---
title: Working with C
part: Larger programs
summary: Calling C functions with extern, printf and other variadic functions, pointers and buffers, linking libraries, and handing Salam functions to C
seo_title: Calling C libraries from Salam | Lesson 22 of the Salam course
description: C interoperability in Salam: declaring libc functions with extern, variadic printf, matching C types, buffers with mem and u8 pointers, the NUL byte trap of str, link dynamic, static and framework, export blocks for callbacks such as qsort, and typed C function pointers.
keywords:
lead: Salam talks to C libraries directly, with no glue code and no wrapper generator. That puts the C standard library and every other library written in C within reach of a Salam program.
---

## extern {#extern}

Inside an `extern:` block, declare C functions with their parameter and result types, then call them like any Salam function. The declarations have no body: the code lives in the C library, and Salam only needs to know how to call it.

{{example.ffi-extern}}

The compiler trusts these declarations completely. If a declaration does not match the real C function, for example an `int` where C expects a `double`, nothing warns you and the program reads garbage, so copy each signature carefully from the library's header or manual page.

## Matching C types {#types}

| C                                         | Salam                             |
| ----------------------------------------- | --------------------------------- |
| `int`, `unsigned int`                     | `int` (`i32`), `uint` (`u32`)     |
| `long long`, `int64_t`, `uint8_t`, ...    | `i64`, `i64`, `u8`, ...           |
| `size_t`                                  | `usize`                           |
| `ssize_t`, `intptr_t`                     | `size`                            |
| `double`, `float`                         | `f64`, `f32`                      |
| `const char*` holding text                | `str`                             |
| `char*` or `unsigned char*` holding bytes | `u8*`, or `void*`                 |
| `void*`, `T*`                             | `void*`, `T*`                     |
| a function pointer                        | `void*`, or `extern func (...) R` |

A Salam `str` already ends with a zero byte, so it can be passed straight to any C function that wants a string.

## printf and other variadic functions {#printf}

A C function that takes a variable number of arguments, such as `printf`, is declared with `...` after its fixed parameters. The C format rules apply: `%d` for an `int`, `%f` for an `f64`, `%s` for a `str`, and widths such as `%-8s` and `%6.2f` for columns:

{{example.ffi-printf}}

Output from `printf` and from `println` comes out in the order the program wrote it, because Salam empties its own output buffer before calling a C function that writes. The `%-8s` padding counts bytes, not letters, so text in Persian or any other non-Latin script lines up differently; for anything but plain ASCII, `println` or the [fmt](/std/fmt/) package is the better tool.

## Pointers, buffers and the zero byte {#pointers}

Many C functions write into memory you give them. Allocate it with [mem](/std/mem/), pass the pointer, and free it when you are done; `defer` right after the allocation keeps that from being forgotten. Index a pointer like an array: `buf[i]` reads or writes one element.

{{example.ffi-buffer}}

Watch the middle of that output. A `str` ends at its first zero byte, so the five bytes `H i 0 ! !` turn into the two-byte string `Hi`, and nothing reports it: the rest is simply gone. Text from C is fine as a `str`; binary data such as images, compressed files or network packets is not. Keep binary data as a pointer and a length, and read it through the pointer, as the loop that adds up all five bytes does.

A C function that may return no string, such as `getenv` for a variable that is not set, returns a null pointer. Check it with `(value as void*) == null` before you use the value. A string returned by C belongs to the C library, so never free it yourself.

## Linking a library {#link}

Functions from the C standard library need nothing extra. For any other library, tell the linker which one to use with `link`, written before the `extern` block. The kind is always written out:

- `link dynamic "sqlite3"` links the shared library, like `-lsqlite3` in a C build
- `link static "z"` asks for the static library `libz.a`, which is copied into the program
- `link framework "Cocoa"` links a macOS framework

A bare `link "m"` is an error that names the three kinds. Since a framework exists only on macOS, wrap it in a compile-time `if`, as in this example, which links the C math library:

{{example.ffi-link}}

## export: Salam functions for C {#export}

Some C functions call you back. `qsort` sorts an array of any type, and asks a function of yours to compare two elements. A Salam function that C has to call goes in an `export:` block: it is then a real C function under its plain name, and `&name` is its address, which you pass where C expects a function pointer:

{{example.ffi-qsort}}

The comparison gets two `void*` pointers to the elements, casts them to `i32*` and reads them with `[0]`. The numbers have to sit in memory that C can reach, so the program copies them into a buffer from `mem`, lets `qsort` sort them in place, and reads the result back through the pointer.

An exported function is always an ordinary public C symbol, which brings a few rules:

- every function in the block needs a body; declarations without one belong in `extern`
- no variables, no generic functions, and no `...` parameters
- no `pub`, `inline` or `noinline`; only `deprecated`, `pure` and `noret` are allowed
- the name must be a single word, because it becomes the C name, and is best kept to Latin letters: the LLVM backend cannot emit a non-ASCII export name yet

## Calling through a C function pointer {#pointer}

The other direction works too. `(&name) as extern func (f64) f64` turns the address of a C function, or of an exported Salam one, into a typed value you can store, pass around and call. `extern func (...) R` is also a parameter type, so one Salam function can work with any C function of that shape:

{{example.ffi-pointer}}

A plain Salam function name used as a value is its address as an `i64`, which is what callback tables such as a web router take. For a `void*` slot, or for a cast to a typed C function, write `&name`.

On 32-bit Windows the Win32 API uses the `stdcall` calling convention. A pointer to such a function, for example an address from `GetProcAddress`, takes the type `extern stdcall func (...) R` so that the call matches it. On every other target the word changes nothing.

## Rules of thumb {#rules}

- Copy every C signature exactly; the compiler cannot check it.
- Use `str` for text and a pointer plus a length for bytes.
- Free what you allocate with `mem`, and nothing that C hands back unless its documentation says so.
- Check pointers that C may return as null before using them.
- Prefer the Salam standard library when it already covers the job: it does the C calls for you and works the same on every system.

> [!NOTE]
> Different systems sometimes need different C functions. The `extern` block can go inside a top-level `if SALAM_OS_WINDOWS:`, as shown in [Conditional compilation](/learn/compile-time/).
