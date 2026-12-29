#!/bin/sh
# Builds the tests/kernel program with the native backend and the built-in
# linker, for the *-none targets, and checks it against the LLVM path.
#
# i686: the kernel is built natively and with LLVM, both are booted in
# qemu-system-x86_64 and must print the same text and exit with the same code.
# x86_64, aarch64 and riscv64: there is no emulator here, so the check links the
# kept native object with ld.lld and compares the layout (section names, types,
# flags, addresses of the sections before .rodata, entry point; riscv64 against
# lld --no-relax, since the built-in linker does not relax) and, when
# python3 is present, every branch and call target as function plus offset.
#
# Needs clang, ld.lld, llvm-readelf, llvm-objdump, llvm-nm and qemu-system-x86_64.
#
# Usage: tools/bash/native-freestanding-check.sh <salam> [arch...]
#   e.g. tools/bash/native-freestanding-check.sh ./salam
#        tools/bash/native-freestanding-check.sh ./salam riscv64 aarch64

set -u
SALAM=$1
shift
case "$SALAM" in /*) ;; */*) SALAM="$(pwd)/$SALAM" ;; esac
ARCHES=${*:-"i686 x86_64 aarch64 riscv64"}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work" || exit 1
fail=0
bad() {
    echo "FAIL: $*"
    fail=1
}

cat >targets.py <<'PY'
import bisect, re, subprocess, sys

def syms(f):
    out = subprocess.check_output(["llvm-nm", "-n", "--defined-only", f], text=True)
    res = []
    for ln in out.splitlines():
        p = ln.split()
        if len(p) == 3 and p[1] in "TtWw" and not p[2].startswith((".L", "$")):
            res.append((int(p[0], 16), p[2]))
    return res

def targets(f):
    s = syms(f)
    a = [x for x, _ in s]
    d = subprocess.check_output(["llvm-objdump", "-d", "--no-show-raw-insn", f], text=True)
    res = []
    for ln in d.splitlines():
        m = re.match(r"\s*([0-9a-f]+):\s+(\S+)\s+(.*)", ln)
        if not m:
            continue
        ins, ops = m.group(2), m.group(3)
        if ins in ("call", "callq", "jmp", "jmpq", "jal", "j", "tail", "bl", "b") or ins.startswith(("b.", "j", "b", "cbz", "cbnz", "tbz", "tbnz")):
            t = re.findall(r"0x([0-9a-f]+)", ops)
            if t:
                v = int(t[0], 16)
                i = bisect.bisect_right(a, v) - 1
                res.append((ins, s[i][1] if i >= 0 else "?", v - s[i][0] if i >= 0 else v))
    return res

x, y = targets(sys.argv[1]), targets(sys.argv[2])
print(len(x), len(y))
sys.exit(0 if x == y else 1)
PY

cat >boot_x86_64.s <<'EOF2'
.section .text.boot, "ax"
.global _start
_start:
    cli
    lea stack_top(%rip), %rsp
    call main
1:  hlt
    jmp 1b
.section .bss
.align 16
stack_bottom: .skip 16384
stack_top:
EOF2
cat >boot_aarch64.s <<'EOF2'
.section .text.boot, "ax"
.global _start
_start:
    ldr x0, =stack_top
    mov sp, x0
    bl main
1:  wfe
    b 1b
.section .bss
.align 16
stack_bottom: .skip 16384
stack_top:
EOF2
cat >other.ld <<'EOF2'
ENTRY(_start)
SECTIONS
{
    . = BASE;
    .text : { KEEP(*(.text.boot)) *(.text*) }
    .rodata : { *(.rodata*) }
    .data : { *(.data*) }
    .bss (NOLOAD) : { . = ALIGN(8); __bss_start = .; *(COMMON) *(.bss*) . = ALIGN(8); __bss_end = .; }
    /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) *(.riscv.attributes) }
}
EOF2

rt_flags="-ffreestanding -fno-builtin -fno-stack-protector -fno-pic -fno-pie -O2"

