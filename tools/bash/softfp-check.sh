#!/bin/sh

set -eu

here=$(cd "$(dirname "$0")/../.." && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

cc=${CC:-gcc}
"$cc" -O1 -DSALAM_SOFTFP_TEST -fno-builtin -frounding-math \
    "$here/tests/baremetal/softfp_test.c" -o "$out/softfp_test" -lm
"$out/softfp_test"

clang --target=riscv32-unknown-none-elf -march=rv32imc -mabi=ilp32 -ffreestanding \
    -fno-builtin -fno-pic -O2 -DSALAM_BOARD_ESP32C3 -c "$here/std/baremetal/runtime.c" -o "$out/rt.o"
if llvm-nm -u "$out/rt.o" | grep -q .; then
    echo "runtime for riscv32 has undefined symbols" >&2
    llvm-nm -u "$out/rt.o" >&2
    exit 1
fi
echo "softfp: ok"
