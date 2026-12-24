#!/bin/sh
set +e
KEY=AIzaSyAwSu43CiHHXTwZmcYr26NonC7efzVbVw4
DB=https://mafiachat99-default-rtdb.firebaseio.com
[ -f /tmp/dom.env ] && . /tmp/dom.env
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

py() {
  python3 - "$@" <<'PY'
import json,sys
mode=sys.argv[1]
raw=open('/tmp/dom.json').read()
d=json.loads(raw)
st=json.loads(d['st'])
chain=st.get('chain') or []
hands=st.get('hands') or {}
uid=sys.argv[2]
hand=hands.get(uid) or []
left=chain[0][0] if chain else None
right=chain[-1][1] if chain else None
def playable(t):
    if not chain: return True
    return t[0]==left or t[1]==left or t[0]==right or t[1]==right
if mode=='index':
    for i,t in enumerate(hand):
        if playable(t):
            print(i); sys.exit(0)
    print(''); sys.exit(0)
if mode=='play':
    for i,t in enumerate(hand):
        if not playable(t): continue
        nc=[list(x) for x in chain]
        if not nc:
            nc.append([t[0],t[1]])
        elif t[0]==right:
            nc.append([t[0],t[1]])
        elif t[1]==right:
            nc.append([t[1],t[0]])
        elif t[1]==left:
            nc.insert(0,[t[0],t[1]])
        else:
            nc.insert(0,[t[1],t[0]])
        nh=[list(x) for x in hand]
        nh.pop(i)
        hands2=dict(hands); hands2[uid]=nh
        out={'chain':nc,'hands':hands2,'turn':sys.argv[3],'pass':0}
        print(json.dumps({'st':json.dumps(out,separators=(',',':')),'done':len(nh)==0}))
        sys.exit(0)
    print(json.dumps({'st':None,'done':False}))
    sys.exit(0)
if mode=='pips':
    print(sum(t[0]+t[1] for t in hand))
    sys.exit(0)
PY
}

getgame() {
  curl -s -m 25 "$DB/games/$GID4.json?auth=$TOK4" > /tmp/dom.json
}

