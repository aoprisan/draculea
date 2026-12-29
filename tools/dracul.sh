#!/usr/bin/env bash
# Tests the command `dracul` with real signals. All cases run at the same time.
set -euo pipefail
cd "$(dirname "$0")/.."
. tools/lib.sh
blood build dracul.main -o "$tmp/dracul" >/dev/null
blood build trials.ancestor.main -o "$tmp/ancestor" >/dev/null
blood build trials.gentle.main -o "$tmp/gentle" >/dev/null
dracul=$tmp/dracul

# Starts dracul in the background: $father, and its words in $err, the son's in $out.
start() {
    out=$tmp/$case.out err=$tmp/$case.err
    "$dracul" "$@" >"$out" 2>"$err" &
    father=$!
}
# Waits for the father and compares its exit code with $1.
leaves_with() {
    local code=0
    within 15 gone "$father" || { kill -9 "$father"; echo "the father did not leave"; return 1; }
    wait "$father" || code=$?
    [ "$code" = "$1" ] || { echo "exit code $code instead of $1"; return 1; }
}
son_of() { sed -n "s/^dracul: life $1 begins, pid //p" "$err"; }
family() { sed -n 's/^son \([0-9]*\) grandson \([0-9]*\)$/\1 \2/p' "$err" | head -1; }

# A son that says goodbye when it is asked to leave.
polite='trap "echo farewell; exit 0" TERM; echo ready; while :; do sleep 0.02; done'

stops_politely() {
    start -- sh -c "$polite"
    within 5 says "$out" ready
    son=$(son_of 1)
    kill "-$1" "$father"
    leaves_with 0
    says "$out" farewell && says "$err" 'dracul: stopped' && gone "$son"
}
case_term() { stops_politely TERM; }
case_int() { stops_politely INT; }
case_hup() { stops_politely HUP; }
case_quit() { stops_politely QUIT; }

case_no_mercy_for_the_deaf() {
    start --mercy 0.5 -- sh -c 'trap "" TERM; echo ready; while :; do sleep 0.02; done'
    within 5 says "$out" ready
    kill -TERM "$father"
    leaves_with 0
    gone "$(son_of 1)"
}
case_an_heir_may_tidy_up() {
    start --beat -- "$tmp/gentle" 500
    within 5 says "$err" '^ready'
    kill -TERM "$father"
    leaves_with 0
    says "$err" '^tidy$'
}
case_mercy_ends_for_an_heir() {
    start --beat --mercy 0.5 -- "$tmp/gentle" 60000
    within 5 says "$err" '^ready'
    kill -TERM "$father"
    leaves_with 0
    says "$err" '^tidying up' && gone "$(son_of 1)"
}
case_a_leaving_heir_dies_with_its_father() {
    start --beat --mercy 60 -- "$tmp/gentle" 60000
    within 5 says "$err" '^ready'
    son=$(son_of 1)
    kill -TERM "$father"
    within 5 says "$err" '^tidying up'
    kill -9 "$father"
    wait "$father" 2>/dev/null || true
    if ! within 3 gone "$son"; then kill -9 "$son"; echo 'the son lives'; return 1; fi
}
# A program that knows nothing of beats may wait for the end of its input instead of a signal.
case_closed_input_ends_a_program() {
    start --mercy 60 -- sh -c 'trap "" TERM; echo ready; cat; echo farewell'
    within 5 says "$out" ready
    kill -TERM "$father"
    leaves_with 0
    says "$out" farewell
}
case_stop_while_waiting() {
    start --backoff 60 -- false
    within 5 says "$err" 'life 2 in'
    kill -TERM "$father"
    leaves_with 0
}
case_done() { start -- true; leaves_with 0; }
case_exiled() { start --restarts 1 --backoff 0.01 -- false; leaves_with 1; says "$err" 'exiled after 2 lives'; }
case_final_code() {
    start --final 3,78 --backoff 0.01 -- sh -c 'exit 78'
    leaves_with 3
    says "$err" 'exit code 78 is final' && ! says "$err" 'life 2'
}
case_usage() { start --silence soon -- true; leaves_with 2; }
case_no_program() { start; leaves_with 2; }
case_missing_program() { start -- /no/such/program; leaves_with 2; }
case_silence() { start --silence 0.5 --boot 0.5 --restarts 0 -- sleep 60; leaves_with 1; says "$err" 'silent for'; }
case_output_passes_through() {
    start -- sh -c 'printf "one\ntwo"; echo complaint >&2'
    leaves_with 0
    [ "$(cat "$out")" = "$(printf 'one\ntwo')" ] && says "$err" '^complaint$'
}
case_nobody_reads() {
    local code=0
    "$dracul" --mercy 1 -- sh -c 'while :; do echo busy; sleep 0.01; done' 2>"$tmp/$case.err" | head -1 >/dev/null || code=${PIPESTATUS[0]}
    [ "$code" = 1 ] && says "$tmp/$case.err" 'nobody reads'
}
case_nohup() {
    start --nohup -- sh -c "$polite"
    within 5 says "$out" ready
    kill -HUP "$father"; sleep 0.4
    alive "$father" && ! says "$out" farewell
    kill -TERM "$father"
    leaves_with 0
    says "$out" farewell
}

