#!/bin/sh
# Checks 'build --platform=web --ssr', which compiles the page and the server at the
# same time: a broken page stops the build and leaves nothing behind, and a good
# project gives a server and the page files.

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
mkdir "$work/tmp"
export TMPDIR="$work/tmp"

leftover() {
    n=$(find "$work/tmp" -maxdepth 1 -name 'salam-*' | wc -l)
    if [ "$n" -eq 0 ]; then echo "$1: nothing left behind"; else echo "$1: $n folders left behind"; fi
}

cp -R "$root/tests/$lang/ssr/site" "$work/bad"
printf '\n@@@ (\n' >>"$work/bad/pages/about.salam"
if "$salam" build --platform=web --ssr="$work/bad-out" "$work/bad" --no-color >"$work/bad.log" 2>&1; then
    echo "broken page: built"
else
    echo "broken page: failed"
fi
if [ -e "$work/bad-out/server" ]; then echo "broken page: server written"; else echo "broken page: no server"; fi
leftover "broken page"

cp -R "$root/tests/$lang/ssr/site" "$work/good"
if "$salam" build --platform=web --ssr="$work/good-out" "$work/good" --no-color >"$work/good.log" 2>&1; then
    echo "good page: built"
else
    echo "good page: failed"
fi
if [ -x "$work/good-out/server" ]; then echo "good page: server written"; else echo "good page: no server"; fi
if [ -f "$work/good-out/public/.shell.html" ]; then echo "good page: shell written"; else echo "good page: no shell"; fi
leftover "good page"
