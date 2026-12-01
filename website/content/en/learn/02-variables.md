---
title: Variables and constants
part: Getting started
summary: Declaring with :=, mutable variables, scope, globals, constants and naming rules
seo_title: Variables and constants in Salam | Lesson 2 of the Salam course
description: Declare variables with := in Salam, make them changeable with mut, understand block scope and shadowing, pick a value without mut, give a value an explicit type, use globals and compile-time constants, and follow the naming rules.
keywords: Salam variables, mut, const, scope, Salam tutorial
lead: Variables are names for values. In Salam a variable cannot be changed unless you say so, which heads off a whole class of quiet bugs.
---

## Declaring a variable {#define}

`:=` introduces a new name and gives it a value. The type comes from the value, so you do not have to write it: `"Maryam"` makes a `str` and `85` makes an `int`. From then on the type is fixed, and putting text into a number variable later is an error. Names can be several words, such as `book_price`.

{{example.variables}}

A variable always starts with a value. There is no way to declare a name now and fill it in later, so you never read a variable that holds leftover garbage.

## Changeable variables {#mutable}

A variable declared with `:=` never changes again. If you want to give it a new value later, write `mut` before the name and then assign with `=`. The shorthands `+=`, `-=` and `++` are there too.

{{example.var-mut}}

> [!NOTE]
> Salam is strict about this: if you declare something `mut` and never change it, or declare a variable and never use it, the program does not compile. The rule catches dead code and typos.

## Where a variable lives {#scope}

A variable exists from the line that declares it to the `end` of the block it was declared in. A name made inside an `if` is gone once the `if` closes, and using it afterwards is an "unknown identifier" error. Keep a variable in the smallest block that needs it.

{{example.var-scope}}

The second `if` declares its own `label`. That is allowed in an inner block, and it hides the outer one until the block ends; the outer `label` is never touched, as the last line shows. This is called shadowing, and it is easy to misread, so use a new name unless you really mean it. Declaring the same name twice in the same block is an error.

## Choosing a value without mut {#choose}

A common reason to reach for `mut` is a value that depends on a condition: declare it empty, then set it in each branch of an `if`. Most of the time the [ternary operator](/learn/operators/#ternary) does the same job in one line and the variable can stay unchangeable:

{{example.var-choose}}

With more than two cases, a [match](/learn/match/) expression plays the same role. Fewer `mut` variables means fewer places where a value can change behind your back.

## Choosing the type {#typed}

When you want a type other than the default, convert the value with `as`. A whole number is `int` (32 bits) by default and a decimal one is `f64`.

{{example.var-typed}}

Older Salam code wrote the type before the value, as in `age: int = 17`. That form was removed and is now a parse error that tells you to write `age := 17`, or `age := 17 as i64` when the type matters. The `name: Type` form lives on only for function parameters and struct fields.

## Global variables {#global}

Outside any function you can declare global variables with `mut` and constants with `const`; every function in the program can reach them. Here a global counts how many times a function has been called:

{{example.var-global}}

Globals go near the top of the file: after the `import` lines and the constants, and before any type or function. Use them sparingly: a value passed in as a parameter is easier to follow than one that any function might change.

## Constants {#const}

`const` declares a value that is fixed when the program is compiled. A constant can be computed from numbers and from other constants, so you can name the parts of a calculation instead of writing a bare `604800`. Constants also work inside a function, where they are visible only in that function.

{{example.var-const}}

The name of a constant has to be a single word: `MAX VALUE` is a parse error, so write `MAX_VALUE` or `MAXVALUE`. Global variables and ordinary variables may still have names of several words.

There is a difference between `:=` and `const` that matters once a variable holds several values, such as an [array](/learn/arrays/). `:=` fixes the name: it cannot be pointed at a whole new value, but the elements inside can still be changed. `const` freezes everything, elements included.

{{example.var-contents}}

Here a wrong reading is corrected in place even though `readings` is not `mut`. Writing `DAYS[2] = "Fri"` instead is an error, because a `const` is fully immutable.

## Naming rules {#naming}

- Names are made of English or Persian letters, digits and `_`, and may not start with a digit.
- Upper and lower case are different: `name` and `Name` are two variables.
- Keywords, such as `if`, `and`, `to` or `in`, cannot be used as names, and not as one word of a longer name either: `max to go` is rejected.
- A variable cannot share its name with a function in the same file, so a name always means one thing.
- Starting a name with `_` silences the unused variable error. The compiler advises against it for dead code, since the code stays in the program; keep it for values you really mean to ignore.

These are the errors you will meet most often while getting used to variables:

| Code                                  | Error | What it means                                          |
| ------------------------------------- | ----- | ------------------------------------------------------ |
| `x := 5` then `x = 6`                 | E013  | cannot reassign immutable variable 'x'; add `mut`      |
| `mut x := 5`, never changed           | E069  | declared 'mut' but never mutated; drop the `mut`       |
| `x := 5`, never used                  | E059  | unused variable 'x'                                    |
| `x := 5` twice in one block           | E001  | redefinition of 'x'                                    |
| `mut total := 0` then `total = "ten"` | E002  | cannot assign 'str' to 'i32'                           |
| `total := 5` next to `func total`     | E090  | 'total' is already the name of a function in this file |
