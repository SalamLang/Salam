#!/bin/sh
# Builds tests/en/ssr/gzip and checks the response compression of the
# generated server: gzip for pages, scripts and styles, Vary, the ETag of each
# form, 304, Range, small bodies and the SALAM_GZIP switch.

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

jsname=""
for f in dist/public/index.??????????.js; do [ -e "$f" ] && jsname=${f##*/}; done
cssname=""
for f in dist/public/index.??????????.css; do [ -e "$f" ] && cssname=${f##*/}; done

start() {
    PORT=0 HOST=127.0.0.1 "$@" ./dist/server >server.log 2>&1 &
    pid=$!
    url=""
    tries=0
    while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
        sleep 0.1
        url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' server.log)
        tries=$((tries + 1))
    done
}

hdr() {
    name=$1
    shift
    curl -s -I "$@" | tr -d '\r' | grep -i "^$name:" | sed 's/^[^:]*: */  /' | head -1
}

start env
for path in / "/$jsname" "/$cssname" /small; do
    label=$(echo "$path" | sed -E 's/\.[0-9a-f]{10}\./\./')
    echo "== $label gzip"
    hdr Content-Encoding -H 'Accept-Encoding: gzip' "$url$path"
    hdr Vary -H 'Accept-Encoding: gzip' "$url$path"
    echo "== $label identity"
    hdr Content-Encoding "$url$path"
    hdr Vary "$url$path"
done
for path in "/$jsname" "/$cssname"; do
    label=$(echo "$path" | sed -E 's/\.[0-9a-f]{10}\./\./')
    curl -s -H 'Accept-Encoding: gzip' "$url$path" | gunzip >got.out
    cmp -s got.out "dist/public$path" && echo "$label round trip ok" || echo "$label round trip differs"
    plain=$(curl -s "$url$path" | wc -c)
    zipped=$(curl -s -H 'Accept-Encoding: gzip' "$url$path" | wc -c)
    [ "$zipped" -lt "$plain" ] && echo "$label smaller" || echo "$label not smaller"
    declared=$(hdr Content-Length -H 'Accept-Encoding: gzip' "$url$path" | tr -d ' ')
    [ "$declared" = "$zipped" ] && echo "$label length matches" || echo "$label length differs"
done
echo "== q=0"
hdr Content-Encoding -H 'Accept-Encoding: gzip;q=0' "$url/$jsname"
echo "== range"
curl -s -o /dev/null -w '%{http_code} %{size_download}\n' -H 'Accept-Encoding: gzip' -H 'Range: bytes=0-9' "$url/$jsname"
echo "== etag"
plain_tag=$(hdr ETag "$url/$jsname" | tr -d ' ')
gz_tag=$(hdr ETag -H 'Accept-Encoding: gzip' "$url/$jsname" | tr -d ' ')
[ "$plain_tag" != "$gz_tag" ] && echo "tags differ" || echo "tags equal"
curl -s -o /dev/null -w '%{http_code}\n' -H 'Accept-Encoding: gzip' -H "If-None-Match: $gz_tag" "$url/$jsname"
curl -s -o /dev/null -w '%{http_code}\n' -H 'Accept-Encoding: gzip' -H "If-None-Match: $plain_tag" "$url/$jsname"
curl -s -o /dev/null -w '%{http_code}\n' -H "If-None-Match: $plain_tag" "$url/$jsname"
echo "== head"
hdr Content-Encoding -X HEAD -H 'Accept-Encoding: gzip' "$url/$jsname"
stop

gzip -k -9 dist/public/$jsname
touch -d '+1 minute' dist/public/$jsname.gz
echo "== precompressed"
start env
curl -s -H 'Accept-Encoding: gzip' "$url/$jsname" | cmp -s - dist/public/$jsname.gz && echo "uses index.js.gz" || echo "ignores index.js.gz"
stop

echo "== switched off"
start env SALAM_GZIP=0
hdr Content-Encoding -H 'Accept-Encoding: gzip' "$url/$jsname"
hdr Content-Encoding -H 'Accept-Encoding: gzip' "$url/"
stop
