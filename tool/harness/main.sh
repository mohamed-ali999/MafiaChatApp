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
adb install -r app-x86_64-release.apk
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
timeout 300 sh /tmp/mic.sh || true
echo "== BLOCK mic.sh end ==" 
cp tool/harness/voice.sh /tmp/voice.sh
echo "== BLOCK voice.sh start ==" 
timeout 300 sh /tmp/voice.sh || true
echo "== BLOCK voice.sh end ==" 
cp tool/harness/profile.sh /tmp/profile.sh
echo "== BLOCK profile.sh start ==" 
timeout 300 sh /tmp/profile.sh || true
echo "== BLOCK profile.sh end ==" 
cp tool/harness/room2.sh /tmp/room2.sh
cp tool/harness/shop.sh /tmp/shop.sh
echo "== BLOCK shop.sh start ==" 
timeout 300 sh /tmp/shop.sh || true
echo "== BLOCK shop.sh end ==" 
cp tool/harness/admin.sh /tmp/admin.sh
echo "== BLOCK room2.sh start ==" 
timeout 300 sh /tmp/room2.sh || true
echo "== BLOCK room2.sh end ==" 
echo "== BLOCK admin.sh start ==" 
timeout 300 sh /tmp/admin.sh || true
echo "== BLOCK admin.sh end ==" 
cp tool/harness/item7.sh /tmp/item7.sh
echo "== BLOCK item7.sh start ==" 
timeout 300 sh /tmp/item7.sh || true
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
timeout 300 sh /tmp/review.sh || true
echo "== BLOCK review.sh end ==" 
echo "== BLOCK bots start ==" 
cp tool/harness/bots.sh /tmp/bots.sh
timeout 300 sh /tmp/bots.sh || true
echo "== BLOCK bots end ==" 
echo "== BLOCK cleanup.sh start ==" 
cp tool/harness/cleanup.sh /tmp/cleanup.sh
timeout 300 sh /tmp/cleanup.sh || true
echo "== BLOCK cleanup.sh end ==" 
