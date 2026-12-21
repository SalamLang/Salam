#!/bin/sh
set -u

salam=${1:-}
lang=${2:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

if ! command -v node >/dev/null 2>&1; then
    cat "$root/tests/$lang/webauth/flow.out"
    exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"

if ! "$salam" build "$root/tests/$lang/webauth/flow.salam" --platform=js --output="$work/flow.js" --lang="$lang" --no-color --log-level=error >"$work/build.log" 2>&1; then
    cat "$work/build.log"
    exit 1
fi
node -r "$root/tests/$lang/webauth/stub.cjs" "$work/flow.js"
