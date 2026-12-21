#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/ssr/stream (en by default) and checks streamed
# routes (public/_stream): the first chunk arrives before the render ends and
# holds only the preload hints, the rest is the whole page, a late status or
# redirect is carried in the page, and other routes, HEAD, HTTP/1.0 and cached
# routes are answered as before.

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
pid=""
cleanup() {
    [ -z "$pid" ] || kill "$pid" 2>/dev/null
    rm -rf "$work"
}
trap cleanup EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

cp -R "$root/tests/$lang/ssr/stream" site
"$salam" build site --platform=web --ssr="$work/dist" --no-color --log-level=error --lang="$lang" >build.log 2>&1 || {
    cat build.log
    exit 1
}

PORT=0 HOST=127.0.0.1 SALAM_PUBLIC="$work/dist/public" dist/server >server.log 2>&1 &
pid=$!
url=""
tries=0
while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' server.log)
    tries=$((tries + 1))
done

get() {
    times=$(curl -s -D "$work/h" -o "$work/b" -w '%{http_code} %{time_starttransfer} %{time_total}' "$@")
    code=${times%% *}
    rest=${times#* }
    first=${rest%% *}
}

header() {
    tr -d '\r' <"$work/h" | grep -i "^$1:" | sed 's/^[^:]*: *//'
}

under() {
    awk -v a="$1" -v b="$2" 'BEGIN { exit !(a < b) }' && echo yes || echo no
}

count() {
    grep -o "$1" "$work/b" | wc -l | tr -d ' '
}

show() {
    echo "status: $code"
    echo "transfer: $(header transfer-encoding)"
    echo "first byte before the render ends: $(under "$first" 0.7)"
}

echo "== streamed route"
get "$url/slow/21"
show
echo "buffering: $(header x-accel-buffering)"
echo "cache control: $(header cache-control)"
echo "starts with preload: $(head -c 120 "$work/b" | grep -c '^<!doctype html><meta charset="utf-8"><link rel="preload" href="/index[^"]*css" as="style">')"
echo "preload script: $(count 'rel="preload" href="/index[^"]*js" as="script"')"
echo "doctypes: $(count '<!doctype')"
echo "title: $(grep -o '<title>[^<]*' "$work/b" | sed 's/<title>//')"
echo "content: $(grep -o '<p[^>]*>[^<]*' "$work/b" | sed 's/<[^>]*>//')"
echo "state: $(count 'id="__salam"')"
echo "noindex: $(count 'content="noindex"')"

echo "== the same render without streaming"
get "$url/plain/21"
show
echo "content: $(grep -o '<p[^>]*>[^<]*' "$work/b" | sed 's/<[^>]*>//')"

echo "== late status"
get "$url/gone/1"
show
echo "noindex: $(count 'content="noindex"')"
echo "content: $(grep -o '<p[^>]*>[^<]*' "$work/b" | sed 's/<[^>]*>//')"

echo "== late redirect"
get "$url/move/1"
show
echo "location: $(header location)"
echo "refresh: $(grep -o '<meta http-equiv="refresh"[^>]*>' "$work/b")"

echo "== gzip is left out of a streamed page"
get -H 'Accept-Encoding: gzip' "$url/slow/2"
echo "encoding: $(header content-encoding)"
echo "content: $(grep -o '<p[^>]*>[^<]*' "$work/b" | sed 's/<[^>]*>//')"

echo "== keep alive"
both=$(curl -s -o /dev/null -o /dev/null -w '%{http_code}:%{num_connects} ' "$url/slow/3" "$url/slow/4")
echo "$both"

echo "== HTTP/1.0"
get --http1.0 "$url/slow/5"
show

echo "== HEAD"
get -I "$url/slow/5"
echo "status: $code"
echo "transfer: $(header transfer-encoding)"

echo "== cached route is not streamed"
get "$url/kept/6"
show
echo "cache: $(header x-salam-cache)"
get "$url/kept/6"
echo "cache: $(header x-salam-cache)"

echo "== unlisted 404"
get "$url/nowhere"
echo "status: $code"
echo "transfer: $(header transfer-encoding)"

echo "== the rules file is not served"
get "$url/_stream"
echo "status: $code"
