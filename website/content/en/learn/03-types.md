---
title: Types
part: Getting started
summary: Whole and decimal numbers, their ranges, overflow, booleans, characters, mixing types and conversion
seo_title: Data types in Salam | Lesson 3 of the Salam course
description: The data types in Salam: int, uint, i64, f64, str, bool and char, number bases and sizes, the range of every number type, what happens when a number overflows, why 0.1 + 0.2 is not 0.3, mixing types in arithmetic, converting with as, and turning text into numbers.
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

## The range of each number type {#ranges}

A type of `n` bits can hold `2**n` different values. A signed type splits them between negative and positive numbers, so it runs from `-2**(n-1)` to `2**(n-1) - 1`. An unsigned type starts at zero and runs to `2**n - 1`. In the tables, `2**7` means 2 to the power 7, the way Salam writes a [power](/learn/operators/#power).

| Signed type  | Persian          | Bits (bytes) | Smallest                                   | Largest                                   | Range                      |
| ------------ | ---------------- | ------------ | ------------------------------------------ | ----------------------------------------- | -------------------------- |
| `i8`         | `صحیح۸`          | 8 (1)        | `-128`                                     | `127`                                     | `-2**7` to `2**7 - 1`      |
| `i16`        | `صحیح۱۶`         | 16 (2)       | `-32768`                                   | `32767`                                   | `-2**15` to `2**15 - 1`    |
| `int`, `i32` | `صحیح`, `صحیح۳۲` | 32 (4)       | `-2147483648`                              | `2147483647`                              | `-2**31` to `2**31 - 1`    |
| `i64`        | `صحیح۶۴`         | 64 (8)       | `-9223372036854775808`                     | `9223372036854775807`                     | `-2**63` to `2**63 - 1`    |
| `i128`       | `صحیح۱۲۸`        | 128 (16)     | `-170141183460469231731687303715884105728` | `170141183460469231731687303715884105727` | `-2**127` to `2**127 - 1`  |
| `size`       | `اندازه`         | address wide | as `i64` on 64-bit, as `int` on 32-bit     | as `i64` on 64-bit, as `int` on 32-bit    | follows the target machine |

| Unsigned type | Persian            | Bits (bytes) | Smallest | Largest                                   | Range                      |
| ------------- | ------------------ | ------------ | -------- | ----------------------------------------- | -------------------------- |
| `u8`          | `طبیعی۸`           | 8 (1)        | `0`      | `255`                                     | `0` to `2**8 - 1`          |
| `u16`         | `طبیعی۱۶`          | 16 (2)       | `0`      | `65535`                                   | `0` to `2**16 - 1`         |
| `uint`, `u32` | `طبیعی`, `طبیعی۳۲` | 32 (4)       | `0`      | `4294967295`                              | `0` to `2**32 - 1`         |
| `u64`         | `طبیعی۶۴`          | 64 (8)       | `0`      | `18446744073709551615`                    | `0` to `2**64 - 1`         |
| `u128`        | `طبیعی۱۲۸`         | 128 (16)     | `0`      | `340282366920938463463374607431768211455` | `0` to `2**128 - 1`        |
| `usize`       | `اندازه مثبت`      | address wide | `0`      | as `u64` on 64-bit, as `uint` on 32-bit   | follows the target machine |

`int` and `uint` are 32 bits on every machine. Only `size` and `usize` change with the target: 8 bytes in a 64-bit program, 4 bytes in a 32-bit one. This program prints the ends of the fixed types:

{{example.types-limits}}

Up to version 0.7.5, write the smallest `i64` and `i128` with `as`, as the example does: there a bare `-9223372036854775808` is not read as an `i64`. A literal passed to a `u128` parameter needs `as u128` too.

## When a number does not fit {#overflow}

Going past either end of a type is called overflow. What happens next depends on the type and on how the program was built. Plain `salam run` and `salam build` make a development build, which checks signed arithmetic and stops the program:

`runtime error: signed integer overflow in addition at views.salam:2`

A build with `--release` leaves the check out, and the number wraps around to the other end and carries on without a word. `--no-overflow-trap` removes only this check from a development build. Do not build a program on that wrapping: treat signed overflow as a mistake, and when you want a number to wrap, use an unsigned type or the [wrapping functions](#overflow-checked).

| Operation                                              | Development build      | `--release` build                                                                                                                      |
| ------------------------------------------------------ | ---------------------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| `+`, `-`, `*` and `-x` on `i8` to `i64`, `int`, `size` | stops with an error    | wraps around                                                                                                                           |
| the smallest value of those types `/ -1` or `% -1`     | stops with an error    | `/` gives the smallest value again, `%` gives 0                                                                                        |
| `+`, `-`, `*` on unsigned types                        | wraps around           | wraps around                                                                                                                           |
| any overflow on `i128`                                 | wraps around, no check | wraps around                                                                                                                           |
| whole number `/` or `%` by zero                        | stops with an error    | no promise up to 64 bits: depending on the target it stops, crashes or gives a meaningless value; `i128` and `u128` stop with an error |
| decimal `/ 0.0`                                        | `inf`, `-inf` or `nan` | `inf`, `-inf` or `nan`                                                                                                                 |

Arithmetic is done in the type of its operands, so two `i8` values of 100 do not add up to 200: the sum is an `i8` too, and it overflows. `+=` and `++` follow the same rules.

A page counter stored in an `int` goes wrong after about two billion views, while the same counter in an `i64` keeps going. This example runs with `--no-overflow-trap` to show the wrapping. Without that flag, as in the online editor, it stops at the first addition.

{{example.types-overflow}}

So pick the type from the largest value you expect, not the first value you see. Use `i64` for counters, sizes of files, money in the smallest unit and time in milliseconds, and keep unsigned types for things that really are never negative, such as bytes.

### Casts and shifts {#overflow-casts}

These never stop the program, in any build:

- `as` from one whole type to another keeps the lowest bits: `200 as i8` is -56 and `-1 as uint` is 4294967295.
- `as` from a decimal to a whole type cuts the fraction off. A value outside the range becomes the nearest end of the target type, and `nan` becomes 0.
- A shift count is taken modulo the width of the left side, so on an `int`, `<< 33` is the same as `<< 1`. Bits pushed off the top are lost, and `1 << 31` is the smallest `int`.
- An `f64` too large for an `f32` becomes `inf`.

{{example.types-edges}}

### What the compiler catches first {#overflow-compile}

When the compiler can see the values, you do not have to wait for the program to run. Signed arithmetic up to `i64` that is certain to overflow is error E148, and arithmetic that can overflow is warning W149; see [values are checked before the program runs](/learn/rules/#values). This is why the example above passes its values through functions. A whole number divided by a written `0`, and a shift written wider than the type, are error E021, and `300 as u8` gets warning W154.

### Checked, wrapping and saturating arithmetic {#overflow-checked}

To decide for yourself, whatever the build, use the [math](/std/math/) package on `i64` values. `CheckedAdd`, `CheckedSub` and `CheckedMul` return `false` when the result does not fit. `WrappingAdd`, `WrappingSub` and `WrappingMul` always wrap. `SaturatingAdd`, `SaturatingSub` and `SaturatingMul` stop at the largest or smallest value.

{{example.types-checked}}

### The interpreter and JavaScript builds {#overflow-targets}

The table describes compiled programs. Two other ways of running Salam differ:

- The interpreter (`salam run --backend=vm`) and the online editor, which uses it, check signed overflow and division by zero like a development build. They do so even with `--release`; only `--no-overflow-trap` turns the overflow check off.
- A `--platform=js` build never stops on signed overflow, it wraps. Division by zero stops a development build, but with `--release` it may give 0 or another value instead. `usize` is not exact there above `2**53`, so use `u64` for large numbers.

## A literal takes the type it is given {#literals}

A whole number written in the code, or an expression made only of such numbers like `2 * 3` or `-5`, is accepted wherever a narrower integer type is expected, as long as the value fits: an argument, a struct field, an array element, an assignment, a returned value. `shade(200)` works for a `u8` parameter and `shade(300)` is an error, and so is any variable of a wider type, because only the written value is known to fit. A number that does not fit is a type error: E012 for an argument, E002 for an assignment, a field or a returned value. A number too large even for 128 bits is E423. Arithmetic keeps its own types.

{{example.type-literal-fit}}

## Decimal numbers {#floats}

A decimal literal such as `2.5` is an `f64`, and it can be written with an exponent: `1.5e3` is 1500. Printing uses the shortest form that reads back as the same number, so `10.0` prints as `10`. Decimal numbers are stored in binary, and most decimal fractions have no exact binary form:

{{example.types-float}}

That tiny error is why you should not compare decimal results with `==`; check that the difference is small enough instead. `f32` (also called `float`) saves memory but keeps only about seven digits, as the last line shows. For money, where every cent must add up, use the [decimal](/std/decimal/) package, or count in whole cents with an `i64`.

Both decimal types follow the IEEE 754 standard, and each reaches as far below zero as above it. The sizes below are approximate:

| Type           | Persian            | Bits (bytes) | Largest   | Smallest above zero | Digits kept    | Every whole number exact up to |
| -------------- | ------------------ | ------------ | --------- | ------------------- | -------------- | ------------------------------ |
| `f32`, `float` | `اعشار۳۲`, `اعشار` | 32 (4)       | `3.4e38`  | `1.4e-45`           | about 7        | `2**24`                        |
| `f64`          | `اعشار۶۴`          | 64 (8)       | `1.8e308` | `4.9e-324`          | about 15 to 17 | `2**53`                        |

Very close to zero, below about `1.2e-38` for `f32` and `2.2e-308` for `f64`, a number keeps fewer digits. A result too large for the type becomes `inf` or `-inf`, and a result with no meaning, such as `inf - inf`, is `nan`. Neither stops the program:

{{example.types-float-limits}}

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
- A whole number that does not fit the target wraps: `300 as u8` is 44. A decimal that does not fit becomes the nearest end of the target, as [above](#overflow-casts).
- A cast to the type the value already has is an error (E093 useless cast), so remove it.
- Text never becomes a number through `as`: `"42" as int` is an error. Use `to_int()`, below.

## Text and numbers {#text}

Numbers often arrive as text: typed by a user, read from a file, sent by a web form. `to_int()` and `to_float()` turn text into numbers, and `+` with a string on the left turns a number into text.

{{example.types-parse}}

Watch the third value: text that is not a number gives 0, with no error. If 0 is a value that could really appear, check the text first, for example with the digit tests in the [str](/std/str/) package. To write a number with a fixed number of decimal places, use `conv.FormatFloatPrec` from the [conv](/std/conv/) package.

> [!NOTE]
> Names for existing types (`type Age = int`) and brand new types built on them are covered in the [new types lesson](/learn/custom-types/).
