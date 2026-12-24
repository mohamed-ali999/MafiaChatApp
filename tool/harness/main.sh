set +e
rm -f state.log logcat.txt
echo "run=${GITHUB_RUN_ID} sha=${GITHUB_SHA}" > state.log
adb start-server >/dev/null 2>&1
adb logcat -G 32M >/dev/null 2>&1; adb logcat -c >/dev/null 2>&1; echo "logcat buffer 32M" 
n=0; while [ -z "$(adb devices | grep -w device | grep -v List)" ] && [ $n -lt 60 ]; do sleep 5; n=$((n+1)); done; echo "adb_device_wait=$n" >> state.log
adb wait-for-device
j=0; while [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" != "1" ] && [ $j -lt 80 ]; do sleep 3; j=$((j+1)); done; echo "boot_completed after $j waits" >> state.log
sleep 20
adb shell input keyevent KEYCODE_WAKEUP; adb shell wm dismiss-keyguard; true
adb install -r app-release.apk
adb shell pm grant com.mafiachat.mafiachat_app android.permission.RECORD_AUDIO || true
adb shell screencap -p /sdcard/Pictures/test.png || true
adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Pictures/test.png > /dev/null 2>&1 || true
adb shell settings put secure show_ime_with_hard_keyboard 0
adb shell settings put secure show_ime_with_hard_keyboard 0 --user 0 2>/dev/null || true
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0
adb shell dumpsys package com.mafiachat.mafiachat_app | grep -m1 versionName || true
adb shell svc power stayon true || true
adb shell settings put global hide_error_dialogs 1 || true
adb shell pm disable-user --user 0 com.google.android.apps.nexuslauncher || true
adb shell am force-stop com.google.android.apps.nexuslauncher || true
adb shell settings put secure anr_show_background 0 || true
adb shell input keyevent KEYCODE_WAKEUP; adb shell wm dismiss-keyguard; true
sleep 5
adb shell am start -n com.mafiachat.mafiachat_app/.MainActivity
sleep 25
# الفوكس ساعات بيفضل null بعد البوت — بنستنى لحد ما التطبيق يبقى هو الفوكس فعلاً
f=0; while [ $f -lt 12 ]; do W=$(adb shell dumpsys window | grep -E -m2 'mCurrentFocus|mFocusedApp'); echo "$W" | grep -q com.mafiachat && break; adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1; adb shell wm dismiss-keyguard >/dev/null 2>&1; adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -n com.mafiachat.mafiachat_app/.MainActivity >/dev/null 2>&1; sleep 6; f=$((f+1)); done; echo "focus_waits=$f $(adb shell dumpsys window | grep -m1 mCurrentFocus)" >> state.log
i=0; while [ $i -lt 20 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); echo "wait $i | $L" >> state.log; echo "$L" | grep -q com.mafiachat && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; i=$((i+1)); sleep 10; done; true
adb exec-out screencap -p > shot-01-login.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-01-login.png; n=$((n+1)); done; echo "shot-01-login.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-01-login.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-01-login.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-01-login.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
adb shell input tap 534 1271
sleep 2
adb shell input text "$(cat .ci_user)"
sleep 1
adb shell input keyevent 61
sleep 1
adb shell input text "$(cat .ci_pass)"
sleep 1
adb shell input keyevent 66
sleep 20
adb exec-out screencap -p > shot-02-room-list.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-02-room-list.png; n=$((n+1)); done; echo "shot-02-room-list.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-02-room-list.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-02-room-list.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-02-room-list.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
adb shell input tap 540 694
sleep 8
adb exec-out screencap -p > shot-03-room.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-03-room.png; n=$((n+1)); done; echo "shot-03-room.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-03-room.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-03-room.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-03-room.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
echo "composer block removed (typing proof deferred)" >> state.log
cp tool/harness/mic_peer.html /tmp/mic_peer.html
cp tool/harness/mic.sh /tmp/mic.sh
echo "== BLOCK mic.sh start ==" 
sh /tmp/mic.sh || true
echo "== BLOCK mic.sh end ==" 
cp tool/harness/voice.sh /tmp/voice.sh
echo "== BLOCK voice.sh start ==" 
sh /tmp/voice.sh || true
echo "== BLOCK voice.sh end ==" 
cp tool/harness/profile.sh /tmp/profile.sh
echo "== BLOCK profile.sh start ==" 
sh /tmp/profile.sh || true
echo "== BLOCK profile.sh end ==" 
cp tool/harness/room2.sh /tmp/room2.sh
echo "== BLOCK room2.sh start ==" 
sh /tmp/room2.sh || true
echo "== BLOCK room2.sh end ==" 
cp tool/harness/shop.sh /tmp/shop.sh
echo "== BLOCK shop.sh start ==" 
sh /tmp/shop.sh || true
echo "== BLOCK shop.sh end ==" 
cp tool/harness/admin.sh /tmp/admin.sh
echo "== BLOCK admin.sh start ==" 
sh /tmp/admin.sh || true
echo "== BLOCK admin.sh end ==" 
cp tool/harness/item7.sh /tmp/item7.sh
echo "== BLOCK item7.sh start ==" 
sh /tmp/item7.sh || true
echo "== BLOCK item7.sh end ==" 
adb shell input keyevent 4
sleep 3
adb shell input tap 947 400
sleep 2
adb shell input tap 230 250
sleep 2
adb shell input tap 947 400
sleep 2
adb exec-out screencap -p > shot-06-story-sheet.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-06-story-sheet.png; n=$((n+1)); done; echo "shot-06-story-sheet.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-06-story-sheet.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-06-story-sheet.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-06-story-sheet.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
adb shell input tap 540 2136
sleep 3
adb shell input text "test%sstory"
sleep 2
adb exec-out screencap -p > shot-07-story-text.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-07-story-text.png; n=$((n+1)); done; echo "shot-07-story-text.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-07-story-text.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-07-story-text.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-07-story-text.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
adb shell input keyevent 66
sleep 5
adb exec-out screencap -p > shot-08-after-publish.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-08-after-publish.png; n=$((n+1)); done; echo "shot-08-after-publish.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-08-after-publish.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-08-after-publish.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-08-after-publish.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
adb shell input tap 947 400
sleep 4
adb exec-out screencap -p > shot-09-story-viewer.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-09-story-viewer.png; n=$((n+1)); done; echo "shot-09-story-viewer.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-09-story-viewer.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-09-story-viewer.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-09-story-viewer.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
adb shell input tap 93 213
sleep 2
adb shell input tap 323 2197
sleep 3
adb exec-out screencap -p > shot-10-games-tab.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-10-games-tab.png; n=$((n+1)); done; echo "shot-10-games-tab.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-10-games-tab.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-10-games-tab.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-10-games-tab.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
adb shell input tap 540 340
sleep 3
adb exec-out screencap -p > shot-11-games-panel.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-11-games-panel.png; n=$((n+1)); done; echo "shot-11-games-panel.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-11-games-panel.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-11-games-panel.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-11-games-panel.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
cp tool/harness/sud.sh /tmp/sud.sh
echo "== BLOCK sud.sh start ==" 
sh /tmp/sud.sh || true
echo "== BLOCK sud.sh end ==" 
adb exec-out screencap -p > shot-28-sudoku-board.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-28-sudoku-board.png; n=$((n+1)); done; echo "shot-28-sudoku-board.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-28-sudoku-board.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-28-sudoku-board.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-28-sudoku-board.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
SG=$(adb logcat -d | grep SUDOKU_GRID | tail -1); SP=$(adb logcat -d | grep SUDOKU_PAD | tail -1); SK=$(adb logcat -d | grep SUDOKU_CHECK | tail -1); GX=$(echo "$SG" | sed -n 's/.*x=\([0-9-]*\).*/\1/p'); GY=$(echo "$SG" | sed -n 's/.*y=\([0-9-]*\).*/\1/p'); GW=$(echo "$SG" | sed -n 's/.*w=\([0-9]*\).*/\1/p'); GH=$(echo "$SG" | sed -n 's/.*h=\([0-9]*\).*/\1/p'); PX=$(echo "$SP" | sed -n 's/.*x=\([0-9-]*\).*/\1/p'); PY=$(echo "$SP" | sed -n 's/.*y=\([0-9-]*\).*/\1/p'); PW=$(echo "$SP" | sed -n 's/.*w=\([0-9]*\).*/\1/p'); PH=$(echo "$SP" | sed -n 's/.*h=\([0-9]*\).*/\1/p'); CX=$(echo "$SK" | sed -n 's/.*x=\([0-9-]*\).*/\1/p'); CY=$(echo "$SK" | sed -n 's/.*y=\([0-9-]*\).*/\1/p'); CW=$(echo "$SK" | sed -n 's/.*w=\([0-9]*\).*/\1/p'); CH=$(echo "$SK" | sed -n 's/.*h=\([0-9]*\).*/\1/p'); printf "GX=%s\nGY=%s\nGW=%s\nGH=%s\nPX=%s\nPY=%s\nPW=%s\nPH=%s\nCX=%s\nCY=%s\nCW=%s\nCH=%s\n" "$GX" "$GY" "$GW" "$GH" "$PX" "$PY" "$PW" "$PH" "$CX" "$CY" "$CW" "$CH" > /tmp/sud.env; echo "sudoku_grid $SG" >> state.log; echo "sudoku_pad $SP" >> state.log; if [ -z "$GW" ] || [ -z "$PW" ]; then echo "SUDOKU_NO_RECTS" | tee -a state.log; true; fi
. /tmp/sud.env; adb shell input tap $(awk -v x=$GX -v w=$GW 'BEGIN{c=w/9; printf "%d", x+2.5*c}') $(awk -v y=$GY -v h=$GH 'BEGIN{c=h/9; printf "%d", y+0.5*c}')
sleep 2
adb exec-out screencap -p > shot-29-sudoku-cell.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-29-sudoku-cell.png; n=$((n+1)); done; echo "shot-29-sudoku-cell.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-29-sudoku-cell.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-29-sudoku-cell.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-29-sudoku-cell.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
. /tmp/sud.env; adb shell input tap $(awk -v x=$PX -v w=$PW 'BEGIN{c=w/5; printf "%d", x+0.5*c}') $(awk -v y=$PY -v h=$PH 'BEGIN{printf "%d", y+h/2}')
sleep 2
adb exec-out screencap -p > shot-30-sudoku-filled.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-30-sudoku-filled.png; n=$((n+1)); done; echo "shot-30-sudoku-filled.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-30-sudoku-filled.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-30-sudoku-filled.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-30-sudoku-filled.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
. /tmp/sud.env; adb shell input tap $((CX+CW/2)) $((CY+CH/2))
sleep 2
adb exec-out screencap -p > shot-31-sudoku-check.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-31-sudoku-check.png; n=$((n+1)); done; echo "shot-31-sudoku-check.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-31-sudoku-check.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-31-sudoku-check.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-31-sudoku-check.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
echo "== BLOCK sud.sh start ==" 
sh /tmp/sud.sh back || true
echo "== BLOCK sud.sh end ==" 
adb shell input tap 806 383
sleep 6
adb exec-out screencap -p > shot-12-xo-board.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-12-xo-board.png; n=$((n+1)); done; echo "shot-12-xo-board.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-12-xo-board.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-12-xo-board.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-12-xo-board.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
cp tool/harness/p2.sh /tmp/p2.sh
echo "== BLOCK p2.sh start ==" 
sh /tmp/p2.sh setup || true
echo "== BLOCK p2.sh end ==" 
adb exec-out screencap -p > shot-13-xo-opponent-joined.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-13-xo-opponent-joined.png; n=$((n+1)); done; echo "shot-13-xo-opponent-joined.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-13-xo-opponent-joined.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-13-xo-opponent-joined.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-13-xo-opponent-joined.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
adb shell input tap 209 746
sleep 3
adb exec-out screencap -p > shot-14-xo-x-moved.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-14-xo-x-moved.png; n=$((n+1)); done; echo "shot-14-xo-x-moved.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-14-xo-x-moved.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-14-xo-x-moved.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-14-xo-x-moved.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
echo "== BLOCK p2.sh start ==" 
sh /tmp/p2.sh move 3 || true
echo "== BLOCK p2.sh end ==" 
sleep 3
adb exec-out screencap -p > shot-15-xo-o-moved.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-15-xo-o-moved.png; n=$((n+1)); done; echo "shot-15-xo-o-moved.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-15-xo-o-moved.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-15-xo-o-moved.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-15-xo-o-moved.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
adb shell input tap 539 746
sleep 3
echo "== BLOCK p2.sh start ==" 
sh /tmp/p2.sh move 4 || true
echo "== BLOCK p2.sh end ==" 
sleep 3
adb shell input tap 874 746
sleep 4
adb exec-out screencap -p > shot-16-xo-win.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-16-xo-win.png; n=$((n+1)); done; echo "shot-16-xo-win.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-16-xo-win.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-16-xo-win.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-16-xo-win.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
echo "== BLOCK p2.sh start ==" 
sh /tmp/p2.sh final || true
echo "== BLOCK p2.sh end ==" 
adb shell input tap 540 2166
sleep 3
adb shell input tap 275 383
sleep 7
adb exec-out screencap -p > shot-17-chess-board.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-17-chess-board.png; n=$((n+1)); done; echo "shot-17-chess-board.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-17-chess-board.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-17-chess-board.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-17-chess-board.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
CB=$(adb logcat -d | grep CHESS_BOARD | tail -1); BX=$(echo "$CB" | sed -n 's/.*x=\([0-9-]*\).*/\1/p'); BY=$(echo "$CB" | sed -n 's/.*y=\([0-9-]*\).*/\1/p'); BW=$(echo "$CB" | sed -n 's/.*w=\([0-9]*\).*/\1/p'); printf "BX=%s\nBY=%s\nBW=%s\n" "$BX" "$BY" "$BW" > /tmp/chess.env; echo "chess_board $CB" >> state.log; if [ -z "$BW" ] || [ "$BW" -lt 100 ]; then echo "CHESS_NO_BOARD $CB" | tee -a state.log; true; fi
echo "== BLOCK p2.sh start ==" 
sh /tmp/p2.sh chess || true
echo "== BLOCK p2.sh end ==" 
sleep 2
adb exec-out screencap -p > shot-18-chess-opponent-joined.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-18-chess-opponent-joined.png; n=$((n+1)); done; echo "shot-18-chess-opponent-joined.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-18-chess-opponent-joined.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-18-chess-opponent-joined.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-18-chess-opponent-joined.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
. /tmp/chess.env; adb shell input tap $(awk -v x=$BX -v w=$BW -v i=52 'BEGIN{c=w/8; printf "%d", x+(i%8)*c+c/2}') $(awk -v y=$BY -v w=$BW -v i=52 'BEGIN{c=w/8; printf "%d", y+int(i/8)*c+c/2}')
sleep 2
. /tmp/chess.env; adb shell input tap $(awk -v x=$BX -v w=$BW -v i=36 'BEGIN{c=w/8; printf "%d", x+(i%8)*c+c/2}') $(awk -v y=$BY -v w=$BW -v i=36 'BEGIN{c=w/8; printf "%d", y+int(i/8)*c+c/2}')
sleep 4
echo "== BLOCK p2.sh start ==" 
sh /tmp/p2.sh chmove 13 21 || true
echo "== BLOCK p2.sh end ==" 
sleep 3
. /tmp/chess.env; adb shell input tap $(awk -v x=$BX -v w=$BW -v i=51 'BEGIN{c=w/8; printf "%d", x+(i%8)*c+c/2}') $(awk -v y=$BY -v w=$BW -v i=51 'BEGIN{c=w/8; printf "%d", y+int(i/8)*c+c/2}')
sleep 2
. /tmp/chess.env; adb shell input tap $(awk -v x=$BX -v w=$BW -v i=35 'BEGIN{c=w/8; printf "%d", x+(i%8)*c+c/2}') $(awk -v y=$BY -v w=$BW -v i=35 'BEGIN{c=w/8; printf "%d", y+int(i/8)*c+c/2}')
sleep 4
echo "== BLOCK p2.sh start ==" 
sh /tmp/p2.sh chmove 14 30 || true
echo "== BLOCK p2.sh end ==" 
sleep 3
adb exec-out screencap -p > shot-19-chess-before-mate.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-19-chess-before-mate.png; n=$((n+1)); done; echo "shot-19-chess-before-mate.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-19-chess-before-mate.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-19-chess-before-mate.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-19-chess-before-mate.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
. /tmp/chess.env; adb shell input tap $(awk -v x=$BX -v w=$BW -v i=59 'BEGIN{c=w/8; printf "%d", x+(i%8)*c+c/2}') $(awk -v y=$BY -v w=$BW -v i=59 'BEGIN{c=w/8; printf "%d", y+int(i/8)*c+c/2}')
sleep 2
. /tmp/chess.env; adb shell input tap $(awk -v x=$BX -v w=$BW -v i=31 'BEGIN{c=w/8; printf "%d", x+(i%8)*c+c/2}') $(awk -v y=$BY -v w=$BW -v i=31 'BEGIN{c=w/8; printf "%d", y+int(i/8)*c+c/2}')
sleep 5
adb exec-out screencap -p > shot-20-chess-mate.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-20-chess-mate.png; n=$((n+1)); done; echo "shot-20-chess-mate.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-20-chess-mate.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-20-chess-mate.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-20-chess-mate.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
echo "== BLOCK p2.sh start ==" 
sh /tmp/p2.sh chessfinal || true
echo "== BLOCK p2.sh end ==" 
cp tool/harness/dom.sh /tmp/dom.sh
adb shell input tap 540 2166
sleep 3
adb shell input tap 806 520
sleep 7
adb exec-out screencap -p > shot-21-domino-board.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-21-domino-board.png; n=$((n+1)); done; echo "shot-21-domino-board.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-21-domino-board.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-21-domino-board.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-21-domino-board.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
DH=$(adb logcat -d | grep DOMINO_HAND | tail -1); HX=$(echo "$DH" | sed -n 's/.*x=\([0-9-]*\).*/\1/p'); HY=$(echo "$DH" | sed -n 's/.*y=\([0-9-]*\).*/\1/p'); HW=$(echo "$DH" | sed -n 's/.*w=\([0-9]*\).*/\1/p'); HH=$(echo "$DH" | sed -n 's/.*h=\([0-9]*\).*/\1/p'); printf "HX=%s\nHY=%s\nHW=%s\nHH=%s\n" "$HX" "$HY" "$HW" "$HH" > /tmp/dom.env; echo "domino_hand $DH" >> state.log; if [ -z "$HW" ] || [ "$HW" -lt 100 ]; then echo "DOMINO_NO_HAND $DH" | tee -a state.log; true; fi
echo "== BLOCK dom.sh start ==" 
sh /tmp/dom.sh start || true
echo "== BLOCK dom.sh end ==" 
sleep 2
adb exec-out screencap -p > shot-22-domino-joined.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-22-domino-joined.png; n=$((n+1)); done; echo "shot-22-domino-joined.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-22-domino-joined.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-22-domino-joined.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-22-domino-joined.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
echo "== BLOCK dom.sh start ==" 
sh /tmp/dom.sh drive || true
echo "== BLOCK dom.sh end ==" 
sleep 2
adb exec-out screencap -p > shot-24-domino-win.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-24-domino-win.png; n=$((n+1)); done; echo "shot-24-domino-win.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-24-domino-win.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-24-domino-win.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-24-domino-win.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
echo "== BLOCK dom.sh start ==" 
sh /tmp/dom.sh final || true
echo "== BLOCK dom.sh end ==" 
cp tool/harness/snake.sh /tmp/snake.sh
adb shell input tap 540 2166
sleep 3
adb shell input tap 275 520
sleep 7
adb exec-out screencap -p > shot-25-snake-board.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-25-snake-board.png; n=$((n+1)); done; echo "shot-25-snake-board.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-25-snake-board.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-25-snake-board.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-25-snake-board.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
echo "== BLOCK snake.sh start ==" 
sh /tmp/snake.sh start || true
echo "== BLOCK snake.sh end ==" 
sleep 2
echo "== BLOCK snake.sh start ==" 
sh /tmp/snake.sh drive || true
echo "== BLOCK snake.sh end ==" 
sleep 2
adb exec-out screencap -p > shot-27-snake-win.png; ok=0; n=0; while [ $n -lt 4 ]; do L=$(adb shell dumpsys window | grep -m1 mCurrentFocus); R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity); echo "try$n focus=$L resumed=$R" >> state.log; adb shell dumpsys window | grep mCurrentFocus | head -3 >> state.log 2>&1; echo "$L" | grep -q com.mafiachat && ok=1; true; [ $ok -eq 1 ] && break; adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1; adb shell wm dismiss-keyguard > /dev/null 2>&1; adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity > /dev/null 2>&1; sleep 14; adb exec-out screencap -p > shot-27-snake-win.png; n=$((n+1)); done; echo "shot-27-snake-win.png | $L | $R" >> state.log; if [ $ok -eq 0 ]; then echo "LEFT_APP at shot-27-snake-win.png: $L | $R" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; H=$(md5sum shot-27-snake-win.png | cut -d" " -f1); if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at shot-27-snake-win.png" | tee -a state.log; adb logcat -d > logcat.txt 2>/dev/null; true; fi; echo "$H" > /tmp/prev.md5; true
echo "== BLOCK snake.sh start ==" 
sh /tmp/snake.sh final || true
echo "== BLOCK snake.sh end ==" 
adb logcat -d | grep -E "BOT_WELCOME|BOT_QURAN|BOT_ATHKAR|ADMIN_|POLL_|YT_|GIFT_|CMD_|MIC_JOIN" | tail -150
adb logcat -d > logcat.txt
[ -s logcat.txt ] || echo "logcat produced no output" > logcat.txt
echo "--- crash markers ---"
grep -c "FATAL EXCEPTION" logcat.txt || true
grep -c "ANR in com.mafiachat" logcat.txt || true
echo "--- final focus ---"
tail -3 state.log

echo "== BLOCK review.sh start ==" 
cp tool/harness/review.sh /tmp/review.sh
sh /tmp/review.sh || true
echo "== BLOCK review.sh end ==" 
echo "== BLOCK bots start ==" 
cp tool/harness/bots.sh /tmp/bots.sh
sh /tmp/bots.sh || true
echo "== BLOCK bots end ==" 
echo "== BLOCK cleanup.sh start ==" 
cp tool/harness/cleanup.sh /tmp/cleanup.sh
sh /tmp/cleanup.sh || true
echo "== BLOCK cleanup.sh end ==" 
