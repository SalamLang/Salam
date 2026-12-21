#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/ssr/csp (en by default), the page project with
# csp = "strict" in salam.toml, and checks the served page: no inline event
# handler attribute, delegated data attributes instead, the delegation code in
# the script file, and the Content-Security-Policy header of the project.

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

cp -R "$root/tests/$lang/ssr/csp" site
"$salam" build site --platform=web --ssr="$work/dist" --no-minify --no-color --log-level=error --lang="$lang" >build.log 2>&1 || {
    cat build.log
    exit 1
}

PORT=0 HOST=127.0.0.1 dist/server >server.log 2>&1 &
pid=$!
url=""
tries=0
while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' server.log)
    tries=$((tries + 1))
done

curl -s "$url/" >page.html
echo "== header"
curl -s -D - -o /dev/null "$url/" | tr -d '\r' | grep -i '^content-security-policy:' | tr '[:upper:]' '[:lower:]'
echo "== inline handlers"
grep -oE ' on[a-z]+="' page.html | wc -l | tr -d ' '
echo "== delegated attributes"
grep -oE 'data-salam-on-click="[^"]*"' page.html | wc -l | tr -d ' '
echo "== instance marks"
grep -oE 'data-salam-at="[0-9:;]*"' page.html | wc -l | tr -d ' '
echo "== inline scripts"
grep -oE '<script>' page.html | wc -l | tr -d ' '
src=$(sed -n 's/.*<script src="\([^"]*\)".*/\1/p' page.html | head -n 1)
curl -s "$url/$src" >page.js
echo "== script"
grep -o 'var __salam_csp_h = ' page.js | wc -l | tr -d ' '
grep -c 'addEventListener' page.js | sed 's/^[1-9][0-9]*$/yes/'
