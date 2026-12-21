#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/websound (en by default) for the web and runs
# tools/js/test-page-sound.js on it (CHROME, and playwright-core on NODE_PATH).

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
(cd "$work" && "$salam" build "$root/tests/$lang/websound/main.salam" --platform=web --output="$work/index.html" --no-color --lang="$lang") >"$work/build.log" 2>&1
if [ ! -s "$work/index.html" ]; then
    echo "FAIL the sound page did not build"
    cat "$work/build.log"
    exit 1
fi
node "$root/tools/js/test-page-sound.js" "$work"
