set +e
rm -f state.log
echo "mk run=${GITHUB_RUN_ID}" > state.log
log(){ echo "$*" >> state.log; }
getx(){ echo "$1" | sed -n 's/.*x=\([0-9-]*\).*/\1/p'; }
gety(){ echo "$1" | sed -n 's/.*y=\([0-9-]*\).*/\1/p'; }
getw(){ echo "$1" | sed -n 's/.*w=\([0-9]*\).*/\1/p'; }
geth(){ echo "$1" | sed -n 's/.*h=\([0-9]*\).*/\1/p'; }
tapel(){ L=$(getx "$1"); T=$(gety "$1"); W=$(getw "$1"); H=$(geth "$1"); [ -z "$W" ] && return 1; adb shell input tap $((L+W/2)) $((T+H/2)); return 0; }
shot(){
  N=$1
  L=$(adb shell dumpsys window | grep -m1 mCurrentFocus)
  adb exec-out screencap -p > "$N"
  echo "$N | $L" >> state.log
  if ! echo "$L" | grep -q com.mafiachat; then log "LEFT_APP at $N"; fi
  return 0
}

adb start-server >/dev/null 2>&1
n=0; while [ -z "$(adb devices | grep -w device | grep -v List)" ] && [ $n -lt 60 ]; do sleep 5; n=$((n+1)); done
adb wait-for-device
j=0; while [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" != "1" ] && [ $j -lt 80 ]; do sleep 3; j=$((j+1)); done
sleep 20
adb shell input keyevent KEYCODE_WAKEUP; adb shell wm dismiss-keyguard; true
adb install -r app-x86_64-release.apk
adb shell pm grant com.mafiachat.mafiachat_app android.permission.RECORD_AUDIO || true
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0
adb shell settings put global hide_error_dialogs 1 || true
adb shell svc power stayon true || true
adb shell am start -n com.mafiachat.mafiachat_app/.MainActivity
sleep 28
shot mk-0-login.png

adb shell input tap 534 1271
sleep 2
adb shell input text "$(cat .ci_user)"
sleep 1
adb shell input keyevent 61
sleep 1
adb shell input text "$(cat .ci_pass)"
sleep 1
adb shell input keyevent 66
sleep 25
shot mk-1-rooms.png

# الغرفة العامة (الكارت التاني)
adb shell input tap 540 920
sleep 15
shot mk-2-room.png
adb shell input keyevent 4
sleep 4

# تبويب الألعاب
adb shell input tap 323 2160
sleep 7
shot mk-3-games.png

# تبويب ملفي
adb shell input tap 108 2160
sleep 7
shot mk-4-profile.png

# المتجر من داخل ملفي
SE=$(adb logcat -d | grep 'SHOP_ENTRY ' | tail -1)
log "shop_entry $SE"
if tapel "$SE"; then
  sleep 7
  shot mk-5-shop.png
else
  log "NO_SHOP_ENTRY"
fi

adb logcat -d > logcat.txt 2>/dev/null
log MK_DONE
exit 0

# rerun marker
