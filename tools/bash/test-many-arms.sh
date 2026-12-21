#!/bin/sh
# One switch with thousands of arms that run on must be reported in
# time: the fallthrough quick fix used to read the whole file again per arm.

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
    head='تابع ف(ایکس: صحیح):'
    sw='    ترابرد ایکس:'
    arm=': سرچاپ ایکس پایان'
    tail='پایان'
    main='تابع ریشه:'
    ;;
*)
    head='func f(x: int):'
    sw='    switch x:'
    arm=': println x end'
    tail='end'
    main='func main:'
    ;;
esac

{
    echo "$head"
    echo "$sw"
    awk -v n=10000 -v a="$arm" 'BEGIN {
        pad = "//"; for (j = 0; j < 240; j++) pad = pad " padding"
        for (i = 0; i < n; i++) print "        " i a " " pad
    }'
    echo "    $tail"
    echo "$tail"
    echo "$main"
    echo "    $([ "$lang" = fa ] && echo 'ف' || echo 'f')(1)"
    echo "$tail"
} >"$work/arms.salam"

limit=20
if command -v timeout >/dev/null 2>&1; then
    timeout "$limit" "$salam" check "$work/arms.salam" --lang="$lang" --no-color >"$work/out.log" 2>&1
    rc=$?
else
    "$salam" check "$work/arms.salam" --lang="$lang" --no-color >"$work/out.log" 2>&1
    rc=$?
fi

if [ "$rc" -eq 124 ]; then
    echo "10000 arms: too slow"
elif [ "$rc" -eq 1 ] && grep -qE 'E339|۳۳۹' "$work/out.log"; then
    echo "10000 arms: reported in time"
else
    echo "10000 arms: unexpected exit $rc"
fi
