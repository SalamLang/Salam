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

## Deploying a Linux program

A plain `salam build app.salam` on Linux x86-64 links the host's glibc
dynamically (`ld-linux-x86-64.so.2`, `libc.so.6`, `libm.so.6`). The version
tags the binary asks for come from the glibc it was linked against, symbol by
symbol, so the minimum glibc of the result is the highest tag among the symbols
it uses. Measured with `objdump -T app | grep -o 'GLIBC_[0-9.]*' | sort -uV`
on a host with glibc 2.43:

| Program                        | Highest tag | Where it comes from                   |
| ------------------------------ | ----------- | ------------------------------------- |
| `println` only                 | `2.34`      | `__libc_start_main@GLIBC_2.34`        |
| `net.http` with worker threads | `2.34`      | `__libc_start_main`, `pthread_create` |

Every program built on a host with glibc 2.34 or newer therefore needs glibc
2.34 or newer on the machine it runs on: Debian 12 and Ubuntu 22.04 and later
are fine; Debian 11, Ubuntu 20.04, CentOS 7 and Alpine are not (`version
GLIBC_2.34 not found`). glibc versions the start-up and thread symbols at
2.2.5 before 2.34, so a build on an older host should ask for less; that was
not measured here. Building on the oldest distribution you deploy to is the way
to keep the floor low.

To remove the dependency, pick a static build:

```sh
salam build app.salam --libc=musl -o app
salam build app.salam --target=x86_64-linux-musl -o app
salam build app.salam --libc=salam -o app
```

The first two are the same: a statically linked executable against the bundled
musl, with no dynamic loader, so it starts in `FROM scratch` and Alpine images
and on any distribution. `--target=x86_64-linux-musl` also works with the
releases that do not have `--libc` yet. `--libc=salam` links Salam's own
runtime instead and needs no C library at all, but it does not cover every C
function yet (sockets and `getaddrinfo` among them), and the compiler stops
with "the Salam libc does not provide every C function this program uses yet"
when a program needs one; use `--libc=musl` for those. None of the three needs `--release`; the overflow and bounds checks stay on.

Checked on x86-64 with `net.http`'s `http_workers` test program: the glibc
build is a dynamic PIE needing glibc 2.34, the `--libc=musl` build is
`statically linked` and passes the same test.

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
| `__salam_call1r`      | Calls a function pointer and returns its result (thread start functions)   |
| `__salam_init_bounds` | Reads the linker's `.init_array` and `.fini_array` bounds                  |
| `__salam_fsqrt`       | The hardware square root (`sqrtsd`, `fsqrt`)                               |
| `__salam_clone`       | `clone` for a new thread: the child pops its entry point off the new stack |
| `__salam_tp`          | Reads the thread pointer (`%fs:0`, `tpidr_el0`)                            |
| `__salam_set_tp`      | Sets the thread pointer of the main thread                                 |

The object is generated by `compiler/driver/driver_libc.salam` (x86_64 and
aarch64 today) and linked with the built-in linker, statically, with no crt
files and no archives. The LLVM backend writes an object first and then uses
the same link.

`__salam_libc_start` reads `argc`, `argv`, `envp` and the auxiliary vector
from the initial stack, maps the runtime state and the main thread's block,
points the thread pointer at that block, runs the
constructors, calls `main` and passes its result to `exit`, which runs the
`atexit` handlers and destructors and flushes the `FILE` buffers.

## What is in `std/libc`

| File           | Contents                                                                                                             |
| -------------- | -------------------------------------------------------------------------------------------------------------------- |
| `libc.salam`   | System call numbers, startup, `exit`, `atexit`, `getenv`, `errno`, `syscall`, signals, `raise`, `abort`              |
| `memory.salam` | A size-class allocator over `mmap` (`malloc`, `calloc`, `realloc`, `free`), `mem*` and `str*` functions              |
| `stdio.salam`  | `read`/`write`/`open`/`close`, buffered `FILE` streams, `fgets`, `fseeko`, `opendir`/`readdir`                       |
| `number.salam` | `strtol` family, `strtod`, `printf`/`snprintf`/`dprintf`, `clock_gettime`, `time`                                    |
| `posix.salam`  | Files and directories, `stat`, pipes, `fork`, `execvp`, `waitpid`, `system`, `setenv`, `poll`, `sysconf`             |
| `math.salam`   | `libm`: `exp`, `log`, `pow`, trigonometric and hyperbolic functions, rounding, `fmod`, `hypot`, `cbrt`               |
| `thread.salam` | `pthread_*` threads, mutexes and condition variables over `clone` and `futex`, signal sets, `sigwait`, `sigprocmask` |
| `int128.salam` | `__divti3`, `__udivti3`, `__modti3`, `__umodti3`: the 128-bit division the LLVM backend calls                        |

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

## Threads

Every thread owns an 8 KiB block, and the thread pointer (`%fs` on x86_64,
`tpidr_el0` on aarch64) points at it. The block holds the thread's `errno`,
its kernel thread id, its start function and result, and the scratch space
the libc uses for system call arguments, so none of that is shared. Byte
offset 0x28 stays free for a stack protector canary. Compiled Salam code
does not use thread-local storage, so nothing else needs the thread pointer.

`pthread_create` maps the stack, a guard page below it and the block above
it in one `mmap`, and starts the thread with `CLONE_SETTLS` and
`CLONE_CHILD_CLEARTID`: the kernel clears the thread id when the thread is
gone and wakes `pthread_join`, which then unmaps the lot. A detached thread
cannot unmap the stack it runs on, so it puts itself on a list, and the next
`pthread_create` unmaps every entry whose thread id the kernel has cleared.

Mutexes are one futex word (0 free, 1 locked, 2 locked with waiters), and
recursive mutexes add an owner and a depth. A condition variable is a
sequence number: a waiter reads it, unlocks, and sleeps only while it is
unchanged, so a signal between the two is never lost. Timed waits pass the
absolute deadline to `FUTEX_WAIT_BITSET`.

The allocator, the stream list and each `FILE` take their locks only once a
second thread has been started, so single-threaded programs pay a load and
a branch. `fork` holds the allocator lock across the `clone` and clears
every lock in the child.

## Limits today

- No `pthread_key_*` or `pthread_once` yet; the standard library does not
  use them.
- No sockets, `dlopen`, `getaddrinfo`, `popen` or `posix_spawn` yet.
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
