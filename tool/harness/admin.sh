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
log "admin_room=$RID"
MICS0=$(curl -s -m 20 "$DB/rooms/$RID/maxMics.json?auth=$TOK")
log "admin_mics_before=$MICS0"

# ===== أوامر الشات =====
adb logcat -c; sleep 1
FLD=$(adb logcat -d | grep 'ROOM_FIELD ' | tail -1)
log "cmd_field $FLD"
if tapel "$FLD"; then
  sleep 2
  adb shell input text "/dice"
  sleep 2
  SB2=$(adb logcat -d | grep 'ROOM_SEND ' | tail -1)
  if tapel "$SB2"; then
    sleep 4
    log "cmd_dice $(adb logcat -d | grep CMD_DICE | tail -1)"
    shot shot-85-cmd-dice.png
  else log "CMD_NO_SEND"; fi
fi


# ===== لوحة الإدارة =====
SB=$(adb logcat -d | grep 'ROOM_SETTINGS ' | tail -1)
log "admin_settings_btn $SB"
if tapel "$SB"; then
  sleep 4
  AB=$(adb logcat -d | grep 'ADMIN_PANEL_BTN ' | tail -1)
  log "admin_panel_btn $AB"
  if tapel "$AB"; then
    sleep 4
    shot shot-80-admin-room.png
    # تبويب الأعضاء
    MB=$(adb logcat -d | grep 'ADMIN_TAB_MEMBERS ' | tail -1)
    log "admin_tab_members $MB"
    if tapel "$MB"; then
      sleep 3
      shot shot-81-admin-members.png
      R0=$(adb logcat -d | grep 'ADMIN_MEMBER_ROW0 ' | tail -1)
      log "admin_member_row0 $R0"
      if tapel "$R0"; then
        sleep 3
        shot shot-82-admin-member-actions.png
        adb shell input keyevent 4
        sleep 2
      fi
    fi
    # تبويب البوتات
    BB=$(adb logcat -d | grep 'ADMIN_TAB_BOTS ' | tail -1)
    log "admin_tab_bots $BB"
    if tapel "$BB"; then
      sleep 3
      shot shot-83-admin-bots.png
    fi
    # غيّر عدد الكراسي واحفظ (إثبات إن الإعداد بيتحفظ فعلاً)
    RB=$(adb logcat -d | grep 'ADMIN_TAB_ROOM ' | tail -1)
    tapel "$RB"; sleep 3
    FB=$(adb logcat -d | grep 'ADMIN_MICS_FIELD ' | tail -1)
    log "admin_mics_field $FB"
    if tapel "$FB"; then
      sleep 2
      adb shell input keyevent 123
      adb shell input keyevent 67 67
      adb shell input text "4"
      sleep 2
      SV=$(adb logcat -d | grep 'ADMIN_SAVE_ROOM ' | tail -1)
      log "admin_save_btn $SV"
      if tapel "$SV"; then
        sleep 4
        log "admin_room_saved $(adb logcat -d | grep ADMIN_ROOM_SAVED | tail -1)"
        log "admin_mics_after=$(curl -s -m 20 "$DB/rooms/$RID/maxMics.json?auth=$TOK")"
        shot shot-84-admin-saved.png
      else log "ADMIN_NO_SAVE"; fi
    else log "ADMIN_NO_FIELD"; fi
    adb shell input keyevent 4
    sleep 3
  else log "ADMIN_NO_PANEL_BTN"; fi
else log "ADMIN_NO_SETTINGS"; fi

# رجّع عدد الكراسي زي ما كان
if [ "$MICS0" = "null" ]; then
  curl -s -m 20 -X DELETE "$DB/rooms/$RID/maxMics.json?auth=$TOK" > /dev/null 2>&1
else
  curl -s -m 20 -X PUT "$DB/rooms/$RID/maxMics.json?auth=$TOK" -d "$MICS0" > /dev/null 2>&1
fi
log "admin_mics_restored=$(curl -s -m 20 "$DB/rooms/$RID/maxMics.json?auth=$TOK")"

log "ADMIN_BLOCK_DONE"
exit 0
