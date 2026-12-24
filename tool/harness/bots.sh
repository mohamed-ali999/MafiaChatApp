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
  if [ $ok -eq 0 ]; then log "LEFT_APP at $N"; true; fi
  H=$(md5sum "$N" | cut -d" " -f1)
  if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then log "DUP at $N"; true; fi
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
log "bots_room=$RID"

# نسخة من الإعدادات الحالية عشان نرجّعها بالظبط
curl -s -m 20 "$DB/settings/athkar.json?auth=$TOK" > /tmp/athkar_orig.json
curl -s -m 20 "$DB/rooms/$RID/quran.json?auth=$TOK" > /tmp/quran_orig.json
log "athkar_orig=$(head -c 120 /tmp/athkar_orig.json)"
log "quran_orig=$(head -c 120 /tmp/quran_orig.json)"

# عضو تجريبي (بيدخل الغرفة كأنه حد حقيقي)
STAMP=$(date +%s%N)
E5="ci5_${GITHUB_RUN_ID}_${STAMP}@mafia.local"; P5="Ci5x${GITHUB_RUN_ID}${STAMP}q9"
S5=$(curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$KEY" -H 'Content-Type: application/json' -d "{\"email\":\"$E5\",\"password\":\"$P5\",\"returnSecureToken\":true}")
U5=$(echo "$S5" | jq -r '.localId'); T5=$(echo "$S5" | jq -r '.idToken')
if [ -n "$U5" ]; then
  curl -s -m 25 -X PUT "$DB/users/$U5.json?auth=$T5" -H 'Content-Type: application/json' -d "{\"username\":\"ci5test\",\"name\":\"عضو ترحيب\",\"role\":\"member\",\"coins\":0,\"gold\":0,\"msgCount\":0,\"bio\":\"\",\"avatar\":\"\",\"createdAt\":$(date +%s)000}" > /dev/null
fi

# ===== ١) الترحيب: العضو التجريبي يدخل =====
# استنى التطبيق ياخد أول لقطة presence (وإلا العضو يتحسب موجود أصلاً)
sleep 22
curl -s -m 25 -X PUT "$DB/presence/$RID/ci5join_$GITHUB_RUN_ID.json?auth=$TOK" -H 'Content-Type: application/json' -d "{\"uid\":\"$U5\",\"name\":\"عضو ترحيب\",\"role\":\"member\",\"ts\":$(date +%s)000}" > /dev/null
sleep 10
curl -s -m 25 -X PUT "$DB/presence/$RID/ci5join2_$GITHUB_RUN_ID.json?auth=$TOK" -H 'Content-Type: application/json' -d "{\"uid\":\"$U5\",\"name\":\"عضو ترحيب\",\"role\":\"member\",\"ts\":$(date +%s)000}" > /dev/null
sleep 14
adb shell input swipe 540 1500 540 900 300
sleep 2
shot shot-70-welcome.png
log "welcome_msg $(curl -s -m 25 "$DB/rooms/$RID/messages.json?auth=$TOK&orderBy=%22ts%22&limitToLast=6" | jq -r '[to_entries[]|select(.value.uid=="bot_welcome")]|last|.value.text' 2>/dev/null)"
log "welcome_log $(adb logcat -d | grep BOT_WELCOME | tail -1)"

# ===== ٢) بوت القرآن: نفعّله لغرفة الاختبار بس =====
curl -s -m 25 -X PUT "$DB/rooms/$RID/quran.json?auth=$TOK" -H 'Content-Type: application/json' -d '{"on":true,"every":60}' > /dev/null
sleep 42
adb shell input swipe 540 1500 540 900 300
sleep 2
shot shot-71-quran.png
log "quran_msg $(curl -s -m 25 "$DB/rooms/$RID/messages.json?auth=$TOK&orderBy=%22ts%22&limitToLast=6" | jq -r '[to_entries[]|select(.value.uid=="bot_quran")]|last|.value.text' 2>/dev/null)"
log "quran_log $(adb logcat -d | grep BOT_QURAN | tail -1)"

# ===== ٣) بوت الأذكار =====
curl -s -m 25 -X PUT "$DB/settings/athkar.json?auth=$TOK" -H 'Content-Type: application/json' -d "{\"enabled\":true,\"intervalMin\":1,\"roomId\":\"$RID\",\"botName\":\"الذكر\",\"messages\":[\"سبحان الله وبحمده — اختبار\",\"أستغفر الله العظيم — اختبار\"]}" > /dev/null
sleep 50
adb shell input swipe 540 1500 540 900 300
sleep 2
shot shot-72-athkar.png
log "athkar_msg $(curl -s -m 25 "$DB/rooms/$RID/messages.json?auth=$TOK&orderBy=%22ts%22&limitToLast=6" | jq -r '[to_entries[]|select(.value.uid=="bot_athkar")]|last|.value.text' 2>/dev/null)"
log "athkar_log $(adb logcat -d | grep BOT_ATHKAR | tail -1)"

# ===== رجّع كل حاجة زي ما كانت =====
if [ "$(cat /tmp/quran_orig.json)" = "null" ]; then
  curl -s -m 20 -X DELETE "$DB/rooms/$RID/quran.json?auth=$TOK" > /dev/null 2>&1
else
  curl -s -m 20 -X PUT "$DB/rooms/$RID/quran.json?auth=$TOK" -H 'Content-Type: application/json' -d "$(cat /tmp/quran_orig.json)" > /dev/null 2>&1
fi
if [ "$(cat /tmp/athkar_orig.json)" = "null" ]; then
  curl -s -m 20 -X DELETE "$DB/settings/athkar.json?auth=$TOK" > /dev/null 2>&1
else
  curl -s -m 20 -X PUT "$DB/settings/athkar.json?auth=$TOK" -H 'Content-Type: application/json' -d "$(cat /tmp/athkar_orig.json)" > /dev/null 2>&1
fi
curl -s -m 20 -X DELETE "$DB/presence/$RID/ci5join_$GITHUB_RUN_ID.json?auth=$TOK" > /dev/null 2>&1
curl -s -m 20 -X DELETE "$DB/presence/$RID/ci5join2_$GITHUB_RUN_ID.json?auth=$TOK" > /dev/null 2>&1
# امسح رسايل البوتات التجريبية والعضو التجريبي
for K in $(curl -s -m 25 "$DB/rooms/$RID/messages.json?auth=$TOK" | jq -r --arg u "$U5" 'to_entries[]|select((.value.uid|tostring|startswith("bot_")) or .value.uid==$u)|.key' 2>/dev/null); do
  curl -s -m 20 -X DELETE "$DB/rooms/$RID/messages/$K.json?auth=$TOK" > /dev/null 2>&1
done
log "bots_room_deleted=$(curl -s -m 20 "$DB/rooms/$RID.json?auth=$TOK&shallow=true")"
curl -s -m 20 -X DELETE "$DB/users/$U5.json?auth=$TOK" > /dev/null 2>&1
log "bots_msgs_left $(curl -s -m 25 "$DB/rooms/$RID/messages.json?auth=$TOK" | jq -r 'if type=="object" then [to_entries[]|select(.value.uid|tostring|startswith("bot_"))]|length else 0 end' 2>/dev/null)"
log "quran_after=$(curl -s -m 20 "$DB/rooms/$RID/quran.json?auth=$TOK")"
log "athkar_after=$(curl -s -m 20 "$DB/settings/athkar.json?auth=$TOK" | head -c 100)"
log "BOTS_BLOCK_DONE"
exit 0
