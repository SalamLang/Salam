#!/bin/sh

set -eu

here=$(cd "$(dirname "$0")" && pwd)
salam=${SALAM:-salam}
cc=${CC:-clang}
out=${OUT:-$here/kernel.elf}
backend=${BACKEND:-llvm}

cd "$here"

"$cc" --target=riscv32-unknown-none-elf -march=rv32imc -mabi=ilp32 -c boot.s -o boot.o

"$salam" build ../main.salam \
    --backend="$backend" \
    --target=riscv32-unknown-none \
    --entry=_start \
    --linker-script=linker.ld \
    --link-object=boot.o \
    --output="$out" \
    --log-level=error

echo "kernel: $out"
