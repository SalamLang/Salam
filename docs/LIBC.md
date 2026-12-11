# Salam libc: programs without glibc or musl

`--libc` picks the C library a native Linux program is linked with:

| Value    | What the program links                                                          |
| -------- | ------------------------------------------------------------------------------- |
| `salam`  | Salam's own runtime (`std/libc`), written in Salam. Static, no C library at all |
| `glibc`  | glibc, through the `<arch>-linux-gnu` target                                    |
| `musl`   | musl, through the `<arch>-linux-musl` target (static)                           |
| `system` | whatever the host uses today                                                    |
| `auto`   | the default; `system` for now                                                   |

`$SALAM_LIBC` sets the default when `--libc` is not given.

```sh
salam build app.salam --libc=salam -o app
file app        # ELF 64-bit LSB executable, x86-64, statically linked
```

The program needs nothing at runtime: no `ld-linux.so`, no `libc.so.6`, no
`libm`. It runs on any Linux kernel of the last ten years, whatever the
distribution, glibc version or musl. Cross builds need no sysroot either:
`--target=aarch64-linux-gnu --libc=salam` works on a machine with no AArch64
toolchain installed.

## Which systems it covers

A C library has two jobs: the C functions themselves (`malloc`, `printf`,
`strtod`...) and the door into the kernel. Salam can do the first everywhere.
The second depends on what each kernel promises.

| System                     | `--libc=salam`                 | Why                                                                                                                                     |
| -------------------------- | ------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------- |
| Linux x86_64               | yes                            | The system call numbers and their ABI are stable                                                                                        |
| Linux aarch64              | yes (built, not yet run in CI) | Same                                                                                                                                    |
| Linux i686, armhf, riscv64 | planned                        | Same; each needs its stub and system call table                                                                                         |
| Android                    | no                             | Bionic is part of the platform; apps must use it                                                                                        |
| macOS, iOS                 | no, by design                  | Apple changes system call numbers between releases and supports only calls through `libSystem.dylib`; static binaries are not supported |
| Windows                    | planned                        | The kernel interface is `kernel32.dll`/`ntdll.dll`, not system calls; the plan is a runtime over `kernel32` with no `msvcrt`/`ucrt`     |
| FreeBSD, NetBSD            | possible later                 | Stable system calls, like Linux                                                                                                         |
| OpenBSD                    | no                             | The kernel only accepts system calls made from `libc.so`                                                                                |

On macOS and Windows a program always reaches the kernel through the
system's own library; `--libc=salam` stops with an error that says so.

## How it works

`--libc=salam` defines `SALAM_LIBC_SALAM`, and `std/core` then imports
`std/libc`. That package defines the C names (`malloc`, `write`, `fopen`,
`snprintf`, `sigaction`...) in `export:` blocks, so the rest of the standard
library and the code the compiler generates call them unchanged.

Salam has no inline assembly, so the compiler writes a small ELF object for
the target with the few instructions Salam cannot express, and links it with
the program:

| Symbol                | Job                                                                        |
| --------------------- | -------------------------------------------------------------------------- |
| `_start`              | Clears the frame pointer, aligns the stack, calls `__salam_libc_start(sp)` |
| `__salam_syscall6`    | Moves its arguments into the system call registers and traps               |
| `__salam_sigreturn`   | The signal return trampoline (`rt_sigreturn`)                              |
| `__salam_call_main`   | Jumps to the program's `main`                                              |
| `__salam_call0/1`     | Calls a function pointer (constructors, `atexit` handlers)                 |
| `__salam_init_bounds` | Reads the linker's `.init_array` and `.fini_array` bounds                  |
| `__salam_fsqrt`       | The hardware square root (`sqrtsd`, `fsqrt`)                               |

The object is generated by `compiler/driver/driver_libc.salam` (x86_64 and
aarch64 today) and linked with the built-in linker, statically, with no crt
files and no archives. The LLVM backend writes an object first and then uses
the same link.

`__salam_libc_start` reads `argc`, `argv`, `envp` and the auxiliary vector
from the initial stack, maps one page of runtime state, runs the
constructors, calls `main` and passes its result to `exit`, which runs the
`atexit` handlers and destructors and flushes the `FILE` buffers.

## What is in `std/libc`

