---
title: What the compiler insists on
part: Larger programs
summary: The strict rules of Salam, the error code for each, and how to fix them
seo_title: Compiler rules and error messages in Salam | Lesson 19 of the Salam course
description: The strict rules of the Salam compiler and the errors it reports: how to read a diagnostic, unused names, mutability, types and casts, missing returns and incomplete matches, dead code, the order of definitions, exit codes, and a table of the common error codes.
keywords:
lead: The Salam compiler catches a great many mistakes before the program ever runs. Every message says what is wrong, where, and usually how to fix it. This lesson goes through the rules behind the messages you will meet most.
---

## Why so strict? {#why}

Every error the compiler catches is an error that never reaches a user. That is why Salam treats as errors several things that other languages only warn about: a variable nobody reads, a `mut` that never changes, a branch that can never run. Warnings tend to pile up and get ignored; an error is fixed on the spot, so a Salam program that compiles has no such leftovers in it.

## Reading an error {#read}

A typical message looks like this:

`[SEMANTIC][ERROR] E013: cannot reassign immutable variable 'total'; declare it 'mut' to reassign it, or assign to its elements or fields instead (app.salam:3:5)`

- `E013` is the error code. It is the same in English and Persian, so it is the thing to search for.
- Then comes the problem, and after the semicolon the usual fix. Read the message to the end; the fix is often all you need.
- The end of the line gives the file, line and column: line 3, column 5 of `app.salam`.

Mistakes in the shape of the code, such as a missing `end` or a word that is not Salam, are reported by the parser instead. Those show the line itself with a caret under the spot, and often a `help:` line, for example `error: '&&' is not a Salam operator; write 'and'`. A Persian file gets its messages in Persian.

Fix the first error first. One mistake can cause others further down: misspell a name, and the compiler reports both the unknown name (`E001`) and the variable you meant, which is now unused (`E059`).

## Nothing unused {#unused}

A variable, parameter, private function or import that nothing uses is an error: `E059`, `E062`, `E066` and `E082`. Usually the right fix is to delete it, or to notice that you forgot to use it. Starting the name with `_` silences the error, but keep that for the one real case: a signature you do not control. Changing a variable is not using it: a variable that is only assigned or counted up (`=`, `+=`, `++`) and never read is `E059` too, and so is a private global of your program that no function reads (globals inside imported packages are not checked). Writes through a field, an index or a method call, such as `items.Push(1)`, count as a use. Here every handler must take a user and a text, and `Shout` has no use for the user:

{{example.rules-unused}}

Without the `_`, the compiler would say `E062: unused parameter 'user'`, and its message itself says to use `_` only when the signature is fixed.

## mut only where things change {#mutability}

A variable made with `:=` cannot be reassigned (`E013`). Add `mut` when it must change, and only then: a `mut` that never changes is also an error (`E069`). Adding to a Vector or a HashMap changes the data it points to, not the variable, so `push` works without `mut`. A value fixed for the whole program is a `const`.

{{example.rules-mut}}

## Types are never guessed {#types}

Salam does not convert between types behind your back. Putting a `str` where an `int` belongs is `E002` in an assignment and `E012` in a call, and a condition must be a real `bool`: `if items:` with a number is `E021`, so write `if items > 0:`. The two branches of `?:` must have the same type. Convert explicitly with `as`, but not when the value already has that type: `n as int` on an `int` is a useless cast, `E093`.

## Every path is checked {#flow}

The compiler follows every path through a function. A function that returns a value must return it on every path (`E071: function 'sign' can fall off its end`), a `match` on an enum must cover every member or have an `else` (`E080` names the missing ones), and code after a `ret` can never run (`E070`). The same goes for a condition that is always false (`E068`), an empty `if` branch (`E060`) and a statement whose value is thrown away, like `n + 1` on its own line (`E110`).

{{example.rules-flow}}

When a new member is added to `Light` later, every `match` that does not handle it stops compiling, which is exactly where you need to look.

## Values are checked before the program runs {#values}

The compiler also follows the values that move through a function: what a counter is on each pass of a loop, how many items a Vector holds after its pushes, whether a pointer can still be `null`. When a line is certain to go wrong, the build stops with an error that names the value: an index past the end (`E146: index out of bounds: 'i' is 3, but 'xs' has 3 elements (on pass 4 of the loop on line 3)`), a signed number that overflows its type (`E148`), a division by a value that is 0 (`E150`) or a read through a `null` pointer (`E152`). When it goes wrong only for some values, you get a warning instead (`W147`, `W149`, `W151`, `W153`), and a check such as `if i < xs.len():` before the line is enough to silence it. Values the compiler cannot see, such as a parameter or what a function returns, are never guessed at.

One case worth remembering: `repeat 0 to n in i:` counts up to and including `n`, so `repeat 0 to xs.len() in i:` reads one item past the end. Count with `repeat xs.len() in i:` or `each i, x in xs:` instead.

## Errors with throw, try and catch, and main's exit code {#exit}

A function that can fail says so in its signature: `throw` after the return type. It fails with `throw`, which takes an `Error` (or just a message). Every call to such a function is marked: `try` in front of the call passes the error on to the caller, which then has to be declared `throw` as well; a `try: ... catch e: ... end` block handles it, and the calls inside need no mark. `try f() catch value` gives a fallback instead. Nothing is hidden: you can see on every line where an error can come from, and `defer` still runs when one passes through.

{{example.rules-exit}}

