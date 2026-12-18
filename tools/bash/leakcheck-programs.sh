#!/bin/sh

set -u

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
BIN="${1:-}"
BUDGET="${2:-$ROOT/tools/program-leak-budget.txt}"

[ -n "$BIN" ] || {
    echo "usage: $0 <salam> [budget-file]" >&2
    exit 2
}
case "$BIN" in /* | [A-Za-z]:*) ;; *) BIN="$(pwd)/$BIN" ;; esac
[ -x "$BIN" ] || {
    echo "leakcheck-programs: '$BIN' is not executable" >&2
    exit 2
}
[ -f "$BUDGET" ] || {
    echo "leakcheck-programs: no budget file at '$BUDGET'" >&2
    exit 2
}

: "${SALAM_STD:=$ROOT/std}"
export SALAM_STD
if [ -z "${SALAM_CC:-}" ]; then
    for c in gcc clang cc; do
        command -v "$c" >/dev/null 2>&1 && {
            SALAM_CC=$c
            break
        }
    done
fi
[ -n "${SALAM_CC:-}" ] || {
    echo "leakcheck-programs: no C compiler on this host" >&2
    exit 2
}

W=${TMPDIR:-/tmp}/salam-program-leak.$$
rm -rf "$W"
mkdir -p "$W"
[ "${KEEP:-0}" = "1" ] || trap 'rm -rf "$W"' EXIT INT TERM

LEAK_ASAN_OPTIONS='detect_leaks=1:exitcode=0:max_leaks=1:print_suppressions=0'

budget_for() {
    awk -v k="$1" '$1 == k { print $2; found = 1 } END { if (!found) print "" }' "$BUDGET"
}

OVER=0
UNDER=0
MISSING=0
BROKE=0

run_case() {
    name=$1
    base="$ROOT/tests/en/stdlib/$name"
    uiflag=""
    script=""
    case "$name" in
        ui/*)
            base="$ROOT/tests/en/ui/${name#ui/}"
            uiflag="--ui=native"
            script="$base.script"
            ;;
    esac
    src="$base.salam"
    if [ ! -f "$src" ]; then
        printf '  %-24s missing source %s\n' "$name" "$src"
        BROKE=$((BROKE + 1))
        return
    fi
    d="$W/$name"
    mkdir -p "$d/tests"
    ln -s "$ROOT/tests/fixtures" "$d/tests/fixtures"
    if ! (cd "$d" && "$BIN" build "$src" ${uiflag:+"$uiflag"} --output="$d/prog" --asan \
        --cc="$SALAM_CC" --log-level=error >"$d/build.log" 2>&1); then
        printf '  %-24s BUILD FAILED (see %s)\n' "$name" "$d/build.log"
        BROKE=$((BROKE + 1))
        return
    fi
    (
        cd "$d" || exit 1
        if [ -n "$script" ]; then
            export SALAM_WINDOW_BACKEND=headless SALAM_UI_SCRIPT="$script"
        fi
        ASAN_OPTIONS="$LEAK_ASAN_OPTIONS" "$d/prog" \
            >"$d/run.out" 2>"$d/run.err"
    )
    if grep -q 'ERROR: AddressSanitizer' "$d/run.err"; then
        printf '  %-24s MEMORY ERROR (see %s)\n' "$name" "$d/run.err"
        BROKE=$((BROKE + 1))
        return
    fi
    exp="$base.out"
    if ! grep -q '0 failed' "$d/run.out" 2>/dev/null && ! { [ -f "$exp" ] && cmp -s "$exp" "$d/run.out"; }; then
        printf '  %-24s TEST FAILED (see %s)\n' "$name" "$d/run.out"
        BROKE=$((BROKE + 1))
        return
    fi
    got=$(sed -n 's/.*AddressSanitizer: \([0-9]*\) byte(s) leaked in \([0-9]*\) allocation.*/\1 \2/p' \
        "$d/run.err" | sed 1q)
    if [ -z "$got" ]; then
        bytes=0
        allocs=0
    else
        bytes=${got% *}
        allocs=${got#* }
    fi
    want=$(budget_for "$name")
    if [ -z "$want" ]; then
        printf '  %-24s %9s B  %6s allocs   (no budget line - add one)\n' \
            "$name" "$bytes" "$allocs"
        MISSING=$((MISSING + 1))
        return
    fi
    if [ "$allocs" -gt "$want" ]; then
        printf '  %-24s %9s B  %6s allocs   OVER budget %s\n' \
            "$name" "$bytes" "$allocs" "$want"
        OVER=$((OVER + 1))
    elif [ "$allocs" -lt "$want" ]; then
        printf '  %-24s %9s B  %6s allocs   under budget %s - lower it\n' \
            "$name" "$bytes" "$allocs" "$want"
        UNDER=$((UNDER + 1))
    else
        printf '  %-24s %9s B  %6s allocs   at budget %s\n' \
            "$name" "$bytes" "$allocs" "$want"
    fi
}

echo "salam  : $BIN"
echo "budget : $BUDGET"
echo "stdlib : $SALAM_STD"
echo "cc     : $SALAM_CC"
echo
echo "leaked allocations per program:"

CASES=$(awk '$1 !~ /^#/ && NF == 2 { print $1 }' "$BUDGET")
if [ -n "${LEAK_ONLY:-}" ]; then
    CASES=$(printf '%s\n' "$CASES" | grep -E "$LEAK_ONLY")
fi
for c in $CASES; do
    run_case "$c"
done

echo
if [ "$BROKE" -gt 0 ]; then
    echo "leakcheck-programs: $BROKE case(s) did not build or did not pass" >&2
    exit 1
fi
if [ "$MISSING" -gt 0 ]; then
    echo "leakcheck-programs: $MISSING case(s) have no budget line" >&2
    exit 1
fi
if [ "$OVER" -gt 0 ]; then
    echo "leakcheck-programs: FAILED - $OVER program(s) leak more than the budget." >&2
    echo "  Find the new leak with:" >&2
    echo "    salam build tests/en/stdlib/<case>.salam --output=/tmp/p --asan --cc=gcc" >&2
    echo "    ASAN_OPTIONS=detect_leaks=1:max_leaks=100000:fast_unwind_on_malloc=0 /tmp/p" >&2
    echo "  then group the report by its deepest _Salam_* frame." >&2
    exit 1
fi
if [ "$UNDER" -gt 0 ]; then
    echo "leakcheck-programs: $UNDER case(s) improved - lower those numbers in"
    echo "  $(basename "$BUDGET") in the same change that fixed them."
fi
echo "leakcheck-programs: OK"
