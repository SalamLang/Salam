#!/bin/sh
# Tests the split help: a short command list, one command with its options,
# and the old full text behind 'help all'.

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
    head -n "$LIMIT" out.txt
    if [ "$COUNT" = 1 ]; then
        echo "lines $(wc -l <out.txt | tr -d ' ')"
    fi
    echo "exit $rc"
}

COUNT=1
LIMIT=60
show --help --lang="$lang"
COUNT=0
LIMIT=3
show help --lang="$lang"
LIMIT=3
show help build --lang="$lang"
LIMIT=3
show help serve --lang="$lang"
LIMIT=4
show help fmt --lang="$lang"
LIMIT=3
show help nosuch --lang="$lang"
LIMIT=4
show help all --lang="$lang"
if "$salam" help all 2>&1 | grep -q 'Build options:'; then echo "help all keeps the option sections"; fi
if "$salam" help all 2>&1 | grep -q 'Inspect options:'; then echo "help all keeps the last section"; fi
