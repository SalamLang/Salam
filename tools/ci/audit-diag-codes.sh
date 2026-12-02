#!/bin/sh
set -eu

root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"

max=-1
list=1
for arg in "$@"; do
    case "$arg" in
    --max=*) max=${arg#--max=} ;;
    --count) list=0 ;;
    -h | --help)
        echo "usage: audit-diag-codes.sh [--count] [--max=N]"
        echo "Lists parser, lexer and semantic diagnostics that carry no E code."
        echo "With --max=N the exit status is 1 when more than N are found."
        exit 0
        ;;
    esac
done

found=$(
    {
        grep -n 'p_error(p\|p_error_at(p\|p_error_verbatim(p' compiler/parser/*.salam | grep -v 'func p_error'
        grep -n 'lg.LogAt(\|lg.LogAtHelp(\|lg.LogSpanHelp(\|error_at(L\|esc_error(L' compiler/lexer/*.salam | grep -v 'func error_at\|func esc_error'
        grep -nE '\b(serr|serr_help|swarn|swarn_help|swarn_soft)\(s, 0,' compiler/semantic/*.salam
    } | sed -E 's/^([^:]+):([0-9]+):[[:space:]]*/\1:\2: /' | sort -t: -k1,1 -k2,2n
)

count=0
if [ -n "$found" ]; then
    count=$(printf '%s\n' "$found" | wc -l | tr -d ' ')
fi

coded=$(grep -c 'p_error_coded(p, [0-9]' compiler/parser/*.salam | awk -F: '{s += $2} END {print s + 0}')

if [ "$list" -eq 1 ] && [ -n "$found" ]; then
    printf '%s\n' "$found"
fi
echo "diagnostics sites without a code: $count (parser sites with a code: $coded)"

if [ "$max" -ge 0 ] && [ "$count" -gt "$max" ]; then
    echo "more than $max diagnostics without a code" >&2
    exit 1
fi
