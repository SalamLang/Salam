# 🖥️ Salam Platform & Word-Size Support

This document explains which CPU word sizes (32-bit / 64-bit) and operating
systems Salam supports, how each backend behaves, and how the release pipeline
produces binaries for them.

## 📋 TL;DR

- ✅ **64-bit** (x86-64, arm64): fully supported, every backend, all features.
- ✅ **32-bit** (i686, armhf, wasm32): supported.
  - The **C backend** (`--backend=c`) emits standard C and lets the system C
    compiler resolve pointer and `size_t` width, so it is correct on 32-bit
    by construction.
  - The **LLVM backend** (`--backend=llvm`) is pointer-width aware and emits 32-bit IR for a
    32-bit `--target` (see below). The Linux i686 and armhf release compilers
    have LLVM linked in. They are statically linked, so under
    `salam llvm --jit` a program can call only the C and GCC runtime libraries
    linked into the compiler.
  - The **native backend** (`--backend=native`) writes i686 and 32-bit ARM
    machine code itself, as well as x86-64, AArch64 and RISC-V 64.

With no `--backend`, a compiler on an x86-64 or AArch64 Linux, Windows or
macOS host uses the native backend and its built-in linker. It uses LLVM (when
LLVM is linked in) or C instead on other hosts, for targets the native backend
does not cover (including `arm-linux-*` triples, whose LLVM baseline is ARMv6
while the native backend needs ARMv7-A; name an `armv7` triple or pass
`--backend=native`), with `--asan`, `--lto`, `-O<n>`, `--emit-c`, `--cc`,
several input files that the first one does not all include, `--export` of the
entry function, a library with `export_pub`, `--export` or `--link-object`,
(with LLVM linked in) a `--release` native page app, and when the native
backend cannot build a program.

Several input files stay on the native backend when the first one defines the
entry function and includes or imports every other one, directly or through
another file; `--backend=llvm` builds those too. Files of one package are not
listed separately: name the entry file or the directory. `--entry` and
`--linker-script` only apply to freestanding targets (see
[FREESTANDING.md](FREESTANDING.md)); on other targets they are ignored with a
warning.

## 🔢 Can a 32-bit machine use `i64` and `f64`? - Yes.

"32-bit" refers to the **pointer / word width**, not the widest value you can
compute with. Nothing about 64-bit numeric types is lost on a 32-bit CPU:

| Type            | On a 32-bit target                                                                                                                                                                                                                                            |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `i64` / `u64`   | Fully supported. Add/sub are inlined as 32-bit register **pairs**; multiply/divide/modulo call the compiler's runtime helpers (`__divdi3`, `__moddi3`, `__udivdi3`, …). Correct, just a few instructions slower than native 64-bit.                           |
| `i128` / `u128` | Fully supported. Add, subtract, multiply and shift are inlined over 64-bit halves. Divide and float conversion call Salam's own helpers in `std/core`, because 32-bit libgcc has no `__udivti3`. No C ABI, so `extern` functions cannot use them here (E160). |
| `f64` (double)  | Fully supported and usually **native** - the FPU (x87 / SSE2 / NEON) operates on 64-bit doubles regardless of pointer width.                                                                                                                                  |
| `i32` / `f32`   | Native.                                                                                                                                                                                                                                                       |

What actually changes on 32-bit is only:

- **pointers are 4 bytes** (not 8), and
- **`size_t` / `uintptr` is 4 bytes** (not 8).

So the only real porting work is making sure the compiler never assumes a
pointer or `size_t` is 64 bits. That is exactly what the changes below address.

## ⚙️ How Each Backend Handles Word Size

### 🔵 C backend (`--backend=c`) - portable by construction

Salam types lower to standard C types: `i64`→`int64_t`, `f64`→`double`,
`size(T)`→C's `sizeof`, pointers→native C pointers. The **system C compiler**
(gcc / tcc / clang) then resolves every width for the actual target. Build the
generated C with a 32-bit compiler and you get correct 32-bit code for free -
no special handling in Salam is required.

### 🟠 LLVM backend (`--backend=llvm`, `salam llvm`) - width-aware

