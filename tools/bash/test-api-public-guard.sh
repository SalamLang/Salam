#!/bin/sh
# Builds tests/<lang>/api/public_guard and asks for files of public/ that
# pattern keys of [middleware] cover, without the key and with it. Then it
# starts the server from other folders, to see where it finds public/.
#   usage: SALAM_TEST_LANG=fa test-api-public-guard.sh [salam]

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
work=$(CDPATH='' cd -- "$work" && pwd -P)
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
cp -R "$root/tests/$lang/api/public_guard" "$work/site"
mkdir -p "$work/app" "$work/empty" "$work/bare"

"$salam" build "$work/site" --output="$work/app/server" --no-color --log-level=error --lang="$lang" >"$work/build.log" 2>&1 || {
    cat "$work/build.log"
    exit 1
}

start() {
    cd "$1" || exit 1
    PORT=0 HOST=127.0.0.1 "$2" >"$work/server.log" 2>&1 &
    pid=$!
    url=""
    tries=0
    while [ -z "$url" ] && [ "$tries" -lt 200 ]; do
        sleep 0.05
        url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' "$work/server.log")
        tries=$((tries + 1))
    done
    [ -n "$url" ] || {
        echo "server did not start"
        cat "$work/server.log"
        exit 1
    }
}

code() {
    curl -s --path-as-is -o "$work/body" -w '%{http_code}' "$@"
}

both() {
    shut=$(code "$url$1")
    open=$(code -D "$work/head" -H 'X-Key: open' "$url$1")
    stamp=$(tr -d '\r' <"$work/head" | sed -n 's/^[Xx]-[Ss]tamp: / stamp=/p')
    echo "$1 $shut, with the key $open$stamp"
}

start "$work/site" "$work/app/server"
echo "== a pattern with :id"
both /files/plan.txt
both /files/deep/plan.txt
both "/files/plan.txt?a=1"
both /files/
both /files/index.html
both /files
echo "== another spelling of the path"
both /files%2Fplan.txt
both /%66iles/plan.txt
both /files/%70lan.txt
both //files/plan.txt
both /files//plan.txt
both /files/./plan.txt
both /open/../files/plan.txt
both /files/plan.txt/
echo "== a removed name"
both /files/free.txt
both /media/open/film.txt
echo "== two patterns on one file"
both /files/both.txt
both /team/both.txt
echo "== a method and *rest"
both /media/film.txt
echo "HEAD /media/film.txt $(code -I "$url/media/film.txt"), with the key $(code -I -H 'X-Key: open' "$url/media/film.txt")"
echo "== optional and bracket parts"
both /secret/plan.txt
both /fa/secret/plan.txt
both /team/private/plan.txt
both /team/shared/plan.txt
echo "== a file and its compressed copies"
both /notes.txt
both /notes.txt.br
both /notes.txt.gz
both /notes.txt.zst
echo "== no key covers these"
both /
both /open.txt
both /files/none.txt
stop

echo "== started from another folder"
start "$work/empty" "$work/app/server"
both /open.txt
sed "s|$work|WORK|g" "$work/server.log" | grep 'public folder'
stop
cp -R "$work/site/public" "$work/app/public"
echo "== public/ next to the program"
start "$work/empty" "$work/app/server"
both /open.txt
both /files/plan.txt
grep -c 'public folder' "$work/server.log"
stop
echo "== through a link to the program"
ln -s "$work/app/server" "$work/bare/link"
start "$work/empty" "$work/bare/link"
both /open.txt
stop
echo "== the working folder comes first"
mkdir -p "$work/empty/public"
echo first >"$work/empty/public/open.txt"
start "$work/empty" "$work/app/server"
both /open.txt
cat "$work/body"
stop
echo "== salam test"
cd "$work/site" || exit 1
"$salam" test --no-color --lang="$lang" --format=json >"$work/test.txt" 2>&1
echo "exit $?"
grep -oE '"event":"(pass|fail|skip)","file":"[^"]*","test":"[^"]*"' "$work/test.txt" | sed -E 's/"event":"([a-z]*)","file":"([^"]*)","test":"([^"]*)"/\1 \3/'
