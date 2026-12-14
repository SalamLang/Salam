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
# Both builds use the same C library. On the Linux targets Salam's own C library
# covers it is asked for by name, so that a build which cannot link it fails
# instead of falling back to the system's and timing two libraries against each
# other. macOS and Windows builds of both backends use the system library.
#
# On AArch64 Linux clang turns on outline atomics once a cross gcc is
# installed. Those are helpers in libgcc that Salam's C library does not have,
# so the clang builds there turn them off.
#
# The clang builds of x86 targets are given a CPU, because the default of the
# clang at hand is not always what the native backend targets: clang 18 for
# x86_64-apple-macos takes core2, which divides 64-bit numbers the slow way,
# and Ubuntu's clang for i686 takes a CPU without SSE2, so it computes f64 on
# the x87 stack. Ubuntu's clang also links i686 musl programs dynamically, and
# the hosts have no musl loader, so those builds are linked statically.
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
libc=
case "$TRIPLE" in
x86_64-*linux* | aarch64-*linux* | riscv64-*linux*)
    case "$TRIPLE" in
    *android*) ;;
    *)
        libc=--libc=salam
        echo "both builds use Salam's C library"
        ;;
    esac
    ;;
esac
cpu=
ccpath=$PATH
if [ "${NATIVE_BENCH_CLANG:-}" = 1 ]; then
    for cc in clang-22 clang; do
        if real=$(command -v "$cc"); then
            echo "clang builds use: $("$real" --version | head -1)"
            break
        fi
    done
    ccflag=
    case "$TRIPLE" in
    x86_64-*)
        cpu=--cpu=x86-64
        echo "clang builds are for -march=x86-64"
        ;;
    i[3-6]86-*) ccflag="-march=pentium4 -static" ;;
    aarch64-*linux*) ccflag=-mno-outline-atomics ;;
    esac
    if [ -n "$ccflag" ]; then
        mkdir -p "$DIR/cc"
        printf '#!/bin/sh\nexec "%s" "$@" %s\n' "$real" "$ccflag" >"$DIR/cc/clang-22"
        chmod +x "$DIR/cc/clang-22"
        ccpath=$DIR/cc:$PATH
        echo "clang builds get $ccflag"
    fi
fi
for p in "$ROOT"/benchmark/programs/[0-9][0-9]_*/prog.salam "$DIR/00_empty/prog.salam"; do
    b=$(basename "$(dirname "$p")")
    for mode in on off; do
        off=
        [ "$mode" = off ] && off=lvec,slp,rvec
        if ! (cd "$DIR" && SALAM_NG_OFF=$off "$SALAM" build "$p" --backend=native --release --target="$TRIPLE" \
            ${libc:+"$libc"} --output="$b.$mode" --log-level=error >"$b.$mode.log" 2>&1); then
            echo "FAIL $b ($mode): build failed"
            echo "$b ($mode)" >>"$DIR/build-failures.txt"
            sed -n 1,5p "$DIR/$b.$mode.log"
            fail=$((fail + 1))
        fi
    done
    if [ "${NATIVE_BENCH_CLANG:-}" = 1 ] &&
        ! (cd "$DIR" && PATH=$ccpath "$SALAM" build "$p" --backend=llvm -O3 --release --target="$TRIPLE" \
            ${cpu:+"$cpu"} ${libc:+"$libc"} --output="$b.clang" --log-level=error >"$b.clang.log" 2>&1); then
        echo "note: $b: no clang build"
        sed -n 1,5p "$DIR/$b.clang.log"
        rm -f "$DIR/$b.clang" "$DIR/$b.clang.exe"
    fi
    n=$((n + 1))
done
rm -rf "$DIR/cc"
echo "native bench stage ($TRIPLE): $n programs, $fail builds failed"
[ "$fail" -eq 0 ] || [ "${NATIVE_BENCH_KEEP_GOING:-}" = 1 ]
