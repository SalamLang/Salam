# Salam libc: programs without glibc or musl

`--libc` picks the C library a native Linux program is linked with:

| Value    | What the program links                                                          |
| -------- | ------------------------------------------------------------------------------- |
| `salam`  | Salam's own runtime (`std/libc`), written in Salam. Static, no C library at all |
| `glibc`  | glibc, through the `<arch>-linux-gnu` target                                    |
| `musl`   | musl, through the `<arch>-linux-musl` target (static)                           |
| `system` | whatever the host uses today                                                    |
| `auto`   | the default: `salam` when the program can use it, else `system`                 |

`$SALAM_LIBC` sets the default when `--libc` is not given; `SALAM_LIBC=system`
brings back the system C library for every build.

## What `auto` picks

`auto` uses `salam` for an executable built for Linux on x86_64, aarch64 or
riscv64 with the native or LLVM backend. It uses `system` for other targets,
the C backend, `--asan`, libraries and object files, `--cc` or
`--linker=system`, and extra object files on the command line.

A program it starts with `salam` is built again with the system C library,
with one info line saying why, when:

- it links a C library other than the `m`, `c`, `pthread`, `rt` and `util`
  that `std/libc` stands in for (`link static "z"`, `link dynamic "sqlite3"`,
  `os.dl`'s `link dynamic "dl"`),
- it calls a C function `std/libc` does not define, or
- it declares `dlopen`, `dlsym`, `dlclose` or `dlerror` in an `extern` block,
  in its own files or in a package it imports.

`--libc=salam` keeps the strict behaviour: the same cases are errors, except
`link dynamic "dl"`, which links the `std/libc` stubs (loading a library then
fails at runtime).

```sh
salam build app.salam --libc=salam -o app
file app        # ELF 64-bit LSB executable, x86-64, statically linked
```

The program needs nothing at runtime: no `ld-linux.so`, no `libc.so.6`, no
`libm`. It runs on any Linux kernel of the last ten years, whatever the
distribution, glibc version or musl. Cross builds need no sysroot either:
`--target=aarch64-linux-gnu --libc=salam` or `--target=riscv64-linux-gnu
--libc=salam` works on a machine with no cross toolchain installed.

## Deploying a Linux program

A program built with `--libc=system`, or one that `auto` builds with the
system C library, links the host's glibc on Linux x86-64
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

| System            | `--libc=salam`                 | Why                                                                                                                                     |
| ----------------- | ------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------- |
| Linux x86_64      | yes                            | The system call numbers and their ABI are stable                                                                                        |
| Linux aarch64     | yes (built, not yet run in CI) | Same                                                                                                                                    |
| Linux riscv64     | yes (built, not yet run in CI) | Same; it shares the generic system call table with aarch64                                                                              |
| Linux i686, armhf | planned                        | 32-bit `time_t` and `off_t`, time64 system calls and every struct layout in `std/libc` differ from the 64-bit targets                   |
| Android           | no                             | Bionic is part of the platform; apps must use it                                                                                        |
| macOS, iOS        | no, by design                  | Apple changes system call numbers between releases and supports only calls through `libSystem.dylib`; static binaries are not supported |
| Windows           | planned                        | The kernel interface is `kernel32.dll`/`ntdll.dll`, not system calls; the plan is a runtime over `kernel32` with no `msvcrt`/`ucrt`     |
| FreeBSD, NetBSD   | possible later                 | Stable system calls, like Linux                                                                                                         |
| OpenBSD           | no                             | The kernel only accepts system calls made from `libc.so`                                                                                |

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
| `__salam_movsq/stosq` | `rep movsq` and `rep stosq` for large copies and fills (x86_64 only)       |
| `__salam_clone`       | `clone` for a new thread: the child pops its entry point off the new stack |
| `__salam_tp`          | Reads the thread pointer (`%fs:0`, `tpidr_el0`, `tp`)                      |
| `__salam_set_tp`      | Sets the thread pointer of the main thread                                 |
| `environ`             | An 8-byte common symbol: the C `environ` variable, shared with the program |

The object is generated by `compiler/driver/driver_libc.salam` (x86_64,
aarch64 and riscv64 today) and linked with the built-in linker, statically, with no crt
files and no archives. The LLVM backend writes an object first and then uses
the same link.

`__salam_libc_start` reads `argc`, `argv`, `envp` and the auxiliary vector
from the initial stack, maps the runtime state and the main thread's block,
points the thread pointer at that block, runs the
constructors, calls `main` and passes its result to `exit`, which runs the
`atexit` handlers and destructors and flushes the `FILE` buffers.

## What is in `std/libc`

| File             | Contents                                                                                                                               |
| ---------------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| `libc.salam`     | System call numbers, startup, `exit`, `atexit`, `getenv`, `errno`, `syscall`, signals, `raise`, `abort`                                |
| `memory.salam`   | A size-class allocator over `mmap` (`malloc`, `calloc`, `realloc`, `free`), `mem*` and `str*` functions                                |
| `stdio.salam`    | `read`/`write`/`open`/`close`, buffered `FILE` streams, `fgets`, `fseeko`, `opendir`/`readdir`                                         |
| `number.salam`   | `strtol` family, `strtod`, `printf`/`snprintf`/`dprintf`, `clock_gettime`, `time`                                                      |
| `posix.salam`    | Files and directories, `stat`, pipes, `fork`, `execvp`, `waitpid`, `system`, `setenv`, `poll`, `sysconf`                               |
| `math.salam`     | `libm`: `exp`, `log`, `pow`, trigonometric and hyperbolic functions, rounding, `fmod`, `hypot`, `cbrt`                                 |
| `thread.salam`   | `pthread_*` threads, mutexes, condition variables, keys and `pthread_once` over `clone` and `futex`, signal sets, `sigwait`            |
| `int128.salam`   | `__divti3`, `__udivti3`, `__modti3`, `__umodti3`: the 128-bit division the LLVM backend calls                                          |
| `net.salam`      | Sockets, `epoll`, `inotify`, `getaddrinfo` and `getnameinfo` with a DNS resolver, `gethostbyname`, `inet_pton`/`inet_ntop`, byte order |
| `time.salam`     | `localtime`, `mktime`, `gmtime`, `timegm`, `tzset`: time zones from TZif files and POSIX `TZ` strings                                  |
| `strftime.salam` | `strftime` in the C locale with the glibc flags and widths, `asctime`, `ctime`, `difftime`                                             |
| `spawn.salam`    | `posix_spawn`, `posix_spawnp`, their file actions and attributes, `popen`, `pclose`                                                    |
| `term.salam`     | `termios` (`tcgetattr`, `tcsetattr`, `cfmakeraw`, speeds), pseudo-terminals, `openpty`, `forkpty`, `login_tty`                         |
| `user.salam`     | Users and groups from `/etc/passwd` and `/etc/group` (`getpwnam`, `getgrgid`, `getgrouplist`, ...), rlimits, `truncate`                |
| `dl.salam`       | `dlopen`, `dlsym`, `dlclose` that fail with a `dlerror` message, and `setlocale` for the C locale                                      |

`strtod` and the `%e`/`%f`/`%g` conversions reuse the exact decimal
conversion in `std/conv/numfmt`, so `--libc=salam` prints and parses floating
point numbers exactly like the default build.

The `printf` family reads its variadic arguments the way the System V x86_64
and AAPCS64 calling conventions pass them: integers and pointers in the
integer registers and then on the stack, `double`s in the vector registers.
Up to 16 integer and 8 floating-point arguments are supported. The RISC-V
psABI passes a variadic `double` in the next integer register instead, so on
riscv64 the conversions take every argument, `double`s included, from one
list of up to 16.

On riscv64 the kernel has no `SA_RESTORER`: its `sigaction` has no restorer
field, and a handler returns through the vDSO, so `std/libc` passes the
three-field layout there.

## Math

`math.salam` aims for correctly rounded results: the nearest double to the
exact value, which is better than glibc gives for `tan`, `asin`, `acos`,
`sinh`, `cosh`, `tanh` and `cbrt`. Each function has two paths:

1. A fast path evaluates with lookup tables (`2^(j/128)` for `exp` and what is
   built on it, reciprocals and their logarithms for `log`, `sin` and `cos` at
   multiples of 1/64 for the trigonometric functions, `asin` and `acos`, `atan`
   at multiples of 1/8), a Newton iteration for `cbrt` and a series for `sinh`
   and `tanh` below 0.25, and carries a bound on its own error. When the result
   rounds the same way at both ends of that bound (Ziv's test), it is returned.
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
`tpidr_el0` on aarch64, `tp` on riscv64) points at it. The block holds the thread's `errno`,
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

The `atexit` list has a lock of its own. The allocator, the stream list and each `FILE` take their locks only once a
second thread has been started, so single-threaded programs pay a load and
a branch. Before that, `malloc` and `calloc` of up to 1 KB take the first free
block of their size class, and `free` puts it back, without calling the general
allocator. `fork` holds the allocator lock across the `clone` and clears
every lock in the child.

Thread-specific data has 128 keys (`PTHREAD_KEYS_MAX` in musl is 128 too;
glibc has 1024). A global table holds each key's destructor and a sequence
number that is odd while the key exists; each thread block holds a value and
the sequence number it was stored under. Deleting a key bumps the number, so
a later key in the same slot never sees an old value. When a thread ends,
destructors run for every non-null value, up to four rounds, as POSIX asks;
`exit` in the main thread does not run them, as in glibc.

`pthread_once` keeps its state in the 4-byte `pthread_once_t`: 0 not run, 1
running, 2 done, 3 running with waiters, who sleep on a futex until the first
caller finishes.

## Names and addresses

`getaddrinfo` answers in the order glibc does: numeric addresses first, then
`/etc/hosts` (case-insensitive, aliases included), then DNS. DNS reads
`/etc/resolv.conf` (`nameserver`, `search`/`domain`, `options ndots`,
`timeout`, `attempts`), asks each server over UDP from a connected socket
with a random query id, and retries over TCP when the answer is truncated.
Names with fewer dots than `ndots` try the search domains first. An
`AF_UNSPEC` lookup asks for `A` and then `AAAA` records.

When both families come back, the results are sorted by two of the RFC 6724
rules, not the whole algorithm: addresses this host cannot route to (checked
with a UDP `connect`, which sends nothing) go last, then higher precedence
first, so `::1` comes before `127.0.0.1` and IPv6 comes first only where it
works. Each reply must repeat the query's id and question before its records
are used, and each server gets one deadline for its answer. Service names
come from `/etc/services`. `gethostbyname` and `inet_ntoa` return per-thread
buffers.

Scoped IPv6 literals keep their zone (`fe80::1%2` or `fe80::1%eth0`) in
`sin6_scope_id`. The socket types follow glibc's table: `ai_protocol` alone
picks the matching type, and an impossible pair such as `SOCK_STREAM` with
UDP is `EAI_SOCKTYPE`. A numeric service above 65535 is `EAI_SERVICE`, as in
musl (glibc wraps it).

Against glibc on this machine the results are identical for `localhost`,
literals, `/etc/hosts` names, service names, the error codes and real DNS
names (same addresses in the same order), except that glibc lists
`127.0.0.1` twice for an `AF_INET` lookup of `localhost`.

`getnameinfo` goes the other way: the first `/etc/hosts` line with the
address, then a `PTR` query (`in-addr.arpa` or `ip6.arpa`; IPv4-mapped
addresses are asked as IPv4, as glibc does), then the numeric form unless
`NI_NAMEREQD`. `NI_NOFQDN` cuts the local domain, taken from the hostname or
from its `/etc/hosts` line. Link-local IPv6 addresses get `%` and the
interface name. A buffer that is too small gives `EAI_OVERFLOW` with the
same partial output glibc leaves. 236 cases (flags, families, ports, scopes,
short buffers, `AF_UNIX`) match glibc, and `NI_NOFQDN` matched it in
containers with and without a domain in the hostname.

## Time zones

The zone comes from `TZ` the way glibc reads it: unset means
`/etc/localtime`, empty means UTC, `:name` or a zone name loads
`/usr/share/zoneinfo/name`, and anything else is a POSIX string such as
`EST5EDT,M3.2.0,M11.1.0` or `<+0330>-3:30`. TZif files are read in their
64-bit form, and the POSIX rule in their footer covers times after the last
transition. The parsed zone is kept until `TZ` changes.

`localtime` and `mktime` print the same fields, offsets and zone names as
glibc for 653 times between 1900 and 2100 in 23 zones, including Lord Howe's
half-hour DST, Dublin's negative DST, Chatham, Kathmandu and southern
hemisphere POSIX rules (which, like glibc, count as DST all year before
1970).

`mktime` follows glibc for times that occur twice or not at all: it starts
from the offset of its previous result, a time in a spring-forward gap
becomes the one whose `tm_isdst` differs from the requested value (or the
DST one for `-1`), and a requested `tm_isdst` that does not match is
honoured with the offset of the nearest time that does, or one hour when
the zone has none. That gives the same answers as glibc for 22,320 calls
per zone, in 20 zones, around every transition hour of four years. TZif
files with type or name indices out of range are rejected, and a file that
could not be read because of a temporary error (no memory, too many open
files) is tried again on the next call.

## Formatting dates

`strftime` follows glibc's rules in the C locale, quirks included: the `_`,
`-`, `0`, `^` and `#` flags, field widths, the `E` and `O` modifiers (which
change nothing in the C locale), the ISO 8601 week and year in `%V`, `%G`
and `%g`, `%s` through `mktime`, and an unknown conversion copied as it was
written. A result that does not fit returns 0. A grid of 46 conversions
with 18 flag and width forms over 48 dates, plus out-of-range fields, gives
the same bytes and return values as glibc 2.42 in seven zones. The one known
difference: for a `struct tm` with no `tm_zone` and `tm_isdst` set, in a zone
without daylight time today, glibc names the zone after whatever time the
program last converted, while `std/libc` uses the zone's own names.

## Processes and terminals

`posix_spawn` starts the child the way glibc and musl do: `clone` with
`CLONE_VM | CLONE_VFORK` on a small stack of its own, so a large program
spawns without copying its page tables. All signals are blocked around the
`clone`; the child resets every caught signal to its default (a handler
would run in the parent's memory), applies the attributes (`SETSID`,
`SETPGROUP`, `RESETIDS`, scheduling, `SETSIGDEF`, `SETSIGMASK`) and the file
actions in order, and then calls `execve`. A failure is written to a
close-on-exec pipe, as in musl, so it reaches the parent even where
`CLONE_VFORK` is emulated with a plain fork (qemu-user); the parent reaps
that child and returns the error, so `posix_spawn` never reports success
for a program that did not start. `posix_spawnp` searches the caller's `PATH` like musl: `EACCES` wins
over `ENOENT` when no directory has the program. `popen` runs `/bin/sh -c`
through `posix_spawn`, closes the other `popen` streams in the child, and
`pclose` waits for that child.

`environ` is a real data symbol, so `extern: environ` in Salam or C code
reads the same array `getenv`, `setenv`, `putenv`, `unsetenv` and
`clearenv` use. `setenv` copies the array the first time it grows it and
notices when the program points `environ` somewhere else.
`setenv`, `putenv`, `unsetenv` and `clearenv` take one lock, so several threads
may call them. `getenv` takes it only when a name is not found in a threaded
program, to look again: `unsetenv` moves entries while it may be walking. An
array or value it can still be reading is never freed.

`tcgetattr` and `tcsetattr` convert between glibc's `struct termios` and the
kernel's. Speeds are the `B` codes (`B9600` is 13) as in musl and glibc
before 2.42; `cfsetspeed` also accepts the baud rate itself (`9600`).
Pseudo-terminals come from `/dev/ptmx`.

## Speed and size

`std/libc` is compiled the way a C library is: without Salam's runtime
checks (null pointers, overflow, bounds), in every build mode, so a
development build of a program does not pay for checks inside `strlen`.

- `strlen` on x86_64 and aarch64 first reads two unaligned words, only when
  16 bytes from the start stay inside one 4 KiB page, so short strings need no
  loop. Longer strings are read in aligned 16 byte blocks, and the string next
  to a page end takes aligned words. No load crosses a page. riscv64 uses the
  aligned path only.
- `strcmp` and `memcmp` read eight bytes at a time. `strcmp` and
  `memcmp` work out the answer from the first word that differs with bit
  masks instead of going back to single bytes.
- `memcpy`, `memmove` and `memset` move 32 bytes a round. On x86_64, a
  forward copy of 512 bytes or more uses `rep movsq` and a fill of 4 KiB or
  more `rep stosq`. Unlike `rep movsb`, these are fast on every x86_64 CPU,
  also where the hypervisor hides the `ERMS` flag, and also when source and
  destination overlap by a few bytes, as in `memmove` for `Vector.RemoveAt`.
- A block of up to 1 KB has no header: a 16 byte block takes 16 bytes. Arenas
  are 4 MiB, aligned to 4 MiB and cut into 64 KiB spans, each for one size
  class, and the first 64 bytes of an arena hold the class of every span, so
  `free` finds the class from the address. Blocks up to 256 KiB keep a 16 byte
  header. Bigger ones have a mapping of their own and start 16 bytes into a
  page, an offset the allocator never gives to any other block.
- `calloc` does not clear memory that comes fresh from `mmap`, which is
  already zero.
- `realloc` of a block bigger than 256 KiB moves its pages with `mremap`
  instead of copying.

The built-in linker removes the functions a program never calls (x86_64 and
aarch64; riscv64 keeps whole objects for now). It splits the code of every
Salam object at function boundaries and keeps only what `_start` reaches.
`.eh_frame` is split the same way, one piece per record: the unwind record
of a removed function goes with it, and `.eh_frame_hdr` lists only the
functions that remain, so debuggers and profilers still unwind. A hello
world is 45 KB (28 KB with `--release`), a static file that needs nothing
else; with `--libc=system` it is 22 KB plus glibc's shared libraries.

When the whole program is one module (`--release`, or `SALAM_PKG_CACHE=0`),
the native backend also skips the libc functions that `main` and the
startup code never reach before it compiles anything, so it does not spend
time on code the linker would drop. The functions the backend calls on its
own (`memcpy`, `memset`, the `__` helpers for wide division and soft float,
128-bit division) are always kept. A `--release` hello world builds in about
1.1 s instead of 2.2 s.

On the 46 programs in `benchmark/programs` (x86_64, an AMD EPYC virtual
machine, best of 5 runs pinned to one core), the time a program takes with
`--libc=salam` divided by the time with `--libc=system` has a geometric
mean of 0.98 in a default build and 1.02 with `--release`. Every program
prints the same output with both. Single programs range from 0.7 to 1.6,
and the same binary moves by 15% or more between runs on that machine,
so one row says little on its own. glibc's `memcpy` and `memset` are still
faster on short and medium blocks (they use vector registers).

## Limits today

- A static program cannot load shared libraries: `dlopen` and `dlsym` return
  null and `dlerror` says why, so `os.dl` reports `Supported()` as false.
  `link "dl"`, `link "rt"` and `link "util"` are accepted, since glibc 2.34
  moved those libraries into libc and `std/libc` has their functions.
- Only the C locale: `setlocale` accepts `""`, `C`, `POSIX` and `C.UTF-8`.
- Users and groups come from `/etc/passwd` and `/etc/group` only (no NSS,
  so no LDAP or systemd-homed accounts).
- No `/etc/nsswitch.conf`: hosts are looked up in `/etc/hosts` and DNS only,
  in both directions (`getaddrinfo` and `getnameinfo`).
- `link` libraries cannot be used: a C library is built against a C library.
- When a program uses a C function `std/libc` does not define, a
  `--libc=salam` link fails and the error names the function; the default
  `auto` builds that program with the system C library instead.

## Adding a function

Add it to the right file in `std/libc` inside the `export:` block, with the C
name and a C-compatible signature (`int` is a C `int`, `i64` a `long`, `u64`
a `size_t`, pointers as `void*` or `u8*`). Use the `_sys` helpers for system
calls and `_ret` to turn a negative kernel result into `-1` and `errno`. Keep
the code free of `str`, `Vector` and `println`: they allocate and may call
back into the function being written. Add the system call number to both
blocks at the top of `libc.salam`.
