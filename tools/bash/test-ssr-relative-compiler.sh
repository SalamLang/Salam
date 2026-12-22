#!/bin/sh
# Runs 'build --platform=web --ssr' through a relative path to the compiler into two different
# output folders and checks that the second build reuses the cached std scripts of the first.

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
export SALAM_CACHE="$work/cache"
unset SALAM_NO_JS_CACHE
mkdir "$work/x" "$work/run"
ln -s "$salam" "$work/x/salam"
cd "$work/run" || exit 1

for n in 1 2; do
    ../x/salam build --platform=web --ssr="out$n" "$root/tests/$lang/ssr/site" --no-color --log-level=info >"build$n.log" 2>&1
    sed -n 's/.*js cache: \([0-9]*\) std modules reused, \([0-9]*\) compiled.*/\1 \2/p' "build$n.log" | tail -1 >"count$n"
done
read -r _ compiled1 <count1
read -r reused2 compiled2 <count2
[ "${compiled1:-0}" -gt 0 ] && echo "first build: compiled" || echo "first build: NOT compiled"
if [ "${reused2:-0}" -gt 0 ] && [ "${compiled2:-1}" -eq 0 ]; then echo "second build: reused"; else echo "second build: NOT reused"; fi
if diff -r out1/public out2/public >/dev/null; then echo "public folders: same"; else echo "public folders: DIFFERENT"; fi
