#!/bin/sh
# Tests that building over a program that is still running replaces the file
# with the native backend, and that an output that cannot be written is
# reported as such without a build by another backend.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
lang=${SALAM_TEST_LANG:-en}

work=$(mktemp -d)
trap 'kill "${pid:-0}" 2>/dev/null; rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

if [ "$lang" = fa ]; then
    printf 'تابع ریشه:\n    خط := ورودی "منتظر "\n    سرچاپ خط\nپایان\n' >main.salam
else
    printf 'func main:\n    line := input "waiting "\n    println line\nend\n' >main.salam
fi

echo "== first build"
"$salam" build main.salam --output=app --no-color --lang="$lang" >log1 2>&1
echo "built: $([ -x app ] && echo yes || echo no)"

echo "== build over a running program"
mkfifo fifo
./app <fifo >run.out 2>&1 &
pid=$!
exec 3>fifo
sleep 1
"$salam" build main.salam --output=app --no-color --lang="$lang" >log2 2>&1
echo "rc: $?"
if grep -q 'trying the other backends' log2; then
    echo "other backend tried"
else
    echo "no other backend"
fi
echo "ok" >&3
exec 3>&-
wait "$pid"
echo "old program: $(cat run.out)"
printf 'second\n' | ./app >run2.out 2>&1
echo "new program: $(cat run2.out)"