# ---- restart on request ----
# Says which life it is, and goodbye.
counted='trap "echo farewell; exit 0" TERM; echo "life $DRACUL_LIFE"; while :; do sleep 0.02; done'
case_restart_on_request() {
    # No restart is allowed, so a request that counted as a death would end it all.
    start --restarts 0 -- sh -c "$counted"
    for life in 1 2 3; do
        within 5 says "$out" "life $life"
        son=$(son_of $life)
        [ "$life" = 3 ] || { kill -USR1 "$father"; within 5 gone "$son"; }
    done
    alive "$father"
    kill -TERM "$father"
    leaves_with 0
    [ "$(grep -c farewell "$out")" = 3 ] && says "$err" 'restart on request'
}
case_restart_ends_a_wait() {
    start --backoff 60 -- sh -c 'if [ "$DRACUL_LIFE" = 1 ]; then exit 1; fi; echo back; exit 0'
    within 5 says "$err" 'life 2 in'
    kill -USR1 "$father"
    leaves_with 0
    says "$out" back
}
case_restart_then_stop() {
    start --mercy 1 -- sh -c 'trap "" TERM; echo ready; while :; do sleep 0.02; done'
    within 5 says "$out" ready
    kill -USR1 "$father"; sleep 0.2; kill -TERM "$father"
    leaves_with 0
    ! says "$err" 'life 2 begins'
}
case_stop_signal() {
    # Not INT or QUIT: a script starts its background jobs with those ignored, and the son inherits it.
    start --signal USR2 -- sh -c 'trap "echo chosen; exit 0" USR2; trap "echo terminated; exit 0" TERM; echo ready; while :; do sleep 0.02; done'
    within 5 says "$out" ready
    kill -TERM "$father"
    leaves_with 0
    says "$out" chosen && ! says "$out" terminated
}
case_no_such_signal() { start --signal KILL -- true; leaves_with 2; }

# ---- a reader that does not read ----
# Starts dracul with its output in a pipe that a sleeping $reader holds open. Its words go to $err.
start_unread() {
    err=$tmp/$case.err
    mkfifo "$tmp/$case.pipe"
    sleep 60 <"$tmp/$case.pipe" &
    reader=$!
    "$dracul" "$@" >"$tmp/$case.pipe" 2>"$err" &
    father=$!
}
much='head -c 3000000 /dev/zero | tr "\0" x'
case_signal_while_nobody_reads() {
    start_unread --mercy 0.5 -- sh -c "$much; sleep 60"
    sleep 1
    local from=$SECONDS
    kill -TERM "$father"
    leaves_with 0 || { kill "$reader"; return 1; }
    kill "$reader"
    [ $((SECONDS - from)) -le 5 ] && says "$err" 'were not read' && gone "$(son_of 1)"
}
case_signal_when_done_but_nobody_reads() {
    start_unread --mercy 0.5 -- sh -c 'head -c 300000 /dev/zero | tr "\0" x'
    sleep 1
    alive "$father"
    kill -TERM "$father"
    leaves_with 0 || { kill "$reader"; return 1; }
    kill "$reader"
}
case_a_hung_son_is_found_while_nobody_reads() {
    start_unread --silence 0.5 --boot 0.5 --restarts 0 -- sh -c 'head -c 300000 /dev/zero | tr "\0" x; sleep 60'
    within 5 says "$err" 'silent for' || { kill "$reader"; kill -9 "$father"; return 1; }
    kill "$reader"
    leaves_with 1
}
case_a_slow_reader_gets_everything() {
    err=$tmp/$case.err
    local n
    n=$("$dracul" -- sh -c "$much" 2>"$err" | { sleep 1; tr -d '\n' | wc -c; })
    [ "$((n))" = 3000000 ] || { echo "$n bytes"; return 1; }
}
case_words_and_output_in_one_unread_pipe() {
    mkfifo "$tmp/$case.pipe"; err=$tmp/$case.err; : >"$err"
    sleep 60 <"$tmp/$case.pipe" &
    reader=$!
    "$dracul" --mercy 0.5 --backoff 0 --window 0 -- sh -c 'head -c 9000 /dev/zero | tr "\0" x; exit 1' >"$tmp/$case.pipe" 2>&1 &
    father=$!
    sleep 1
    kill -TERM "$father"
    leaves_with 0 || { kill "$reader"; return 1; }
    kill "$reader"
}

# ---- grandchildren ----
born() { within 5 says "$err" grandson; read -r son grandson <<<"$(family)"; alive "$son" && alive "$grandson"; }

