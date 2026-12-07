---
title: defer and function modifiers
part: Functions
summary: Running cleanup at the end of a block with defer, in what order and when, plus the pure, inline, noinline, noret and deprecated modifiers
seo_title: defer and function modifiers in Salam | Lesson 11 of the Salam course
description: The defer statement in Salam: cleanup order, defer on every return path, defer inside loops and blocks, when a deferred statement reads its values, freeing collections and closing files, and the pure, inline, noinline, noret and deprecated modifiers.
keywords:
lead: defer keeps cleanup next to the code that needs it, so it cannot be forgotten on an early return. The function modifiers tell the compiler how a function behaves, and some of them it checks for you.
---

## defer {#defer}

A statement written after `defer` does not run where it stands. It runs when the surrounding block ends. With several defers, the last one runs first, the way you undo steps in reverse order. The commonest use is releasing something right beside the line that acquired it.

{{example.defer}}

## Every way out {#exit}

A deferred statement runs whichever way the block is left: at its end, at a `ret` in the middle, or at a `break` out of a loop. That is the whole point. A function with several `ret` statements needs one `defer`, not a copy of the cleanup before each `ret`.

{{example.defer-return}}

The deferred line runs after the result has been worked out but before the caller gets it, so it is printed before `position:`. The same holds in `main`: a `ret 1` still runs `main`'s defers, which is why `os.Exit` is not allowed there.

## defer belongs to its block {#blocks}

A defer runs at the end of the block it is written in, not at the end of the function. Inside a loop that means at the end of every round, and inside an `if` at the end of that branch.

{{example.defer-blocks}}

So something acquired inside a loop body and deferred there is released before the next round starts, which is usually exactly what you want.

## When the values are read {#when}

A deferred statement reads its variables when it runs, not when the `defer` line is reached. If a variable changes in between, the defer sees the new value. To keep the value from the moment of the `defer`, copy it into another variable first.

{{example.defer-late}}

## Freeing collections {#free}

A `Vector` or a `HashMap` takes memory that you give back with `free()`. Write `defer x.free()` on the line right after creating it, and every path out of the function frees it, including the early `ret 0` here.

{{example.defer-free}}

The [collections lesson](/learn/collections/) covers `Vector` and `HashMap`, and the [memory lesson](/learn/memory/) explains what needs freeing and why.

## Closing files {#files}

The same pattern closes files. Check that the open worked, then defer the close straight away; the code that follows may return early without leaving the file open. Here `main` also defers deleting the temporary file, so it is gone when the program ends.

{{example.defer-file}}

A defer may call a function that returns a value, as `os.Remove` does; the value is simply dropped. There is no block form `defer: ... end`. When the cleanup takes several steps, put them in a function and defer the call.

## Function modifiers {#modifiers}

These words go before `func` and say something about the function. Some are promises the compiler checks, others are hints:

| Modifier     | Meaning                                                     | What the compiler does                                                     |
| ------------ | ----------------------------------------------------------- | -------------------------------------------------------------------------- |
| `pure`       | No side effects: the result depends only on the arguments   | Rejects printing, writing a global or calling an impure function inside it |
| `inline`     | Place the body at the call site                             | Takes it as a hint, useful for small functions called very often           |
| `noinline`   | Keep it a real call                                         | Takes it as a hint, handy when profiling or debugging                      |
| `noret`      | The function never returns, for example it ends the program | Treats code after a call to it as unreachable                              |
| `deprecated` | The function is obsolete                                    | Warns at every call (W013)                                                 |
| `pub`        | Visible outside its package                                 | See the [packages lesson](/learn/packages/)                                |

{{example.fn-mods}}

Add a `println` to `net_price` and the build stops with "'pure' function 'net price' cannot call 'println': it has side effects". That check is what makes `pure` worth writing: a pure function is safe to call anywhere, any number of times.

{{example.fn-noret}}

Called with an age of -3, `check_age` prints "error: impossible age -3" and the program exits with code 2. Because `fail` is `noret`, the compiler knows the call never comes back, and a statement written right after it is rejected as unreachable (E070). It does not check the body, though: a `noret` function that does return crashes the program, so make sure it always ends in `os.Exit` or another call that never returns. `old_total` is marked `deprecated`, so any call to it is reported as W013, and warnings are errors: the build stops until the caller moves to the replacement.

## Rules of thumb {#rules}

- Write the `defer` on the line right after you acquire the thing it releases.
- Defers run in reverse order, at the end of their own block.
- A deferred statement sees the values its variables have when it runs.
- Mark a function `pure` when it is, and let the compiler keep it that way.
- Use `noret` only for functions that really end the program.
