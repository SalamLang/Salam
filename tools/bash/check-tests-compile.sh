#!/bin/sh

set -u

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
BIN="${1:-}"

[ -n "$BIN" ] || {
    echo "usage: $0 <salam> [dir ...]" >&2
    exit 2
}
shift
case "$BIN" in /* | [A-Za-z]:*) ;; *) BIN="$(pwd)/$BIN" ;; esac
[ -x "$BIN" ] || {
    echo "check-tests-compile: '$BIN' is not executable" >&2
    exit 2
}

: "${SALAM_STD:=$ROOT/std}"
export SALAM_STD

if [ "$#" -eq 0 ]; then
    set -- tests/en/db tests/fa/db tests/en/editor-selected tests/fa/editor-selected
fi

cd "$ROOT" || exit 2
LIST=${TMPDIR:-/tmp}/salam-check-tests.$$
trap 'rm -f "$LIST" "$LIST.bad"' EXIT INT TERM
: >"$LIST"
for d in "$@"; do
    for f in "$d"/*.salam; do
        [ -f "$f" ] && echo "$f" >>"$LIST"
    done
done
total=$(wc -l <"$LIST" | tr -d ' ')

JOBS=${CHECK_JOBS:-4}
export BIN LIST
xargs -P "$JOBS" -I '{}' sh -c '
    if ! "$BIN" check "$1" --no-color --log-level=error >/dev/null 2>&1; then
        echo "$1" >>"$LIST.bad"
    fi
' sh '{}' <"$LIST"

if [ -s "$LIST.bad" ]; then
    echo "check-tests-compile: these tests no longer compile:" >&2
    sort "$LIST.bad" >&2
    echo "  see the error with: salam check <file>" >&2
    exit 1
fi
echo "check-tests-compile: $total files compile"
