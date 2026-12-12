#!/bin/sh
# Builds every benchmark in benchmark/programs with --backend=native for a
# target twice, once with the vectorizers and once without (SALAM_NG_OFF),
# into <dir> as <name>.on and <name>.off, for tools/bash/native-bench-run.sh
# to run on a machine of that target. With NATIVE_BENCH_CLANG=1 it also
# builds <name>.clang with --backend=llvm -O3 where clang can, so the run
# compares the native backend with clang on the same hardware. An empty
# program, 00_empty, is built the same way to show what starting a process
# costs there. A failed build fails the script, unless NATIVE_BENCH_KEEP_GOING=1:
# then it is listed in <dir>/build-failures.txt for the run to report.
#
# Usage: tools/bash/native-bench-stage.sh <salam> <triple> <dir>

set -u
SALAM=$1
case "$SALAM" in /*) ;; */*) SALAM="$(pwd)/$SALAM" ;; esac
TRIPLE=$2
mkdir -p "$3"
DIR=$(cd "$3" && pwd)
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
fail=0
n=0
rm -f "$DIR/build-failures.txt"
mkdir -p "$DIR/00_empty"
printf 'func main:\n    ret 0\nend\n' >"$DIR/00_empty/prog.salam"
if [ "${NATIVE_BENCH_CLANG:-}" = 1 ]; then
    for cc in clang-22 clang; do
        if command -v "$cc" >/dev/null 2>&1; then
            echo "clang builds use: $("$cc" --version | head -1)"
            break
        fi
    done
fi
for p in "$ROOT"/benchmark/programs/[0-9][0-9]_*/prog.salam "$DIR/00_empty/prog.salam"; do
    b=$(basename "$(dirname "$p")")
    for mode in on off; do
        off=
        [ "$mode" = off ] && off=lvec,slp,rvec
        if ! (cd "$DIR" && SALAM_NG_OFF=$off "$SALAM" build "$p" --backend=native --release --target="$TRIPLE" \
            --output="$b.$mode" --log-level=error >"$b.$mode.log" 2>&1); then
            echo "FAIL $b ($mode): build failed"
            echo "$b ($mode)" >>"$DIR/build-failures.txt"
            sed -n 1,5p "$DIR/$b.$mode.log"
            fail=$((fail + 1))
        fi
    done
    if [ "${NATIVE_BENCH_CLANG:-}" = 1 ] &&
        ! (cd "$DIR" && "$SALAM" build "$p" --backend=llvm -O3 --release --target="$TRIPLE" \
            --output="$b.clang" --log-level=error >"$b.clang.log" 2>&1); then
        echo "note: $b: no clang build"
        sed -n 1,5p "$DIR/$b.clang.log"
        rm -f "$DIR/$b.clang" "$DIR/$b.clang.exe"
    fi
    n=$((n + 1))
done
echo "native bench stage ($TRIPLE): $n programs, $fail builds failed"
[ "$fail" -eq 0 ] || [ "${NATIVE_BENCH_KEEP_GOING:-}" = 1 ]
