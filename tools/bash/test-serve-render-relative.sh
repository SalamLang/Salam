#!/bin/sh
# Starts 'salam serve --render' through a relative path to the compiler from another
# folder and checks that the page is built and served, and built again after each
# save. The second save is three characters shorter and three seconds later.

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

mkdir "$work/x" "$work/run"
ln -s "$salam" "$work/x/salam"
cp -R "$root/tests/$lang/ssr/site" "$work/site"
port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')

cd "$work/run" || exit 1
../x/salam serve ../site --render --port="$port" --no-color --lang="$lang" >"$work/serve.log" 2>&1 &
pid=$!
i=0
until curl -s -o /dev/null "http://127.0.0.1:$port/" 2>/dev/null; do
    i=$((i + 1))
    [ "$i" -lt 240 ] || break
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.5
done
code=$(curl -s -o "$work/page.html" -w '%{http_code}' "http://127.0.0.1:$port/" 2>/dev/null)
echo "status: $code"
if grep -q "not found" "$work/serve.log"; then
    echo "compiler not found"
else
    echo "compiler found"
fi
if [ -s "$work/page.html" ]; then echo "page served"; else echo "no page"; fi

saved() {
    cat "$root/tests/$lang/ssr/site/$page" >"$work/next"
    printf '\n// %s\n' "$1" >>"$work/next"
    touch -t "$2" "$work/next"
    mv "$work/next" "$work/site/$page"
    i=0
    until [ "$(grep -c '^salam: rebuilt' "$work/serve.log")" -ge "$3" ]; do
        i=$((i + 1))
        [ "$i" -lt 240 ] || break
        sleep 0.25
    done
    if [ "$i" -lt 240 ]; then echo "save $3: rebuilt"; else echo "save $3: NOT REBUILT"; fi
}

page=main.salam
saved "longer" 203001010101.01 1
sleep 2
saved "lon" 203001010101.04 2
