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

# ===== ١) المتجر: شراء إطار وتفعيله =====
adb shell input tap 108 2197
sleep 4
SE=$(adb logcat -d | grep 'SHOP_ENTRY ' | tail -1)
log "shop_entry $SE"
if tapel "$SE"; then
  sleep 4
  shot shot-60-shop.png
  FI=$(adb logcat -d | grep 'SHOP_ITEM_f1 ' | tail -1)
  log "shop_item $FI"
  if tapel "$FI"; then
    sleep 3
    shot shot-61-shop-confirm.png
    CY=$(adb logcat -d | grep 'SHOP_CONFIRM_YES ' | tail -1)
    log "shop_confirm $CY"
    if tapel "$CY"; then
      sleep 4
      log "shop_buy $(adb logcat -d | grep SHOP_BUY_OK | tail -1)"
      shot shot-62-shop-bought.png
      adb shell input keyevent 4
      sleep 3
      shot shot-63-me-frame.png
      log "shop_equip $(adb logcat -d | grep SHOP_EQUIP | tail -1)"
      log "shop_db_frame $(curl -s -m 20 "$DB/users/$MYU/frame.json?auth=$TOK") coins=$(curl -s -m 20 "$DB/users/$MYU/coins.json?auth=$TOK")"
    else log "SHOP_NO_CONFIRM"; fi
  else log "SHOP_NO_ITEM"; fi
else log "SHOP_NO_ENTRY"; fi

# ===== ٢) هدية بالذهب لعضو تجريبي (مش عضو حقيقي) =====
STAMP=$(date +%s%N)
E4="ci4_${GITHUB_RUN_ID}_${STAMP}@mafia.local"; P4="Ci4x${GITHUB_RUN_ID}${STAMP}q9"
S4=$(curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$KEY" -H 'Content-Type: application/json' -d "{\"email\":\"$E4\",\"password\":\"$P4\",\"returnSecureToken\":true}")
U4=$(echo "$S4" | jq -r '.localId'); T4=$(echo "$S4" | jq -r '.idToken')
log "gift_test_uid_len=${#U4}"
if [ -n "$U4" ]; then
  curl -s -m 25 -X PUT "$DB/users/$U4.json?auth=$T4" -H 'Content-Type: application/json' -d "{\"username\":\"ci4test\",\"name\":\"0 عضو تجريبي\",\"role\":\"member\",\"coins\":0,\"gold\":0,\"msgCount\":0,\"bio\":\"\",\"avatar\":\"\",\"createdAt\":$(date +%s)000}" > /dev/null
fi
adb shell input tap 752 2197
sleep 4
shot shot-64-members.png
# ارجع للرئيسية وافتح تبويب الأعضاء من البار السفلي
adb shell input keyevent 4; sleep 2
adb shell input keyevent 4; sleep 2
NB=$(adb logcat -d | grep 'NAV_MEMBERS ' | tail -1); log "nav_members $NB"
if tapel "$NB"; then sleep 5; shot shot-64-members.png; else log "NO_NAV_MEMBERS"; fi
GIFTED=0
i=0
while [ $i -lt 12 ]; do
  R=$(adb logcat -d | grep "MEMBER_ROW$i " | tail -1)
  if tapel "$R"; then
    sleep 3
    NM=$(adb logcat -d | grep 'PROF_NAME ' | tail -1)
    log "member_open$i $NM"
    case "$NM" in
      *"عضو تجريبي"*)
        GB=$(adb logcat -d | grep 'PROF_GIFT_BTN ' | tail -1)
        log "gift_btn $GB"
        if tapel "$GB"; then
          sleep 3
          shot shot-65-gift-sheet.png
          PG=$(adb logcat -d | grep 'GIFT_PAY_GOLD ' | tail -1)
          log "gift_pay $PG"
          tapel "$PG"
          sleep 2
          HI=$(adb logcat -d | grep 'GIFT_ITEM_heart ' | tail -1)
          log "gift_item $HI"
          if tapel "$HI"; then
            sleep 4
            log "gift_send $(adb logcat -d | grep GIFT_SEND_OK | tail -1)"
            shot shot-66-gift-gold.png
            GIFTED=1
          else log "GIFT_NO_ITEM"; fi
        else log "GIFT_NO_BTN"; fi
        ;;
      *)
        adb shell input keyevent 4
        sleep 2
        ;;
    esac
  fi
  [ $GIFTED -eq 1 ] && break
  i=$((i+1))
done
log "GIFT_DONE=$GIFTED"
# تنظيف: امسح الهدية التجريبية من الفيد وصف العضو التجريبي
for K in $(curl -s -m 25 "$DB/giftFeed.json?auth=$TOK" | jq -r --arg m "$MYU" 'to_entries[]|select(.value.from==$m)|.key' 2>/dev/null); do
  curl -s -m 20 -X DELETE "$DB/giftFeed/$K.json?auth=$TOK" > /dev/null 2>&1
done
for K in $(curl -s -m 25 "$DB/sentGifts/$MYU.json?auth=$TOK" | jq -r --arg u "$U4" 'to_entries[]|select(.value.to==$u)|.key' 2>/dev/null); do
  curl -s -m 20 -X DELETE "$DB/sentGifts/$MYU/$K.json?auth=$TOK" > /dev/null 2>&1
done
curl -s -m 20 -X DELETE "$DB/gifts/$U4.json?auth=$TOK" > /dev/null 2>&1
curl -s -m 20 -X DELETE "$DB/users/$U4.json?auth=$TOK" > /dev/null 2>&1
log "gift_feed_left $(curl -s -m 25 "$DB/giftFeed.json?auth=$TOK" | jq -r --arg m "$MYU" '[to_entries[]|select(.value.from==$m)]|length' 2>/dev/null)"
log "SHOP_BLOCK_DONE"
exit 0
