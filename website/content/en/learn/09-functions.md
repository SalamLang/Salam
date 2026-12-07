---
title: Functions
part: Functions
summary: Declaring and calling functions, early return, default values, several results with tuples, recursion, overloads, reference parameters and main's exit code
seo_title: Functions in Salam | Lesson 9 of the Salam course
description: Functions in Salam: parameters and the result type, ret and early return, default values, returning several values with a tuple or a struct, recursion, overloading, reference parameters and the exit code of main.
keywords:
lead: Functions are named pieces of a program that take input and give back a result. They are how you break a program into small parts that each do one job, can be read on their own and can be used again.
---

## Declaring and calling {#define}

A function is declared as `func name(parameters): result type:` and its body ends with `end`. Every parameter is written as `name: type`, and `ret` hands the result back to the caller. A function that gives nothing back simply leaves out the result type.

{{example.fn-basics}}

The order of functions in a file does not matter: `main` may call a function that is declared further down. A call always needs its parentheses, even when there are no arguments.

## Returning early {#ret}

`ret` leaves the function at once, wherever it stands. That lets you deal with the bad cases first, each with its own `ret`, and keep the normal path at the bottom without deep nesting. In a function with no result type, a bare `ret` just leaves.

{{example.fn-early-return}}

> [!NOTE]
> A function with a result type must reach a `ret` on every path. If it can fall off its end, the compiler stops with E071 and asks for a final `ret`.

## Default values {#defaults}

A parameter with a default value is optional at the call. Put such parameters after the ones without a default.

{{example.fn-params}}

A default value must be a constant or built from globals; it cannot refer to another parameter, so `func box(w: int, h: int = w)` fails with "unknown identifier". Write an overload instead (see below). Arguments after the positional ones may be named, in any order: `box(h = 5)` fills the parameter `h` and leaves the others at their defaults. A named argument can skip a parameter whose default is a plain literal, and a positional argument cannot follow a named one. The compiler stops on an unknown name, a name given twice, or a required parameter that is missing.

## Inferring the result type {#infer}

Leave the result type out and Salam works it out from the `ret` statements. This is handy for short helpers; for a function others will call, writing the type out makes it easier to read.

{{example.fn-infer}}

## Returning several values {#results}

A function can return more than one value as a _tuple_. Write the result type as `(int, int)`, build the tuple with `ret a, b`, and take it apart at the call with `hours, minutes := split_minutes(135)`. Use `_` for a part you do not need, and put `mut` in front of a name you will change later. You must give one name for every part, or the compiler stops with E158.

{{example.fn-tuples}}

You can also keep the tuple whole and read its parts as `trip.0` and `trip.1`. A tuple works anywhere a type does: as a parameter, a struct field, or in `Vector<(int, str)>`. It prints as `(0, 45)` and two tuples compare with `==`.

When the parts deserve names that callers will read often, a small struct is still the clearer choice. Structs have a [lesson of their own](/learn/structs/); here all you need is that the fields are marked `pub` so that code outside the struct can read them.

{{example.fn-results}}

## Taking values apart {#destructure}

The same `:=` that takes a tuple apart also takes a struct apart, and the parts can nest. `Point { x, y } := p` declares `x` and `y` from the fields of the same names, `Point { x = px } := p` gives a field a different name, and `name, (a, b) := describe()` splits a tuple whose second part is itself a tuple. Put `mut` in front of a name you will change later, and use `_` for a part you do not need.

{{example.fn-destructure}}

## Recursion {#recursion}

A function may call itself. Each call gets its own copy of the parameters, and a recursive function always needs a base case, a condition where it returns without calling itself again. Here that is `n < 2`.

{{example.functions}}

This version of `fibonacci` is easy to read but slow: every call makes two more, so the work roughly doubles with each step of `n`. For large inputs, a loop that carries the last two values is far faster. Very deep recursion can also run out of stack, so prefer a loop when the depth grows with the size of the input.

## Overloading {#overload}

Several functions may share a name as long as their parameters differ, either in type or in number. Salam picks the right one from the arguments at compile time.

{{example.fn-overload}}

## Multi-word names {#names}

A function name can be several words, so that a call reads like a sentence. Every word is part of the name, so none of them may be a keyword: `func print line` or `func each item` is rejected because of `print` and `each`.

{{example.fn-multiword}}

## Reference parameters {#ref}

Parameters are copied by default, so changing one inside the function is invisible outside it. Write `&:` after the parameter name and the function works on the caller's own variable and can change it. The variable you pass should be declared `mut`. A reference parameter also saves copying a large struct on every call.

{{example.fn-ref}}

Prefer returning a value when you can: `score = next score(score)` shows what changes right at the call. Use `&:` when a function updates something in place, such as a struct or a `Vector`.

## Functions as values {#values}

A function can also be handed to another function. The bare name of a named function, without parentheses, is its address in memory, typed `i64`; that is the form C-style callback registries take. To pass a function to a parameter with a function type such as `func (int) int`, wrap it in a short anonymous function. The [next lesson](/learn/lambdas/) covers both.

## main and the exit code {#main}

`main` is where the program starts, and what it returns is the program's exit code. Falling off its end, or a bare `ret`, exits with 0, which means success. `ret 1` (or any other number) reports a failure to the shell or the script that started the program. Error messages go through `printerrln`, so they do not mix with the normal output.

{{example.fn-main-exit}}

With 20 ordered and only 12 in stock, the program would print the message to the error stream and exit with 1. The deferred line still runs either way. Calling `os.Exit` inside `main` is an error (E109), because it would skip `main`'s `defer` statements, while `ret` runs them. The [defer lesson](/learn/defer/) explains those.

## Rules of thumb {#rules}

- Give each function one job and a name that says what it does.
- Handle the bad cases first, each with an early `ret`.
- Return a tuple to give back a few related values, or a struct when the parts need names.
- Make sure every path of a function with a result type ends in `ret`.
- Report failure from `main` with `ret 1`, not with `os.Exit`.
