#!/bin/sh
# One function with tens of thousands of locals that share a name must be
# checked in linear time: the leak checks used to count the same name by
# scanning every declaration for each declaration.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
lang=${SALAM_TEST_LANG:-en}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"

case "$lang" in
fa)
    head='تابع ریشه:'
    line='    مقدار := )'
    tail='پایان'
    ;;
*)
    head='func main:'
    line='    x := )'
    tail='end'
    ;;
esac

{
    echo "$head"
    awk -v n=80000 -v l="$line" 'BEGIN { for (i = 0; i < n; i++) print l }'
    echo "$tail"
} >"$work/many.salam"

limit=20
if command -v timeout >/dev/null 2>&1; then
    timeout "$limit" "$salam" check "$work/many.salam" --lang="$lang" --no-color >"$work/out.log" 2>&1
    rc=$?
else
    "$salam" check "$work/many.salam" --lang="$lang" --no-color >"$work/out.log" 2>&1
    rc=$?
fi

if [ "$rc" -eq 124 ]; then
    echo "80000 locals: too slow"
elif [ "$rc" -eq 1 ] && [ -s "$work/out.log" ]; then
    echo "80000 locals: checked in time"
else
    echo "80000 locals: unexpected exit $rc"
fi
