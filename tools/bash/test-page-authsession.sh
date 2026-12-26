#!/bin/sh

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"

if ! "$salam" build "$root/tests/$lang/webauth/page.salam" --platform=web --output="$work/index.html" --lang="$lang" --no-color --log-level=error >"$work/build.log" 2>&1; then
    echo "FAIL the build ended with an error"
    cat "$work/build.log"
    exit 1
fi
node "$root/tools/js/test-page-authsession.js" "$work/index.html"