Forgetting the mark is a compile error, `E155`, and `try` in a function that is not declared `throw` is `E156`. A bug such as an index out of bounds is not an error value: it stops the program, and `catch` does not see it. The [error package](/std/error/) lists the kinds of errors and what an `Error` carries.

The value `main` returns is the program's exit code: `ret 1` reports failure to the shell, and no `ret` means 0. Calling `os.Exit` inside `main` is `E109`, because it would skip the cleanup that `main` deferred.

## The errors you will meet most {#common}

| Code   | What you wrote                                                                   | What the compiler says                                                                                                           | The fix                                                                                              |
| ------ | -------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- |
| `E001` | A misspelled name                                                                | unknown identifier 'cuont'                                                                                                       | Correct the spelling                                                                                 |
| `E002` | `number = "five"`                                                                | cannot assign 'str' to 'i32'                                                                                                     | Use the right type, or convert with `as`                                                             |
| `E012` | `twice("4")`, `add(1)`                                                           | argument 1: cannot pass 'str' to 'i32'; 'add' expects 2 arguments, got 1                                                         | Match the function's parameters                                                                      |
| `E013` | `total := 0` then `total = 5`                                                    | cannot reassign immutable variable 'total'                                                                                       | Declare it with `mut`                                                                                |
| `E017` | `name.shout()`, `a.balance`                                                      | str has no method 'shout'; field 'balance' is private in struct 'Account'                                                        | Call a method that exists, or make the member `pub`                                                  |
| `E021` | `if items:`                                                                      | if condition must be bool, got 'i32'                                                                                             | Write a comparison: `if items > 0:`                                                                  |
| `E059` | `number := 5`, never read                                                        | unused variable 'number'                                                                                                         | Use it or remove it                                                                                  |
| `E060` | An `if` with an empty body                                                       | the 'if' branch is empty                                                                                                         | Fill it, or negate the condition with `not`                                                          |
| `E062` | A parameter the body never reads                                                 | unused parameter 'h'                                                                                                             | Remove it, or use `_` for a fixed signature                                                          |
| `E066` | A private function nothing calls                                                 | unused function 'helper'                                                                                                         | Call it or remove it                                                                                 |
| `E068` | `if false:`                                                                      | 'if' condition is always false: its body can never run                                                                           | Remove the dead branch                                                                               |
| `E069` | `mut number := 5`, never changed                                                 | variable 'number' is declared 'mut' but never mutated                                                                            | Remove `mut`                                                                                         |
| `E070` | A statement after `ret`                                                          | unreachable code                                                                                                                 | Remove it or move it up                                                                              |
| `E071` | A path with no `ret`                                                             | function 'sign' can fall off its end without returning a 'str' value                                                             | Add a final `ret`                                                                                    |
| `E080` | A `match` that skips a member                                                    | non-exhaustive match on enum 'Light': missing member Yellow                                                                      | Add the member, or an `else` arm                                                                     |
| `E082` | `import math`, never used                                                        | unused import 'math'                                                                                                             | Remove the import                                                                                    |
| `E084` | A `const` after a function                                                       | constant 'RATE' must be declared before any function or type definition                                                          | Move it to the top                                                                                   |
| `E087` | A struct after a function                                                        | 'P' must be declared before any function definition                                                                              | Move the types above the functions                                                                   |
| `E090` | A variable with a function's name                                                | 'total' is already the name of a function in this file                                                                           | Rename one of them                                                                                   |
| `E093` | `n as int` on an `int`                                                           | useless cast                                                                                                                     | Remove the cast                                                                                      |
| `E108` | An `import` after an `include`                                                   | 'import str' must come before every include                                                                                      | Put the imports first                                                                                |
| `E109` | `os.Exit(1)` in `main`                                                           | do not call os.Exit in main                                                                                                      | Write `ret 1`                                                                                        |
| `E110` | `n + 1` alone on a line                                                          | this statement has no effect                                                                                                     | Assign the result, or remove the line                                                                |
| `E162` | `n = n + 1`, `n += 1`, `n = n + 5`, `n = n`                                      | 'n = n + 1' is not allowed: write 'n++'; 'n = n + 5' is not allowed: write 'n += 5'; 'n = n' does nothing: remove this statement | Write `n++` to step by one, `n += 5` for any other amount, and remove statements that change nothing |
| `E251` | `done := true`, then `until not done:`                                           | the condition of this loop is always false, so its body never runs                                                               | Remove the loop, or fix the condition                                                                |
| `E252` | `running := true`, then `until running:` with no `break` and no call in the body | the condition of this loop is always true and nothing in its body can end it, so it never stops                                  | Change a value the condition reads inside the loop, or leave it with `break` or `ret`                |

A few mistakes are caught by the parser and have no code: `while` (the loop is `until`, see the [loops lesson](/learn/loops/)), `&&` and `||` (write `and` and `or`), a typed declaration like `n: int = 2` (write `n := 2`), and a reserved word used as a name, such as a parameter called `to`.

## A few hints {#tips}

- Fix the first message first, then build again; many of the later ones disappear with it.
- Read every message to the end. The part after the semicolon is usually the fix.
- Do not reach for `_` or `pub` to make an error go away. The compiler is pointing at code that is dead, unfinished or in the wrong place.
- Search the code, such as `E071`, rather than the wording: the code is the same in every language.
- Run `salam format` before chasing order errors; it moves many definitions into place for you.
