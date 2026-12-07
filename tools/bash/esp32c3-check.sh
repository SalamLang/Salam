#!/bin/sh

set -eu

here=$(cd "$(dirname "$0")/../.." && pwd)
salam=${1:-${SALAM:-salam}}
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

for flag in "" "--backend=native"; do
    SALAM_STD=$here/std "$salam" build "$here/examples/esp32c3/blink.salam" \
        --target=riscv32-esp32c3-none $flag --output="$out/blink.elf" --log-level=error

    header=$(llvm-readelf -h "$out/blink.elf")
    echo "$header" | grep -q "Machine:.*RISC-V" || { echo "not a RISC-V image" >&2; exit 1; }
    echo "$header" | grep -q "Class:.*ELF32" || { echo "not an ELF32 image" >&2; exit 1; }
    echo "$header" | grep -q "Entry point address:.*0x40380000" || { echo "unexpected entry point" >&2; exit 1; }

    if llvm-objdump -d "$out/blink.elf" | grep -E "[[:space:]](fadd|fsub|fmul|fdiv|fld|fsd|flw|fsw)\." >/dev/null; then
        echo "image contains floating point instructions" >&2
        exit 1
    fi

    for sym in salam_rt_gpio_write salam_rt_gpio_read salam_rt_micros salam_rt_uart_write __adddf3; do
        llvm-nm "$out/blink.elf" | grep -q " T $sym$" || { echo "missing $sym" >&2; exit 1; }
    done
    if ${PYTHON:-python3} -c "import unicorn" 2>/dev/null; then
        got=$(${PYTHON:-python3} "$here/tools/riscv/run_elf.py" esp32c3 "$out/blink.elf" 30000000)
        want=$(printf 'tick  0  dist  -1  cm\ntick  1  dist  -1  cm\ntick  2  dist  -1  cm')
        if [ "$got" != "$want" ]; then
            echo "emulated output differs" >&2
            echo "$got" >&2
            exit 1
        fi
        echo "esp32c3$flag: ran in the emulator"
    fi
    echo "esp32c3$flag: ok"
done
