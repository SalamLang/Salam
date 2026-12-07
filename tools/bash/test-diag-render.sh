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

printf 'func main:\n    println "a" + oops_name\nend\n' >plain.salam
printf 'func main:\n\tprintln "\330\263\331\204\330\247\331\205" + ab\342\200\214cd + zz\nend\n' >fa.salam
printf 'func main:\n    println "\344\275\240\345\245\275" + oops\nend\n' >wide.salam

show() {
    echo "== $*"
    "$salam" "$@" $lf >out.txt 2>&1
    rc=$?
    if grep -q "$(printf '\033')" out.txt; then
        echo "(color escapes present)"
    fi
    sed -e 's/\x1b\[[0-9;]*m//g' out.txt | grep -vE '^[ ]*[0-9]* *(\||│) *$|^[ ]*│ *$'
    echo "exit $rc"
}

showenv() {
    var=$1
    shift
    echo "== $var $*"
    env "$var" "$salam" "$@" $lf >out.txt 2>&1
    rc=$?
    if grep -q "$(printf '\033')" out.txt; then
        echo "(color escapes present)"
    else
        echo "(no color escapes)"
    fi
    sed -e 's/\x1b\[[0-9;]*m//g' out.txt | grep -vE '^[ ]*[0-9]* *(\||│) *$|^[ ]*│ *$' | head -3
    echo "exit $rc"
}

show check plain.salam --no-color
showenv SALAM_DIAG_STYLE=unicode check plain.salam --no-color
showenv SALAM_DIAG_STYLE=plain check plain.salam --no-color
showenv SALAM_DIAG_STYLE=ascii check plain.salam --no-color
show check plain.salam --no-color --error-charset=unicode
show check plain.salam --no-color --error-charset=plain
show check plain.salam --no-color --error-charset=bogus
showenv CLICOLOR_FORCE=1 check plain.salam
showenv NO_COLOR=1 check plain.salam
showenv CLICOLOR=0 check plain.salam
showenv TERM=dumb check plain.salam
env NO_COLOR=1 "$salam" check plain.salam --color >out.txt 2>&1
grep -q "$(printf '\033')" out.txt && echo "== NO_COLOR with --color: color escapes present"
env NO_COLOR=1 CLICOLOR_FORCE=1 "$salam" check plain.salam >out.txt 2>&1
grep -q "$(printf '\033')" out.txt || echo "== NO_COLOR beats CLICOLOR_FORCE: no color escapes"
show check plain.salam --no-color --error-style=gcc --error-charset=unicode
show check plain.salam --no-color --error-format=json --error-charset=unicode
show check wide.salam --no-color --error-charset=unicode
show check fa.salam --no-color --error-charset=unicode
show check fa.salam --no-color --error-charset=ascii
show check fa.salam --no-color --error-charset=unicode --error-lang=fa
show check fa.salam --no-color --error-charset=plain --error-lang=fa