case_grandson_dies_with_a_killed_son() {
    start --beat --restarts 0 -- "$tmp/ancestor"
    born
    kill -9 "$son"
    leaves_with 1
    gone "$grandson"
}
case_grandson_dies_with_a_stopped_son() {
    start --beat --mercy 0.5 -- "$tmp/ancestor"
    born
    kill -TERM "$father"
    leaves_with 0
    gone "$son" && gone "$grandson"
}
case_grandson_dies_with_a_hung_son() {
    start --beat --silence 1 --restarts 0 -- "$tmp/ancestor"
    born
    kill -STOP "$son"
    leaves_with 1
    says "$err" 'silent for' && gone "$son" && gone "$grandson"
}
case_grandson_dies_with_the_father() {
    start --beat -- "$tmp/ancestor"
    born
    kill -9 "$father"
    wait "$father" 2>/dev/null || true
    if ! within 3 gone "$grandson"; then kill -9 "$grandson"; echo 'the grandson lives'; return 1; fi
    gone "$son"
}

# ---- the guard: any program dies with a father who is killed ----
# A program that knows nothing of draculea, takes no hint, and has a child. Says who they are.
stubborn='trap "" TERM HUP INT; sleep 300 & echo "son $$ grandson $!" >&2; while :; do sleep 0.05; done'
guard_of() { ps -A -o ppid= -o pid= -o args= | sed -n "s/^ *$father  *\([0-9]*\) .*read -r n.*/\1/p"; }
both_gone() { gone "$son" && gone "$grandson"; }
# Kills the father and expects the family to go.
orphan_them() {
    kill -9 "$father"
    wait "$father" 2>/dev/null || true
    if ! within 3 both_gone; then kill -9 "$son" "$grandson"; echo 'the program lives'; return 1; fi
}
case_guard_kills_any_program() {
    start -- sh -c "$stubborn"
    born
    guard=$(guard_of)
    [ -n "$guard" ]
    orphan_them
    within 3 gone "$guard"
}
case_guard_knows_the_next_life() {
    start --backoff 0.01 -- sh -c "[ \"\$DRACUL_LIFE\" = 2 ] || exit 1; $stubborn"
    born
    orphan_them
}
case_guard_acts_while_a_stop_takes_long() {
    start --mercy 60 -- sh -c "$stubborn"
    born
    kill -TERM "$father"; sleep 0.3
    orphan_them
}
case_guard_leaves_with_the_father() {
    start -- sh -c "$polite"
    within 5 says "$out" ready
    guard=$(guard_of)
    [ -n "$guard" ]
    # What a terminal or a careless script sends does not end it.
    kill -HUP "$guard"; kill -INT "$guard"; kill -TERM "$guard"; sleep 0.2
    alive "$guard"
    kill -TERM "$father"
    leaves_with 0
    gone "$guard" && says "$out" farewell
}
case_a_lost_guard_is_reported() {
    start --backoff 0.3 -- sh -c '[ "$DRACUL_LIFE" = 2 ] || { echo ready; sleep 0.5; exit 1; }'
    within 5 says "$out" ready
    kill -9 "$(guard_of)"
    leaves_with 0
    says "$err" 'no guard'
}

# ---- a father that was stopped ----
case_stopped_father() {
    start --beat --silence 1 -- "$tmp/ancestor"
    born
    kill -STOP "$father"; sleep 2.5; kill -CONT "$father"
    sleep 1.5
    kill -TERM "$father"
    leaves_with 0
    ! says "$err" 'life 1 is over'
}
# As when a whole container is frozen. The father wakes first, when the son could not beat yet.
case_stopped_father_and_son() {
    start --beat --silence 1 -- "$tmp/ancestor"
    born
    kill -STOP "$father" "$son"; sleep 2.5; kill -CONT "$father"; sleep 0.4; kill -CONT "$son"
    sleep 1
    kill -TERM "$father"
    leaves_with 0
    ! says "$err" 'life 1 is over'
}

names=$(declare -F | sed -n 's/^declare -f case_//p')
# Not all at once: a crowded machine would test its patience, not ours.
jobs_at_once=${JOBS:-8}
for case in $names; do
    while [ "$(jobs -rp | wc -l)" -ge "$jobs_at_once" ]; do sleep 0.02; done
    ( set +e; ( set -e; "case_$case" ) >"$tmp/$case.why" 2>&1; echo $? >"$tmp/$case.code" ) &
done
wait
failed=0
for case in $names; do
    if [ "$(cat "$tmp/$case.code")" != 0 ]; then
        failed=$((failed + 1))
        echo "FAILED: $case" >&2
        cat "$tmp/$case.why" "$tmp/$case.err" >&2
    fi
done
echo "dracul: $(echo "$names" | wc -l | tr -d ' ') cases, $failed failed"
[ "$failed" = 0 ]