for arch in $ARCHES; do
    echo "== $arch"
    triple="$arch-unknown-none"
    ctriple="$arch-unknown-none-elf"
    mc=""
    case $arch in
    i686)
        clang --target=$ctriple -c "$ROOT/tests/kernel/boot.s" -o boot_$arch.o || exit 1
        script="$ROOT/tests/kernel/linker.ld"
        emu=elf_i386
        ;;
    x86_64)
        clang --target=$ctriple -c boot_x86_64.s -o boot_$arch.o || exit 1
        sed 's/BASE/0x100000/' other.ld >script_$arch.ld
        script=$PWD/script_$arch.ld
        emu=elf_x86_64
        ;;
    aarch64)
        clang --target=$ctriple -c boot_aarch64.s -o boot_$arch.o || exit 1
        sed 's/BASE/0x40000000/' other.ld >script_$arch.ld
        script=$PWD/script_$arch.ld
        emu=aarch64elf
        ;;
    riscv64)
        mc="-march=rv64gc -mabi=lp64d -mcmodel=medany"
        clang --target=$ctriple -march=rv64gc -mabi=lp64d -c "$ROOT/tests/kernel/riscv64/boot.s" -o boot_$arch.o || exit 1
        script="$ROOT/tests/kernel/riscv64/linker.ld"
        emu=elf64lriscv
        ;;
    esac
    [ "$arch" = x86_64 ] && mc="-mno-red-zone"
    clang --target=$ctriple $rt_flags $mc -c "$ROOT/std/baremetal/runtime.c" -o rt_$arch.o || exit 1

    if ! SALAM_STD="$ROOT/std" "$SALAM" build "$ROOT/tests/kernel/main.salam" --backend=native \
        --target=$triple --entry=_start --linker-script="$script" --link-object=boot_$arch.o \
        --output=native_$arch.elf --keep-temp --log-level=info >native_$arch.log 2>&1; then
        cat native_$arch.log
        bad "$arch: the native build failed"
        continue
    fi
    obj=$(sed -n 's/.*kept native object: //p' native_$arch.log | tail -1)
    if [ -z "$obj" ] || [ ! -f "$obj" ]; then
        bad "$arch: no kept native object in the log"
        continue
    fi
    cp "$obj" main_$arch.o
    rm -f "$obj"
    norelax=""
    [ "$arch" = riscv64 ] && norelax="--no-relax"
    ld.lld -m $emu -static --build-id=none $norelax -e _start -T "$script" -o lld_$arch.elf \
        main_$arch.o boot_$arch.o rt_$arch.o || {
            bad "$arch: ld.lld could not link the native object"
            continue
        }

    llvm-readelf -hW native_$arch.elf | grep -E "Type:|Machine:|Entry|Flags:" >n.h
    llvm-readelf -hW lld_$arch.elf | grep -E "Type:|Machine:|Entry|Flags:" >l.h
    if ! diff n.h l.h >hdr.diff; then
        bad "$arch: ELF header differs from lld: $(cat hdr.diff)"
    fi

    llvm-readelf -SW native_$arch.elf | grep -E "^ +\[ *[0-9]+\] \." | grep -v "\.symtab\|\.strtab\|\.shstrtab" |
        sed 's/^ *\[ *[0-9]*\] *//' >n.s
    llvm-readelf -SW lld_$arch.elf | grep -E "^ +\[ *[0-9]+\] \." | grep -v "\.symtab\|\.strtab\|\.shstrtab" |
        sed 's/^ *\[ *[0-9]*\] *//' >l.s
    while read -r name type addr off size es flg rest; do
        case $name in .rodata | .data | .bss | .sdata) break ;; esac
        want=$(awk -v n="$name" '$1 == n' l.s)
        got="$name $type $addr $off $size $es $flg $rest"
        got=$(echo "$got" | tr -s ' ')
        want=$(echo "$want" | tr -s ' ')
        [ "$got" = "$want" ] || bad "$arch: section $name differs: native '$got' lld '$want'"
    done <n.s
    while read -r name type addr rest; do
        w=$(awk -v n="$name" '$1 == n {print $2}' l.s)
        [ -n "$w" ] && [ "$w" = "$type" ] || bad "$arch: section $name has type $type, lld has '$w'"
        wf=$(awk -v n="$name" '$1 == n' l.s | tr -s ' ' | cut -d' ' -f7 | tr -d MS)
        gf=$(echo "$name $type $addr $rest" | tr -s ' ' | cut -d' ' -f7 | tr -d MS)
        [ "$wf" = "$gf" ] || bad "$arch: section $name flags $gf, lld has $wf"
    done <n.s
    echo "layout: $(wc -l <n.s) native sections checked against lld"

    if command -v python3 >/dev/null 2>&1; then
        lld_x=lld_$arch.elf
        llvm-objcopy --wildcard --strip-symbol='$[dx]*' $lld_x lld_clean.elf
        if python3 -I targets.py native_$arch.elf lld_clean.elf >t.out; then
            echo "branch and call targets: $(cat t.out) compared, identical"
        else
            bad "$arch: branch or call targets differ from lld ($(cat t.out))"
        fi
    fi

    if [ "$arch" = x86_64 ]; then
        if ! SALAM_STD="$ROOT/std" "$SALAM" build "$ROOT/tests/kernel/main.salam" --backend=llvm \
            --target=$triple --entry=_start --linker-script="$script" --link-object=boot_$arch.o \
            --output=llvm_$arch.elf --log-level=error >llvm.log 2>&1; then
            cat llvm.log
            bad "$arch: the LLVM build failed"
            continue
        fi
        for f in native_$arch.elf llvm_$arch.elf; do
            below=$(llvm-objdump -d --no-show-raw-insn $f | grep -cE -e '-0x[0-9a-f]+\(%rsp[,)]')
            [ "$below" = 0 ] || bad "$f: $below accesses below %rsp, an interrupt would overwrite them"
        done
        echo "red zone: unused by both backends"
    fi

    if [ "$arch" = i686 ]; then
        qemu="qemu-system-x86_64 -display none -serial stdio -device isa-debug-exit,iobase=0xf4,iosize=0x04"
        timeout 30 $qemu -kernel native_$arch.elf >native.out 2>&1
        nrc=$?
        if ! SALAM_STD="$ROOT/std" "$SALAM" build "$ROOT/tests/kernel/main.salam" --backend=llvm \
            --target=$triple --entry=_start --linker-script="$script" --link-object=boot_$arch.o \
            --output=llvm_$arch.elf --log-level=error >llvm.log 2>&1; then
            cat llvm.log
            bad "$arch: the LLVM build failed"
            continue
        fi
        timeout 30 $qemu -kernel llvm_$arch.elf >llvm.out 2>&1
        lrc=$?
        if [ "$nrc" != 1 ] || ! grep -q "halting QEMU" native.out; then
            tail -5 native.out
            bad "i686: the native kernel did not run to completion (exit code $nrc)"
        fi
        if [ "$lrc" != 1 ] || ! grep -q "halting QEMU" llvm.out; then
            tail -5 llvm.out
            bad "i686: the LLVM kernel did not run to completion (exit code $lrc)"
        fi
        if [ "$nrc" != "$lrc" ] || ! cmp -s native.out llvm.out; then
            diff native.out llvm.out | head
            bad "i686: qemu output or exit code differs (native $nrc, llvm $lrc)"
        else
            echo "qemu: identical output, exit code $nrc, $(wc -l <native.out) lines"
        fi
    fi
