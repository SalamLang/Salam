#!/bin/sh
# Builds tests/en/ssr/gzip and checks Range requests for the plain static
# files of the generated server: 206 with Content-Range, suffix and open
# ended ranges, 416, ranges that are ignored (several ranges, a bad spec), and
# If-Range with a date that matches and one that does not.
#   usage: test-ssr-range.sh [salam]

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
pid=""
stop() {
    [ -z "$pid" ] || kill "$pid" 2>/dev/null
    [ -z "$pid" ] || wait "$pid" 2>/dev/null
    pid=""
}
cleanup() {
    stop
    rm -rf "$work"
}
trap cleanup EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

cp -R "$root/tests/en/ssr/gzip" site
"$salam" build site --platform=web --ssr="$work/dist" --no-color --log-level=error >build.log 2>&1 || {
    cat build.log
    exit 1
}

PORT=0 HOST=127.0.0.1 ./dist/server >server.log 2>&1 &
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

jsname=$(ls dist/public | grep -E '^index\.[0-9a-f]{10}\.js$' | head -1)
cssname=$(ls dist/public | grep -E '^index\.[0-9a-f]{10}\.css$' | head -1)
file=dist/public/$jsname
size=$(wc -c <"$file" | tr -d ' ')
echo "size ok: $([ "$size" -gt 2000 ] && echo yes || echo no)"

hdr() {
    name=$1
    shift
    curl -s -I "$@" | tr -d '\r' | grep -i "^$name:" | sed 's/^[^:]*: */  /' | head -1
}

part() {
    label=$1
    want=$2
    shift 2
    code=$(curl -s -o got.out -w '%{http_code}' "$@" "$url/$jsname")
    if [ "$want" = none ]; then
        echo "$label: $code"
    elif cmp -s got.out want.out; then
        echo "$label: $code, body as expected"
    else
        echo "$label: $code, body differs"
    fi
}

echo "== whole file"
hdr Accept-Ranges "$url/$jsname"
last=$(hdr Last-Modified "$url/$jsname" | sed 's/^  //')
[ -n "$last" ] && echo "has Last-Modified" || echo "no Last-Modified"

echo "== ranges"
head -c 10 "$file" >want.out
part "first ten bytes" want -H 'Range: bytes=0-9'
hdr Content-Range -H 'Range: bytes=0-9' "$url/$jsname" | sed "s|/$size|/SIZE|"
head -c 100 "$file" | tail -c 50 >want.out
part "middle" want -H 'Range: bytes=50-99'
tail -c 5 "$file" >want.out
part "suffix" want -H 'Range: bytes=-5'
hdr Content-Range -H 'Range: bytes=-5' "$url/$jsname" | sed "s|$((size - 5))-$((size - 1))/$size|LAST5/SIZE|"
tail -c +101 "$file" >want.out
part "open ended" want -H 'Range: bytes=100-'
cp "$file" want.out
part "end past the file" want -H "Range: bytes=0-$((size + 1000))"
hdr Content-Range -H "Range: bytes=$((size - 3))-$((size + 50))" "$url/$jsname" | sed "s|$((size - 3))-$((size - 1))/$size|LAST3/SIZE|"
head -c 20 "$file" >want.out
part "twenty bytes" want -H 'Range: bytes=0-19'

echo "== unsatisfiable"
part "start past the end" none -H "Range: bytes=$size-"
hdr Content-Range -H "Range: bytes=$size-" "$url/$jsname" | sed "s|/$size|/SIZE|"
part "zero suffix" none -H 'Range: bytes=-0'

echo "== ignored"
cp "$file" want.out
part "two ranges" want -H 'Range: bytes=0-4,10-14'
part "bad spec" want -H 'Range: bytes=abc'
part "reversed" want -H 'Range: bytes=9-2'
part "other unit" want -H 'Range: items=0-4'

echo "== if-range"
head -c 10 "$file" >want.out
part "matching date" want -H 'Range: bytes=0-9' -H "If-Range: $last"
cp "$file" want.out
part "other date" want -H 'Range: bytes=0-9' -H 'If-Range: Thu, 01 Jan 1970 00:00:01 GMT'
part "entity tag" want -H 'Range: bytes=0-9' -H 'If-Range: "abc"'

echo "== compression"
head -c 10 "$file" >want.out
part "range with gzip accepted" want -H 'Accept-Encoding: gzip' -H 'Range: bytes=0-9'
hdr Content-Encoding -H 'Accept-Encoding: gzip' -H 'Range: bytes=0-9' "$url/$jsname"
echo "== head"
hdr Content-Range -X HEAD -H 'Range: bytes=0-9' "$url/$jsname" | sed "s|/$size|/SIZE|"
echo "== page"
code=$(curl -s -o /dev/null -w '%{http_code}' -H 'Range: bytes=0-9' "$url/")
echo "page with Range: $code"
