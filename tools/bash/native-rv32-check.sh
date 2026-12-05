#!/bin/sh
# Builds riscv32 (rv32imc, ilp32, no FPU) programs with the native backend and
# runs them in the Unicorn emulator (tools/riscv/run_elf.py).
#
# 1. tests/kernel/main.salam is built natively and with --backend=llvm; the
#    console output of both must be identical.
# 2. A set of tests/en programs is built natively and the console output must
#    equal the .out file next to each test.
#
# Needs clang (for the boot code), python3 with unicorn, and the salam binary.
#
# Usage: tools/bash/native-rv32-check.sh <salam>

set -u
SALAM=$1
case "$SALAM" in /*) ;; */*) SALAM="$(pwd)/$SALAM" ;; esac
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SALAM_STD=${SALAM_STD:-$ROOT/std}
export SALAM_STD
PY=${PYTHON:-python3}
CC=${CC:-clang}
EMU=$ROOT/tools/riscv/run_elf.py
KDIR=$ROOT/tests/kernel/riscv32
MAXI=${MAXI:-400000000}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work" || exit 1
fail=0
bad() {
    echo "FAIL: $*"
    fail=1
}

if ! "$PY" -c "import unicorn" 2>/dev/null; then
    echo "SKIP: python3 with unicorn is needed"
    exit 0
fi

"$CC" --target=riscv32-unknown-none-elf -march=rv32imc -mabi=ilp32 -c "$KDIR/boot.s" -o boot.o || exit 1

build() {
    backend=$1
    src=$2
    out=$3
    "$SALAM" build "$src" \
        --backend="$backend" \
        --target=riscv32-unknown-none \
        --entry=_start \
        --linker-script="$KDIR/linker.ld" \
        --link-object=boot.o \
        --output="$out" \
        --log-level=error
}

run() {
    timeout 120 "$PY" "$EMU" virt "$1" "$MAXI"
}

if build native "$ROOT/tests/kernel/main.salam" kernel.n.elf >kernel.n.log 2>&1; then
    if build llvm "$ROOT/tests/kernel/main.salam" kernel.l.elf >kernel.l.log 2>&1; then
        run kernel.n.elf >kernel.n.out 2>&1
        run kernel.l.elf >kernel.l.out 2>&1
        if cmp -s kernel.n.out kernel.l.out; then
            echo "ok: kernel (native output equals llvm output)"
        else
            bad "kernel output differs"
            diff kernel.n.out kernel.l.out | head -20
        fi
    else
        bad "kernel llvm build"
        head -5 kernel.l.log
    fi
else
    bad "kernel native build"
    head -5 kernel.n.log
fi

TESTS="
basics/collatz basics/digit_sum basics/lcm basics/leap_year basics/prime_factors
basics/range_sum basics/repeat basics/bitwise_basics basics/count_bits
basics/palindrome basics/power_iter basics/sqrt_newton basics/average
basics/minmax basics/slices basics/star_triangle basics/cipher_primes
basics/number_bases basics/dec_to_bin general/atomic_i64_wide
types/int128_features types/int128_more types/int128_const types/int128_diff_arith
general/extern_struct_abi general/extern_fnptr_struct general/extern_struct_overflow
"

pass=0
total=0
for t in $TESTS; do
    src=$ROOT/tests/en/$t.salam
    [ -f "$src" ] || continue
    total=$((total + 1))
    n=$(echo "$t" | tr / _)
    if [ -f "${src%.salam}.c" ]; then
        lib=$(basename "${src%.salam}")
        "$CC" --target=riscv32-unknown-none-elf -march=rv32imc -mabi=ilp32 -ffreestanding -fno-builtin -O1 \
            -c "${src%.salam}.c" -o "$lib.o" || exit 1
        llvm-ar rcs "lib$lib.a" "$lib.o" || exit 1
        sed "s#link static \"$lib\"#link static \"$PWD/lib$lib.a\"#" "$src" >"$n.salam"
        src=$n.salam
    fi
    if ! build native "$src" "$n.elf" >"$n.log" 2>&1; then
        bad "$t native build: $(head -c 200 "$n.log" | tr '\n' ' ')"
        continue
    fi
    run "$n.elf" >"$n.run" 2>&1
    if cmp -s "$n.run" "$ROOT/tests/en/$t.out"; then
        pass=$((pass + 1))
    else
        bad "$t output differs from the .out file"
    fi
done
echo "tests/en: $pass of $total match their .out files"

[ "$pass" = "$total" ] || fail=1
if [ "$fail" = 0 ]; then
    echo "native-rv32-check: ok"
else
    exit 1
fi
