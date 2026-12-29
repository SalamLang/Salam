#!/bin/sh
# Builds examples/uefi/hello.salam into a UEFI application with the native
# backend (--target=x86_64-unknown-uefi), checks the PE header (subsystem 10,
# no import table, a .reloc section) and boots it under QEMU with OVMF. The
# program prints through the firmware console and shuts the machine down; the
# serial log is compared with the expected text.
#
# Skipped with exit status 0 when qemu-system-x86_64 or the OVMF firmware is
# missing. Set OVMF_CODE and OVMF_VARS to point at other firmware files.
#
# Usage: tools/bash/native-uefi-check.sh <salam> [timeout-seconds]

set -u
SALAM=${1:-salam}
LIMIT=${2:-240}
case "$SALAM" in /*) ;; */*) SALAM="$(pwd)/$SALAM" ;; esac
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
SRC=$ROOT/examples/uefi/hello.salam

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
fail=0

if command -v clang >/dev/null 2>&1; then
    printf '.globl ng_probe\nng_probe:\n    ret\n' >"$work/h.s"
    for arch in x86_64 aarch64; do
        clang --target="$arch-unknown-none-elf" -c "$work/h.s" -o "$work/h.o" || exit 1
        if (cd "$work" && SALAM_STD="$ROOT/std" "$SALAM" build "$SRC" --backend=native \
            --target="$arch-unknown-uefi" --link-object="$work/h.o" --output="$work/bad.efi" \
            --log-level=error) >"$work/bad.log" 2>&1; then
            echo "FAIL: $arch: an ELF object was accepted by a UEFI link"
            exit 1
        fi
        grep -q "is an ELF object; a UEFI program needs a COFF object" "$work/bad.log" || {
            cat "$work/bad.log"
            echo "FAIL: $arch: the ELF object error is not the expected one"
            exit 1
        }
        clang --target="$arch-unknown-windows-gnu" -c "$work/h.s" -o "$work/h.o" || exit 1
        (cd "$work" && SALAM_STD="$ROOT/std" "$SALAM" build "$SRC" --backend=native \
            --target="$arch-unknown-uefi" --link-object="$work/h.o" --output="$work/good.efi" \
            --log-level=error) || {
                echo "FAIL: $arch: a COFF object was refused by a UEFI link"
                exit 1
            }
    done
    echo "native-uefi-check: object format errors ok"
fi

if ! command -v qemu-system-x86_64 >/dev/null 2>&1; then
    echo "native-uefi-check: qemu-system-x86_64 not found, skipped"
    exit 0
fi
code=${OVMF_CODE:-}
vars=${OVMF_VARS:-}
if [ -z "$code" ]; then
    for d in /usr/share/OVMF /usr/share/edk2/ovmf /usr/share/edk2-ovmf/x64 /usr/share/qemu; do
        for f in OVMF_CODE_4M.fd OVMF_CODE.fd; do
            if [ -f "$d/$f" ]; then
                code=$d/$f
                break 2
            fi
        done
    done
fi
if [ -z "$vars" ] && [ -n "$code" ]; then
    for f in "$(dirname "$code")/OVMF_VARS_4M.fd" "$(dirname "$code")/OVMF_VARS.fd"; do
        if [ -f "$f" ]; then
            vars=$f
            break
        fi
    done
fi
if [ -z "$code" ] || [ -z "$vars" ]; then
    echo "native-uefi-check: OVMF firmware not found, skipped"
    exit 0
fi

mkdir -p "$work/disk/EFI/BOOT"
efi=$work/disk/EFI/BOOT/BOOTX64.EFI

if ! (cd "$work" && SALAM_STD="$ROOT/std" "$SALAM" build "$SRC" --backend=native --target=x86_64-unknown-uefi --output="$efi" --log-level=error); then
    echo "FAIL: build"
    exit 1
fi

hex() {
    od -An -tu"$2" -j "$1" -N "$2" "$efi" | tr -d ' '
}
peoff=$(hex 60 4)
magic=$(hex "$peoff" 4)
machine=$(hex $((peoff + 4)) 2)
opt=$((peoff + 24))
subsystem=$(hex $((opt + 68)) 2)
imports=$(hex $((opt + 112 + 8)) 4)
relocs=$(hex $((opt + 112 + 5 * 8)) 4)
[ "$magic" = 17744 ] || {
    echo "FAIL: not a PE file"
    fail=1
}
[ "$machine" = 34404 ] || {
    echo "FAIL: machine $machine, want x86-64"
    fail=1
}
[ "$subsystem" = 10 ] || {
    echo "FAIL: subsystem $subsystem, want 10 (EFI application)"
    fail=1
}
[ "$imports" = 0 ] || {
    echo "FAIL: the image has an import table"
    fail=1
}
[ "$relocs" != 0 ] || {
    echo "FAIL: the image has no base relocations"
    fail=1
}

cp "$vars" "$work/vars.fd"
timeout "$LIMIT" qemu-system-x86_64 -machine q35 -m 256 \
    -drive if=pflash,format=raw,readonly=on,file="$code" \
    -drive if=pflash,format=raw,file="$work/vars.fd" \
    -drive format=raw,file=fat:rw:"$work/disk" \
    -display none -serial stdio -net none -no-reboot </dev/null >"$work/serial.log" 2>"$work/qemu.err"
rc=$?
tr -d '\r' <"$work/serial.log" >"$work/serial.txt"
while IFS= read -r line; do
    if ! grep -a -F -x -q -- "$line" "$work/serial.txt"; then
        echo "FAIL: the console did not print: $line"
        fail=1
    fi
done <<EOF
Hello from Salam on UEFI
uefi.Println works
sum: 42
vector: 1000 items, last 999
Salam UEFI has 10 bytes
EOF
if [ "$rc" -eq 124 ]; then
    echo "FAIL: the machine did not shut down within ${LIMIT}s"
    fail=1
elif [ "$rc" -ne 0 ]; then
    echo "FAIL: qemu exited with status $rc"
    fail=1
fi
if [ "$fail" -ne 0 ]; then
    echo "--- serial log ---"
    cat "$work/serial.txt"
    cat "$work/qemu.err"
    exit 1
fi
echo "native-uefi-check: ok"
