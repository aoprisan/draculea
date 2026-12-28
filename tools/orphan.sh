#!/usr/bin/env bash
# Kills the father with -9 and checks that the son does not outlive it. Linux only.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
blood build draculea_examples.throne.main -o "$tmp/throne" >/dev/null
"$tmp/throne" >"$tmp/log" 2>&1 &
father=$!
for _ in $(seq 100); do grep -q 'son 2: step 1' "$tmp/log" && break; sleep 0.05; done
son=$(pgrep -P "$father")
kill -9 "$father"
wait "$father" 2>/dev/null || true
for _ in $(seq 40); do
    if ! kill -0 "$son" 2>/dev/null || grep -q '^State:.Z' "/proc/$son/status" 2>/dev/null; then
        echo "ok: the son left with its father"
        exit 0
    fi
    sleep 0.05
done
echo "FAILED: son $son outlived its father" >&2
kill -9 "$son"
exit 1
