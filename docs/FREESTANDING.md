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
(`-m elf_i386`, `-m elf_x86_64`, `-m aarch64elf`, `-m elf64lriscv`). Without
`ld.lld` the built-in linker is used for `x86_64`, `i686`, `aarch64` and
riscv. The host's own linker is never used. It does not link libc, crt files
or `-lm`. For riscv64 the program and the runtime are
built with `-march=rv64gc -mabi=lp64d -mcmodel=medany`, so code can live at
`0x80000000` and floating point uses the hardware registers; build your own
assembly and C objects with the same flags.

On `x86_64` the code does not use the red zone, so an interrupt that arrives
without a stack switch cannot overwrite locals. Build your own C objects with
`-mno-red-zone`, and keep hand written assembly from storing below `%rsp`. The
compiler still uses the SSE registers, so an interrupt handler that calls Salam
or C code has to save them.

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
and Bluetooth need the vendor radio firmware and are not part of the runtime;
see "ESP32-C3 with Wi-Fi and Bluetooth (through ESP-IDF)" below.

## ESP32-C3 with Wi-Fi and Bluetooth (through ESP-IDF)

The radio needs Espressif's closed firmware blobs and their operating system
layer, so Salam does not drive it directly. Instead the Salam program is built
as an object file and linked into an ESP-IDF project; ESP-IDF owns the chip,
and `std/baremetal/boards/esp32c3/idf_radio.c` answers the radio hooks that
`hw.wifi` and `hw.ble` call.

**Status: not run on a device.** `idf_radio.c` was written against the ESP-IDF
v5 API from memory and is only compile-checked, with
`tools/bash/idf-radio-check.sh`, against small stub headers in
`tests/baremetal/idf_stubs/` that declare the IDF symbols it uses. It has not
been linked with real IDF libraries or flashed. The packages themselves are
tested through their built-in simulation (`SimAddNetwork`, `SimAddBleDevice`
and the other `Sim` functions), which needs no board.

### Hook table

`hw.board` declares one extern per hook when `SALAM_FREESTANDING` is set and
routes the numbered `WifiCall`, `WifiCallStr`, `BleCall` and `BleCallStr`
functions to them. Every hook returns an `int`; -1 means "unsupported or
failed". `std/baremetal/runtime.c` gives each one a weak default that returns
-1, so a program for a board without a radio still links, and `Init` returns
false there.

| Hook | Meaning |
| --- | --- |
| `salam_rt_wifi_init()` | start the station interface, 0 on success |
| `salam_rt_wifi_scan()` | blocking scan, returns the number of networks |
| `salam_rt_wifi_scan_field(index, field, pos)` | field 0 SSID byte `pos`, 1 BSSID byte `pos`, 2 RSSI, 3 channel, 4 security (0 open, 1 WEP, 2 WPA, 3 WPA2, 4 WPA3); -1 past the end of a text |
| `salam_rt_wifi_connect(ssid, password)` | start connecting, 0 when started |
| `salam_rt_wifi_disconnect()` | drop the link |
| `salam_rt_wifi_state()` | 0 disconnected, 1 connecting, 2 connected, 3 failed, -1 no radio |
| `salam_rt_wifi_info(field, pos)` | field 0 IPv4 octet `pos`, 1 RSSI of the access point, 2 MAC byte `pos` |
| `salam_rt_wifi_ap_start(ssid, password, channel)` | start the soft access point |
| `salam_rt_wifi_tcp_open(host, port)` | socket id, or -1 |
| `salam_rt_wifi_tcp_write(sock, byte)`, `salam_rt_wifi_tcp_flush(sock)` | buffer a byte, send the buffer |
| `salam_rt_wifi_tcp_read(sock, timeout_ms)` | a byte, -1 on timeout, -2 when closed |
| `salam_rt_wifi_tcp_close(sock)` | close the socket |
| `salam_rt_ble_init(name)` | prepare the controller and the device name |
| `salam_rt_ble_advertise(enable)` | 1 starts, 0 stops, -1 asks whether advertising |
| `salam_rt_ble_scan(timeout_ms)`, `salam_rt_ble_scan_field(index, field, pos)` | blocking scan; field 0 name byte, 1 address byte, 2 RSSI |
| `salam_rt_ble_service(uuid)`, `salam_rt_ble_characteristic(service, uuid, props)` | add to the GATT table, return a handle |
| `salam_rt_ble_value_clear/push/get(handle, ...)`, `salam_rt_ble_notify(handle)` | the value of a characteristic and a notification |
| `salam_rt_ble_poll()`, `salam_rt_ble_event_byte(pos)`, `salam_rt_ble_event_pop()` | the oldest remote write: its characteristic handle, its bytes, then drop it |
| `salam_rt_ble_connect(address)`, `salam_rt_ble_disconnect()`, `salam_rt_ble_connected()` | central role |
| `salam_rt_ble_read(uuid)`, `salam_rt_ble_read_byte(pos)` | read a remote characteristic, then fetch its bytes |
| `salam_rt_ble_tx_clear()`, `salam_rt_ble_tx_push(byte)`, `salam_rt_ble_write(uuid)` | stage and write a remote characteristic |

Text crosses the boundary one byte at a time, so no hook needs a buffer
pointer. Bluetooth services and characteristics must be added before the first
`Advertise`, `Scan` or `Connect`: NimBLE freezes its GATT table when the host
starts, and `idf_radio.c` starts the host lazily at that first call.

### Building and linking

[examples/esp32c3/ble_board.salam](../examples/esp32c3/ble_board.salam) is a
ready program: it advertises as `salam-board` and sends back what is written to
it, which the [Bluetooth phone example](../examples/mobile/bluetooth/main.salam)
connects to.

1. Build the program as an object. The installed compiler's command is
   `salam obj`; a compiler that knows the board triple also accepts
   `--target=riscv32-esp32c3-none`, and `riscv32-unknown-none` works for an
   object that only needs the C library and the hooks:

   ```sh
   SALAM_STD=std salam obj app.salam --target=riscv32-unknown-none --output=salam_app.o
   ```

   The object has no start-up code. It leaves `main`, `malloc`, `memcpy`,
   `write` and similar names for the C library, `__muldi3` and the soft-float
   helpers for libgcc, and the `salam_rt_*` hooks for `idf_radio.c`.

2. Create an ESP-IDF component (for example `main/`) with a copy of
   `idf_radio.c`, the object, and a tiny entry file:

   ```c
   int main(void);

   void app_main(void)
   {
       main();
   }
   ```

   `CMakeLists.txt`:

   ```cmake
   idf_component_register(SRCS "app_main.c" "idf_radio.c"
                          INCLUDE_DIRS "."
                          REQUIRES nvs_flash esp_wifi esp_netif esp_event esp_timer bt driver lwip)
   target_link_libraries(${COMPONENT_LIB} INTERFACE "${CMAKE_CURRENT_SOURCE_DIR}/salam_app.o")
   ```

3. In `menuconfig` enable Bluetooth with the NimBLE host (`CONFIG_BT_ENABLED`,
   `CONFIG_BT_NIMBLE_ENABLED`), then `idf.py build flash monitor`.

`idf_radio.c` also implements `salam_rt_micros` and the GPIO hooks with
ESP-IDF drivers, so `hw.gpio` and the timing calls work in this setup; define
`SALAM_IDF_NO_BOARD_HOOKS` to leave them out. The I2C and UART hooks are not
provided: a program that uses `hw.i2c` or `hw.uart` this way must supply
`salam_rt_i2c_*` and `salam_rt_uart_*` itself, or the link fails.

On a computer the same program, unchanged, runs against the simulated radio.
