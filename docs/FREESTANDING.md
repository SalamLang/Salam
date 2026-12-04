# Freestanding Salam: kernels and other bare-metal programs

A freestanding build produces a program that does not call an operating system:
no libc, no C runtime start files, no syscalls. Salam can emit one for x86-64,
i686, aarch64, riscv64 and riscv32 through its LLVM backend, and the compiler ships a
small runtime that supplies the names the code generator expects.

This is the target to use for an operating-system kernel, a bootloader payload,
a unikernel, a hypervisor component or any project that owns the machine.

## Quick start

```sh
salam build kernel.salam \
    --target=i686-unknown-none \
    --entry=_start \
    --linker-script=linker.ld \
    --link-object=boot.o \
    --output=kernel.elf
```

- `--target` selects the machine and marks the build freestanding. `*-none`
  and the `*-salamos*` triples are freestanding; a `*-uefi` triple is also
  freestanding but keeps the UEFI object format.
- `--entry` is the symbol the linker starts at. It defaults to `_start` for a
  freestanding build. The Salam `main` function is emitted with its normal
  signature (no `argc`/`argv` magic) and the symbol `main`, so a small
  assembly entry point can call it.
- `--linker-script` passes `-T script` to `ld.lld`. With `--backend=native` the
  built-in linker reads it instead (see "Native backend" below).
- `--image-base=ADDRESS` sets the load address of a native build that has no
  linker script.
- On a target that is not freestanding, `--entry` and `--linker-script` are
  ignored with a warning.
- `--link-object` adds an object file to the link; repeat it for several.
  Use this for the boot stub, interrupt vectors or a board support package.
- `--no-freestanding-runtime` stops the compiler from adding its runtime, for
  a kernel that provides all the symbols itself.

The compiler compiles the LLVM IR to an object and links it with `ld.lld`
(`-m elf_i386`, `-m elf_x86_64`, `-m aarch64elf`, `-m elf64lriscv`). It does
not link libc, crt files or `-lm`. For riscv64 the program and the runtime are
built with `-march=rv64gc -mabi=lp64d -mcmodel=medany`, so code can live at
`0x80000000` and floating point uses the hardware registers; build your own
assembly and C objects with the same flags.

## What the built-in runtime provides

`std/baremetal/runtime.c` is compiled for the chosen target and linked into the
program. It supplies:

- `malloc`, `calloc`, `realloc`, `free`: a 16 MiB bump allocator, with a small
  header so `realloc` can copy the old contents;
- `memcpy`, `memmove`, `memset`, `memcmp`, `strlen`, `strcmp`, `strncmp`,
  `strstr`, `strtol`, `strtod`, `snprintf`, `printf`, `dprintf`;
- `write`, `isatty`, `fflush`, `atexit`, `signal`, `raise`, `sched_yield`,
  `abort`, `exit`;
- console output: on x86, COM1 serial, the VGA text buffer at `0xB8000` and
  the QEMU debug console at port `0xE9`; on aarch64, the PL011 UART at
  `0x09000000`; on riscv64, the NS16550 UART at `0x10000000` (both are the
  QEMU `virt` board addresses). The VGA buffer prints bytes (ASCII), so use
  serial for UTF-8 text such as Persian;
- the `salam_rt_*` hooks used by `std/baremetal`.

Every hook is weak, so a kernel can replace `salam_rt_write`, `salam_rt_exit`,
`salam_rt_outb` and the others with its own implementation. Keep
`--no-freestanding-runtime` when the replacement also covers libc names such as
`malloc` and `memcpy`.

The default heap is a static 16 MiB array. Set `SALAM_RT_HEAP_SIZE` when
compiling the runtime yourself, or call `malloc` from your own allocator by
replacing the ones in the runtime. On riscv64, `SALAM_RT_UART_BASE` and
`SALAM_RT_TEST_BASE` move the UART and the QEMU test device for other boards.

## Compile-time names

A freestanding target defines:

| Name | Meaning |
| --- | --- |
| `SALAM_FREESTANDING` | No host operating system is available |
| `SALAM_KERNEL` | The target is a kernel (`*-none` and `*-salamos-kernel`) |
| `SALAM_OS_NONE` | The generic `*-none` target |
| `SALAM_OS_SALAMOS` | A `*-salamos*` target |

