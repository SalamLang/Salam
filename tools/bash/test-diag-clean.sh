#!/bin/sh
# Tests that diagnostics do not show compiler made names, are not repeated,
# and only suggest an include for a file that can be part of the program.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
lang=${SALAM_TEST_LANG:-en}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

cat >dup.salam <<'SRC'
func Show<T>(a: T): T:
    ret a + undefined_name
end

func main:
    println Show(1)
    println Show(2)
    println Show("x")
end
SRC

cat >thr.salam <<'SRC'
func apply(f: func (int) int throw, x: int): int:
    ret try f(x)
end

func main:
    println apply((x: int): ret x end, 1)
end
SRC

cat >ret.salam <<'SRC'
func f(): int throw:
    ret 1
end

func g(): str throw:
    x := try f()
    ret x
end

func main:
    try:
        println g()
    catch e:
        println e.ToStr()
    end
end
SRC

cat >big.salam <<'SRC'
func main:
    big := 9223372036854775807 as i64
    println big + (big * 2)
end
SRC

cat >helper_prog.salam <<'SRC'
func helper(): int:
    ret 1
end

func main:
    println helper()
end
SRC

cat >shared_lib.salam <<'SRC'
func shared(): int:
    ret 2
end
SRC

cat >use.salam <<'SRC'
func main:
    println helper()
    println shared()
end
SRC

if [ "$lang" = fa ]; then
    for p in dup ret big use helper_prog shared_lib; do
        "$salam" translate fa "$p.salam" --rewrite >/dev/null 2>&1
    done
fi

show() {
    echo "== $*"
    "$salam" "$@" >out.txt 2>&1
    rc=$?
    grep -E '^(error|warning|خطا|هشدار)|help:|= |declares|اعلام' out.txt | sed -e 's/^\[[0-9: -]*\]//' | grep -v 'fix:'
    echo "exit $rc"
}

show check dup.salam --no-color --lang="$lang"
if [ "$lang" = en ]; then
    show check thr.salam --no-color --lang="$lang"
fi
show check ret.salam --no-color --lang="$lang"
show check big.salam --no-color --lang="$lang"
show check use.salam --no-color --lang="$lang"
