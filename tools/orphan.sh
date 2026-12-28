#!/usr/bin/env bash
# Kills the father with -9 and checks that the son does not outlive it.
set -euo pipefail
cd "$(dirname "$0")/.."
. tools/lib.sh
blood build draculea_examples.throne.main -o "$tmp/throne" >/dev/null
"$tmp/throne" >"$tmp/log" 2>&1 &
father=$!
within 5 says "$tmp/log" 'son 2: step 1'
son=$(pgrep -P "$father")
kill -9 "$father"
wait "$father" 2>/dev/null || true
if within 2 gone "$son"; then
    echo "ok: the son left with its father"
else
    echo "FAILED: son $son outlived its father" >&2
    kill -9 "$son"
    exit 1
fi
