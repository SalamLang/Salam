#!/bin/sh
set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

SALAM_SERIAL_CODEGEN=1 "$salam" build "$root/tests/en/general/lambda_default_modules.salam" \
    --backend=c --output="$work/prog" --log-level=error || exit 1
./prog
