#!/bin/sh
set +e
KEY=AIzaSyAwSu43CiHHXTwZmcYr26NonC7efzVbVw4
DB=https://mafiachat99-default-rtdb.firebaseio.com
log(){ echo "$*" >> state.log; }
AUTH=$(curl -s -m 25 -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=$KEY" -H 'Content-Type: application/json' -d "{\"email\":\"$(cat .ci_user)@mafia.local\",\"password\":\"$(cat .ci_pass)\",\"returnSecureToken\":true}")
TOK=$(echo "$AUTH" | jq -r '.idToken')
RID=$(cat /tmp/rid.txt 2>/dev/null)
log "cleanup_room=$RID"
if [ -n "$RID" ]; then
  curl -s -m 20 -X DELETE "$DB/rooms/$RID.json?auth=$TOK" > /dev/null 2>&1
fi
log "cleanup_room_after=$(curl -s -m 20 "$DB/rooms/$RID.json?auth=$TOK&shallow=true")"
log "cleanup_rooms=$(curl -s -m 20 "$DB/rooms.json?auth=$TOK&shallow=true" | jq -r 'keys|join(",")')"
log "CLEANUP_BLOCK_DONE"
exit 0