Use them in a top-level `if` so host-only code is not compiled:

```salam fragment
if SALAM_FREESTANDING:
    import baremetal
end
```

The Persian names are `سلام خودایستا`, `سلام هسته` and `سلام سیستم هیچ`.

## `std/baremetal`

```salam
import baremetal

func main:
    baremetal.Clear()
    baremetal.WriteAt(0, 0, "Salam", 0x0F as u8)
    println "serial and VGA"
    baremetal.ExitQemu(0)
end
```

| Function | Purpose |
| --- | --- |
| `Halt()` | Stop the CPU (`cli; hlt` on x86, `wfi` on aarch64 and riscv64) |
| `Exit(code)` | Leave through `salam_rt_exit`; the kernel decides what that means |
| `Out8(port, value)`, `In8(port)` | x86 port I/O |
| `Clear()` | Clear the VGA text screen (x86 only; does nothing elsewhere) |
| `WriteAt(row, col, text, color)` | Write one text row directly to VGA memory (x86 only) |
| `SerialWrite(text)` | Write to the serial console without buffering |
| `Panic(message)` | Print a kernel panic line and halt |
| `ExitQemu(code)` | Exit QEMU: `isa-debug-exit` (port `0xF4`) on x86, the SiFive test device at `0x100000` on riscv64 |
| `HeapUsed()`, `HeapSize()` | Bump allocator counters in bytes |

Persian programs call the same functions with their `@fa` names, for example
`کرنل.توقف()` and `کرنل.نوشتن جایگاه(...)`.

## A bootable example

`tests/kernel/` contains a complete Multiboot v1 kernel for `i686`:

```sh
SALAM=/path/to/salam sh tests/kernel/build.sh
qemu-system-i386 -kernel tests/kernel/kernel.elf \
    -serial stdio -display gtk \
    -device isa-debug-exit,iobase=0xf4,iosize=0x04
```

The 32-bit Multiboot entry point in `boot.s` sets up a stack, enables SSE and
calls the Salam `main`. QEMU's `-kernel` loader only accepts a 32-bit ELF, so the
demo uses `i686`. The `x86_64-unknown-none` target produces a normal x86-64 ELF
that a 64-bit bootloader (GRUB, Limbo, Limine or your own) can load.

The same `main.salam` also boots on RISC-V. `tests/kernel/riscv64/` has a boot
stub for the QEMU `virt` board, which starts at `0x80000000` in machine mode:

```sh
SALAM=/path/to/salam sh tests/kernel/riscv64/build.sh
qemu-system-riscv64 -machine virt -bios none \
    -kernel tests/kernel/riscv64/kernel.elf -display none -serial stdio
```

The boot stub turns on the FPU (`mstatus.FS`) before `main`, because the code
generator uses the floating-point registers. The output goes to the UART and `ExitQemu(0)` ends QEMU with exit status 0
(any other code `n` exits with status `n`).

## Native backend

`--backend=native` builds the same kernels without LLVM and without `ld.lld`
for the `x86_64`, `i686`, `aarch64` and `riscv64` `*-none` targets. The
default stays LLVM. The native code generator emits the object, `clang`
still compiles `std/baremetal/runtime.c` (unless `--no-freestanding-runtime`),
and the built-in linker links the result as a static `ET_EXEC`:

```sh
salam build kernel.salam \
    --backend=native \
    --target=i686-unknown-none \
    --entry=_start \
    --linker-script=linker.ld \
    --link-object=boot.o \
    --output=kernel.elf
```

The built-in linker understands a subset of linker scripts (`ENTRY`,
`SECTIONS`, `KEEP`, `PROVIDE`, `ALIGN`, `NOLOAD`, `/DISCARD/`, `*(COMMON)`);
the scripts in `tests/kernel` use only that subset. Anything else is an error
that names the construct. It drops input sections the entry point and `KEEP`
do not reach, which `ld.lld` does not. The subset and the differences are
listed in `NATIVE_LINKER.md`.

## What is not there

