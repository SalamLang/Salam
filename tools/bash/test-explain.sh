#!/bin/sh
# Tests 'salam explain', the diagnostic codes of parse errors, and that
# warnings do not fail 'salam check'.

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

show() {
    echo "== $*"
    "$salam" "$@" >out.txt 2>&1
    rc=$?
    grep -vE '^ *[0-9]* *\|? *$' out.txt | sed -e 's/^\[[0-9: -]*\]//'
    echo "exit $rc"
}

show explain E013 --lang="$lang"
show explain 59 --lang="$lang"
show explain w154 --lang="$lang"
show explain E999 --lang="$lang"
show explain --lang="$lang"
show explain --list

printf 'func main:\n    x := (1 +\n    println x\nend\n' >p1.salam
printf 'func main:\n    if 1 < 2\n        println 1\n    end\nend\n' >p2.salam
printf 'func main:\n    println "abc\nend\n' >p3.salam
printf 'func main:\n    println 1\n' >p4.salam
printf 'func main:\n    x := 300 as u8\n    println x\nend\n' >w.salam

show check p1.salam --no-color --lang="$lang"
show check p2.salam --no-color --lang="$lang"
show check p3.salam --no-color --lang="$lang"
show check p4.salam --no-color --lang="$lang"
show check w.salam --no-color --lang="$lang"
show run w.salam --no-color --lang="$lang"
