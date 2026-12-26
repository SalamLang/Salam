#!/bin/sh
# Tests that a call to a C function no library has stops the build on macOS.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

printf 'extern:\n    func no_such_routine_xyz(x: int): int\nend\n\nfunc main:\n    println no_such_routine_xyz(1)\nend\n' >m.salam

for backend in c native auto; do
    echo "== backend $backend"
    if "$salam" build m.salam --backend=$backend --force -o m --no-color >log 2>&1; then
        echo "built"
    else
        grep -o 'no_such_routine_xyz' log | head -1
    fi
done