Freestanding means the program owns the machine, so the parts of `std` that
need an operating system are not usable: files, sockets, processes, threads,
wall-clock time and most of `os`, `fs`, `net`, `db` and `gui`. `str`, `mem`,
`conv`, `encoding` and the collection types work. Floats print and parse the same way as on a hosted target (shortest round-trip text), and the runtime supplies the 64-bit division helpers that 32-bit targets need. `SALAM_KERNEL` removes the
parts of `std` that cannot build in a kernel.

There is no interrupt, paging or device-management layer in the compiler. A
kernel provides those in Salam, or in a small assembly/C board support package
linked with `--link-object`. The compiler's job is to give that project a
correct, libc-free object and a predictable calling convention.

## Supported triples

| Target | Output | Notes |
| --- | --- | --- |
| `x86_64-unknown-none` | ELF64 | QEMU `-kernel` needs a 32-bit loader; use GRUB/Limine |
| `i686-unknown-none` | ELF32 | Multiboot example, QEMU `-kernel`, 32-bit PCs |
| `aarch64-unknown-none` | ELF64 | PL011 serial at `0x09000000`, `wfi` halt |
| `riscv64-unknown-none` | ELF64 | NS16550 UART at `0x10000000`, `wfi` halt, QEMU `virt` |
| `x86_64-unknown-uefi` | PE32+ | With `--backend=native`: a UEFI application, see `docs/NATIVE_BACKEND.md` and `std/uefi` |
| `riscv32-unknown-none` | ELF32 | `rv32imc`, `ilp32`, NS16550 UART at `0x10000000`, `wfi` halt, QEMU `virt`; `SALAM_ARCH` is `"riscv32"` |
| `x86_64-unknown-salamos` | ELF64 | Salam OS userspace-style target |
| `x86_64-unknown-salamos-kernel` | ELF64 | `SALAM_KERNEL` is set |

Other machines need a runtime for their console and memory: pass
`--no-freestanding-runtime` and provide `malloc`, `memcpy`, `write` and the
`salam_rt_*` hooks.

## ESP32-C3 (riscv32, no operating system)

`riscv32-esp32c3-none` builds a program for the ESP32-C3 chip (rv32imc, no
FPU). The compiler assembles the board boot code, links it with
`std/baremetal/boards/esp32c3/linker.ld` (code in IRAM at `0x40380000`, data
and the stack in DRAM from `0x3FCA0000`) and compiles the runtime with
`-DSALAM_BOARD_ESP32C3`, so the board hooks behind `hw.gpio`, `hw.uart`,
`hw.i2c` and the timer are real:

```sh
salam build blink.salam --target=riscv32-esp32c3-none --output=blink.elf
esptool.py --chip esp32c3 elf2image blink.elf
esptool.py --chip esp32c3 write_flash 0x0 bootloader.bin 0x8000 partition-table.bin 0x10000 blink.bin
```

The second-stage bootloader and partition table come from any ESP-IDF or
Arduino build of the same chip. Passing `--linker-script` or `--link-object`
yourself turns the defaults off.

What the board layer provides:

| Piece | Details |
| --- | --- |
| Console | UART0 FIFO, `println` prints on the USB serial or the TX/RX pins (GPIO21, GPIO20) |
| GPIO | pins 0 to 21 through the GPIO and IO MUX registers, input, output and pull-up |
| Timer | the 16 MHz system timer, microsecond resolution |
| I2C | bit-banged on any two pins, SDA GPIO8 and SCL GPIO9 by default (`SALAM_RT_I2C0_SDA`, `SALAM_RT_I2C0_SCL`) |
| Floats | `std/baremetal/softfp.c`, an IEEE double and float library, since the chip has no FPU |
| Watchdogs | the RTC, super and timer-group watchdogs are turned off at start |
| Heap | a 96 KiB bump allocator (`SALAM_RT_HEAP_SIZE`) |

The register map was written from the chip reference manual and has not been
run on a physical board in this repository's tests; the soft-float library is
checked against the host FPU bit for bit by `tools/bash/softfp-check.sh`. Wi-Fi
and Bluetooth need the vendor radio firmware and are not part of the runtime.
