#!/bin/sh

set -u

ROOT=$(cd "$(dirname "$0")/../.." && pwd)

if [ "${1:-}" = "--one" ]; then
    BIN=$2
    W=$3
    CC=$4
    mode=$5
    name=$6
    src="$ROOT/tests/en/$name.salam"
    d="$W/$(echo "$name" | tr '/' '_')"
    mkdir -p "$d"
    if ! (cd "$d" && "$BIN" build "$src" --output="$d/prog" --asan --cc="$CC" --log-level=error >"$d/build.log" 2>&1); then
        echo "FAIL  $name: build failed"
        head -5 "$d/build.log"
        exit 0
    fi
    if [ "$mode" = clean ]; then
        leaks=1
    else
        leaks=0
    fi
    (
        cd "$d" || exit 1
        ASAN_OPTIONS="detect_leaks=$leaks:abort_on_error=0:symbolize=1:log_path=$d/asan" \
            LSAN_OPTIONS="suppressions=$ROOT/tools/lsan.supp:print_suppressions=0" \
            timeout 120 "$d/prog" >"$d/run.out" 2>&1 </dev/null
    )
    cat "$d"/asan.* >"$d/run.err" 2>/dev/null
    if grep -q 'Sanitizer' "$d/run.err"; then
        kind=$(grep -o 'ERROR: [A-Za-z]*Sanitizer: [a-zA-Z-]*' "$d/run.err" | sed 1q)
        echo "FAIL  $name: $kind"
        grep -m1 -A6 'ERROR: [A-Za-z]*Sanitizer' "$d/run.err" | cut -c1-160
        exit 0
    fi
    if [ -f "$ROOT/tests/en/$name.out" ] && ! cmp -s "$ROOT/tests/en/$name.out" "$d/run.out"; then
        echo "FAIL  $name: output differs from $name.out"
        exit 0
    fi
    echo "ok    $name ($mode)"
    exit 0
fi

BIN="${SALAM:-salam}"
JOBS=3
CC=""
ONLY=""
while [ $# -gt 0 ]; do
    case "$1" in
        --salam) BIN="$2"; shift 2 ;;
        --jobs) JOBS="$2"; shift 2 ;;
        --cc) CC="$2"; shift 2 ;;
        --only) ONLY="$2"; shift 2 ;;
        *)
            cat >&2 <<'USAGE'
usage: sanitize.sh [--salam BIN] [--jobs N] [--cc CC] [--only clean|leaky]

Builds each program listed in tools/ci/sanitize-clean.txt and
tools/ci/sanitize-leaky.txt (paths under tests/en, without .salam) with
`salam build --asan` and runs it.

clean   AddressSanitizer and LeakSanitizer: any report fails, and so does an
        output (stdout and stderr together) that differs from the program's
        .out file. These programs are leak free today and must stay so.
leaky   AddressSanitizer only (detect_leaks=0): memory errors and wrong
        output fail, leaks do not. These programs leak today; when one is
        fixed, move it to the clean list.

tools/lsan.supp holds the suppressions, as for the leak gate.
USAGE
            exit 2
            ;;
    esac
done

case "$BIN" in
    */*) case "$BIN" in /*) ;; *) BIN="$(pwd)/$BIN" ;; esac ;;
    *) BIN=$(command -v "$BIN" 2>/dev/null || echo "$BIN") ;;
esac
[ -x "$BIN" ] || {
    echo "sanitize: '$BIN' is not executable" >&2
    exit 2
}
if [ -z "$CC" ]; then
    for c in gcc clang cc; do
        command -v "$c" >/dev/null 2>&1 && {
            CC=$c
            break
        }
    done
fi
[ -n "$CC" ] || {
    echo "sanitize: no C compiler on this host" >&2
    exit 2
}
: "${SALAM_STD:=$ROOT/std}"
export SALAM_STD

W=${TMPDIR:-/tmp}/salam-sanitize.$$
mkdir -p "$W"
[ "${KEEP:-0}" = 1 ] || trap 'rm -rf "$W"' EXIT INT TERM

jobs_file="$W/jobs"
: >"$jobs_file"
for mode in clean leaky; do
    [ -z "$ONLY" ] || [ "$ONLY" = "$mode" ] || continue
    while IFS= read -r name; do
        [ -n "$name" ] && printf '%s\n%s\n' "$mode" "$name" >>"$jobs_file"
    done <"$ROOT/tools/ci/sanitize-$mode.txt"
done

echo "sanitize: $(($(wc -l <"$jobs_file") / 2)) programs, $CC, $JOBS at a time"
tr '\n' '\0' <"$jobs_file" | xargs -0 -n 2 -P "$JOBS" sh "$0" --one "$BIN" "$W" "$CC" >"$W/report" 2>&1
sort "$W/report"
fails=$(grep -c '^FAIL' "$W/report")
total=$(grep -c -E '^(ok|FAIL)' "$W/report")
echo "sanitize: $total programs, $fails failed"
[ "$fails" -eq 0 ]