Salam emits textual LLVM IR. Early versions typed every `size_t` position
(`malloc`, `realloc`, `memcpy`, `memmove`, `snprintf`, `strlen`) and the
internal helpers as `i64`, which is wrong on a 32-bit target -
the IR declarations would not match the real libc ABI (most visibly,
`snprintf`'s vararg layout breaks when its `size_t` argument is the wrong
width).

The backend now carries a target **`usize`** width derived from the target
triple:

```sh
salam llvm prog.salam                              # host width (i64 on x86-64)
salam llvm prog.salam --target=i686-linux-gnu      # 32-bit: usize = i32
```

- With no `--target`, `usize` is the host pointer width.
- With a 32-bit triple, all `size_t` positions become `i32`, a matching
  `target triple = "…"` line is emitted, and `llc`/`clang` lower the module to
  real 32-bit machine code (verified: a 32-bit triple produces an
  `ELF 32-bit Intel 80386` object).

Width classification lives in `target_ptr_bits_of()`
(`compiler/llvmgen/llvm_type.salam`); `NewLv` in
`compiler/llvmgen/llvm_api.salam` sets the module's `ptr_bits` and `usize`
from the triple, and the prologue (`emit_prologue()`,
`compiler/llvmgen/llvm_core.salam`) writes the `usize = i32 (32-bit target)`
comment you can check in the `.ll` file.

> ⚠️ **Known gap**: the language has pointer-width integers now (`usize` and
> `size`), but some `std` FFI declarations still spell a C `size_t` as `u64`
> (for example the `malloc`/`memcpy` externs in `std/mem/mem.salam`). If a
> 32-bit LLVM build misbehaves around such a call, try the same program with
> `--backend=c`, which does not depend on those declarations.

### 🟢 Native backend (`--backend=native`)

The native backend writes machine code and the object file itself (ELF,
COFF or Mach-O). It takes the same IR as the LLVM backend, so `usize` and
every other width come out the same way. Targets:

| OS      | Architectures                                              |
| ------- | ---------------------------------------------------------- |
| Linux   | x86-64, i686, AArch64, 32-bit ARM (armhf), RISC-V 64       |
| Windows | x86-64, i686, AArch64                                      |
| macOS   | x86-64, arm64 (and `universal-apple-macos`)                |
| FreeBSD | x86-64, AArch64                                            |
| OpenBSD | x86-64, AArch64                                            |
| NetBSD  | x86-64                                                     |
| Android | AArch64, x86-64, armv7, i686 (explicit `--backend=native`) |

FreeBSD (`x86_64-unknown-freebsd` and `aarch64-unknown-freebsd`) links
dynamically against `libc.so.7` from a FreeBSD base sysroot that you supply
(an unpacked `base.txz`, named by `SALAM_FREEBSD_SYSROOT`); a missing sysroot
is an error.
What was verified: executables built on Linux with the built-in linker ran
correctly on FreeBSD 14.4-RELEASE amd64, booted under qemu-system-x86_64 (TCG,
no KVM), for hello world and about 40 programs from `tests/en` (threads,
files, directories, JSON, compression, time zones, runtime panics) whose
output matched the expected files. The same was done for AArch64: 599
programs from `tests/en` (`basics`, `features`, `data`, `general`) built for
`aarch64-unknown-freebsd14.4` ran on FreeBSD 14.4-RELEASE arm64 booted from
the release's `bootonly.iso` under qemu-system-aarch64 (TCG, UEFI firmware),
and 577 matched their expected output. The other 22 need compiler flags or a
different build mode (the same programs fail the same way when built for
x86-64 Linux with the plain command), and two
more (`fileio`, `termcore`) failed in the first run only because of where
the live system ran them, and passed from `/tmp` with a redirected stdin
(counted among the 577). Not verified: real hardware, other FreeBSD releases
(15.x splits out `libsys`), a static link (not implemented), sockets and
TLS, and riscv64 FreeBSD, which is not selected automatically and has never
been linked or run (there is no qemu-system-riscv64 to run it with).
OpenBSD (`x86_64-unknown-openbsd`) links dynamically against `libc.so` from an
OpenBSD base sysroot that you supply (the `usr/lib` and `usr/libexec` files of
`base80.tgz`, named by `SALAM_OPENBSD_SYSROOT`); a missing sysroot is an
error. What was verified: executables built on Linux with the built-in linker
ran on OpenBSD 8.0 amd64, booted from `miniroot80.img` under qemu-system-x86_64
(TCG, no KVM) with the sysroot's `ld.so` and libraries copied into the
installer's RAM disk. Hello world and 47 programs from `tests/en` (`basics`,
`features`, `data`, `general`) printed exactly the expected output, and 20 of 24
programs from `tests/en/stdlib` did. Of the four others, three fail because the
standard library has no OpenBSD layouts for `stat` (file mode and times read
as -1 or false) and for the system information calls, and `reality_time_diff`
crashes with SIGSEGV (not investigated). Not verified: real hardware, other
OpenBSD releases, CPUs that enforce indirect-branch tracking (qemu TCG does not emulate it, so the
`PT_OPENBSD_NOBTCFI` opt-out is untested), sockets and TLS, and threads
(`libpthread`).

