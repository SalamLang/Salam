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

ALL=0
if [ "$#" -eq 0 ]; then
    ALL=1
    set -- tests/en/db tests/fa/db tests/en/editor-selected tests/fa/editor-selected
    for l in en fa; do
        for s in general exec features basics types match switch data interop apps stdlib; do
            set -- "$@" "tests/$l/$s"
        done
    done
fi

cd "$ROOT" || exit 2
LIST=${TMPDIR:-/tmp}/salam-check-tests.$$
trap 'rm -f "$LIST" "$LIST.bad"' EXIT INT TERM
: >"$LIST"
for d in "$@"; do
    for f in "$d"/*.salam; do
        [ -f "$f" ] || continue
        case "$d" in
        */db | */editor-selected) ;;
        *)
            if [ "$ALL" = 1 ]; then
                case "${f##*/}" in _* | *_linux.salam) continue ;; esac
                p=${f%.salam}
                [ -f "$p.out" ] || [ -f "$p.expect" ] || [ -f "$p.buildonly" ] || continue
            fi
            ;;
        esac
        echo "$f" >>"$LIST"
    done
done
total=$(wc -l <"$LIST" | tr -d ' ')

JOBS=${CHECK_JOBS:-4}
export BIN LIST
xargs -P "$JOBS" -I '{}' sh -c '
    f=$1
    lang=en
    case "$f" in tests/fa/*) lang=fa ;; esac
    flags=$(grep -E "^[[:space:]]*//[[:space:]]*(FLAGS|پرچم):[[:space:]]" "$f" | head -1 | sed -E "s#^[[:space:]]*//[[:space:]]*(FLAGS|پرچم):[[:space:]]*##" | tr -d "\r")
    defs=$(grep -o "DEFINE: [A-Za-z0-9_]*" "$f" | sed "s/DEFINE: /-D/" | tr "\n" " ")
    defs="$defs$(grep -o "CONST: [!-~]*" "$f" | sed "s/CONST: /-d/" | tr "\n" " ")"
    set -f
    # shellcheck disable=SC2086
    if ! "$BIN" check "$f" --no-color --log-level=error --lang="$lang" $flags $defs >/dev/null 2>&1; then
        echo "$f" >>"$LIST.bad"
    fi
' sh '{}' <"$LIST"

if [ -s "$LIST.bad" ]; then
    echo "check-tests-compile: these tests no longer compile:" >&2
    sort "$LIST.bad" >&2
    echo "  see the error with: salam check <file>" >&2
    exit 1
fi
echo "check-tests-compile: $total files compile"
