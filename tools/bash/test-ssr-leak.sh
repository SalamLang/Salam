#!/bin/sh
# Opt in leak check for the generated SSR server: builds tests/<lang>/ssr/own with
# the C backend, runs it under valgrind, and compares what is definitely lost
# after a few requests with what is lost after many. The page keeps a new string
# and a new Vector from server functions in component state, so a state that is
# not freed shows up as bytes per request. Skipped when valgrind is missing.
#   usage: test-ssr-leak.sh [salam] [requests] [limit-bytes]

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
requests=${2:-100}
limit=${3:-64}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
command -v valgrind >/dev/null 2>&1 || {
    echo "valgrind is missing, skipped"
    exit 0
}

work=$(mktemp -d)
pid=""
cleanup() {
    [ -z "$pid" ] || kill "$pid" 2>/dev/null
    [ -z "${SALAM_KEEP:-}" ] || cp "$work"/vg*.log "$SALAM_KEEP" 2>/dev/null
    rm -rf "$work"
}
trap cleanup EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1
cp -R "$root/tests/$lang/ssr/own" site
"$salam" build site --platform=web --ssr="$work/dist" --no-color --log-level=error -g --backend=c --lang="$lang" >build.log 2>&1 || {
    cat build.log
    exit 1
}

if [ "$lang" = fa ]; then
    call_make='بساز {"args":{"ن":3}}'
    call_weigh='وییگه {"args":{"پ":{"نام":"abc","اگی":2}}}'
    call_pick='پیکک {"args":{"وورد":"w","یکسترا":"e"}}'
    call_pick_one='پیکک {"args":{"وورد":"w"}}'
    call_local='لوکال {"args":{"ن":3}}'
    call_chain='کهاین {"args":{"ن":3}}'
    call_forward='پیشرو {"args":{"پ":{"نام":"abc","اگی":2}}}'
else
    call_make='Make {"args":{"n":3}}'
    call_weigh='Weigh {"args":{"p":{"name":"abc","age":2}}}'
    call_pick='Pick {"args":{"word":"w","extra":"e"}}'
    call_pick_one='Pick {"args":{"word":"w"}}'
    call_local='Local {"args":{"n":3}}'
    call_chain='Chain {"args":{"n":3}}'
    call_forward='Forward {"args":{"p":{"name":"abc","age":2}}}'
fi

lost() {
    round=$1
    count=$2
    SALAM_PUBLIC="$work/dist/public" PORT=0 HOST=127.0.0.1 valgrind --leak-check=full \
        --log-file="$work/vg$round.log" "$work/dist/server" >"$work/srv$round.log" 2>&1 &
    pid=$!
    tries=0
    until grep -q "listening on" "$work/srv$round.log" 2>/dev/null; do
        tries=$((tries + 1))
        [ "$tries" -lt 300 ] || {
            echo "the server did not start"
            exit 1
        }
        sleep 0.2
    done
    port=$(sed -n 's/.*127.0.0.1:\([0-9]*\).*/\1/p' "$work/srv$round.log" | head -1)
    token=$(curl -s -m 20 "http://127.0.0.1:$port/_salam/session" | sed 's/.*"token":"\([^"]*\)".*/\1/')
    i=0
    while [ "$i" -lt "$count" ]; do
        curl -s -m 20 -o /dev/null "http://127.0.0.1:$port/"
        for call in "$call_make" "$call_weigh" "$call_pick" "$call_pick_one" "$call_local" "$call_chain" "$call_forward"; do
            curl -s -m 20 -o /dev/null -H "X-Salam-Token: $token" -H "Content-Type: application/json" \
                --data "${call#* }" "http://127.0.0.1:$port/_salam/fn/${call%% *}"
        done
        i=$((i + 1))
    done
    kill "$pid"
    wait "$pid" 2>/dev/null
    pid=""
    sed -n 's/.*definitely lost: \([0-9,]*\) bytes.*/\1/p' "$work/vg$round.log" | head -1 | tr -d ','
}

few=$(lost 1 5)
many=$(lost 2 "$requests")
[ -n "$few" ] && [ -n "$many" ] || {
    echo "valgrind gave no leak summary"
    exit 1
}
growth=$((many - few))
echo "own site: lost $few bytes after 5 rounds, $many after $requests rounds, growth $growth bytes (limit $limit)"
[ "$growth" -le "$limit" ] || {
    echo "memory grows with requests"
    exit 1
}
echo "ok"
