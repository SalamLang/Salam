---
title: Conditional compilation
part: Larger programs
summary: Code for each operating system and processor, build flags with -D, and debug-only checks, all decided while compiling
seo_title: Conditional compilation and platform flags in Salam | Lesson 21
description: Conditional compilation in Salam: if on SALAM_OS_WINDOWS, SALAM_OS_LINUX and SALAM_ARCH_X64, platform constants, SALAM_OS as a value, your own -D flags with defined(), -d constants, debug-only checks with SALAM_SAFE, and checking other platforms with --target.
keywords:
lead: Sometimes code has to differ a little between Windows, macOS and Linux, or between a debug build and a release build. Salam makes that choice while compiling, so the branch that does not apply is not in the program at all and costs nothing at run time.
---

## if at compile time {#if}

An `if` at the top level of a file, with a condition known while compiling, keeps only the branch that applies. Whatever is declared inside it, such as constants, globals, `extern` blocks or functions, exists only on the platforms where that branch is taken. Here each platform gets its own path separator, and the rest of the program uses `SEP` without caring where it runs:

{{example.comptime}}

A top-level `if` needs a condition the compiler can work out on its own. Writing `if count > 3:` at the top level is the error "top-level if condition must be a compile-time constant".

## The flags you get {#flags}

The compiler defines a set of `bool` flags that describe the machine the program is built for. One operating system flag and one processor flag are true, plus the family flags that go with them: Linux and macOS also set `SALAM_OS_UNIX`, Android sets `SALAM_OS_LINUX` as well, and macOS and the BSDs set `SALAM_OS_BSD`.

| Flag                                                      | True when building for                                      |
| --------------------------------------------------------- | ----------------------------------------------------------- |
| `SALAM_OS_WINDOWS`                                        | Windows, together with `SALAM_OS_WIN64` or `SALAM_OS_WIN32` |
| `SALAM_OS_LINUX`                                          | Linux and Android                                           |
| `SALAM_OS_MAC`                                            | macOS                                                       |
| `SALAM_OS_ANDROID`                                        | Android                                                     |
| `SALAM_OS_FREEBSD`, `SALAM_OS_OPENBSD`, `SALAM_OS_NETBSD` | each BSD                                                    |
| `SALAM_OS_BSD`                                            | macOS and the BSDs                                          |
| `SALAM_OS_UNIX`                                           | every Unix-like system, WebAssembly included                |
| `SALAM_OS_WASM`                                           | WebAssembly                                                 |
| `SALAM_ARCH_X64`, `SALAM_ARCH_X86`                        | 64-bit and 32-bit Intel and AMD                             |
| `SALAM_ARCH_ARM64`, `SALAM_ARCH_ARM`                      | 64-bit and 32-bit ARM                                       |
| `SALAM_ARCH_RISCV64`                                      | 64-bit RISC-V                                               |
| `SALAM_ARCH_WASM`                                         | WebAssembly                                                 |
| `SALAM_SAFE`                                              | any build made without `--release`                          |

A few more hold a value instead of `true` or `false`. `SALAM_OS` is text such as `"windows"`, `"linux"`, `"mac"`, `"android"` or `"freebsd"`, and `SALAM_ARCH` is `"x64"`, `"x86"`, `"arm64"`, `"arm"`, `"riscv64"` or `"wasm"`. A program compiled to JavaScript (`salam build --platform=js`, and the scripts of a page) gets `"js"` for both, and every `SALAM_OS_*` and `SALAM_ARCH_*` flag is `false` there, because the same code runs in any browser or under Node. `SALAM_VERSION` is the compiler version as text, such as `"0.5.0"`, and `SALAM_VERSION_CODE` the same version as a number, `500`. In a Persian program each of these names has a Persian spelling; the [glossary](/learn/keywords/) lists them all.

## Inside a function {#inline}

The same `if` works inside a function body. When its condition is made of these flags, the compiler keeps the branch that applies and throws the others away, exactly as at the top level. An `else` with a condition chains the platforms:

{{example.comptime-inline}}

Always give the platform branches an `else`. A function that does `if SALAM_OS_WINDOWS: ret ... end` and then carries on with the Unix code builds fine on Linux, but on Windows that `if` becomes "always return", and the code after it is error E070, unreachable code. With an `else` both builds are clean.

The branch that is kept is not a block of its own: what it declares stays visible after the `if`. You can write `user := "USERNAME"` in the Windows branch and `user := "USER"` in the other one, and use `user` below them.

