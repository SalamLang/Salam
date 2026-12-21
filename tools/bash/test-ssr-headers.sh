#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/ssr/headers (en by default) and checks the
# response headers of the generated server: the [web.headers] table and the
# security preset of salam.toml merged with public/_headers, on pages, static
# files and 404 answers, and that _headers itself is not served.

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

cp -R "$root/tests/$lang/ssr/headers" site
"$salam" build site --platform=web --ssr="$work/dist" --no-color --log-level=error --lang="$lang" >build.log 2>&1 || {
    cat build.log
    exit 1
}

echo "== built _headers"
cat dist/public/_headers

PORT=0 HOST=127.0.0.1 dist/server >server.log 2>&1 &
pid=$!
url=""
tries=0
while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' server.log)
    tries=$((tries + 1))
done

names="^(strict-transport-security|permissions-policy|referrer-policy|x-frame-options|"
names="${names}x-content-type-options|content-security-policy|x-from-file|server|x-powered-by):"
for path in / /note.txt /nowhere /_headers; do
    echo "== $path"
    curl -s -D - -o /dev/null "$url$path" | tr -d '\r' | sed -n '1p' | sed 's/HTTP\/[0-9.]* //'
    curl -s -D - -o /dev/null "$url$path" | tr -d '\r' | grep -iE "$names" | tr '[:upper:]' '[:lower:]' | sort
done

names="^(x-robots-tag|cache-control|access-control-allow-origin|server|x-powered-by):"
for path in /admin/panel /admin/note.txt //admin/note.txt /admin//note.txt /fonts/x.txt /f.woff2 /note.txt; do
    echo "== $path"
    curl -s --path-as-is -D - -o /dev/null "$url$path" | tr -d '\r' | sed -n '1p' | sed 's/HTTP\/[0-9.]* //'
    curl -s --path-as-is -D - -o /dev/null "$url$path" | tr -d '\r' | grep -iE "$names" | tr '[:upper:]' '[:lower:]' | sort
done
