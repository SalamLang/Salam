#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/ssr/regions and checks that a streamed route
# sends each load region as soon as its data arrived, that the whole body is
# the same as the one sent without streaming, that a slow reader neither loses
# bytes nor holds up other requests, and that a cached route is sent whole.

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
pid=""
slow=""
cleanup() {
    [ -z "$slow" ] || kill "$slow" 2>/dev/null
    [ -z "$pid" ] || kill "$pid" 2>/dev/null
    rm -rf "$work"
}
trap cleanup EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

cp -R "$root/tests/$lang/ssr/regions" site
"$salam" build site --platform=web --ssr="$work/dist" --no-color --log-level=error --lang="$lang" >build.log 2>&1 || {
    cat build.log
    exit 1
}

PORT=0 HOST=127.0.0.1 SALAM_RENDER_TIMEOUT_MS=0 SALAM_PUBLIC="$work/dist/public" dist/server >server.log 2>&1 &
pid=$!
url=""
tries=0
while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' server.log)
    tries=$((tries + 1))
done

has() {
    if grep -q "$1" "$2"; then echo yes; else echo no; fi
}

header() {
    tr -d '\r' <"$work/h" | grep -i "^$1:" | sed 's/^[^:]*: *//'
}

flat() {
    sed 's/<link rel="preload"[^>]*>//g; s/<!doctype html>//g; s/<meta charset="utf-8">//g' "$1" | tr -d '\n'
}

same() {
    flat "$1" >"$work/a"
    flat "$2" >"$work/z"
    if cmp -s "$work/a" "$work/z"; then echo yes; else echo no; fi
}

echo "== load regions"
curl -s -N --max-time 1.2 "$url/news" >"$work/part"
echo "text before the load arrived early: $(has intro "$work/part")"
echo "first load arrived early: $(has quick-data "$work/part")"
echo "second load arrived early: $(has slow-data "$work/part")"
curl -s -D "$work/h" "$url/news" >"$work/b"
echo "transfer: $(header transfer-encoding)"
echo "second load in the full page: $(has slow-data "$work/b")"
echo "text after the loads: $(has outro "$work/b")"
curl -s --http1.0 "$url/news" >"$work/plain"
echo "same as unstreamed: $(same "$work/b" "$work/plain")"

echo "== slow reader"
curl -s -N "$url/big" | {
    sleep 6
    cat >"$work/big"
} &
slow=$!
sleep 3
times=$(curl -s -o "$work/other" -w '%{time_total}' "$url/news")
echo "another request is not held up: $(awk -v t="$times" 'BEGIN { print (t < 4.5) ? "yes" : "no" }')"
wait "$slow"
slow=""
curl -s --http1.0 "$url/big" >"$work/bigplain"
echo "same as unstreamed: $(same "$work/big" "$work/bigplain")"

echo "== cached route"
curl -s -D "$work/h" "$url/kept" >"$work/k"
echo "chunked: $(header transfer-encoding | grep -c chunked)"
echo "cache: $(header x-salam-cache)"
curl -s -D "$work/h" "$url/kept" >"$work/k2"
echo "cache: $(header x-salam-cache)"
echo "same as the first answer: $(same "$work/k" "$work/k2")"

echo "== server log"
echo "mismatch warnings: $(grep -c 'early head differs' "$work/server.log")"