## Flags as ordinary values {#value}

Outside an `if` these names are plain constants. You can print one, store it in a variable, use it in a `switch`, or mix it with a test that runs at runtime, as in `if SALAM_OS_WINDOWS and retries > 0:`, where only the second half is left for the running program:

{{example.comptime-value}}

What this program prints depends on the machine it is built for, so it is shown without its output. On a 64-bit Linux PC it prints `built for linux on x64`, then `family: linux`, `64-bit: true` and the version.

## Your own flags with -D {#define}

You can add flags of your own from the command line. `-DNAME` defines a flag that is `true`, and `-DNAME=value` one that holds text. `defined(NAME)` asks whether a flag was given at all:

{{example.comptime-define}}

That output comes from a plain `salam run`. With `salam run app.salam -DMODE=fast -DVERBOSE` the same program prints `samples: 10` and `verbose output is on`. This is the usual way to keep a feature, a test hook or extra logging out of the normal build.

Two details matter. At the top level a flag nobody defined counts as `false`, but inside a function an unknown name is still unknown: `if VERBOSE:` without `-DVERBOSE` is error E001. And comparing a missing flag with text, `MODE == "fast"`, is not a compile-time condition at all. Asking `defined(...)` first, as above, works in both places.

## Constants from the command line {#consts}

A flag decides which code is compiled. When all you want is a value, such as a port number or a build label, use `-d` instead: `salam build app.salam -dPORT=9090 -dLABEL=beta` gives the program the constants `PORT` and `LABEL`, as if the file said `const PORT := 9090`. The value is read as a number, or as `true` or `false`, when it looks like one, and as text otherwise; a bare `-dDEBUG` means `true`. The name must be written in capitals, and a constant the file declares itself wins over one given with `-d`.

## Features in salam.toml {#features}

Typing `-D` flags for every build gets old when one code base serves several sites. A project can write its choices down in the `[features]` table of `salam.toml`:

```
[features]
default = ["catalog"]
catalog = []
commerce = ["catalog"]
sms = []
order_sms = ["commerce", "sms"]
```

A feature is a name with the list of features it needs. `default` is the set that is on when you ask for nothing. `salam build`, `salam run`, `salam check` and `salam test` turn each feature that is on into the flag of the same name, exactly as if you had typed `-Dcatalog`, so the code tests it with a top-level `if catalog:`. Switch the set with options:

- `--features=sms,commerce` adds features to the default set. A feature brings in the ones it needs, so `commerce` also turns `catalog` on.
- `--no-default-features` starts from nothing instead of `default`.

A name that is not in the table is an error that lists the names the project has, and a feature that needs a name that does not exist is an error too. Feature names are written like any other name, so use `_` and not `-`. The text and the functions in the branch of a feature that is off are not in the program.

A `[profile.NAME]` table keeps a whole set of choices under one name: `features`, `default_features`, `debug`, `optimize` and `backend`. `salam build --profile=NAME` uses it, and an option on the command line still wins.

## Debug-only checks {#safe}

`SALAM_SAFE` is `true` in every build made without `--release`. That makes it the place for checks you want while developing and do not want to pay for in the program you ship:

{{example.comptime-safe}}

Binary search only works on sorted input. In the debug build the extra loop notices the unsorted array and says so, which explains why the second search misses a number that is there. Built with `--release`, the loop is not compiled at all and the program prints only the two results.

## Checking the other platforms {#check}

Because the branches that do not apply are thrown away before type checking, a mistake inside them stays hidden on your machine: a call to a function that does not exist, written in the Windows branch, compiles without a word on Linux. To check another platform without owning one, compile for it with `--target`:

- `salam obj app.salam --target=x86_64-windows-gnu` checks the Windows branches
- `salam obj app.salam --target=aarch64-apple-darwin` checks the macOS branches

`obj` stops once it has an object file, so it needs no linker or system libraries for that target, and every error it reports is a real one.

## Rules of thumb {#rules}

- Keep platform differences in one small place, such as a constant or a short function, and the rest of the program the same everywhere.
- Give every platform `if` an `else`, especially when a branch returns.
- Test your own flags with `defined(NAME)`, so a build without them still compiles.
- Before you share platform code, build it once with `--target` for each system you support.

> [!NOTE]
> To call a different C library on each system, put the `extern` declarations themselves inside a top-level `if`. The next lesson, [Working with C](/learn/c-interop/), starts from there.
