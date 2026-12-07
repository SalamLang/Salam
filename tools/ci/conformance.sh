#!/bin/sh

set -u

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
DIR="$ROOT/tests/conformance"
KNOWN="$DIR/known-differences.txt"
SALAM_BIN="${SALAM:-salam}"
BACKENDS="native c llvm vm tree js"
UPDATE=""
STRICT=0
TIMEOUT="${CONFORMANCE_TIMEOUT:-120}"

usage() {
    cat >&2 <<'USAGE'
usage: conformance.sh [--salam BIN] [--backends "native c vm"] [--update BACKEND] [--strict] [programs...]

Runs every program in tests/conformance (or the ones named) on each backend
that this machine can use and compares the output with the lines of the
`// EXPECT: text` comments at the top of the program, one comment per output
line, in order.

Backends: native c llvm vm tree js. A backend that is not available here
(no llvm in this compiler, no node for js) is reported as SKIP.

A divergence listed in tests/conformance/known-differences.txt (one
`program backend reason` per line) is reported as KNOWN and does not fail the
run; with --strict a known difference that now passes fails the run, so the
list cannot go stale.

--update BACKEND rewrites the EXPECT comments of the programs from the output
of that backend. Read the diff before committing it.

The exit status is 1 when any program diverges outside the known list.
USAGE
    exit 2
}

while [ $# -gt 0 ]; do
    case "$1" in
        --salam) SALAM_BIN="$2"; shift 2 ;;
        --backends) BACKENDS="$2"; shift 2 ;;
        --update) UPDATE="$2"; shift 2 ;;
        --strict) STRICT=1; shift ;;
        -h | --help) usage ;;
        --) shift; break ;;
        -*) usage ;;
        *) break ;;
    esac
done

case "$SALAM_BIN" in
    */*) case "$SALAM_BIN" in /*) ;; *) SALAM_BIN="$(pwd)/$SALAM_BIN" ;; esac ;;
    *) SALAM_BIN=$(command -v "$SALAM_BIN" 2>/dev/null || echo "$SALAM_BIN") ;;
esac
[ -x "$SALAM_BIN" ] || {
    echo "conformance: '$SALAM_BIN' is not executable" >&2
    exit 2
}

if [ $# -gt 0 ]; then
    PROGRAMS=""
    for p in "$@"; do
        case "$p" in *.salam) ;; *) p="$p.salam" ;; esac
        case "$p" in /*) ;; *) [ -f "$p" ] || p="$DIR/$p" ;; esac
        [ -f "$p" ] || {
            echo "conformance: no program '$p'" >&2
            exit 2
        }
        PROGRAMS="$PROGRAMS $p"
    done
else
    PROGRAMS=$(ls "$DIR"/*.salam)
fi

W=${TMPDIR:-/tmp}/salam-conformance.$$
mkdir -p "$W"
trap 'rm -rf "$W"' EXIT INT TERM

run_one() {
    backend=$1
    src=$2
    out=$3
    case "$backend" in
        js)
            "$SALAM_BIN" build "$src" --platform=js --output="$W/prog.js" --log-level=error >/dev/null 2>"$W/err" || return 1
            timeout "$TIMEOUT" node "$W/prog.js" >"$out" 2>>"$W/err"
            ;;
        *)
            timeout "$TIMEOUT" "$SALAM_BIN" run "$src" --backend="$backend" --log-level=error >"$out" 2>"$W/err"
            ;;
    esac
}

probe() {
    backend=$1
    printf 'func main:\n    println "ok"\nend\n' >"$W/probe.salam"
    case "$backend" in js) command -v node >/dev/null 2>&1 || return 1 ;; esac
    run_one "$backend" "$W/probe.salam" "$W/probe.out" && [ "$(cat "$W/probe.out")" = ok ]
}

expected_of() {
    sed -n 's|^// EXPECT:[ ]\{0,1\}||p' "$1"
}

is_known() {
    [ -f "$KNOWN" ] || return 1
    awk -v p="$1" -v b="$2" '$1 == p && $2 == b { found = 1 } END { exit !found }' "$KNOWN"
}

if [ -n "$UPDATE" ]; then
    probe "$UPDATE" || {
        echo "conformance: backend '$UPDATE' is not available here" >&2
        exit 2
    }
    for src in $PROGRAMS; do
        run_one "$UPDATE" "$src" "$W/got" || {
            echo "conformance: $(basename "$src") failed on $UPDATE" >&2
            cat "$W/err" >&2
            exit 1
        }
        grep -v '^// EXPECT:' "$src" >"$W/body"
        {
            sed 's|^\(.*\)$|// EXPECT: \1|; s|^// EXPECT: $|// EXPECT:|' "$W/got"
            cat "$W/body"
        } >"$W/new"
        cp "$W/new" "$src"
        echo "updated $(basename "$src")"
    done
    exit 0
fi

pass=0
fail=0
known=0
stale=0
skipped=""
for backend in $BACKENDS; do
    if ! probe "$backend"; then
        echo "SKIP $backend (not available here)"
        skipped="$skipped $backend"
        continue
    fi
    for src in $PROGRAMS; do
        name=$(basename "$src" .salam)
        expected_of "$src" >"$W/want"
        if [ ! -s "$W/want" ]; then
            echo "FAIL $name: no // EXPECT: lines"
            fail=$((fail + 1))
            continue
        fi
        if run_one "$backend" "$src" "$W/got"; then
            if cmp -s "$W/want" "$W/got"; then
                ok=1
            else
                ok=0
            fi
        else
            ok=0
        fi
        if [ "$ok" = 1 ]; then
            if is_known "$name" "$backend"; then
                echo "STALE $name on $backend: listed as known but now passes"
                stale=$((stale + 1))
            else
                pass=$((pass + 1))
            fi
        elif is_known "$name" "$backend"; then
            echo "KNOWN $name on $backend"
            known=$((known + 1))
        else
            echo "FAIL $name on $backend"
            diff "$W/want" "$W/got" | head -10
            head -5 "$W/err" | cut -c1-200
            fail=$((fail + 1))
        fi
    done
done

echo "conformance: $pass passed, $known known differences, $stale stale, $fail failed"
[ "$fail" -eq 0 ] || exit 1
[ "$STRICT" -eq 0 ] || [ "$stale" -eq 0 ] || exit 1
exit 0