AArch64 OpenBSD (`aarch64-unknown-openbsd`) is linked the same way against an
arm64 sysroot. It was run on OpenBSD 8.0 arm64, booted from the arm64
`miniroot80.img` under qemu-system-aarch64 (TCG, `cortex-a72`, UEFI firmware)
with the same RAM disk procedure: 47 programs from `tests/en` (`basics`,
`features`, `data`, `general`) matched exactly, and 20 of 24 programs from
`tests/en/stdlib` matched, the same four failures as on amd64. Branch target
identification is not emulated by `cortex-a72`, so it is untested here.

NetBSD (`x86_64-unknown-netbsd`) links dynamically against `libc.so.12` from a
NetBSD sysroot that you supply (`base.tar.xz` and `comp.tar.xz`, named by
`SALAM_NETBSD_SYSROOT`); a missing sysroot is an error. What was verified:
executables built on Linux with the built-in linker ran on NetBSD 11.0 amd64,
booted from `boot-com.iso` under qemu-system-x86_64 (TCG, no KVM), using the
installer's own root file system and libraries. Hello world and 47 programs from
`tests/en` (`basics`, `features`, `data`, `general`) printed exactly the
expected output, and 22 of 24 programs from `tests/en/stdlib` did. The two
others: `env_demo` reports one failed check (not investigated) and
`reality_time_diff` did not finish within 20 seconds. Not verified: real
hardware, other NetBSD releases, PaX MPROTECT enforcement (the default is off),
sockets and TLS, threads, static links (not implemented), and AArch64 NetBSD,
which is not supported.

Android executables are linked against the NDK stub libraries. The i686
target was run on the Android 6.0 x86 system image under the SDK emulator
(576 of 607 programs from `tests/en` matched, the rest are explained in
[NATIVE_LINKER.md](NATIVE_LINKER.md)). AArch64, x86-64 and armv7 are verified
by their ELF structure and against the NDK clang's output only; they were
never started under bionic's linker.

Any other `--target` (wasm32, for example) is rejected with a pointer to
`--backend=llvm`. See [NATIVE_BACKEND.md](NATIVE_BACKEND.md).

## 🧱 Freestanding targets (`*-none`, `*-salamos*`)

Those triples are for programs that run without an operating system: kernels,
unikernels and bootloader payloads. The LLVM backend emits the object with
`-ffreestanding -fno-stack-protector -fno-pic`, links it with `ld.lld` and
never adds libc, crt files or `-lm`. `SALAM_FREESTANDING` and `SALAM_KERNEL`
are defined, and the compiler links its own small runtime from
`std/baremetal` unless `--no-freestanding-runtime` is passed.

```sh
salam build kernel.salam --target=i686-unknown-none \
    --entry=_start --linker-script=linker.ld \
    --link-object=boot.o --output=kernel.elf
```

