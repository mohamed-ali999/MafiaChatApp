#!/bin/sh
set +e
KEY=AIzaSyAwSu43CiHHXTwZmcYr26NonC7efzVbVw4
DB=https://mafiachat99-default-rtdb.firebaseio.com
WAVB64=""
log(){ echo "$*" >> state.log; }
if [ ! -s /tmp/wav.b64 ]; then
python3 -c "
import base64,struct,math
sr=8000
frames=b''.join(struct.pack('<h', int(3000*math.sin(2*math.pi*440*i/sr))) for i in range(sr))
hdr=b'RIFF'+struct.pack('<I',36+len(frames))+b'WAVEfmt '+struct.pack('<IHHIIHH',16,1,1,sr,sr*2,2,16)+b'data'+struct.pack('<I',len(frames))
open('/tmp/wav.b64','w').write(base64.b64encode(hdr+frames).decode())
"
fi
WAVB64=$(cat /tmp/wav.b64 2>/dev/null)
log "wav_b64_len=${#WAVB64}"

getx(){ echo "$1" | sed -n 's/.*x=\([0-9-]*\).*/\1/p'; }
gety(){ echo "$1" | sed -n 's/.*y=\([0-9-]*\).*/\1/p'; }
getw(){ echo "$1" | sed -n 's/.*w=\([0-9]*\).*/\1/p'; }
geth(){ echo "$1" | sed -n 's/.*h=\([0-9]*\).*/\1/p'; }
tapel(){
  L=$(getx "$1"); T=$(gety "$1"); W=$(getw "$1"); H=$(geth "$1")
  if [ -z "$W" ]; then return 1; fi
  adb shell input tap $((L+W/2)) $((T+H/2)); return 0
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
  if [ $ok -eq 0 ]; then log "LEFT_APP at $N"; adb logcat -d > logcat.txt 2>/dev/null; return 0; fi
  H=$(md5sum "$N" | cut -d" " -f1)
  if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then log "DUP at $N"; adb logcat -d > logcat.txt 2>/dev/null; return 0; fi
  echo "$H" > /tmp/prev.md5
}
log "audio_in $(adb shell dumpsys media.audio_policy 2>/dev/null | grep -i -m3 'input' | tr -d '\r')"
RID=$(adb logcat -d | grep 'ROOM_ID ' | tail -1 | sed -n 's/.*ROOM_ID //p')
log "voice_room=$RID"
AUTH=$(curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=$KEY" -H 'Content-Type: application/json' -d "{\"email\":\"$(cat .ci_user)@mafia.local\",\"password\":\"$(cat .ci_pass)\",\"returnSecureToken\":true}")
TOK=$(echo "$AUTH" | jq -r '.idToken'); MYU=$(echo "$AUTH" | jq -r '.localId')
log "voice_auth uidlen=${#MYU} toklen=${#TOK}"
STAMP=$(date +%s%N)
E6="ci6_${GITHUB_RUN_ID}_${STAMP}@mafia.local"; P6="Ci6x${GITHUB_RUN_ID}${STAMP}q9"
S6=$(curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$KEY" -H 'Content-Type: application/json' -d "{\"email\":\"$E6\",\"password\":\"$P6\",\"returnSecureToken\":true}")
U6=$(echo "$S6" | jq -r '.localId'); T6=$(echo "$S6" | jq -r '.idToken')
log "voice_peer uidlen=${#U6}"
if [ -n "$RID" ] && [ -n "$U6" ]; then
  printf '{"uid":"%s","name":"صوت تجريبي","role":"member","color":"#22d3ee","type":"voice","text":"","meta":{"src":"data:audio/wav;base64,%s","dur":1,"mime":"audio/wav","sticker":1},"ts":%s}' "$U6" "$WAVB64" "$(date +%s)000" > /tmp/vm.json
  VR=$(curl -s -m 40 -X POST "$DB/rooms/$RID/messages.json?auth=$T6" -H 'Content-Type: application/json' -d @/tmp/vm.json)
  log "voice_post $(echo "$VR" | head -c 40)"
  sleep 6
  adb shell input swipe 540 1600 540 900 300
  sleep 3
  adb shell input swipe 540 1600 540 900 300
  sleep 4
  shot shot-37-voice-note.png
  PB=$(adb logcat -d | grep 'VOICE_PLAYBTN ' | tail -1)
  log "voice_playbtn $PB"
  if tapel "$PB"; then
    sleep 5
    log "voice_play $(adb logcat -d | grep VOICE_PLAY | tail -1)"
    shot shot-38-voice-playing.png
  else log "VOICE_NO_PLAYBTN"; fi
  MYH=$(curl -s -m 25 "$DB/users/$MYU/username.json?auth=$TOK" | tr -d '"')
  [ -z "$MYH" ] || [ "$MYH" = "null" ] && MYH=app_ci_test
  curl -s -m 25 -X POST "$DB/rooms/$RID/messages.json?auth=$T6" -H 'Content-Type: application/json' -d "{\"uid\":\"$U6\",\"name\":\"منشن تجريبي\",\"role\":\"member\",\"color\":\"#22d3ee\",\"type\":\"text\",\"text\":\"@$MYH اختبار منشن\",\"ts\":$(date +%s)000}" > /tmp/m6.json
  log "mention_post $(head -c 40 /tmp/m6.json)"
  sleep 3
  log "mention_hit $(adb logcat -d | grep MENTION_HIT | tail -1)"
  adb shell input swipe 540 1700 540 900 300; sleep 2
  adb shell input swipe 540 1700 540 900 300; sleep 3
  shot shot-39-mention.png
  AB=$(adb logcat -d | grep 'ROOM_AT ' | tail -1)
  if tapel "$AB"; then
    sleep 4
    shot shot-40-mention-picker.png
    MR=$(adb logcat -d | grep 'MENTION_ROW0 ' | tail -1)
    log "mention_row $MR"
    if tapel "$MR"; then
      sleep 3
      log "mention_pick $(adb logcat -d | grep MENTION_PICK | tail -1)"
      SB=$(adb logcat -d | grep 'ROOM_SEND ' | tail -1)
      if tapel "$SB"; then
        sleep 5
        shot shot-41-mention-sent.png
        MT=$(curl -s -m 25 "$DB/rooms/$RID/messages.json?auth=$TOK&orderBy=%22ts%22&limitToLast=4" | jq -r '[to_entries[]|select(.value.uid=="'"$MYU"'")]|last|.value.text' 2>/dev/null)
        log "mention_sent_text $MT"
        case "$MT" in *@*) log "MENTION_SEND_OK";; *) log "MENTION_SEND_FAIL";; esac
      else log "MENTION_NO_SEND_BTN"; fi
    else log "MENTION_NO_ROW"; fi
  else log "MENTION_NO_AT_BTN"; fi
  # name-tap mention: tap the newest other-member sender name, send, verify
  NB=$(adb logcat -d | grep 'MSG_NAME ' | tail -1)
  log "name_rect $NB"
  if tapel "$NB"; then
    sleep 2
    log "name_insert $(adb logcat -d | grep MENTION_INSERT | tail -1)"
    shot shot-42-name-mention.png
    sleep 5
    SB2=$(adb logcat -d | grep 'ROOM_SEND ' | tail -1)
    log "name_send_rect $SB2"
    if tapel "$SB2"; then
      sleep 6
      NT=$(curl -s -m 25 "$DB/rooms/$RID/messages.json?auth=$TOK&orderBy=%22ts%22&limitToLast=3" | jq -r '[to_entries[]|select(.value.uid=="'"$MYU"'")]|last|.value.text' 2>/dev/null)
      log "name_sent_text $NT"
      case "$NT" in
        *@*) log "NAME_MENTION_OK" ;;
        *) log "NAME_MENTION_FAIL"
           SB3=$(adb logcat -d | grep 'ROOM_SEND ' | tail -1)
           log "name_send_retry_rect $SB3"
           tapel "$SB3"; sleep 6
           NT=$(curl -s -m 25 "$DB/rooms/$RID/messages.json?auth=$TOK&orderBy=%22ts%22&limitToLast=3" | jq -r '[to_entries[]|select(.value.uid=="'"$MYU"'")]|last|.value.text' 2>/dev/null)
           log "name_sent_text2 $NT"
           case "$NT" in *@*) log "NAME_MENTION_OK" ;; *) log "NAME_MENTION_FAIL2" ;; esac ;;
      esac
      shot shot-43-name-mention-sent.png
    else log "NAME_NO_SEND"; fi
  else log "NAME_NO_RECT"; fi
  for K in $(curl -s -m 25 "$DB/rooms/$RID/messages.json?auth=$TOK" | jq -r --arg a "$U6" --arg b "$MYU" 'to_entries[]|select(.value.uid==$a or .value.uid==$b)|.key'); do
    curl -s -m 20 -X DELETE "$DB/rooms/$RID/messages/$K.json?auth=$TOK" > /dev/null 2>&1
  done
  log "test_msgs_left $(curl -s -m 25 "$DB/rooms/$RID/messages.json?auth=$TOK" | jq -r --arg a "$U6" --arg b "$MYU" '[to_entries[]|select(.value.uid==$a or .value.uid==$b)]|length')"
  curl -s -m 25 -X DELETE "$DB/users/$U6.json?auth=$T6" > /dev/null 2>&1
fi
log "VOICE_BLOCK_DONE"
exit 0
