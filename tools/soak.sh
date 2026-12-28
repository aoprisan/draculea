#!/usr/bin/env bash
# Thousands of sons, for as many seconds as you say (default 30). Fails if one ends in another way
# than it had to, or if a father that is at rest still owns something:
# - a child, or a process that a son left behind
# - more file descriptors than after the first burst
# - more memory than after the warm-up, beyond a margin
# At the same time one `dracul` restarts its program without end, and another one keeps a single
# talkative program alive.
set -euo pipefail
cd "$(dirname "$0")/.."
. tools/lib.sh
seconds=${1:-30}
# Memory may grow by this many KiB after the warm-up. A leak grows with the time, this does not.
margin=${MARGIN:-2048}
rounds=8

blood build trials.soak.main -o "$tmp/soak" >/dev/null
blood build dracul.main -o "$tmp/dracul" >/dev/null
sleeper=$tmp/sleeper
cp "$(command -v sleep)" "$sleeper"

fail() { echo "FAILED: $*" >&2; exit 1; }
memory() { ps -o rss= -p "$1" | tr -d ' '; }
descriptors() {
    if [ -d "/proc/$1/fd" ]; then ls "/proc/$1/fd" | wc -l; else lsof -a -p "$1" -d 0-9999 -F f | grep -c '^f'; fi | tr -d ' '
}
children() { ps -A -o ppid= | grep -cw -- "$1" || true; }
# Living processes with the sleeper's name. `ps` puts the state first.
left_behind() { ps -A -o stat= -o args= | grep -F "$sleeper" | grep -v '^Z' | grep -vcE 'grep|soak' || true; }

mkfifo "$tmp/line"
"$tmp/soak" "$rounds" "$sleeper" <"$tmp/line" 2>"$tmp/soak.err" &
father=$!
exec 3>"$tmp/line"
# Without a window no death is ever one too many, and none counts as "in a row".
"$tmp/dracul" --forever --window 0 --backoff 0.005 -- true 2>"$tmp/restless.err" 3>&- &
restless=$!
"$tmp/dracul" --silence 5 -- sh -c 'while :; do echo "still here, and with something to say"; sleep 0.01; done' >/dev/null 2>"$tmp/steady.err" 3>&- &
steady=$!
trap 'exec 3>&-; kill "$restless" "$steady" "$father" 2>/dev/null || true; wait 2>/dev/null || true; rm -rf "$tmp"' EXIT

burst=0 tenth=0 warm=0 fds=0 first=0
start=$SECONDS
while :; do
    burst=$((burst + 1))
    within 60 says "$tmp/soak.err" "^quiet $burst " || fail "burst $burst never ended"
    n=$(children "$father")
    [ "$n" = 0 ] || fail "a father at rest has $n children"
    n=$(left_behind)
    [ "$n" = 0 ] || { ps -A -o pid= -o stat= -o args= | grep -F "$sleeper" >&2; fail "$n processes were left behind"; }
    n=$(descriptors "$father")
    [ "$burst" != 1 ] || fds=$n
    [ "$n" -le "$fds" ] || fail "$n file descriptors after burst $burst, $fds after the first"
    now=$(memory "$father")
    spent=$((SECONDS - start))
    # The first fifth of the time is for warming up.
    if [ "$warm" = 0 ] && [ "$spent" -ge $((seconds / 5)) ]; then
        warm=1 first=$now
        restless_fds=$(descriptors "$restless") restless_first=$(memory "$restless") steady_first=$(memory "$steady")
    fi
    if [ $((spent * 10 / seconds)) -gt "$tenth" ]; then
        tenth=$((spent * 10 / seconds))
        echo "$spent s: father $now KiB, restless $(memory "$restless") KiB, steady $(memory "$steady") KiB"
    fi
    [ "$spent" -lt "$seconds" ] || break
    echo >&3
done

lives=$(sed -n "s/^quiet $burst lives //p" "$tmp/soak.err")
again=$(grep -c 'begins' "$tmp/restless.err")
[ "$again" -ge $((seconds * 5)) ] || fail "the restless dracul had only $again lives"
restless_now=$(memory "$restless") steady_now=$(memory "$steady")
echo "$spent s, $burst bursts, $lives lives: father $now KiB, $fds descriptors"
echo "restless: $again lives, $restless_now KiB. Steady: $steady_now KiB"
[ $((now - first)) -le "$margin" ] || fail "the father grew by $((now - first)) KiB"
[ $((restless_now - restless_first)) -le "$margin" ] || fail "the restless dracul grew by $((restless_now - restless_first)) KiB"
[ $((steady_now - steady_first)) -le "$margin" ] || fail "the steady dracul grew by $((steady_now - steady_first)) KiB"
# A few more are allowed: it may be starting a son right now, which takes some for a moment.
n=$(descriptors "$restless")
[ "$n" -le $((restless_fds + 8)) ] || fail "the restless dracul went from $restless_fds to $n file descriptors"
says "$tmp/steady.err" 'life 1 is over' && fail "the steady program was restarted"

exec 3>&-
code=0
wait "$father" || code=$?
[ "$code" = 0 ] || { grep '^wrong' "$tmp/soak.err" | sort | uniq -c >&2; fail "sons ended in another way than they had to"; }
for p in "$restless" "$steady"; do
    kill -TERM "$p"
    code=0
    wait "$p" || code=$?
    [ "$code" = 0 ] || fail "a dracul left with $code"
done
echo "ok: nothing left behind"
