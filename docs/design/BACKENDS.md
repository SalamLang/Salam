# Backend tiers

Salam has several ways to run a program. They do not all give the same
guarantees. This page says which backends are tier 1 and which are tier 2,
what each tier promises, and which known differences between backends exist
today, so nobody has to find them by accident.

The tiers describe how much testing a backend gets and how a bug in it is
treated. They are not a speed ranking. The tiers can change between releases
and a change is announced in the CHANGELOG.

## The backends

| Backend    | How to pick it                                                                            | What it does                                                                                                            |
| ---------- | ----------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- |
| native     | `--backend=native` (default on x86-64 and AArch64 Linux, Windows and macOS hosts)         | Writes machine code and the object file itself. See [NATIVE_BACKEND.md](../NATIVE_BACKEND.md)                           |
| LLVM       | `--backend=llvm` (default when the compiler has LLVM linked in and native cannot be used) | Emits LLVM IR and links with lld. See [LLVM_DEFAULT_BACKEND.md](../LLVM_DEFAULT_BACKEND.md)                             |
| C          | `--backend=c`, or `--cc=gcc`                                                              | Emits C and lets tcc, gcc or clang compile it. The C backend is the reference the test expectations are written against |
| JavaScript | `salam build --platform=js` or `--platform=web`                                           | Emits JavaScript for browsers                                                                                           |
| VM         | `salam run --backend=vm`, `salam exec`, `salam test --backend=vm`                         | The bytecode interpreter. `SALAM_VM=trace` traces it                                                                    |
| tree       | `salam run --backend=tree`, or `SALAM_VM=0`                                               | The tree walking interpreter                                                                                            |

Which one a plain `salam build` uses is described in
[LLVM_DEFAULT_BACKEND.md](../LLVM_DEFAULT_BACKEND.md) and
[PLATFORMS.md](../PLATFORMS.md).

## Tier 1: native, LLVM, C

A program that compiles must behave the same on every tier 1 backend. A
difference in output, exit code or crash behaviour between two tier 1
backends is a bug, and it is fixed in the backend that disagrees with the
language rules (not by documenting the difference).

What backs that promise:

- The test suite expectations (`.out` files) are held to the C backend, and
  `tools/bash/run-tests.sh` builds most sections with it unless
  `SALAM_BACKEND` is set.
- `tools/bash/backend-sweep.sh` runs the same programs on another backend and
  compares the output with those expectations. The native backend gate
  (`.github/workflows/native-backend-gate.yml`) runs it for `native` over the
  `general`, `features`, `basics`, `types`, `switch`, `match`, `data`,
  `editor-selected` and `stdlib` sections, and also checks that the compiler
  built by the native backend reproduces itself.
- The LLVM self-host gate (`.github/workflows/llvm-selfhost-gate.yml`) builds
  the compiler through the LLVM backend and checks the result runs.
- Both gates run on a manual dispatch or on a `release:` commit to main, not
  on every pull request.

Cross-compilation targets are covered by the platform table in
[PLATFORMS.md](../PLATFORMS.md); not every target is available on every
backend, and a build that asks for a backend that cannot do it fails with a
message that names the backend that can.

## Tier 2: JavaScript, VM, tree

These backends run Salam programs, but they are allowed to be narrower or
slower, and some programs are documented as unsupported on them.

- JavaScript is for browsers. It has no FFI (`extern` to native libraries),
  sockets, sqlite, threads, channels or atomics, a JavaScript array has no
  capacity separate from its length (`v.cap()`), and raw `mem.Allocate`
  pointers do not work. Programs that use those bail out at runtime. `i64`,
  `u64`, `i128` and `u128` are exact BigInts; `usize` and `size` are plain
  numbers, exact only up to 2^53. `SALAM_JS` is defined on this backend.
  Tests live in `tests/en/js`.
- The interpreters (VM and tree) run the same sources without a C compiler or
  linker. They are far slower than compiled code (the heavy `ml`, `nn` and
  `image` demos need minutes), refuse variadic `extern` functions, and stop
  a deep recursion with an error instead of overflowing the stack (see the
  limits below). TLS and SSH crypto runs too slowly for the default handshake
  deadlines. For TLS, raise `handshake_timeout_ms` on `tls.Config`,
  `tls.ServerConfig` or `transport.Settings`. The interpreters have their own
  test section, `tests/en/exec`.

The call depth limit of the interpreters is one call for each 16 KB of thread
stack (`INTERP_STACK_PER_FRAME` in `compiler/interp/interp.salam`):

- the main program: 32768 calls;
- a thread: 2048 calls;
- a thread from `thread.SpawnStack` that asks for more than 32 MB: the
  requested size divided by 16 KB, up to 512 MB. 64 MB gives 4096 calls.

A smaller request still gets 32 MB. When the system refuses a size, the
interpreter makes a smaller thread, with a lower limit. A function that uses
more than 16 KB of stack in one call stops earlier. On Windows the requested
size is not read, and in the browser the limit is 1000 calls. Deeper recursion,
such as 100000 calls on a 64 MB stack, needs a compiled backend.

A tier 2 bug is fixed when it is reported, but it does not block a release on
its own, and the documented limits above are not bugs.

## Known divergences

These are the differences between backends that exist today and are not
documented as intended. Each one reproduces with the installed 0.7.4
compiler. They are listed here so they can be fixed or promoted to a
diagnostic; when one is fixed it is removed from this list in the same pull
request.

### Reading a missing `str` from a `HashMap`

```salam
func main:
    m := HashMap {} as HashMap<str, str>
    s := m.Get("nope")
    println s.Len()
    ret 0
end
```

On native, LLVM and C the program dies with `fatal signal SIGSEGV`: the
missing key gives a null `str` and `.Len()` dereferences it. On the VM and
the tree interpreter it prints `0`. This is the larger pattern behind it:
none of the compiled backends checks a null dereference, while the
interpreters turn some of them into a clean result or error. Use `m.Has(k)`
before `m.Get(k)` for `str` values.

### A struct as a `HashMap` key

```salam
struct K:
    pub a: i32 = 0
end

func main:
    m := HashMap {} as HashMap<K, i32>
    m.Put(K { a = 1 }, 5)
    println m.Get(K { a = 1 })
    ret 0
end
```

The semantic analysis accepts this on every backend. Native and both
interpreters print `5`. The LLVM backend fails with an IR type error (a
struct passed where the integer hash expects an `i64`), and the C backend
generates C that does not compile (a struct passed to `salam_hash_int`).
Until it is fixed, use an `int` or `str` key.

### Backend coverage in CI

Only the native backend has a gate in the release flow that compares its
output with the C backend over the main test sections. LLVM is covered by its
self-host gate. A divergence on LLVM, JavaScript or the interpreters over the
other sections is found by running
`tools/bash/backend-sweep.sh <salam> <exec|js|llvm|native>` locally, which is
the first thing to run when a program behaves differently between two
backends.

## Reporting a backend bug

Say which backend (`--backend=...` or the platform), the smallest program
that differs, and what each backend printed. If the program compiles on the C
backend and prints something else on another tier 1 backend, it is a bug.