case "$cmd" in
start)
  STAMP=$(date +%s%N)
  E4="ci4_${GITHUB_RUN_ID}_${STAMP}@mafia.local"
  P4="Ci4x${GITHUB_RUN_ID}${STAMP}q9"
  SU=$(curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$KEY" -H 'Content-Type: application/json' -d "{\"email\":\"$E4\",\"password\":\"$P4\",\"returnSecureToken\":true}")
  TOK4=$(echo "$SU" | jq -r '.idToken // empty')
  UID4=$(echo "$SU" | jq -r '.localId // empty')
  echo "p4_signup uid_len=${#UID4} msg=$(echo "$SU" | jq -r '.error.message // "ok"' | head -c 100)" >> state.log
  [ -n "$UID4" ] || exit 1
  GID4=$(curl -s -m 25 "$DB/games.json?auth=$TOK4" | jq -r 'to_entries | map(select((.value.type=="domino") and (.value.status=="waiting"))) | sort_by(.value.ts) | last | .key // empty')
  echo "p4_game=$GID4" >> state.log
  [ -n "$GID4" ] || exit 1
  printf 'TOK4=%s\nUID4=%s\nGID4=%s\nE4=%s\nP4=%s\n' "$TOK4" "$UID4" "$GID4" "$E4" "$P4" >> /tmp/dom.env
  curl -s -m 25 -X PUT "$DB/games/$GID4/seats/1.json?auth=$TOK4" -H 'Content-Type: application/json' -d "\"$UID4\"" -o /dev/null -w "p4_seat %{http_code}\n" >> state.log
  curl -s -m 25 -X PUT "$DB/games/$GID4/players/$UID4.json?auth=$TOK4" -H 'Content-Type: application/json' -d "{\"name\":\"لاعب تاني\",\"seat\":\"1\"}" -o /dev/null -w "p4_player %{http_code}\n" >> state.log
  S=""
  for i in 1 2 3 4 5 6 7 8 9 10; do S=$(curl -s -m 25 "$DB/games/$GID4/status.json?auth=$TOK4" | tr -d '"'); [ "$S" = "playing" ] && break; sleep 2; done
  echo "p4_status=$S" >> state.log
  [ "$S" = "playing" ] || exit 1
  ;;
drive)
  APPUID=$(curl -s -m 25 "$DB/games/$GID4.json?auth=$TOK4" | jq -r '.host')
  echo "p4_drive app=$APPUID" >> state.log
  i=0
  midshot=0
  while [ $i -lt 45 ]; do
    getgame
    STATUS=$(jq -r '.status' /tmp/dom.json)
    [ "$STATUS" = "done" ] && break
    TURN=$(jq -r '.st | fromjson | .turn' /tmp/dom.json)
    CL=$(jq -r '.st | fromjson | .chain | length' /tmp/dom.json)
    if [ "$midshot" = "0" ] && [ "$CL" -ge 4 ]; then
      snap shot-23-domino-midgame.png
      midshot=1
    fi
    if [ "$TURN" = "$APPUID" ]; then
      IDX=$(py index "$APPUID")
      if [ -n "$IDX" ]; then
        X=$(awk -v x=$HX -v w=$HW -v i=$IDX 'BEGIN{s=w/7; printf "%d", x+(i+0.5)*s}')
        Y=$(awk -v y=$HY -v h=$HH 'BEGIN{printf "%d", y+h/2}')
        adb shell input tap "$X" "$Y"
        echo "p4_tap idx=$IDX x=$X y=$Y chain=$CL" >> state.log
      else
        PL=""
        k=0
        while [ $k -lt 6 ]; do
          PL=$(adb logcat -d | grep PASS_BTN | tail -1)
          [ -n "$PL" ] && break
          sleep 2
          k=$((k+1))
        done
        PX=$(echo "$PL" | sed -n 's/.*x=\([0-9-]*\).*/\1/p')
        PY=$(echo "$PL" | sed -n 's/.*y=\([0-9-]*\).*/\1/p')
        PW=$(echo "$PL" | sed -n 's/.*w=\([0-9]*\).*/\1/p')
        PH=$(echo "$PL" | sed -n 's/.*h=\([0-9]*\).*/\1/p')
        if [ -n "$PX" ] && [ -n "$PW" ]; then
          adb shell input tap $((PX + PW / 2)) $((PY + PH / 2))
          echo "p4_tap_pass chain=$CL x=$((PX + PW / 2)) y=$((PY + PH / 2))" >> state.log
        else
          echo "p4_pass_no_btn chain=$CL" >> state.log
        fi
      fi
      j=0
      while [ $j -lt 15 ]; do
        sleep 1
        getgame
        T2=$(jq -r '.st | fromjson | .turn' /tmp/dom.json)
        S2=$(jq -r '.status' /tmp/dom.json)
        [ "$S2" = "done" ] && break
        [ "$T2" != "$TURN" ] && break
        j=$((j+1))
      done
      if [ $j -ge 15 ]; then
        echo "p4_stuck idx=$IDX chain=$CL turn_still=$T2" >> state.log
        exit 1
      fi
    else
      OUT=$(py play "$UID4" "$APPUID")
      NEWST=$(echo "$OUT" | jq -r '.st // empty')
      DONE=$(echo "$OUT" | jq -r '.done')
      if [ -z "$NEWST" ]; then
        # مفيش قطعة تلعب: باص
        MY=$(py pips "$UID4")
        OPP=$(py pips "$APPUID")
        if [ "$MY" -le "$OPP" ]; then W="$UID4"; else W="$APPUID"; fi
        curl -s -m 25 -X PATCH "$DB/games/$GID4.json?auth=$TOK4" -H 'Content-Type: application/json' -d "{\"status\":\"done\",\"winner\":\"$W\"}" -o /dev/null -w "p4_blocked %{http_code}\n" >> state.log
        echo "p4_blocked my=$MY opp=$OPP" >> state.log
        break
      fi
      BODY=$(jq -Rn --arg v "$NEWST" '$v')
      curl -s -m 25 -X PUT "$DB/games/$GID4/st.json?auth=$TOK4" -H 'Content-Type: application/json' -d "$BODY" -o /dev/null -w "p4_st %{http_code}\n" >> state.log
      if [ "$DONE" = "true" ]; then
        curl -s -m 25 -X PATCH "$DB/games/$GID4.json?auth=$TOK4" -H 'Content-Type: application/json' -d "{\"status\":\"done\",\"winner\":\"$UID4\"}" -o /dev/null -w "p4_finish %{http_code}\n" >> state.log
        echo "p4_i_won" >> state.log
        break
      fi
      echo "p4_my_move chain=$CL" >> state.log
    fi
    i=$((i+1))
  done
  echo "p4_loop_end i=$i" >> state.log
  ;;
final)
  FINAL=$(curl -s -m 25 "$DB/games/$GID4.json?auth=$TOK4")
  echo "domino_final $(echo "$FINAL" | jq -c '{status:.status,winner:.winner,host:.host,chain:(.st|fromjson|.chain|length),hands:(.st|fromjson|.hands|map_values(length))}')" >> state.log
  ST=$(echo "$FINAL" | jq -r '.status')
  W=$(echo "$FINAL" | jq -r '.winner // empty')
  if [ "$ST" = "done" ] && [ -n "$W" ]; then echo "DOMINO_OK done winner=$W" >> state.log; else echo "DOMINO_FAIL status=$ST winner=$W" >> state.log; exit 1; fi
  curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:delete?key=$KEY" -H 'Content-Type: application/json' -d "{\"idToken\":\"$TOK4\"}" -o /dev/null -w "p4_user_deleted %{http_code}\n" >> state.log
  ;;
esac
exit 0
