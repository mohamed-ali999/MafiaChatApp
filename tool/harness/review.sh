#!/bin/sh
set +e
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
  adb exec-out screencap -p > "$N"; echo "$N | $L" >> state.log
  if [ $ok -eq 0 ]; then log "LEFT_APP at $N"; return 0; fi
  H=$(md5sum "$N" | cut -d" " -f1)
  if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then log "DUP at $N"; return 0; fi
  echo "$H" > /tmp/prev.md5
  return 0
}
# رجوع للرئيسية
adb shell input keyevent 4; sleep 2
adb shell input keyevent 4; sleep 2

# ١) تبويب الخاص
D=$(adb logcat -d | grep 'NAV_DMS ' | tail -1); log "nav_dms $D"
if tapel "$D"; then
  sleep 4
  shot shot-80-dms.png
  adb shell input tap 540 480; sleep 4
  shot shot-81-dm-thread.png
  adb shell input keyevent 4; sleep 3
else log "NO_NAV_DMS"; fi

# ٢) الإشعارات من الجرس في الهيدر
adb shell input tap 217 217; sleep 4
shot shot-82-notifications.png
adb shell input keyevent 4; sleep 3

# ٣) تبويب ملفي
M=$(adb logcat -d | grep 'NAV_ME ' | tail -1); log "nav_me $M"
if tapel "$M"; then
  sleep 4
  shot shot-83-me.png
  adb shell input swipe 540 1500 540 800 300; sleep 2
  shot shot-84-me-scrolled.png
else log "NO_NAV_ME"; fi

# ٤) تبويب الأعضاء (قايمة الأعضاء)
MB=$(adb logcat -d | grep 'NAV_MEMBERS ' | tail -1); log "nav_members $MB"
if tapel "$MB"; then
  sleep 4
  shot shot-85-members.png
else log "NO_NAV_MEMBERS"; fi

# ٥) تبويب الألعاب
G=$(adb logcat -d | grep 'NAV_GAMES ' | tail -1); log "nav_games $G"
if tapel "$G"; then
  sleep 4
  shot shot-86-games.png
else log "NO_NAV_GAMES"; fi

# ٦) تبويب الغرف تاني
RB=$(adb logcat -d | grep 'NAV_ROOMS ' | tail -1); log "nav_rooms $RB"
if tapel "$RB"; then
  sleep 3
  shot shot-87-rooms.png
else log "NO_NAV_ROOMS"; fi
log "REVIEW_BLOCK_DONE"
exit 0
