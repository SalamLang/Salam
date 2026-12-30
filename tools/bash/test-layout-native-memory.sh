#!/bin/sh
# Checks that a large page for a native window is generated in a small amount
# of memory: each generated line once kept a copy of all the lines before it,
# so a dashboard of a few hundred elements used all the memory.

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
    for (k = 1; k <= 5000; k++) {
        print "    div:"
        print "        content = \"row " k "\""
        print "    end"
    }
    print "end"
}' >"$work/large.salam"

# shellcheck disable=SC3045
if (ulimit -v 2000000 2>/dev/null; "$salam" check --ui=native "$work/large.salam" --no-color --log-level=error >"$work/check.log" 2>&1); then
    echo "large native page: checked"
else
    echo "large native page: failed"
fi
