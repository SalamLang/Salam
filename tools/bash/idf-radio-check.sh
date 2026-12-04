#!/bin/sh

set -eu

here=$(cd "$(dirname "$0")/../.." && pwd)
salam=${1:-${SALAM:-salam}}
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

src=$here/std/baremetal/boards/esp32c3/idf_radio.c
stubs=$here/tests/baremetal/idf_stubs
res=$(clang --print-resource-dir)

flags="--target=riscv32-unknown-none-elf -march=rv32imc -mabi=ilp32 -ffreestanding -nostdinc -isystem $res/include -I$stubs -O2 -Wall -Wextra -Werror"

clang $flags -c "$src" -o "$out/idf_radio.o"
clang $flags -DSALAM_IDF_NO_BOARD_HOOKS -c "$src" -o "$out/idf_radio_nohw.o"

hooks=$(grep -o "salam_rt_\(wifi\|ble\)_[a-z_]*" "$here/std/hw/board/board.salam" | sort -u)
count=0
for h in $hooks; do
    llvm-nm "$out/idf_radio.o" | grep -q " T $h$" || { echo "idf_radio.c does not define $h" >&2; exit 1; }
    grep -q "SALAM_WEAK int $h(" "$here/std/baremetal/runtime.c" || { echo "runtime.c has no weak default for $h" >&2; exit 1; }
    count=$((count + 1))
done

if llvm-nm "$out/idf_radio_nohw.o" | grep -q " T salam_rt_micros$"; then
    echo "SALAM_IDF_NO_BOARD_HOOKS still defines salam_rt_micros" >&2
    exit 1
fi

cat > "$out/radio.salam" <<'SRC'
import hw.ble
import hw.wifi

func main: int:
    wifi.Init()
    wifi.Connect("net", "password", 1000)
    wifi.Scan()
    ble.Init("salam")
    ble.Scan(100)
    println "radio"
    ret 0
end
SRC

if command -v "$salam" >/dev/null 2>&1; then
    SALAM_STD=$here/std "$salam" obj "$out/radio.salam" --target=riscv32-unknown-none --output="$out/radio.o" --log-level=error
    need=$(llvm-nm "$out/radio.o" | sed -n 's/^ *U \(salam_rt_\(wifi\|ble\)_[a-z_]*\)$/\1/p')
    [ -n "$need" ] || { echo "program references no radio hooks" >&2; exit 1; }
    for h in $need; do
        llvm-nm "$out/idf_radio.o" | grep -q " T $h$" || { echo "program needs $h, idf_radio.c lacks it" >&2; exit 1; }
    done
fi

echo "idf-radio: ok ($count hooks, compile-checked against stub headers only, not run on a device)"
