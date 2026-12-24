#!/bin/sh
set +e
KEY=AIzaSyAwSu43CiHHXTwZmcYr26NonC7efzVbVw4
DB=https://mafiachat99-default-rtdb.firebaseio.com
[ -f /tmp/p2env ] && . /tmp/p2env
cmd="$1"
case "$cmd" in
setup)
  STAMP=$(date +%s%N)
  E2="ci2_${GITHUB_RUN_ID}_${STAMP}@mafia.local"
  P2="Ci2x${GITHUB_RUN_ID}${STAMP}q9"
  echo "p2_tools curl=$(command -v curl) jq=$(command -v jq)" >> state.log
  SU=$(curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$KEY" -H 'Content-Type: application/json' -d "{\"email\":\"$E2\",\"password\":\"$P2\",\"returnSecureToken\":true}")
  TOK2=$(echo "$SU" | jq -r '.idToken // empty')
  UID2=$(echo "$SU" | jq -r '.localId // empty')
  echo "p2_signup uid_len=${#UID2} tok_len=${#TOK2} msg=$(echo "$SU" | jq -r '.error.message // "ok"' | head -c 100)" >> state.log
  [ -n "$UID2" ] || exit 1
  GID=$(curl -s -m 25 "$DB/games.json?auth=$TOK2" | jq -r 'to_entries | map(select((.value.type=="xo") and (.value.status=="waiting"))) | sort_by(.value.ts) | last | .key // empty')
  echo "p2_game=$GID" >> state.log
  [ -n "$GID" ] || exit 1
  printf '%s\n' "KEY=$KEY" "DB=$DB" "TOK2=$TOK2" "UID2=$UID2" "GID=$GID" "E2=$E2" "P2=$P2" > /tmp/p2env
  curl -s -m 25 -X PUT "$DB/games/$GID/seats/1.json?auth=$TOK2" -H 'Content-Type: application/json' -d "\"$UID2\"" -o /dev/null -w "p2_seat %{http_code}\n" >> state.log
  curl -s -m 25 -X PUT "$DB/games/$GID/players/$UID2.json?auth=$TOK2" -H 'Content-Type: application/json' -d "{\"name\":\"لاعب تاني\",\"seat\":\"1\"}" -o /dev/null -w "p2_player %{http_code}\n" >> state.log
  S=""
  for i in 1 2 3 4 5 6 7 8 9 10; do S=$(curl -s -m 25 "$DB/games/$GID/status.json?auth=$TOK2" | tr -d '"'); [ "$S" = "playing" ] && break; sleep 2; done
  echo "p2_status=$S" >> state.log
  [ "$S" = "playing" ] || exit 1
  ;;
move)
  cell="$2"
  ST=""
  T=""
  for i in 1 2 3 4 5 6 7 8 9 10; do
    ST=$(curl -s -m 25 "$DB/games/$GID/st.json?auth=$TOK2")
    T=$(echo "$ST" | jq -r 'fromjson | .turn' 2>/dev/null)
    [ "$T" = "$UID2" ] && break
    sleep 2
  done
  if [ "$T" != "$UID2" ]; then echo "p2_turn_timeout cell=$cell turn=$T" >> state.log; exit 1; fi
  NEW=$(echo "$ST" | jq -c --argjson c "$cell" 'fromjson | .b[$c]="O" | .turn = .x')
  BODY=$(jq -Rn --arg v "$NEW" '$v')
  curl -s -m 25 -X PUT "$DB/games/$GID/st.json?auth=$TOK2" -H 'Content-Type: application/json' -d "$BODY" -o /dev/null -w "p2_move_$cell %{http_code}\n" >> state.log
  ;;
