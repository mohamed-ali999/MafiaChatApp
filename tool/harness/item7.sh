#!/bin/sh
set +e
KEY=AIzaSyAwSu43CiHHXTwZmcYr26NonC7efzVbVw4
DB=https://mafiachat99-default-rtdb.firebaseio.com
log(){ echo "$*" >> state.log; }
getx(){ echo "$1" | sed -n 's/.*x=\([0-9-]*\).*/\1/p'; }
gety(){ echo "$1" | sed -n 's/.*y=\([0-9-]*\).*/\1/p'; }
getw(){ echo "$1" | sed -n 's/.*w=\([0-9]*\).*/\1/p'; }
geth(){ echo "$1" | sed -n 's/.*h=\([0-9]*\).*/\1/p'; }
tapel(){ L=$(getx "$1"); T=$(gety "$1"); W=$(getw "$1"); H=$(geth "$1"); [ -z "$W" ] && return 1; adb shell input tap $((L+W/2)) $((T+H/2)); return 0; }
shot(){
  N=$1; ok=0; n=0
  while [ $n -lt 4 ]; do
    L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity)
    echo "$L" | grep -q com.mafiachat && ok=1; true
    [ $ok -eq 1 ] && break
    adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1; adb shell wm dismiss-keyguard >/dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity >/dev/null 2>&1; sleep 6; n=$((n+1))
  done
  adb exec-out screencap -p > "$N"; echo "$N | $L | $R" >> state.log
  if [ $ok -eq 0 ]; then log "LEFT_APP at $N"; adb logcat -d > logcat.txt 2>/dev/null; exit 1; fi
  H=$(md5sum "$N" | cut -d" " -f1)
  if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then log "DUP at $N"; adb logcat -d > logcat.txt 2>/dev/null; exit 1; fi
  echo "$H" > /tmp/prev.md5
}
AUTH=$(curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=$KEY" -H 'Content-Type: application/json' -d "{\"email\":\"$(cat .ci_user)@mafia.local\",\"password\":\"$(cat .ci_pass)\",\"returnSecureToken\":true}")
TOK=$(echo "$AUTH" | jq -r '.idToken'); MYU=$(echo "$AUTH" | jq -r '.localId')
ensure_room(){
  adb logcat -c; sleep 4
  F=$(adb logcat -d | grep 'ROOM_FIELD ' | tail -1)
  if [ -n "$F" ]; then log "in_room_ok"; return 0; fi
  # إعادة تشغيل نظيفة: التطبيق بيفتح على تبويب الغرف، وبعدها ندوس أول كارت
  log "app_restart_for_room"
  adb shell am force-stop com.mafiachat.mafiachat_app; sleep 3
  adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 20
  adb logcat -c; sleep 2
  adb shell input tap 540 706; sleep 10
  adb logcat -c; sleep 4
  F=$(adb logcat -d | grep 'ROOM_FIELD ' | tail -1)
  if [ -n "$F" ]; then log "in_room_after_restart"; return 0; fi
  adb shell input tap 540 780; sleep 10
  adb logcat -c; sleep 4
  F=$(adb logcat -d | grep 'ROOM_FIELD ' | tail -1)
  if [ -n "$F" ]; then log "in_room_after_restart2"; return 0; fi
  shot shot-79-not-in-room.png
  log "NOT_IN_ROOM"
  return 1
}
ensure_room || exit 0
RID=$(cat /tmp/rid.txt 2>/dev/null)
log "room_for_block=$RID"
[ -z "$RID" ] && { log "NO_RID_FILE"; exit 0; }
log "item7_room=$RID"

# ===== ١) استفتاء: نعمله من الداتابيز زي ما الشات بيعمل، ونجرب نصوّت من التطبيق =====
PID=$(curl -s -m 25 -X POST "$DB/polls/$RID.json?auth=$TOK" -H 'Content-Type: application/json' -d "{\"q\":\"استفتاء اختبار — رأيك؟\",\"o\":[\"أه\",\"لأ\",\"مش متأكد\"],\"by\":\"$MYU\",\"byName\":\"app_ci_test\",\"ts\":$(date +%s)000}" | jq -r '.name')
log "item7_poll=$PID"
AT=$(adb logcat -d | grep 'ROOM_ATTACH ' | tail -1)
log "item7_attach $AT"
if tapel "$AT"; then
  sleep 7
  PB=$(adb logcat -d | grep 'ROOM_POLL_BTN ' | tail -1)
  log "item7_poll_btn $PB"
  if tapel "$PB"; then
    sleep 6
    shot shot-90-polls.png
    O0=$(adb logcat -d | grep 'POLL_OPT0 ' | tail -1)
    log "item7_opt0 $O0"
    if tapel "$O0"; then
      sleep 4
      log "item7_vote $(adb logcat -d | grep POLL_VOTE | tail -1)"
      log "item7_vote_db=$(curl -s -m 20 "$DB/polls/$RID/$PID/v/$MYU.json?auth=$TOK")"
      shot shot-91-poll-voted.png
    fi
    adb shell input keyevent 4
    sleep 3
  fi
fi

# ===== ٢) حائط الغرفة =====
WB=$(adb logcat -d | grep 'ROOM_WALL_BTN ' | tail -1)
log "item7_wall_btn $WB"
if tapel "$WB"; then
  sleep 5
  shot shot-92-wall.png
  adb shell input keyevent 4
  sleep 3
else log "ITEM7_NO_WALL_BTN"; fi

# ===== ٣) يوتيوب جوه التطبيق =====
AT2=$(adb logcat -d | grep 'ROOM_ATTACH ' | tail -1)
if tapel "$AT2"; then
  sleep 3
  YB=$(adb logcat -d | grep 'ROOM_YOUTUBE_BTN ' | tail -1)
  log "item7_yt_btn $YB"
  if tapel "$YB"; then
    sleep 3
    FB=$(adb logcat -d | grep 'YT_FIELD ' | tail -1)
    log "item7_yt_field $FB"
    if tapel "$FB"; then
      sleep 2
      adb shell input text "quran"
      sleep 2
      SB=$(adb logcat -d | grep 'YT_SEARCH_BTN ' | tail -1)
      if tapel "$SB"; then
        sleep 8
        log "item7_yt_search $(adb logcat -d | grep YT_SEARCH | tail -1)"
        shot shot-93-yt-results.png
        R0=$(adb logcat -d | grep 'YT_ROW0 ' | tail -1)
        log "item7_yt_row0 $R0"
        if tapel "$R0"; then
          sleep 12
          log "item7_yt_player $(adb logcat -d | grep YT_PLAYER | tail -1)"
          shot shot-94-yt-player.png
        else log "ITEM7_NO_YT_ROW"; fi
      else log "ITEM7_NO_YT_SEARCH"; fi
    else log "ITEM7_NO_YT_FIELD"; fi
  else log "ITEM7_NO_YT_BTN"; fi
fi
adb shell input keyevent 4
sleep 2
adb shell input keyevent 4
sleep 2

# تنظيف: امسح الاستفتاء
[ -n "$PID" ] && curl -s -m 20 -X DELETE "$DB/polls/$RID/$PID.json?auth=$TOK" > /dev/null 2>&1
PN=$(adb logcat -d | grep 'POLL_NEW ' | tail -1); log "item7_poll_new $PN"
if tapel "$PN"; then
  sleep 3
  shot shot-95-poll-new.png
  adb shell input tap 540 700; sleep 2
  adb shell input text "pollfromapp"; sleep 2
  POB=$(adb logcat -d | grep 'POLL_CREATE_BTN \|POLL_SAVE ' | tail -1); log "item7_poll_save $POB"
  tapel "$POB"; sleep 4
  log "item7_poll_create $(adb logcat -d | grep POLL_CREATE_OK | tail -1)"
  shot shot-96-poll-created.png
  adb shell input keyevent 4; sleep 2
else log "ITEM7_NO_POLL_NEW"; fi
log "item7_poll_after=$(curl -s -m 20 "$DB/polls/$RID/$PID.json?auth=$TOK")"
log "ITEM7_BLOCK_DONE"
exit 0
