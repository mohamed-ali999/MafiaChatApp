#!/bin/sh
set +e
KEY=AIzaSyAwSu43CiHHXTwZmcYr26NonC7efzVbVw4
DB=https://mafiachat99-default-rtdb.firebaseio.com
[ -f /tmp/sn.env ] && . /tmp/sn.env
cmd="$1"

snap() {
  f="$1"
  adb exec-out screencap -p > "$f"
  L=$(adb shell dumpsys window | grep -m1 mCurrentFocus)
  R=$(adb shell dumpsys activity activities | grep -m1 ResumedActivity)
  echo "$f | $L | $R" >> state.log
  { echo "$L" | grep -q com.mafiachat || echo "$R" | grep -q com.mafiachat; } || { echo "LEFT_APP at $f: $L | $R" | tee -a state.log; return 1; }
  H=$(md5sum "$f" | cut -d' ' -f1)
  if [ -f /tmp/prev.md5 ] && [ "$H" = "$(cat /tmp/prev.md5)" ]; then echo "DUP at $f" | tee -a state.log; return 1; fi
  echo "$H" > /tmp/prev.md5
  return 0
}

snmove() {
  python3 - "$@" <<'PY'
import json,sys
raw=open('/tmp/sn.json').read()
d=json.loads(raw)
st=json.loads(d['st'])
pos=st.get('pos') or {}
uid=sys.argv[1]
dice=int(sys.argv[2])
ladders={1:38,4:14,9:31,21:42,28:84,36:44,51:67,71:91,80:100}
snakes={16:6,47:26,49:11,56:53,62:19,64:60,87:24,93:73,95:75,98:78}
cur=int(pos.get(uid,0))
nxt=cur+dice
if nxt>100: nxt=cur
if nxt in ladders: nxt=ladders[nxt]
elif nxt in snakes: nxt=snakes[nxt]
pos[uid]=nxt
out={'pos':pos,'turn':sys.argv[3],'roll':dice}
print(json.dumps({'st':json.dumps(out,separators=(',',':')),'win':nxt>=100,'pos':nxt}))
PY
}

