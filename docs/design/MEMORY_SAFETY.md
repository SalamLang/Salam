# Strict memory safety

Status: **phase 1, opt-in**. `--ownership=strict` enforces rules 3, 4 and 8
below, and `--ownership=strict-report` shows the same findings as warnings.
The promise in this document is the goal of all phases together. Strict mode
does not give it yet; see [What strict mode does today](#what-strict-mode-does-today).
[OWNERSHIP.md](OWNERSHIP.md) describes the checks that always run.

## Why

The checks in `OWNERSHIP.md` find bugs. When they cannot follow a value they
report nothing, because a false report on correct code was judged worse than a
missed bug. So a program without errors is not proven safe.

Strict mode turns that around: what the compiler cannot prove is an error.

## The promise

A program accepted in strict mode has no use after free, double free, invalid
free, leaked owned value, out-of-bounds access, uninitialized read or data
race, provided that these are correct:

- the compiler, including the frees its code generators emit by themselves;
- the functions marked `@trusted`, and `std/` and `compiler/` until they are
  migrated;
- external C libraries.

Not covered: a container that keeps growing while the program can still reach
it, deadlocks, and running out of memory or stack. Some correct programs are
rejected and need a small rewrite.

## The model

**Storage owns, parameters borrow, `ret` gives away.** There are no lifetimes
and no new keywords.

1. **Storage owns.** Fields, elements and globals own what they hold, and are
   dropped recursively. Storing moves the value, and `.Copy()` keeps both. A
   literal or borrowed `str` is copied when it is stored. `Free()` stays
   shallow, so calling it on a container with owned elements is an error.
   Operations that discard an element (`Clear`, `RemoveAt`, `Truncate`, `Set`,
   `Put` on an existing key, `Pop`) drop it or hand it over.
2. **Parameters borrow.** A function reads a parameter, or changes it through
   `&:`. Keeping it is a move, inferred from the body.
3. **References are temporary.** The results of `.Ref()`, iterators and `Get`
   of an owned element live in locals. A function returns a reference only into
   `this` or a parameter, and the caller then treats the result as part of that
   argument. The container cannot grow, be freed or be reassigned while a
   reference into it is in use.
4. **No overlap.** `&:` arguments do not overlap each other, `this`, or a
   global that the function touches.
5. **Unknown calls borrow.** A function value or `dyn` method may not keep or
   free its arguments. This is checked where the lambda or `impl` is converted.
6. **Threads.** A value that enters `spawn`, `go` or `pool` is moved, read-only
   or a sync type. A task cannot reach a plain `mut` global.
7. **Indices are proven.** `each`, `repeat v.Len() in i`, `if i < v.Len()` and
   `GetOr` are enough. An index that is not proven is an error.
8. **Raw memory is trusted code only.** `mem.*`, `void*`, pointer casts,
   pointer indexing and `extern` calls need `@trusted "reason"` on the function.
9. **Graphs use handles.** `Slab<T>` holds the values and links are handles
   with a generation number, so there are no pointer cycles to leak.

Signed overflow is trapped in strict builds, also with `--release`. A proof
about `a + b` would otherwise be false once the sum wraps.

A call to a `@trusted` function is assumed to borrow its arguments and to
return an owned value, unless its summary says otherwise. A call whose summary
is unknown is rejected.

## What strict mode does today

`compiler/semantic/sema_verify.salam` runs at the end of `SemaOwnPost`. It
walks each function in source order and treats every statement between a
reference and its last use as if it runs, so branches and loops are covered
without a control-flow graph. This is simple, and it rejects some correct code.

| Code | Rejects |
| --- | --- |
| E470 | raw memory outside a `@trusted` function |
| E471 | a reference that is stored, captured, or returned from the wrong place |
| E472 | a reference or element used after its container may change or free it |
| E473 | one value given twice to a call that changes it |

Not checked yet, so a program that strict mode accepts can still have these:

- leaks, and two struct copies that free the same field (phase 2);
- an element stored in a field, a global or a new struct, and used after its
  container is freed (phase 2);
- data races (phase 3);
- indices that are not proven, which still panic at runtime, or go unchecked
  with `--release` (phase 4);
- raw memory in the initializer of a global;
- `std/`, which is trusted, and the frees that the compiler inserts itself;
- the code generated for pages, which is recognised by the names `salamWs*` and
  `__salam_ro_*`, so user code should not use those names.

## Phases

| Phase | Content |
| --- | --- |
| 0 | this document, unknown markers are errors, the cost is measured |
| 1 | the verifier with rules 3, 4 and 8, `--ownership=strict` and `strict-report` |
| 2 | ownership of fields, elements and globals, recursive drop |
| 3 | function values, `dyn` and threads |
| 4 | proven indices |
| 5 | `Slab<T>`, `salam check --memory` |
| 6 | the default for user code, after one release of warnings |
| 7 | `std/` and `compiler/` migrated package by package |

The evidence is random testing: programs that strict mode accepts are generated
and run under the address sanitizer. Any report is a bug in the verifier. The
leak and thread sanitizers join with the phases that cover those errors.
