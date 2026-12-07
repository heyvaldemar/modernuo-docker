#!/bin/sh
# The shard is healthy when its process is up, its game port listens AND it has
# written its world to disk recently. A server that cannot save looks exactly like one that can:
# process up, port open, players connected. On 2026-09-13 a shard served a world
# it could no longer write down for six minutes, and only a person opening the
# save directory for an unrelated reason noticed. This asks the one question
# that covers a full disk, a wrong permission, a broken mount and the next
# upstream rearrangement alike: is the save on disk newer than it should be?
set -u
# The process half asks for the server by its own name. ModernUO is .NET, so its
# comm is dotnet; its command line will not do, because tools/start.sh runs it
# under script(1), whose own command line names ModernUO too.
pgrep -x dotnet >/dev/null || exit 1

# THE PORT HALF: ALIVE IS NOT SERVING. A server that dies at startup can leave
# dotnet running: ModernUO 0.15.6.292 without ISA-L printed "This exception is
# fatal, press return to exit" and waited for a key, with the process up, the
# last save fresh from the run before and 2593 never opened. The two checks
# above called that healthy. So the game port must be in LISTEN. It is read
# from /proc/net/tcp and /proc/net/tcp6 (state 0A), never connected to: a
# client's login is the one thing the shard answers before a session, and
# ModernUO creates an account on the first login it does not know
# (accountHandler.enableAutoAccountCreation), so a probe that connects makes
# accounts and writes to the log. Inside the container the server listens on
# 2593 whatever the host maps; set MODERNUO_LISTEN_PORT if the shard's
# listeners setting moved it.
PORT=${MODERNUO_LISTEN_PORT:-2593}
hex=$(printf '%04X' "$PORT")
grep -qE "^ *[0-9]+: [0-9A-F]+:$hex [0-9A-F]+:[0-9A-F]+ 0A " /proc/net/tcp /proc/net/tcp6 2>/dev/null || exit 1

SAVE=${MODERNUO_SAVE_FILE:-/app/World/Saves/Items/Items.bin}
MAX=${MODERNUO_SAVE_MAX_AGE:-20}
now=$(date +%s)
if [ -f "$SAVE" ]; then
  age=$(( (now - $(stat -c %Y "$SAVE")) / 60 ))
else
  # No save yet: fine while the shard is young, a failure once it has been up
  # longer than the window. A world that is never written is a world lost.
  age=$(( $(ps -o etimes= -p 1 | tr -d ' ') / 60 ))
fi
[ "$age" -lt "$MAX" ]
