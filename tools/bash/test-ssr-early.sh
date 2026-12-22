#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/ssr/early and checks that a streamed route
# whose head cannot change during the render sends the layout up to its first
# dynamic region before the render ends, and that the whole body is the same
# as the one sent without streaming.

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

cp -R "$root/tests/$lang/ssr/early" site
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


echo "== early head"
curl -s --raw -N -D "$work/h" -o "$work/raw" -w '%{time_starttransfer}' "$url/slow/21" >"$work/t"
first=$(cat "$work/t")
echo "first byte before the render ends: $(under "$first" 0.7)"
echo "layout in the stream: $(grep -c 'href="/"' "$work/raw")"
echo "layout line holds no page content: $(grep -E '<a href="/"' "$work/raw" | grep -vc '<p')"
echo "dechunked head has title: $(grep -c '<title>[^<][^<]*</title>' "$work/raw")"
curl -s "$url/slow/21" >"$work/b"
echo "doctypes: $(count '<!doctype')"
echo "paragraph: $(grep -o '<p[^>]*>[^<]*' "$work/b" | sed 's/<[^>]*>//')"
echo "title: $(grep -o '<title>[^<]*' "$work/b" | sed 's/<title>//')"
curl -s --http1.0 "$url/slow/21" >"$work/plain"
sed 's/<link rel="preload"[^>]*>//g; s/<!doctype html><meta charset="utf-8">//' "$work/b" >"$work/b2"
sed 's/<!doctype html>//; s/<meta charset="utf-8">//' "$work/plain" >"$work/p2"
tr -d '\n' <"$work/b2" | sed 's/<meta charset="utf-8">//' >"$work/b3"
tr -d '\n' <"$work/p2" >"$work/p3"
if cmp -s "$work/b3" "$work/p3"; then echo "same as unstreamed: yes"; else echo "same as unstreamed: no"; fi
echo "mismatch warnings: $(grep -c 'early head differs' "$work/server.log")"
