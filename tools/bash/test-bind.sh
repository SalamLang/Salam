#!/bin/sh
set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cp "$root/tests/en/bind/sample.h" "$root/tests/en/bind/libc.h" "$work/"
cd "$work" || exit 1

echo "== bind sample.h"
"$salam" bind sample.h 2>&1
echo "exit $?"
echo "== bind sample.h --link=sample --output=out.salam"
"$salam" bind sample.h --link=sample --output=out.salam 2>&1
echo "exit $?"
head -3 out.salam
echo "== bind sample.h --error-lang=fa"
{ "$salam" bind sample.h --error-lang=fa >/dev/null; } 2>&1
echo "== bind"
"$salam" bind 2>&1
echo "exit $?"
echo "== bind missing.h"
"$salam" bind missing.h 2>&1
echo "exit $?"

"$salam" bind libc.h --output=libc.salam >/dev/null 2>&1
cat libc.salam >prog.salam
cat >>prog.salam <<'EOT'

func main:
    println sqrt(81.0)
    r := div(17, 5)
    println r.quot, r.rem
    println strlen("salam")
    println abs(-4)
end
EOT
echo "== generated declarations run"
"$salam" run prog.salam 2>&1
echo "exit $?"
