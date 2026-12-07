---
title: Types
part: Getting started
summary: Whole and decimal numbers, overflow, booleans, characters, mixing types and conversion
seo_title: Data types in Salam | Lesson 3 of the Salam course
description: The data types in Salam: int, uint, i64, f64, str, bool and char, number bases and sizes, what happens when a number overflows, why 0.1 + 0.2 is not 0.3, mixing types in arithmetic, converting with as, and turning text into numbers.
keywords: Salam types, int, f64, str, type conversion, overflow, static typing
lead: Salam is statically typed: the type of every value is known before the program runs, and the compiler will not let incompatible types mix.
---

## The basic types {#basic}

{{example.types-basic}}

| Type                       | Persian                                | What it holds                          |
| -------------------------- | -------------------------------------- | -------------------------------------- |
| `int`                      | `صحیح`                                 | A 32-bit whole number                  |
| `i8`, `i16`, `i64`, `i128` | `صحیح۸`, `صحیح۱۶`, `صحیح۶۴`, `صحیح۱۲۸` | A whole number of a fixed width        |
| `uint`, `u8` to `u128`     | `طبیعی`, `طبیعی۸` to `طبیعی۱۲۸`        | An unsigned whole number               |
| `f64`, `f32`               | `اعشار۶۴`, `اعشار۳۲`                   | A decimal number                       |
| `bool`                     | `منطقی`                                | `true` or `false`                      |
| `str`                      | `رشته`                                 | Text, in Unicode                       |
| `char`                     | `نویسه`                                | One character, such as `u'S'`          |
| `usize`, `size`            | `اندازه مثبت`, `اندازه`                | A number the width of a memory address |

Text has a lesson of its own, [strings and text](/learn/strings/). This one is about numbers, booleans and characters, and about moving values from one type to another.

## Number sizes and bases {#numbers}

Numbers can be written in base sixteen (`0xFF`), base two (`0b1010`) and base eight (`0o17`), and you can group the digits with `_` to make them readable.

{{example.types-ints}}

A whole number literal is an `int`, unless it is too big for one: `9000000000` becomes an `i64` on its own. `size` gives the size of a type in bytes:

{{example.types-size}}

An `int` runs from about minus two billion to plus two billion, an `i64` to about nine quintillion, an `i128` to about 1.7 times ten to the 38th. A `u8` holds 0 to 255, which is exactly one byte.

## When a number does not fit {#overflow}

If a calculation goes past the end of its type, the number wraps around to the other end and the program carries on without a word. When the compiler can see the values, as in `views += 1000` right after a large constant, it stops the build instead, so this example passes them through a function. A page counter stored in an `int` turns negative after about two billion views; the same counter in an `i64` keeps going. Unsigned types wrap at zero instead, so taking 5 from 3 gives a huge positive number.

{{example.types-overflow}}

So pick the type from the largest value you expect, not the first value you see. Use `i64` for counters, sizes of files, money in the smallest unit and time in milliseconds, and keep unsigned types for things that really are never negative, such as bytes.

## A literal takes the type it is given {#literals}

A whole number written in the code, or an expression made only of such numbers like `2 * 3` or `-5`, is accepted wherever a narrower integer type is expected, as long as the value fits: an argument, a struct field, an array element, an assignment, a returned value. `shade(200)` works for a `u8` parameter and `shade(300)` is an error, and so is any variable of a wider type, because only the written value is known to fit. Arithmetic keeps its own types.

{{example.type-literal-fit}}

## Decimal numbers {#floats}

A decimal literal such as `2.5` is an `f64`, and it can be written with an exponent: `1.5e3` is 1500. Printing uses the shortest form that reads back as the same number, so `10.0` prints as `10`. Decimal numbers are stored in binary, and most decimal fractions have no exact binary form:

{{example.types-float}}

That tiny error is why you should not compare decimal results with `==`; check that the difference is small enough instead. `f32` (also called `float`) saves memory but keeps only about seven digits, as the last line shows. For money, where every cent must add up, use the [decimal](/std/decimal/) package, or count in whole cents with an `i64`.

## Booleans and characters {#chars}

A `bool` is `true` or `false`, and every condition in Salam has to be one. There is no "truthy" number: `if count:` is an error (if condition must be bool, got 'i32'); write `if count != 0:`.

A `char` holds one character. `'A'` works for a single byte, such as an English letter or digit; anything else needs the `u` prefix, as in `u'م'`, and the compiler says so if you forget. Converting a character to `int` gives its Unicode code, and converting back goes the other way:

{{example.types-char}}

## Mixing types and converting {#cast}

Arithmetic may widen a value when nothing can be lost: an `int` with an `f64` gives an `f64`, and an `int` with an `i64` gives an `i64`. Going the other way is never silent. Storing an `f64` in an `int` variable, or passing an `i64` to an `int` parameter, is an error until you write the conversion with `as`.

{{example.types-mix}}

Dividing two whole numbers gives a whole number, with the fraction dropped. Convert one side first when you want the fraction:

{{example.types-cast}}

The rules of `as` in short:

- Decimal to whole cuts the fraction off toward zero: `3.9 as int` is 3 and `-7.9 as int` is -7. It does not round.
- A whole number that does not fit the target wraps: `300 as u8` is 44.
- A cast to the type the value already has is an error (E093 useless cast), so remove it.
- Text never becomes a number through `as`: `"42" as int` is an error. Use `to_int()`, below.

## Text and numbers {#text}

Numbers often arrive as text: typed by a user, read from a file, sent by a web form. `to_int()` and `to_float()` turn text into numbers, and `+` with a string on the left turns a number into text.

{{example.types-parse}}

Watch the third value: text that is not a number gives 0, with no error. If 0 is a value that could really appear, check the text first, for example with the digit tests in the [str](/std/str/) package. To write a number with a fixed number of decimal places, use `conv.FormatFloatPrec` from the [conv](/std/conv/) package.

> [!NOTE]
> Names for existing types (`type Age = int`) and brand new types built on them are covered in the [new types lesson](/learn/custom-types/).
