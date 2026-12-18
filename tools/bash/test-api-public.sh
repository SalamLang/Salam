#!/bin/sh
# Builds tests/<lang>/api/public_files, starts the server and checks how it
# answers the files of public/ and of api.File: content types, compressed
# copies, 304, ranges, refused paths, middleware, and a route that wins over
# a public file.
#   usage: SALAM_TEST_LANG=fa test-api-public.sh [salam]

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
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
cp -R "$root/tests/$lang/api/public_files" "$work/site"
cd "$work/site" || exit 1

"$salam" build . --output="$work/server" --no-color --log-level=error --lang="$lang" >"$work/build.log" 2>&1 || {
    cat "$work/build.log"
    exit 1
}
for f in public/app.svg.br public/app.svg.gz public/index.html.br; do
    [ -f "$f" ] && echo "$f: written" || echo "$f: not written"
done

PORT=0 HOST=127.0.0.1 "$work/server" >"$work/server.log" 2>&1 &
pid=$!
url=""
tries=0
while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' "$work/server.log")
    tries=$((tries + 1))
done
[ -n "$url" ] || {
    echo "server did not start"
    cat "$work/server.log"
    exit 1
}

ask() {
    label=$1
    path=$2
    shift 2
    code=$(curl -s --path-as-is -D "$work/head" -o "$work/body" -w '%{http_code}' "$@" "$url$path")
    echo "== $label: $path $code"
    tr -d '\r' <"$work/head" | grep -iE '^(content-type|content-encoding|content-range|content-disposition|cache-control|vary|location|x-stamp):' | LC_ALL=C sort
}

body() {
    if cmp -s "$work/body" "$1"; then
        echo "body is $1"
    else
        echo "body is not $1"
    fi
}

ask "home" /
body public/index.html
ask "a file" /app.svg
body public/app.svg
tag=$(tr -d '\r' <"$work/head" | sed -n 's/^[Ee][Tt]ag: //p')
[ -n "$tag" ] && echo "has an ETag" || echo "no ETag"
ask "brotli" /app.svg -H 'Accept-Encoding: gzip, br'
body public/app.svg.br
ask "gzip" /app.svg -H 'Accept-Encoding: gzip'
body public/app.svg.gz
ask "not modified" /app.svg -H "If-None-Match: $tag"
ask "range" /app.svg -H 'Range: bytes=0-4'
ask "folder" /docs
ask "folder page" /docs/
body public/docs/index.html
ask "missing" /none.svg
sed 's/,"request_id":"[^"]*"//' "$work/body"
echo
ask "above the folder" /../salam.toml
ask "encoded dots" /%2e%2e/salam.toml
ask "absolute" //etc/hostname
ask "no key" /private/plan.txt
ask "with a key" /private/plan.txt -H 'X-Key: open'
body public/private/plan.txt
ask "the route wins" /about
cat "$work/body"
echo
ask "a file from a handler" /report
body data/report.csv
ask "a file by name" /data/report.csv
ask "a file that is not there" /data/none.csv
ask "a name above the folder" /data/..%2fsalam.toml
stop
echo "== salam test"
"$salam" test --no-color --lang="$lang" --format=json >"$work/test.txt" 2>&1
echo "exit $?"
grep -oE '"event":"(pass|fail|skip)","file":"[^"]*","test":"[^"]*"' "$work/test.txt" | sed -E 's/"event":"([a-z]*)","file":"([^"]*)","test":"([^"]*)"/\1 \3/'
echo "== access log"
grep -c 'app\.svg' "$work/server.log"