The built-in runtime covers `x86_64`, `i686`, `aarch64`, `riscv64` and `riscv32`.
See [FREESTANDING.md](FREESTANDING.md) for the runtime, the `std/baremetal`
API, a bootable Multiboot example in `tests/kernel/` and the same kernel for
the RISC-V `virt` board in `tests/kernel/riscv64/` and `tests/kernel/riscv32/`.
`riscv32` (rv32imc, no FPU) also builds with `--backend=native`, with floats done
through soft-float library calls; see [NATIVE_BACKEND.md](NATIVE_BACKEND.md).

## 🧩 Programs without a C library (`--libc=salam`)

On Linux x86_64, aarch64 and riscv64, a program links Salam's own runtime
(`std/libc`) instead of glibc or musl by default, and `--libc=salam` asks for it
explicitly. The result is a static executable that talks to the kernel through
system calls and runs on any Linux distribution. A program that links a C
library or calls a C function `std/libc` lacks is built with the system C
library instead; `--libc=system`, `--libc=glibc` and `--libc=musl` pick a C
library explicitly. macOS and Windows programs keep their system libraries. See
[LIBC.md](LIBC.md).

A program built with `--libc=system` on Linux x86-64 needs the glibc
version of the machine that built it, at least 2.34 on current distributions;
`--libc=musl` (or `--target=x86_64-linux-musl`) gives a static executable that
needs none. See "Deploying a Linux program" in [LIBC.md](LIBC.md).

## 📦 Release Matrix

> GitHub Actions workflow: `.github/workflows/compiler-release.yml`

| Job                   | Runner                                                   | Release files                                     | Backends in the shipped compiler                                                                   |
| --------------------- | -------------------------------------------------------- | ------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| `build-linux`         | `ubuntu-24.04`                                           | `linux-x86_64` archives, `salam-linux`            | Embedded static LLVM + LLD, with musl, mingw and wasm32-wasi sysroots for cross builds; C backend  |
| `build-linux-musl`    | `ubuntu-24.04`                                           | `linux-x86_64-musl` archives                      | C backend only: fully static against musl, no embedded LLVM, so no cross builds and no JIT         |
| `build-macos`         | `macos-latest` (arm64)                                   | `macos-arm64` archives, `salam-mac`               | Embedded static LLVM; links with the system (Xcode) toolchain                                      |
| `build-macos-intel`   | `macos-15-intel`                                         | `macos-x86_64` archives, `salam-macos-intel`      | Embedded static LLVM; links with the system (Xcode) toolchain                                      |
| `build-windows`       | `windows-2022`, `windows-2025`, `windows-2025-vs2026`    | `windows-x86_64` archives, `salam-windows.exe`    | Embedded static LLVM + LLD and sysroots, plus a bundled tcc for the C backend                      |
| `build-windows-i686`  | `ubuntu-24.04`, cross-compiled with llvm-mingw           | `windows-i686` archives, `salam-windows-i686.exe` | Embedded LLVM + LLD when that cross build succeeds, otherwise built without it; bundled 32-bit tcc |
| `build-windows-arm64` | `ubuntu-24.04`, cross-compiled with llvm-mingw           | `windows-arm64` archives                          | Embedded static LLVM + LLD; native backend by default (no tcc)                                     |
| `build-linux-i686`    | `ubuntu-24.04`, cross-compiled with a musl GCC toolchain | `linux-i686` archives, `salam-linux-i686`         | Embedded static LLVM + LLD and sysroots; statically linked, JIT sees only the C and GCC libraries  |
| `build-linux-armhf`   | `ubuntu-24.04`, cross-compiled with a musl GCC toolchain | `linux-armhf` archives, `salam-linux-armhf`       | Embedded static LLVM + LLD and sysroots; statically linked, JIT sees only the C and GCC libraries  |
| `build-linux-aarch64` | `ubuntu-24.04-arm`                                       | `linux-aarch64` archives, `salam-linux-aarch64`   | Embedded LLVM + LLD                                                                                |

"Archives" means `salam-<version>-<name>.zip`, `.tar.gz` and (after 0.7.8) `.tar.xz`, each with
`std/` next to the binary. Only `build-windows-2025-vs2026` publishes the
Windows x86-64 files; the other two Windows runners test. The Intel macOS
compiler is built on an Intel runner, from a seed cross-compiled on Linux
(`build-macos-intel-seed`). The Windows on
Arm bundle is smoke-tested on a `windows-11-arm` runner
(`smoke-windows-arm64`), and the release takes it from that job, so a bundle
that fails there is not published.

