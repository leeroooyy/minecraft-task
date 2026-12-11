#!/bin/bash
set -euo pipefail

WORK=/tmp/minecraft-build
MC_DIR=/opt/minecraft
FIFO="$WORK/console.fifo"
CONSOLE_LOG="$WORK/console.log"
. "$WORK/build.env"

/opt/java/current/bin/java -version

rm -f "$FIFO" "$CONSOLE_LOG"
mkfifo "$FIFO"
runuser -u minecraft -- /usr/local/bin/minecraft-server <"$FIFO" >"$CONSOLE_LOG" 2>&1 &
MC_PID=$!
exec 3>"$FIFO"

READY=no
for i in $(seq 1 120); do
  if grep -q 'Done (' "$CONSOLE_LOG"; then READY=yes; break; fi
  if ! kill -0 "$MC_PID" 2>/dev/null; then echo "Server process exited"; break; fi
  echo "Waiting for server... ($i/120)"
  sleep 5
done
cat "$CONSOLE_LOG"
if [ "$READY" != yes ]; then
  echo "Minecraft server did not start"
  exit 1
fi

PORT="$(ss -Hltn 'sport = :25565')"
echo "$PORT"
[ -n "$PORT" ]

echo "list" >&3
sleep 3
echo "stop" >&3
exec 3>&-
for i in $(seq 1 60); do
  kill -0 "$MC_PID" 2>/dev/null || break
  sleep 2
done
wait "$MC_PID"

grep -E 'players online|Stopping server|Saving' "$CONSOLE_LOG" || true
test -f "$MC_DIR/world/level.dat"
ls -la "$MC_DIR" "$MC_DIR/world"
du -sh "$MC_DIR/world"

echo "BUILD_SUMMARY minecraft=$MC_VERSION java=$JDK_RELEASE"
