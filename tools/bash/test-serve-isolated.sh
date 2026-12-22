#!/bin/sh
# Serves two static folders with `salam serve`, one with isolated = true under [web],
# and checks in a browser that only that one is cross-origin isolated and shares a
# SharedArrayBuffer with a worker (CHROME, and playwright-core on NODE_PATH).

set -u

salam=${1:-}
port=${2:-49330}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
pids=""
# shellcheck disable=SC2329
cleanup() {
    for p in $pids; do kill "$p" 2>/dev/null; done
    rm -rf "$work"
}
trap cleanup EXIT INT TERM
export SALAM_STD="$root/std"

for name in on off; do
    mkdir -p "$work/$name"
    echo '<!doctype html><title>t</title>' >"$work/$name/index.html"
    cp "$root/tools/js/serve-isolated-worker.js" "$work/$name/worker.js"
done
printf '[web]\nisolated = true\n' >"$work/on/salam.toml"
printf '[web]\nrouter = "history"\n' >"$work/off/salam.toml"

p1=$port
p2=$((port + 1))
"$salam" serve "$work/on" --port="$p1" >"$work/on.log" 2>&1 &
pids="$pids $!"
"$salam" serve "$work/off" --port="$p2" >"$work/off.log" 2>&1 &
pids="$pids $!"
i=0
while [ $i -lt 100 ]; do
    curl -s -o /dev/null "http://127.0.0.1:$p1/" && curl -s -o /dev/null "http://127.0.0.1:$p2/" && break
    sleep 0.3
    i=$((i + 1))
done
h=$(curl -sI "http://127.0.0.1:$p1/" | tr -d '\r' | grep -i '^cross-origin-' | sort | tr '\n' '|')
echo "headers on : $h"
echo "headers off: $(curl -sI "http://127.0.0.1:$p2/" | tr -d '\r' | grep -ci '^cross-origin-')"
node "$root/tools/js/test-serve-isolated.js" "http://127.0.0.1:$p1/" "http://127.0.0.1:$p2/"