Every job except `build-linux`, `build-macos` and `build-windows` is
`continue-on-error`, and the release step attaches their files only when
they were built, so a failed 32-bit, musl, ARM or Windows on Arm build does
not block the release of the three core platforms. A versioned release then
stops if a filename the previous release had is missing, unless the release
commit message says `[allow-fewer-assets]`.

The release also carries the standard library on its own
(`salam-<version>-stdlib.zip`/`.tar.gz`, with `stdlib-index.json` and
`stdlib-doc.html`) and, when that job succeeds, the Android app.

### ❓ Which jobs embed LLVM

- **Linux aarch64** links LLVM 22 and LLD from the apt.llvm.org packages on
  the arm64 runner.
- **Linux i686 and armhf** are cross-compiled on x86-64. The job builds a
  static LLVM + LLD from source with a musl GCC toolchain
  (`tools/bash/build-llvm-musl.sh`, cached), then links it into the compiler
  this run's `build-linux` cross-compiles (`tools/bash/build-linux32.sh`).
  The result is a static binary that carries the sysroots for its own musl
  target, `x86_64-linux-musl`, `x86_64-w64-windows-gnu` and `wasm32-wasi`.
  A native build links with the system gcc or clang, and `--target=` builds
  for those four need nothing installed. A static musl binary cannot look up
  symbols at runtime, so `salam llvm --jit` resolves them from a table made at
  build time out of the toolchain's `libc.a`, `libgcc.a`, `libatomic.a` where
  the toolchain has it and, on armhf, `libgcc_eh.a`; split-stack objects and
  names containing a dot are left out. armhf needs ARMv6 with a hardware FPU.
  The job fails, and uploads nothing, if LLVM cannot be built or fails its
  smoke tests (`tools/bash/smoke-linux32.sh`); armhf runs them under QEMU.
  The job is `continue-on-error`, so the run itself stays green and reports an
  error annotation; a stable release is then stopped by the missing-files check,
  while a nightly is published without that architecture.
- **Linux musl** is a fully static C-backend build, so it runs on any x86-64
  Linux, including ones with an older glibc than the flagship build needs.
- **Windows i686** cross-builds a static LLVM + LLD for `i686-w64-mingw32`
  and embeds it. If that build fails, the job builds `salam.exe` without
  LLVM so that a 32-bit Windows compiler still ships, with its bundled
  32-bit tcc.
- **Windows on Arm** cross-builds a static LLVM + LLD for
  `aarch64-w64-mingw32` (cached) and embeds it. There is no fallback: if that
  build fails, no bundle ships. With no `--backend` it uses the native
  backend and the built-in linker; `--backend=llvm`, `salam llvm --exec` and
  `salam llvm --jit` use the embedded LLVM. Both link against the aarch64
  runtime files packed next to `salam.exe`. It ships no tcc.

## ✅ Recommendation

| Goal                         | Recommendation                                                                                                                                                                                            |
| ---------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 🎯 Targeting 32-bit programs | Use the release compiler for that platform, or cross-compile with `--target=` (e.g. `i686-linux-musl`, `arm-linux-musleabihf`). `--backend=c` is the fallback when an LLVM build of a program misbehaves. |
| 🔬 LLVM pipeline on 32-bit   | Pass an explicit `--target=` (e.g. `i686-linux-gnu`, `armv7-linux-gnueabihf`, `wasm32-wasi`) so the IR is emitted with the right `usize` width.                                                           |
| 🏎️ 64-bit users              | Nothing to do.                                                                                                                                                                                            |

## 🔗 Related

- [Getting Started](GETTING_STARTED.md) - build instructions for all platforms
- [LLVM Default Backend](LLVM_DEFAULT_BACKEND.md) - LLVM backend deep-dive
- [Native Backend](NATIVE_BACKEND.md) - the machine-code generator
- [Releases](https://github.com/SalamLang/Salam/releases) - pre-built binaries for all supported platforms
