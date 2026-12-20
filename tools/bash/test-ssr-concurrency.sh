#!/bin/sh
# Builds tests/en/ssr/hang and checks that a page whose server function calls
# a backend that never answers does not stall the rest of the generated
# server: static files and server function calls are answered at once, the
# page is cut off at the render budget and other pages are not held longer
# than the budget.
#   usage: test-ssr-concurrency.sh [salam]

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
pid=""
hang=""
stop() {
    [ -z "$pid" ] || kill "$pid" 2>/dev/null
    [ -z "$pid" ] || wait "$pid" 2>/dev/null
    pid=""
    [ -z "$hang" ] || kill "$hang" 2>/dev/null
    [ -z "$hang" ] || wait "$hang" 2>/dev/null
    hang=""
}
cleanup() {
    stop
    rm -rf "$work"
}
trap cleanup EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

cat >hang.py <<'PY'
import socket, sys
s = socket.socket()
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("127.0.0.1", 0))
s.listen(64)
print(s.getsockname()[1], flush=True)
held = []
while True:
    c, _ = s.accept()
    held.append(c)
PY
python3 hang.py >hang.port 2>/dev/null &
hang=$!
tries=0
until [ -s hang.port ]; do
    tries=$((tries + 1))
    [ "$tries" -lt 50 ] || {
        echo "hang listener did not start"
        exit 1
    }
    sleep 0.1
done
hang_port=$(cat hang.port)

cp -R "$root/tests/en/ssr/hang" site
"$salam" build site --platform=web --ssr="$work/dist" --no-color --log-level=error >build.log 2>&1 || {
    cat build.log
    exit 1
}

HANG_PORT=$hang_port SALAM_RENDER_TIMEOUT_MS=1500 PORT=0 HOST=127.0.0.1 ./dist/server >server.log 2>&1 &
pid=$!
url=""
tries=0
while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' server.log)
    tries=$((tries + 1))
done
[ -n "$url" ] || {
    echo "server did not start"
    exit 1
}

fail=0
token=$(curl -s -m 20 "$url/_salam/session" | sed 's/.*"token":"\([^"]*\)".*/\1/')

curl -s -m 30 -o /dev/null -w '%{http_code} %{time_total}\n' "$url/slow" >slow.out &
slow=$!
sleep 0.4
curl -s -m 30 -o /dev/null -w '%{http_code} %{time_total}\n' "$url/fast" >fast.out &
fastp=$!
curl -s -m 30 -o /dev/null -w '%{http_code} %{time_total}\n' "$url/" >home.out &
homep=$!

under() {
    name=$1
    got=$2
    limit=$3
    ok=$(awk -v t="$got" -v l="$limit" 'BEGIN { print (t < l) ? 1 : 0 }')
    if [ "$ok" = 1 ]; then
        echo "$name answered in under ${limit}s"
    else
        echo "$name took ${got}s (limit ${limit}s)"
        fail=1
    fi
}

jsname=""
for f in dist/public/index.??????????.js; do [ -e "$f" ] && jsname=${f##*/}; done
r=$(curl -s -m 10 -o /dev/null -w '%{http_code} %{time_total}\n' "$url/$jsname")
echo "static file: ${r%% *}"
under "static file" "${r##* }" 1
r=$(curl -s -m 10 -o /dev/null -w '%{http_code} %{time_total}\n' "$url/_salam/session")
echo "session: ${r%% *}"
under "session" "${r##* }" 1
r=$(curl -s -m 10 -o /dev/null -w '%{http_code} %{time_total}\n' -H "X-Salam-Token: $token" \
    -H "Content-Type: application/json" --data '{"args":{}}' "$url/_salam/fn/Quick")
echo "server function: ${r%% *}"
under "server function" "${r##* }" 1

wait "$slow" "$fastp" "$homep"
r=$(cat slow.out)
echo "hanging page: ${r%% *}"
under "hanging page" "${r##* }" 4
r=$(cat fast.out)
code=${r%% *}
case "$code" in 200 | 503) echo "waiting page: ok" ;; *)
    echo "waiting page: $code"
    fail=1
    ;;
esac
under "waiting page" "${r##* }" 4
r=$(curl -s -m 10 -o /dev/null -w '%{http_code} %{time_total}\n' "$url/fast")
echo "page after the hang: ${r%% *}"
under "page after the hang" "${r##* }" 1

[ "$fail" = 0 ] && echo "ok"
exit "$fail"
