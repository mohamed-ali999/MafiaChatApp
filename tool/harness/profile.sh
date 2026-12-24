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
  if [ $ok -eq 0 ]; then log "LEFT_APP at $N"; adb logcat -d > logcat.txt 2>/dev/null; return 0; fi
  H=$(md5sum "$N" | cut -d" " -f1)
  if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then log "DUP at $N"; adb logcat -d > logcat.txt 2>/dev/null; return 0; fi
  echo "$H" > /tmp/prev.md5
}
AUTH=$(curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=$KEY" -H 'Content-Type: application/json' -d "{\"email\":\"$(cat .ci_user)@mafia.local\",\"password\":\"$(cat .ci_pass)\",\"returnSecureToken\":true}")
TOK=$(echo "$AUTH" | jq -r '.idToken'); MYU=$(echo "$AUTH" | jq -r '.localId')
log "prof_uid_len=${#MYU}"

# صورة تجريبية في جاليري الجهاز
python3 -c "
import zlib,struct
w=h=240
rows=b''
for y in range(h):
    row=b'\x00'
    for x in range(w):
        r=int(30+ (x/w)*200); g=int(90+ (y/h)*120); b=int(200- (x/w)*120)
        row+=bytes((r,g,b))
    rows+=row
def chunk(t,d):
    c=t+d
    return struct.pack('>I',len(d))+c+struct.pack('>I',zlib.crc32(c)&0xffffffff)
png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(rows,9))+chunk(b'IEND',b'')
open('/tmp/avatar.png','wb').write(png)
"
adb push /tmp/avatar.png /sdcard/Pictures/ci_avatar.png >/dev/null 2>&1
adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Pictures/ci_avatar.png >/dev/null 2>&1
log "avatar_pushed $(adb shell ls -l /sdcard/Pictures/ci_avatar.png 2>/dev/null | tr -d '\r')"

adb shell input tap 108 2197
sleep 4
EB=$(adb logcat -d | grep 'PROF_EDIT_BTN ' | tail -1)
log "prof_edit_btn $EB"
if tapel "$EB"; then
  sleep 4
  shot shot-44-profile-edit.png
  AB=$(adb logcat -d | grep 'PROF_AVATAR ' | tail -1)
  if tapel "$AB"; then
    sleep 5
    shot shot-45-photo-picker.png
    adb shell input tap 250 700
    sleep 5
    shot shot-46-avatar-picked.png
  else log "PROF_NO_AVATAR_BTN"; fi
  SB=$(adb logcat -d | grep 'PROF_STATUS ' | tail -1)
  if tapel "$SB"; then
    adb shell input keyevent 123
    adb shell input text "ci_status_$GITHUB_RUN_ID"
    sleep 2
  else log "PROF_NO_STATUS"; fi
  PB=$(adb logcat -d | grep 'PROF_SAVE ' | tail -1)
  if tapel "$PB"; then
    sleep 5
    shot shot-47-profile-saved.png
    PS=$(curl -s -m 25 "$DB/users/$MYU/status.json?auth=$TOK" | tr -d '"')
    PA=$(curl -s -m 25 "$DB/users/$MYU/avatar.json?auth=$TOK" | head -c 40)
    log "prof_db_status=$PS"
    log "prof_db_avatar=${PA}"
    case "$PS" in ci_status_*) log "PROFILE_STATUS_OK";; *) log "PROFILE_STATUS_FAIL";; esac
    case "$PA" in data:image*) log "PROFILE_AVATAR_OK";; *) log "PROFILE_AVATAR_FAIL";; esac
  else log "PROF_NO_SAVE"; fi
else log "PROF_NO_EDIT_BTN"; fi
log "PROFILE_BLOCK_DONE"
exit 0