| File           | Contents                                                                                                 |
| -------------- | -------------------------------------------------------------------------------------------------------- |
| `libc.salam`   | System call numbers, startup, `exit`, `atexit`, `getenv`, `errno`, `syscall`, signals, `raise`, `abort`  |
| `memory.salam` | A size-class allocator over `mmap` (`malloc`, `calloc`, `realloc`, `free`), `mem*` and `str*` functions  |
| `stdio.salam`  | `read`/`write`/`open`/`close`, buffered `FILE` streams, `fgets`, `fseeko`, `opendir`/`readdir`           |
| `number.salam` | `strtol` family, `strtod`, `printf`/`snprintf`/`dprintf`, `clock_gettime`, `time`                        |
| `posix.salam`  | Files and directories, `stat`, pipes, `fork`, `execvp`, `waitpid`, `system`, `setenv`, `poll`, `sysconf` |
| `math.salam`   | `libm`: `exp`, `log`, `pow`, trigonometric and hyperbolic functions, rounding, `fmod`, `hypot`, `cbrt`   |

`strtod` and the `%e`/`%f`/`%g` conversions reuse the exact decimal
conversion in `std/conv/numfmt`, so `--libc=salam` prints and parses floating
point numbers exactly like the default build.

The `printf` family reads its variadic arguments the way the System V x86_64
and AAPCS64 calling conventions pass them: integers and pointers in the
integer registers and then on the stack, `double`s in the vector registers.
Up to 16 integer and 8 floating-point arguments are supported.

## Math

`math.salam` aims for correctly rounded results: the nearest double to the
exact value, which is better than glibc gives for `tan`, `asin`, `acos`,
`sinh`, `cosh`, `tanh` and `cbrt`. Each function has two paths:

1. A fast path evaluates with lookup tables (`2^(j/128)` for `exp`,
   reciprocals and their logarithms for `log`, `sin` and `cos` at multiples of
   1/64, `atan` at multiples of 1/8) and carries a bound on its own error. When
   the result rounds the same way at both ends of that bound (Ziv's test), it
   is returned.
2. Otherwise the value is computed again in double-double arithmetic (about
   106 bits) and rounded once.

`sin`, `cos` and `tan` reduce large arguments exactly with the bits of 2/π
(Payne-Hanek), so `sin(1e300)` is right. `floor`, `ceil`, `trunc`, `round`,
`fmod` and `sqrt` are exact.

Checked against `mpmath` at 300 bits on 60,000 random arguments and 1,084
hand-picked ones (huge, tiny, subnormal, signed zeros, infinities, NaN,
overflow and underflow edges): every result was correctly rounded. glibc
2.43 was one or two units in the last place away on 2,984 of the random
ones, mostly in `cbrt`, `sinh`, `cosh` and `tanh`.

Speed, best of 7 runs of one million calls on a busy 6-core x86_64 machine,
in ns a call (glibc in brackets): `exp` 31 (6), `log` 27 (5), `pow` 86 (14),
`sin` 104 (11), `atan2` 139 (17), `sqrt` with `floor` 6 (6). Away from the
overflow and underflow edges the double-double fallback runs on fewer than 1
call in 400.

## Limits today

- No threads yet: `thread`, `chan`, `pool` and anything that starts a thread
  need `pthread_*`, which comes next together with thread-local `errno` and a
  locked allocator.
- No sockets, `dlopen`, `getaddrinfo`, `popen` or `posix_spawn` yet.
- The LLVM backend may call the 128-bit integer helpers (`__divti3` and
  friends), which are not there yet; the native backend does not need them.
- `link` libraries cannot be used: a C library is built against a C library.
- When a program uses a C function `std/libc` does not define, the link fails
  and the error names the function; build that program with `--libc=system`.

Once the coverage is wide enough, `auto` will choose `salam` on Linux and fall
back to the system C library for programs that need something it lacks.

## Adding a function

Add it to the right file in `std/libc` inside the `export:` block, with the C
name and a C-compatible signature (`int` is a C `int`, `i64` a `long`, `u64`
a `size_t`, pointers as `void*` or `u8*`). Use the `_sys` helpers for system
calls and `_ret` to turn a negative kernel result into `-1` and `errno`. Keep
the code free of `str`, `Vector` and `println`: they allocate and may call
back into the function being written. Add the system call number to both
blocks at the top of `libc.salam`.
