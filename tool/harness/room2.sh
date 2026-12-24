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
    L=$(adb shell dumpsys window | grep -m1 mCurrentFocus)
    echo "$L" | grep -q com.mafiachat && ok=1
    [ $ok -eq 1 ] && break
    adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1; adb shell wm dismiss-keyguard >/dev/null 2>&1
    adb shell am start -W -n com.mafiachat.mafiachat_app/.MainActivity >/dev/null 2>&1; sleep 14; n=$((n+1))
  done
  adb exec-out screencap -p > "$N"; echo "$N | $L" >> state.log
  if [ $ok -eq 0 ]; then log "LEFT_APP at $N"; return 1; fi
  H=$(md5sum "$N" | cut -d" " -f1)
  if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then log "DUP at $N"; return 1; fi
  echo "$H" > /tmp/prev.md5
  return 0
}
AUTH=$(curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=$KEY" -H 'Content-Type: application/json' -d "{\"email\":\"$(cat .ci_user)@mafia.local\",\"password\":\"$(cat .ci_pass)\",\"returnSecureToken\":true}")
TOK=$(echo "$AUTH" | jq -r '.idToken'); MYU=$(echo "$AUTH" | jq -r '.localId')
log "room2_uid_len=${#MYU}"
BEFORE=$(curl -s -m 25 "$DB/rooms.json?auth=$TOK&shallow=true" | jq -r 'keys|join(",")' 2>/dev/null)
log "rooms_before=$BEFORE"

# رجوع لقائمة الغرف
adb shell input keyevent 4; sleep 4
CB=$(adb logcat -d | grep 'HOME_CREATE ' | tail -1); log "home_create $CB"
if tapel "$CB"; then
  sleep 4
  shot shot-50-create-room.png
  NF=$(adb logcat -d | grep 'CR_NAME ' | tail -1); tapel "$NF" && { adb shell input text "ciroom"; sleep 1; log "typed_name"; }
  PF=$(adb logcat -d | grep 'CR_PASS ' | tail -1); tapel "$PF" && { adb shell input text "1234"; sleep 1; log "typed_pass"; }
  SV=$(adb logcat -d | grep 'CR_SAVE ' | tail -1)
  if tapel "$SV"; then
    sleep 5
    log "room_create $(adb logcat -d | grep 'ROOM_CREATE' | tail -1)"
    shot shot-51-room-created.png
  else log "NO_CR_SAVE_RECT"; fi
else log "NO_CREATE_RECT"; fi

# الغرفة الجديدة من السطر اللي التطبيق نفسه كتبه
NEW=$(adb logcat -d | grep 'ROOM_CREATE_OK' | tail -1 | sed -n 's/.*ROOM_CREATE_OK \(room_[a-z0-9]*\).*/\1/p')
log "room_new_id=$NEW"
if [ -n "$NEW" ]; then
  HASH=$(curl -s -m 25 "$DB/rooms/$NEW/passHash.json?auth=$TOK" | tr -d '"')
  NAME0=$(curl -s -m 25 "$DB/rooms/$NEW/name.json?auth=$TOK" | tr -d '"')
  EXP=$(python3 -c "import hashlib;print(hashlib.sha256(('1234|'+'$NEW').encode()).hexdigest())" 2>/dev/null)
  log "room_new name=$NAME0 hash=$HASH"
  if [ "$HASH" = "$EXP" ]; then log "ROOM_HASH_OK"; else log "ROOM_HASH_FAIL"; fi
  # تنظيف: الغرفة دي بتاعتنا احنا، بنمسحها
  # خلي غرفتنا تبقى أول واحدة في القائمة + اسم نضيف
curl -s -m 20 -X PUT "$DB/rooms/$NEW/order.json?auth=$TOK" -H 'Content-Type: application/json' -d '-1' > /dev/null 2>&1
curl -s -m 20 -X PUT "$DB/rooms/$NEW/name.json?auth=$TOK" -H 'Content-Type: application/json' -d '"cispace"' > /dev/null 2>&1
log "space_order=$(curl -s -m 20 "$DB/rooms/$NEW/order.json?auth=$TOK") space_name=$(curl -s -m 20 "$DB/rooms/$NEW/name.json?auth=$TOK")"
echo "$NEW" > /tmp/rid.txt; log "space_room=$NEW (kept for admin/item7/bots, deleted by cleanup.sh)"
  AFTER=$(curl -s -m 25 "$DB/rooms.json?auth=$TOK&shallow=true" | jq -r 'keys|join(",")' 2>/dev/null)
  log "rooms_after=$AFTER"
  [ "$BEFORE" = "$AFTER" ] && log "ROOMS_UNCHANGED_OK" || log "ROOMS_UNCHANGED_FAIL"
else log "NO_NEW_ROOM_ID"; fi
log "ROOM2_BLOCK_DONE"
exit 0
