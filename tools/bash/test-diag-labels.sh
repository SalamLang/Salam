#!/bin/sh
set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
lang=${SALAM_TEST_LANG:-en}
lf=
[ "$lang" = fa ] && lf=--error-lang=fa

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

unset NO_COLOR CLICOLOR CLICOLOR_FORCE SALAM_DIAG_STYLE
export TERM=xterm LANG=C.UTF-8

cat >calls.salam <<'SRC'
func add(a: int, b: int): int:
    ret a + b
end

func main:
    x := add(1)
    y := nothing(2)
    z := json.Get("a")
    n := 5
    n = "a"
    println x, y, z, n
end
SRC
printf 'func main:\n    println 1\n' >noend.salam
printf 'enum Day: Mon, Tue, Wed end\n\nfunc main:\n    d := Day.Mon\n    match d:\n        Day.Mon: println 1 end\n        Day.Tue: println 2 end\n    end\nend\n' >match.salam
printf 'func main:\n    u := 1\n    mut m := 2\n    println m\nend\n' >unused.salam
printf 'func main:\n    mut m := 2\n    println "\330\263\331\204\330\247\331\205", "\344\275\240\345\245\275", zz\nend\n' >wide.salam

show() {
    echo "== $*"
    "$salam" "$@" --no-color $lf >out.txt 2>&1
    rc=$?
    grep -vE '^ +(\||│) *$' out.txt
    echo "exit $rc"
}

for cs in unicode ascii; do
    for f in calls noend match unused wide; do
        show check $f.salam --error-charset=$cs
    done
done
show check calls.salam --error-charset=plain
show check calls.salam --error-charset=unicode --error-format=json