final)
  FINAL=$(curl -s -m 25 "$DB/games/$GID.json?auth=$TOK2")
  echo "final $(echo "$FINAL" | jq -c '{status:.status,winner:.winner,host:.host,b:(.st|fromjson|.b)}')" >> state.log
  W=$(echo "$FINAL" | jq -r '.winner // empty')
  H=$(echo "$FINAL" | jq -r '.host // empty')
  if [ -n "$W" ] && [ "$W" = "$H" ]; then echo "TWO_PLAYER_OK winner_is_host" >> state.log; else echo "TWO_PLAYER_FAIL winner=$W host=$H" >> state.log; exit 1; fi
  curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:delete?key=$KEY" -H 'Content-Type: application/json' -d "{\"idToken\":\"$TOK2\"}" -o /dev/null -w "p2_user_deleted %{http_code}\n" >> state.log
  ;;

chess)
  STAMP=$(date +%s%N)
  E3="ci3_${GITHUB_RUN_ID}_${STAMP}@mafia.local"
  P3="Ci3x${GITHUB_RUN_ID}${STAMP}q9"
  SU=$(curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$KEY" -H 'Content-Type: application/json' -d "{\"email\":\"$E3\",\"password\":\"$P3\",\"returnSecureToken\":true}")
  TOK3=$(echo "$SU" | jq -r '.idToken // empty')
  UID3=$(echo "$SU" | jq -r '.localId // empty')
  echo "p3_signup uid_len=${#UID3} msg=$(echo "$SU" | jq -r '.error.message // "ok"' | head -c 100)" >> state.log
  [ -n "$UID3" ] || exit 1
  GID3=$(curl -s -m 25 "$DB/games.json?auth=$TOK3" | jq -r 'to_entries | map(select((.value.type=="chess") and (.value.status=="waiting"))) | sort_by(.value.ts) | last | .key // empty')
  echo "p3_game=$GID3" >> state.log
  [ -n "$GID3" ] || exit 1
  printf '%s\n' "KEY=$KEY" "DB=$DB" "TOK3=$TOK3" "UID3=$UID3" "GID3=$GID3" "E3=$E3" "P3=$P3" > /tmp/p3env
  curl -s -m 25 -X PUT "$DB/games/$GID3/seats/1.json?auth=$TOK3" -H 'Content-Type: application/json' -d "\"$UID3\"" -o /dev/null -w "p3_seat %{http_code}\n" >> state.log
  curl -s -m 25 -X PUT "$DB/games/$GID3/players/$UID3.json?auth=$TOK3" -H 'Content-Type: application/json' -d "{\"name\":\"لاعب تاني\",\"seat\":\"1\"}" -o /dev/null -w "p3_player %{http_code}\n" >> state.log
  S=""
  for i in 1 2 3 4 5 6 7 8 9 10; do S=$(curl -s -m 25 "$DB/games/$GID3/status.json?auth=$TOK3" | tr -d '"'); [ "$S" = "playing" ] && break; sleep 2; done
  echo "p3_status=$S" >> state.log
  [ "$S" = "playing" ] || exit 1
  ;;
chmove)
  . /tmp/p3env
  FROM="$2"
  TO="$3"
  WHITE=$(curl -s -m 25 "$DB/games/$GID3/players.json?auth=$TOK3" | jq -r 'to_entries | map(select(.value.seat=="0")) | .[0].key')
  ST=$(curl -s -m 25 "$DB/games/$GID3/st.json?auth=$TOK3")
  B=$(echo "$ST" | jq -r 'fromjson | .b')
  NB=$(python3 -c "import sys;b=list(sys.argv[1]);p=b[int(sys.argv[2])];b[int(sys.argv[2])]='.';b[int(sys.argv[3])]=p;print(''.join(b))" "$B" "$FROM" "$TO")
  NEW=$(jq -cn --arg b "$NB" --argjson f "$FROM" --argjson t "$TO" '{b:$b,last:[$f,$t]}')
  BODY=$(jq -Rn --arg v "$NEW" '$v')
  curl -s -m 25 -X PUT "$DB/games/$GID3/st.json?auth=$TOK3" -H 'Content-Type: application/json' -d "$BODY" -o /dev/null -w "p3_st_$FROM-$TO %{http_code}\n" >> state.log
  curl -s -m 25 -X PUT "$DB/games/$GID3/turn.json?auth=$TOK3" -H 'Content-Type: application/json' -d "\"$WHITE\"" -o /dev/null -w "p3_turn %{http_code}\n" >> state.log
  ;;
chessfinal)
  . /tmp/p3env
  FINAL=$(curl -s -m 25 "$DB/games/$GID3.json?auth=$TOK3")
  echo "chess_final $(echo "$FINAL" | jq -c '{status:.status,winner:.winner,host:.host,last:(.st|fromjson|.last),b:(.st|fromjson|.b)}')" >> state.log
  W=$(echo "$FINAL" | jq -r '.winner // empty')
  H=$(echo "$FINAL" | jq -r '.host // empty')
  if [ -n "$W" ] && [ "$W" = "$H" ]; then echo "CHESS_OK winner_is_host" >> state.log; else echo "CHESS_FAIL winner=$W host=$H" >> state.log; exit 1; fi
  curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:delete?key=$KEY" -H 'Content-Type: application/json' -d "{\"idToken\":\"$TOK3\"}" -o /dev/null -w "p3_user_deleted %{http_code}\n" >> state.log
  ;;
esac
exit 0
