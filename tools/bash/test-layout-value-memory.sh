#!/bin/sh
# Checks that a page with many different attribute texts builds in a small
# amount of memory: every text that is not a listed layout value is compared
# with the listed spellings, and that comparison once kept a copy of each
# spelling per text and used all the memory.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"

awk 'BEGIN {
    print "page:"
    for (k = 1; k <= 3000; k++) {
        print "    div:"
        print "        title = \"value number " k " of the test page with some words\""
        print "        content = \"x\""
        print "    end"
    }
    print "end"
}' >"$work/many.salam"

# shellcheck disable=SC3045
if (ulimit -v 4000000 2>/dev/null; "$salam" build --platform=web --inline --no-minify "$work/many.salam" -o "$work/many.html" --no-color --log-level=error >"$work/build.log" 2>&1); then
    echo "many texts: built"
else
    echo "many texts: failed"
fi
if grep -q 'value number 3000 of the test page' "$work/many.html" 2>/dev/null; then
    echo "many texts: last text in the page"
else
    echo "many texts: last text missing"
fi
