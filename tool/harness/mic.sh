#!/bin/sh
log(){ echo "$*" >> state.log; }
getx(){ echo "$1" | sed -n 's/.*x=\([0-9-]*\).*/\1/p'; }
gety(){ echo "$1" | sed -n 's/.*y=\([0-9-]*\).*/\1/p'; }
getw(){ echo "$1" | sed -n 's/.*w=\([0-9]*\).*/\1/p'; }
geth(){ echo "$1" | sed -n 's/.*h=\([0-9]*\).*/\1/p'; }
peer_cleanup(){
  PL=$(grep 'MICP joined room' /tmp/mic_peer.log 2>/dev/null | tail -1)
  PROOM=$(echo "$PL" | sed -n 's/.*joined room \([^ ]*\) seat.*/\1/p')
  PSEAT=$(echo "$PL" | sed -n 's/.*seat \([0-9]*\).*/\1/p')
  if [ -n "$PROOM" ] && [ -n "$PSEAT" ]; then
    PTOK=$(curl -sS -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=AIzaSyAwSu43CiHHXTwZmcYr26NonC7efzVbVw4" -H 'Content-Type: application/json' -d "{\"email\":\"$(cat .ci_user | sed 's/@.*//')@mafia.local\",\"password\":\"$(cat .ci_pass)\",\"returnSecureToken\":true}" | sed -n 's/.*"idToken" *: *"\([^"]*\)".*/\1/p')
    curl -sS -X DELETE "https://mafiachat99-default-rtdb.firebaseio.com/mics/$PROOM/$PSEAT.json?auth=$PTOK" > /tmp/cleanup.json 2>&1
    log "peer_seat_cleanup room=$PROOM seat=$PSEAT after=$(curl -sS "https://mafiachat99-default-rtdb.firebaseio.com/mics/$PROOM/$PSEAT.json?auth=$PTOK")"
  fi
}
shot(){
  N=$1; ok=0; n=0
  while [ $n -lt 4 ]; do
    L=$(adb shell dumpsys window | grep -m1 mCurrentFocus)
    R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity)
    echo "$L" | grep -q com.mafiachat && ok=1
    [ $ok -eq 1 ] && break
    adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1; adb shell wm dismiss-keyguard >/dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity >/dev/null 2>&1
    sleep 6; n=$((n+1))
  done
  adb exec-out screencap -p > "$N"
  echo "$N | $L | $R" >> state.log
  if [ $ok -eq 0 ]; then log "LEFT_APP at $N: $L | $R"; adb logcat -d > logcat.txt 2>/dev/null; peer_cleanup; true; fi
  H=$(md5sum "$N" | cut -d" " -f1)
  if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then log "DUP at $N"; adb logcat -d > logcat.txt 2>/dev/null; peer_cleanup; true; fi
  echo "$H" > /tmp/prev.md5
}
S1=$(adb logcat -d | grep 'MIC_SEAT1 ' | tail -1)
S2=$(adb logcat -d | grep 'MIC_SEAT2 ' | tail -1)
S3=$(adb logcat -d | grep 'MIC_SEAT3 ' | tail -1)
log "mic_seat1 $S1"
log "mic_seat2 $S2"
log "mic_seat3 $S3"
W1=$(getw "$S1")
if [ -z "$W1" ]; then log "MIC_NO_SEATS"; exit 0; fi
CX=0; CY=0
for SEAT in "$S1" "$S2" "$S3"; do
  SW=$(getw "$SEAT")
  [ -z "$SW" ] && continue
  TX=$(( $(getx "$SEAT") + SW/2 )); TY=$(( $(gety "$SEAT") + $(geth "$SEAT")/2 ))
  log "mic_tap_try $TX $TY"
  adb shell input tap $TX $TY
  sleep 7
  if adb logcat -d | grep -q MIC_JOIN; then
    CX=$TX; CY=$TY
    log "mic_join_ok seat_tap=$TX,$TY $(adb logcat -d | grep MIC_JOIN | tail -1)"
    break
  fi
  log "mic_tap_miss $TX $TY tap=$(adb logcat -d | grep MIC_TAP | tail -1) gum=$(adb logcat -d | grep -E 'MIC_GUM|MIC_ERR' | tail -1)"
done
if [ "$CX" = "0" ]; then log "MIC_NO_JOIN"; exit 0; fi
shot shot-32-mic-seats.png
CU=$(cat .ci_user)
case "$CU" in
  *@*) ;;
  *) CU="$CU@mafia.local" ;;
esac
log "mic_creds_email_suffix=$(echo "$CU" | sed 's/.*@//')"
sed -i -e "s|__CU__|$CU|" -e "s|__CP__|$(cat .ci_pass)|" /tmp/mic_peer.html
grep -c 'const CUSER=' /tmp/mic_peer.html >> state.log 2>/dev/null
python3 -m http.server 8899 --directory /tmp > /tmp/httpd.log 2>&1 &
sleep 2
CH=$(command -v google-chrome || command -v google-chrome-stable || command -v chromium || command -v chromium-browser || echo none)
log "chrome=$CH"
if [ "$CH" != "none" ]; then
  $CH --headless=new --no-sandbox --disable-gpu --autoplay-policy=no-user-gesture-required --enable-logging=stderr --v=1 "http://127.0.0.1:8899/mic_peer.html?run=$GITHUB_RUN_ID" > /tmp/mic_peer.log 2>&1 &
fi
sleep 45
grep 'MICP' /tmp/mic_peer.log | tail -12 >> state.log 2>/dev/null
shot shot-33-mic-peer-joined.png
peer_cleanup
LS=$(adb logcat -d | grep MIC_STATS | tail -1)
log "mic_last $LS"
log "mic_stats_count $(adb logcat -d | grep -c MIC_STATS)"
IB=$(echo "$LS" | sed -n 's/.*in_bytes=\([0-9]*\).*/\1/p')
if [ -n "$IB" ] && [ "$IB" -gt 0 ]; then log "MIC_AUDIO_IN $IB"; else log "MIC_NO_AUDIO $LS"; fi
B=$(adb logcat -d | grep 'MIC_BTN ' | tail -1)
BW=$(getw "$B")
log "mic_btn $B"
if [ -n "$BW" ]; then
  BX=$(( $(getx "$B") + BW/2 )); BY=$(( $(gety "$B") + $(geth "$B")/2 ))
  adb shell input tap $BX $BY
  sleep 3
  log "mic_mute_off $(adb logcat -d | grep MIC_MUTE | tail -1)"
  shot shot-34-mic-muted.png
  adb shell input tap $BX $BY
  sleep 3
  log "mic_mute_on $(adb logcat -d | grep MIC_MUTE | tail -1)"
  shot shot-35-mic-open.png
fi
adb shell input tap $CX $CY
sleep 5
log "mic_leave $(adb logcat -d | grep MIC_LEAVE | tail -1)"
adb exec-out screencap -p > shot-36-mic-left.png; echo "shot-36-mic-left.png | forced-capture" >> state.log
pkill -f mic_peer.html >/dev/null 2>&1
log "MIC_BLOCK_DONE"
exit 0