done

echo "== default script and errors"
clang --target=x86_64-unknown-none-elf -c boot_x86_64.s -o boot_d.o || exit 1
nb() {
    SALAM_STD="$ROOT/std" "$SALAM" build "$ROOT/tests/kernel/main.salam" --backend=native \
        --target=x86_64-unknown-none --link-object=boot_d.o --output=d.elf --log-level=error "$@" 2>&1
}
if out=$(nb --image-base=0x200000); then
    first=$(llvm-readelf -SW d.elf | awk '{for (i = 1; i <= NF; i++) if ($i == ".text") {print $(i + 2); exit}}')
    [ "$first" = 0000000000200000 ] || bad "default script: .text at $first, want 0000000000200000"
    entry=$(llvm-readelf -hW d.elf | awk '/Entry/ {print $4}')
    sym=$(llvm-nm d.elf | awk '$3 == "_start" {print "0x" $1}')
    [ "$entry" = 0x200000 ] && [ "$sym" = 0x0000000000200000 ] || bad "default script: entry $entry, _start $sym"
    echo "default script: ok"
else
    echo "$out" | tail -3
    bad "default script build failed"
fi
echo "PHDRS { text PT_LOAD; }" >bad1.ld
if out=$(nb --linker-script="$PWD/bad1.ld"); then
    bad "a script with PHDRS was accepted"
else
    echo "$out" | grep -q "unsupported linker script construct 'PHDRS'" || bad "PHDRS error not named: $out"
fi
echo "SECTIONS { . = 1M; .text : { *(.text*) } }" >bad2.ld
if out=$(nb --linker-script="$PWD/bad2.ld"); then
    bad "a script that leaves .bss unmatched was accepted"
else
    echo "$out" | grep -q "is not matched by any pattern" || bad "unmatched section error missing: $out"
fi
if out=$(nb --image-base=zz); then
    bad "a bad --image-base was accepted"
fi
echo "errors: ok"

if [ $fail -ne 0 ]; then
    echo "native freestanding check: FAILED"
    exit 1
fi
echo "native freestanding check: ok"
