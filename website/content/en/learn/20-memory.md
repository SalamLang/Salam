---
title: Values, references and memory
part: Larger programs
summary: Copies and sharing, copy and deep_copy, freeing memory, who frees a string, pointers and memcheck
seo_title: Values, references and memory management in Salam | Lesson 20
description: How memory works in Salam: structs and arrays are copied, a Vector or HashMap shares its storage, copy() and deep_copy(), reference parameters with &:, freeing with free and defer, who frees a returned string, pointers with mem.Allocate, and finding leaks with salam memcheck.
keywords:
lead: Salam runs without a garbage collector. Nothing is freed behind your back, and nothing is shared unless you can see why. This lesson shows when a value is copied, when it is shared, and who is responsible for giving memory back.
---

## Structs are copied {#copy}

When you put a struct into another variable, or pass it to a function, a copy is made, and changing the copy leaves the original alone. If a function has to change the caller's value, declare the parameter as a reference with `&:`. A reference also saves copying a large struct; the [functions lesson](/learn/functions/) has more on it.

{{example.mem-copy}}

## Arrays are copied, slices are views {#arrays}

A fixed array such as `int[3]` is a value too: assigning it or passing it as `int[3]` copies every element. A slice parameter, `int[]`, is a view of the caller's array, so writing through it changes the original. Choose the parameter type by what the function is allowed to do.

{{example.mem-array}}

## A Vector shares its storage {#share}

A Vector or a HashMap is a small header (where the items are, how many there are, how much room is left) that points at storage on the heap. Assigning one hands the whole buffer to the new name: `view := cart` is a move. From then on use `view`; touching `cart` again is `E259`, because two names would share one buffer, and growing the Vector through one of them can move the storage out from under the other (`E258`). That is why the example frees `view` and never uses `cart` again. When you need both names, or an independent value, take `cart.copy()` and free it like any other Vector.

{{example.mem-share}}

A HashMap behaves the same way, and so does a Vector inside a struct: copying the struct copies the header of its Vector, not the items.

## copy and deep_copy {#deep}

`copy()` gives new storage only for the outer container. When the items are containers themselves, as in a Vector of rows, the copy still shares every row. `deep_copy()` goes all the way down and copies the rows too. Change one seat in the original below: the shallow copy sees it, the deep copy does not.

{{example.mem-deep}}

Each copy has to be freed, and so does every container a deep copy made: that is why `free_grid` frees each row before the outer Vector, while the shallow copy, whose rows belong to the original, only frees its own storage. A struct gets `copy()` and `deep_copy()` too, built by the compiler from its fields.

## Freeing: free and defer {#free}

Numbers, booleans, plain structs and fixed arrays need no freeing. Anything that holds heap storage does: a Vector, a HashMap, a `dyn` box, and the strings described in the next section. The habit worth forming is to write `defer x.free()` on the line right after `x` is created, so it is freed when the function ends, whatever path it takes.

A function that builds and returns a container hands it over: from then on the caller owns it and frees it. Freeing a container frees its own storage, not what the items own, so a map of Vectors frees each Vector first.

{{example.mem-free}}

Look at how `by_class` adds a name. `groups.get(c)` returns a copy of the Vector's header, so pushing onto it and doing nothing else could leave the map holding the old length. Taking the Vector out, pushing, and putting it back with `put` keeps the map up to date.

## Who frees a string {#strings}

A string literal such as `"hello"` is part of the program and is never freed. A string that is built while the program runs lives on the heap. The rule in the standard library is simple: a function that returns a `str` returns a new string that the caller owns, on every path, so you free it with `mem.Free(s as void*)` when you are done. Follow the same rule in your own functions.

The compiler reports freeing a literal as `E378`, and freeing the result of a function that returns a non-empty literal on some path as `W378`.

A HashMap, Set, Counter or OrderedMap keeps the `str` pointer you give it as a key; it does not copy the text, just as a Vector does not copy the strings pushed into it. Free such a key only after the last use of the container (or use `.FreeAll()` when the container owns its keys), or remove the entry first. Freeing it earlier is reported as `W379`.

{{example.mem-str}}

- `tag` frees the result of `slug` after using it. Writing `ret "#" + slug(title)` instead would leave that string with no owner, and it would never be freed.
- Every `+` on strings makes a new heap string, so a chain like `a + b + c` leaves the middle result behind. Short-lived programs do not mind; a loop or a server that runs for days does. For text built-in pieces, use a `str.NewBuilder()`, take the result with `BufStr` and release the builder with `BufFree`.

## Pointers and mem {#pointers}

For raw memory and for C libraries, Salam has pointers: `i64*` points at an `i64`, `void*` is an untyped pointer and `null` is the empty one. `mem.Allocate(bytes)` returns a block of memory, `p[i]` reads and writes the i-th element, and `mem.Free` gives the block back. `size(T)` tells you how many bytes one element takes.

{{example.mem-pointer}}

Nothing checks a pointer for you: reading past the end of the block, or using it after `mem.Free`, is a bug that may not show up right away. Ordinary Salam code rarely needs pointers; reach for a Vector first. The [C interop lesson](/learn/c-interop/) shows where pointers are needed.

## What the compiler catches first {#compile}

Much of this is checked before the program runs. Using memory after it was freed is `E139`, and `E256` when only some paths free it first; freeing twice is `E140` or `E257`; returning a value that the function's own `defer` frees is `E141`; using a Vector after assigning it to another name is `E259`, and the compiler offers to add `.copy()` where it was handed over; a new string handed to another name, or a Vector captured by a lambda that outlives the function, is the same move (`E259`), and a move that happens only on some paths, in one branch of an `if` or in a loop, is `E347`; a local that owns heap memory and is not freed on some path is `E345`; keeping a copy of a Vector, or a pointer from `.ref()`, across a `push` that may move its storage is `E258`. Freeing a fresh `Vector<str>` (or a `HashMap` with owned keys or values) with `.Free()` alone leaks its elements the same way, so it is `E345` too (`W344` under `--ownership=warn`); call `.FreeAll()` to release the elements with the container — only when every element is an owned heap pointer (`str`, `T*`), and for a map only when the keys **and** values are — or free each owned element first (for a mixed map, only the owned entries) and then call `.Free()`. All of these stop the build. `--ownership=warn` turns the move and leak checks back into warnings (`W163`, `W346`, `W344`). A block from `mem.Allocate` that nothing frees, returns, stores or passes on is `W158`, and reading or writing past the end of such a block is `E146`. Each message names the line that freed or allocated the memory.

## Finding leaks with memcheck {#memcheck}

`salam memcheck app.salam` builds the program with debug information and runs it under a memory checker: Valgrind when it is installed, AddressSanitizer otherwise. When the program ends it reports memory that was never freed and any read or write outside a block, each with the line of Salam code that allocated it. `salam build app.salam --asan` builds the same AddressSanitizer check into an ordinary executable.

The string and pointer examples above run under `salam memcheck` with no errors. Run it now and then on your own programs, and always on anything meant to run for a long time.

## Rules of thumb {#rules}

- Structs and fixed arrays are values: assigning copies them. Use `&:` when a function must change the caller's value.
- Assigning a Vector or a HashMap moves its buffer: the old name must not be used again (`E259`). Use `copy()` or `deep_copy()` when you need an independent value.
- Whoever creates heap memory frees it, or hands it to someone who will. Write `defer x.free()` right after creating `x`.
- A `str` returned by a function belongs to the caller; free it with `mem.Free`. Never free a literal.
- Free what is inside a container before the container itself.
- Check long-running programs with `salam memcheck`.