case "$cmd" in
start)
  STAMP=$(date +%s%N)
  E5="ci5_${GITHUB_RUN_ID}_${STAMP}@mafia.local"
  P5="Ci5x${GITHUB_RUN_ID}${STAMP}q9"
  SU=$(curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$KEY" -H 'Content-Type: application/json' -d "{\"email\":\"$E5\",\"password\":\"$P5\",\"returnSecureToken\":true}")
  TOK5=$(echo "$SU" | jq -r '.idToken // empty')
  UID5=$(echo "$SU" | jq -r '.localId // empty')
  echo "p5_signup uid_len=${#UID5} msg=$(echo "$SU" | jq -r '.error.message // "ok"' | head -c 100)" >> state.log
  [ -n "$UID5" ] || exit 1
  GID5=$(curl -s -m 25 "$DB/games.json?auth=$TOK5" | jq -r 'to_entries | map(select((.value.type=="snake") and (.value.status=="waiting"))) | sort_by(.value.ts) | last | .key // empty')
  echo "p5_game=$GID5" >> state.log
  [ -n "$GID5" ] || exit 1
  printf 'TOK5=%s\nUID5=%s\nGID5=%s\n' "$TOK5" "$UID5" "$GID5" >> /tmp/sn.env
  curl -s -m 25 -X PUT "$DB/games/$GID5/seats/1.json?auth=$TOK5" -H 'Content-Type: application/json' -d "\"$UID5\"" -o /dev/null -w "p5_seat %{http_code}\n" >> state.log
  curl -s -m 25 -X PUT "$DB/games/$GID5/players/$UID5.json?auth=$TOK5" -H 'Content-Type: application/json' -d "{\"name\":\"لاعب تاني\",\"seat\":\"1\"}" -o /dev/null -w "p5_player %{http_code}\n" >> state.log
  S=""
  for i in 1 2 3 4 5 6 7 8 9 10; do S=$(curl -s -m 25 "$DB/games/$GID5/status.json?auth=$TOK5" | tr -d '"'); [ "$S" = "playing" ] && break; sleep 2; done
  echo "p5_status=$S" >> state.log
  [ "$S" = "playing" ] || exit 1
  ;;
drive)
  APPUID=$(curl -s -m 25 "$DB/games/$GID5.json?auth=$TOK5" | jq -r '.host')
  echo "p5_drive app=$APPUID" >> state.log
  i=0
  midshot=0
  while [ $i -lt 150 ]; do
    curl -s -m 25 "$DB/games/$GID5.json?auth=$TOK5" > /tmp/sn.json
    STATUS=$(jq -r '.status' /tmp/sn.json)
    [ "$STATUS" = "done" ] && break
    TURN=$(jq -r '.st | fromjson | .turn' /tmp/sn.json)
    MY=$(jq -r --arg u "$APPUID" '.st | fromjson | .pos[$u]' /tmp/sn.json)
    OP=$(jq -r --arg u "$UID5" '.st | fromjson | .pos[$u]' /tmp/sn.json)
    if [ "$midshot" = "0" ] && [ "$MY" -ge 20 ]; then
      snap shot-26-snake-midgame.png
      midshot=1
    fi
    if [ "$TURN" = "$APPUID" ]; then
      RL=$(adb logcat -d | grep SNAKE_ROLL | tail -1)
      RX=$(echo "$RL" | sed -n 's/.*x=\([0-9-]*\).*/\1/p')
      RY=$(echo "$RL" | sed -n 's/.*y=\([0-9-]*\).*/\1/p')
      RW=$(echo "$RL" | sed -n 's/.*w=\([0-9]*\).*/\1/p')
      RH=$(echo "$RL" | sed -n 's/.*h=\([0-9]*\).*/\1/p')
      if [ -z "$RX" ] || [ -z "$RW" ]; then echo "p5_no_roll_btn" >> state.log; exit 1; fi
      adb shell input tap $((RX + RW / 2)) $((RY + RH / 2))
      j=0
      while [ $j -lt 12 ]; do
        sleep 1
        curl -s -m 25 "$DB/games/$GID5.json?auth=$TOK5" > /tmp/sn2.json
        S2=$(jq -r '.status' /tmp/sn2.json)
        [ "$S2" = "done" ] && break
        T2=$(jq -r '.st | fromjson | .turn' /tmp/sn2.json)
        [ "$T2" != "$TURN" ] && break
        j=$((j+1))
      done
      echo "p5_app_roll my=$MY opp=$OP" >> state.log
    else
      DICE=$(( $(od -An -N1 -tu1 /dev/urandom) % 6 + 1 ))
      OUT=$(snmove "$UID5" "$DICE" "$APPUID")
      NEWST=$(echo "$OUT" | jq -r '.st')
      WIN=$(echo "$OUT" | jq -r '.win')
      NEWPOS=$(echo "$OUT" | jq -r '.pos')
      BODY=$(jq -Rn --arg v "$NEWST" '$v')
      curl -s -m 25 -X PUT "$DB/games/$GID5/st.json?auth=$TOK5" -H 'Content-Type: application/json' -d "$BODY" -o /dev/null -w "p5_st %{http_code}\n" >> state.log
      echo "p5_my_roll dice=$DICE pos=$NEWPOS my=$MY opp=$OP" >> state.log
      if [ "$WIN" = "true" ]; then
        curl -s -m 25 -X PATCH "$DB/games/$GID5.json?auth=$TOK5" -H 'Content-Type: application/json' -d "{\"status\":\"done\",\"winner\":\"$UID5\"}" -o /dev/null -w "p5_finish %{http_code}\n" >> state.log
        echo "p5_i_won" >> state.log
        break
      fi
    fi
    i=$((i+1))
  done
  echo "p5_loop_end i=$i" >> state.log
  ;;
final)
  FINAL=$(curl -s -m 25 "$DB/games/$GID5.json?auth=$TOK5")
  echo "snake_final $(echo "$FINAL" | jq -c '{status:.status,winner:.winner,host:.host,pos:(.st|fromjson|.pos),roll:(.st|fromjson|.roll)}')" >> state.log
  ST=$(echo "$FINAL" | jq -r '.status')
  W=$(echo "$FINAL" | jq -r '.winner // empty')
  if [ "$ST" = "done" ] && [ -n "$W" ]; then echo "SNAKE_OK done winner=$W" >> state.log; else echo "SNAKE_FAIL status=$ST winner=$W" >> state.log; exit 1; fi
  curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:delete?key=$KEY" -H 'Content-Type: application/json' -d "{\"idToken\":\"$TOK5\"}" -o /dev/null -w "p5_user_deleted %{http_code}\n" >> state.log
  ;;
esac
exit 0
