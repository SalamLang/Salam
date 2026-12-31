---
title: Your first program
part: Getting started
summary: The entry point, running a program, printing output, exit codes, input, comments and the shape of a program
seo_title: Your first Salam program | Lesson 1 of the Salam course
description: Write and run your first Salam program: the main function, the salam commands, println and print, standard error, exit codes, reading input, comments, the order of a source file, and the first errors you are likely to meet.
keywords: first Salam program, hello world Salam, learn Salam, Salam tutorial
lead: In this lesson you write and run your first Salam program, learn the handful of commands you will use every day, and get a feel for what Salam code looks like.
---

## Hello, world {#hello}

Every Salam program starts at `func main`, the first thing that runs. A block opens with a colon (`:`) and closes with `end`, and indenting the lines inside it keeps the code readable. Text goes between double quotes, and `println` takes its value without parentheses.

In an English file the function is always `main`; in a Persian file it is always `ریشه`, never «اصلی». A function with another name compiles but does not run: you get "entry point is missing". The program needs no `package` line either.

{{example.hello}}

## Running a program {#run}

Save your code in a file with a `.salam` extension, say `hello.salam`. `salam run hello.salam` compiles it and runs it straight away. If you want a standalone executable instead, use `salam build hello.salam` and a native binary appears next to your source. You can also run every example here in the [online editor](https://editor.salamlang.ir/#lang=en) without installing anything.

| Command                                              | What it does                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| ---------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `salam run hello.salam`                              | Compiles the program, runs it, and keeps nothing afterwards                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `salam build hello.salam`                            | Builds a native executable named `hello` that runs without Salam installed                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `salam build hello.salam --target=x86_64-linux-musl` | Builds a fully static Linux executable that needs no C library on the machine it runs on, for Docker `scratch`, Alpine or an old distribution. A plain `salam build` on Linux (x86_64, aarch64, riscv64) is static too, as long as neither `--libc` nor `SALAM_LIBC` chooses another C library (with the system one the file can be dynamically linked): it uses Salam's own C library, and falls back to the system C library only for a program that links a C library or calls a C function Salam's library lacks. Such a program, built on a host with glibc 2.34 or newer, needs glibc 2.34 or newer to start |
| `salam run hello.salam --backend=vm`                 | Runs the program in the interpreter, with no C compiler involved                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `salam format hello.salam`                           | Rewrites the file in the standard layout; `--check` only reports                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `salam translate fa hello.salam`                     | Writes a Persian copy, `hello.fa.salam`; `translate en` goes the other way                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `salam new shop`                                     | Creates a project folder `shop` with a `main.salam` and a `salam.toml` inside; `salam run` in that folder runs it                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `salam add github.com/owner/repo`                    | Adds a package from GitHub to the project; `remove`, `update` and `deps` manage the rest (see [packages](/learn/packages/#remote))                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| `salam version`                                      | Prints the version of the compiler                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| `salam upgrade`                                      | Upgrades the compiler and its standard library to the newest release; `--check` only reports whether one is out                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| `salam upgrade-std`                                  | Updates only the standard library from GitHub (`main` by default, or a branch, tag or commit); the compiler stays as it is. `--check` only reports whether it changed                                                                                                                                                                                                                                                                                                                                                                                                                                              |

## Printing output {#print}

`println` prints its values and moves to the next line; `print` stays on the same line. Separate several values with commas and Salam writes them out with one space between them.

{{example.start-print}}

Any value can be printed as it is: whole and decimal numbers, `true` and `false`, the result of a calculation, even a whole list. Here is a small receipt:

{{example.start-values}}

Three rules cover nearly every printing mistake:

- No parentheses around the values: `println "hi"`, not `println("hi")`.
- A comma between every two values: `println "a", "b"`. Leaving it out is an error, not a joined string.
- `println` always needs a value. For an empty line write `println ""`.

For error messages use `printerrln` and `printerr`. They write to standard error, so they stay out of the program's real output and survive being piped elsewhere: with `salam run app.salam > out.txt`, the normal lines land in the file and the errors still show on screen.

{{example.start-stderr}}

## Exit codes {#exit}

When a program ends it hands the operating system a number, its exit code. Zero means success and anything else means something went wrong; scripts and build tools read it to decide whether to carry on. Give `main` the return type `int` and the value you `ret` becomes the exit code. A plain `func main:` that simply reaches its `end` exits with 0.

{{example.start-exit}}

With 820 MB free the check passes and the program returns 0. Change `free_mb` to 300 and it prints the message to standard error and exits with 1, which you can see with `echo $?` right after running it in a Unix shell.

## Reading input {#input}

`input` reads one line from the user and gives it back as a string. Like `print` it takes no parentheses, and it always wants a prompt, which it prints before reading. If you do not want one, write `input ""`. What comes back is always text; when you need a number, convert it with `to_int()` (or `to_float()` for decimals):

{{example.start-input}}

Store the answer in a variable first and use the variable afterwards: `input` may not appear inside another expression, so `println input "Name: "` and `if input "Go? " == "y":` are error E296. It may only be written as `name := input "..."` or `name = input "..."`.

If the user types something that is not a number, `to_int()` gives 0 rather than stopping the program, so check the value before trusting it. This example waits for a person at the keyboard, which is why it shows no output here.

## Comments {#comments}

Anything after `//` to the end of the line, and anything between `/*` and `*/`, is a comment and is not run.

{{example.start-comments}}

Block comments nest: a `/* ... */` inside another one is fine, so you can wrap a stretch of code that already contains a block comment to switch it off for a moment.

## One line blocks {#one-line}

When the body of a block is short, you can put the whole thing on one line:

{{example.start-oneline}}

## The shape of a program {#shape}

A real program is more than `main`. A source file is read from the top, in this order: `import` lines for libraries, then constants, then global variables, then your own types, then functions. Functions can call each other in any order, so `main` is free to sit at the top and use helpers that are written further down.

{{example.start-shape}}

`import str` brings in the string library, and `str.Repeat` is one of its functions; the [packages lesson](/learn/packages/) covers libraries properly. A constant below a function, or an `import` below a constant, is a compile error that tells you where to move it.

## When the compiler says no {#errors}

Salam checks a lot before it runs anything, and it points at the exact line and column with a message that says what to do. These are the ones a beginner meets first:

| You wrote                       | The compiler says                                               |
| ------------------------------- | --------------------------------------------------------------- |
| `println("hi")`                 | print arguments must not be wrapped in parentheses; remove them |
| `println` on its own            | print needs a value: write 'println ""' for an empty line       |
| `println "a" "b"`               | expected ',' between the values to print                        |
| `x := 5`, and `x` is never used | E059: unused variable 'x'                                       |
| `a && b`                        | '&&' is not a Salam operator; write 'and'                       |

Read the first message first: one mistake can cause a few more errors below it, and those usually go away once the first is fixed. The [compiler rules lesson](/learn/rules/) explains the stricter checks and why they help.

> [!NOTE]
> Salam is bilingual: every program on this site can also be written with Persian words. The [keyword lesson](/learn/keywords/) has the full table.
