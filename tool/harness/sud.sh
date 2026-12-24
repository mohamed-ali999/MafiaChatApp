#!/bin/sh
log(){ echo "$*" >> state.log; }
CMD="$1"
getx(){ echo "$1" | sed -n 's/.*x=\([0-9-]*\).*/\1/p'; }
gety(){ echo "$1" | sed -n 's/.*y=\([0-9-]*\).*/\1/p'; }
getw(){ echo "$1" | sed -n 's/.*w=\([0-9]*\).*/\1/p'; }
geth(){ echo "$1" | sed -n 's/.*h=\([0-9]*\).*/\1/p'; }
tile(){ adb logcat -d | grep 'GAMES_TILE sudoku ' | tail -1; }
if [ "$CMD" = "back" ]; then
  adb shell input keyevent 4
  sleep 3
  adb shell input tap 540 2166
  sleep 3
  T2=$(adb logcat -d | grep 'GAMES_TILE online ' | tail -1)
  W2=$(echo "$T2" | sed -n 's/.*w=\([0-9]*\).*/\1/p')
  if [ -n "$W2" ]; then
    X2=$(echo "$T2" | sed -n 's/.*x=\([0-9-]*\).*/\1/p')
    Y2=$(echo "$T2" | sed -n 's/.*y=\([0-9-]*\).*/\1/p')
    H2=$(echo "$T2" | sed -n 's/.*h=\([0-9]*\).*/\1/p')
    adb shell input tap $((X2+W2/2)) $((Y2+H2/2))
  else
    adb shell input tap 540 340
  fi
  sleep 4
  log "sudoku_back_to_panel"
  exit 0
fi
adb shell input keyevent 4
sleep 3
adb shell input tap 540 2166
sleep 4
T=$(tile)
i=0
while [ $i -lt 4 ] && [ -z "$T" ]; do
  adb shell input keyevent 4
  sleep 2
  R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity)
  if ! echo "$R" | grep -q com.mafiachat; then
    adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity >/dev/null 2>&1
    sleep 5
    adb shell input tap 540 2166
    sleep 4
  fi
  T=$(tile)
  i=$((i+1))
done
log "games_tile $T"
W=$(getw "$T")
if [ -z "$W" ]; then log "GAMES_TILE_MISSING"; exit 1; fi
CX=$(( $(getx "$T") + W/2 )); CY=$(( $(gety "$T") + $(geth "$T")/2 ))
if [ "$CX" -lt 60 ]; then CX=200; fi
if [ "$CX" -gt 1020 ]; then CX=880; fi
log "sudoku_tap $CX $CY"
adb shell input tap $CX $CY
sleep 6
exit 0
