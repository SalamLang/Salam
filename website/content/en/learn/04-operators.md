---
title: Operators
part: Getting started
summary: Arithmetic, division and remainder, powers, comparison, logic, the ternary, compound assignment, bitwise flags and precedence
seo_title: Operators in Salam | Lesson 4 of the Salam course
description: Arithmetic, integer division and remainder, the power operator, comparison operators, logical and, or and not with short-circuit evaluation, the ternary, compound assignment, bitwise flags and the precedence table in Salam, with examples.
keywords: Salam operators, and or not, ternary, bitwise, operator precedence
lead: Operators work on values: they do arithmetic, compare things and join conditions together. Most of them look the way you expect; this lesson spends its time on the few places where they do not.
---

## Arithmetic {#arith}

`+ - * / %` behave as they do in mathematics, and `**` raises to a power. Multiplication and division happen before addition and subtraction, and parentheses change the order.

{{example.ops-arith}}

`+` also joins strings, and with a string on its left it turns a number into text: `"total: " + 5` is `"total: 5"`. The [strings lesson](/learn/strings/) has more.

## Division and remainder {#divide}

Dividing two whole numbers gives a whole number: `17 / 5` is 3, and `%` gives what is left over, 2. That pair is exactly what you need to split minutes into hours, to count how many tables a group needs, or to tell even numbers from odd ones.

{{example.ops-divide}}

Two details are worth remembering:

- Division cuts toward zero, so `-7 / 2` is -3, and the remainder takes the sign of the left side, so `-7 % 2` is -1. A test such as `n % 2 == 1` therefore misses negative odd numbers; `n % 2 != 0` catches them all.
- `%` also works on decimals, as C's `fmod` does: the result keeps the sign of the left number, so `-7.5 % 2.0` is `-1.5`, and `x % 0.0` is NaN. Dividing a whole number by a literal `0` is a compile error. A zero that turns up at runtime stops a development build with `runtime error: division by zero`, but a `--release` build does not promise that for types up to 64 bits, so test the divisor first; [when a number does not fit](/learn/types/#overflow) has the details.

## Powers {#power}

`**` raises a number to a power, and its result is always an `f64`, even for two whole numbers. That lets it handle `2 ** 0.5` and `2 ** -1`, but it means you convert with `as int` when you need a whole number back.

{{example.ops-power}}

`**` groups from the right, so `2 ** 3 ** 2` is `2 ** 9`, and it binds tighter than a leading minus, so `-2 ** 2` is -4, as in mathematics. For the same reason `**=` works on an `f64` variable but not on an `int` one, because the result would not fit back in.

## Comparison {#compare}

A comparison produces a `bool`. The operators are `==`, `!=`, `<`, `>`, `<=` and `>=`. Join conditions with `and` and `or`, and invert one with `not`.

{{example.ops-compare}}

Strings compare with the same operators. `==` checks that the text is the same, and `<` orders by character code, so every capital letter comes before every small one: `"Zebra" < "apple"` is `true`.

Comparisons do not chain. `1 < x < 10` compares the `bool` from `1 < x` with 10, and the compiler rejects it (cannot compare 'bool' and 'i32'); write `x > 1 and x < 10`.

## Combining conditions {#logic}

`and` and `or` stop as soon as the answer is known. If the left side of `and` is false, the right side never runs; if the left side of `or` is true, the same. That makes it safe to guard a risky check with a simple one, as the first `if` does here: the division only happens when `count` is not zero.

{{example.ops-logic}}

Only the third call to `check` ran. `not` binds tighter than any comparison, so `not count == 3` means `(not count) == 3` and is an error; write `not (count == 3)`, or simply `count != 3`. Salam has no `&&`, `||` or `!`; the compiler rejects them and names the word to write instead.

## The ternary operator {#ternary}

`condition ? a : b` gives `a` when the condition holds and `b` otherwise. Ternaries can be chained to pick from several ranges, and they read top to bottom: the first condition that holds wins.

{{example.ops-ternary}}

Both branches must have the same type: `n > 3 ? "big" : 0` is an error. A chain of more than three or four cases is usually clearer as a [match](/learn/match/).

## Changing a variable in place {#compound}

`+=`, `-=`, `*=`, `/=` and `%=` apply an operator and store the result back in the variable, which must be `mut`. `+=` also appends to a string. `++` adds one and `--` takes one away, and they are the only way to step a number by one.

{{example.ops-compound}}

This is the way to change a variable, and the compiler enforces it (error E162). To add or take away exactly one, write `n++` or `n--`: `n += 1`, `n = n + 1` and `n = 1 + n` are all rejected. For any other amount keep the compound form: write `n += 5` rather than `n = n + 5`, and `total *= rate` rather than `total = total * rate`. Statements that change nothing, such as `n = n`, `n += 0` or `n *= 1`, are rejected as well, and the message says to remove them. `n = other - n` and `n = n * a + b` are not self-updates, so they stay legal.

Used as a value, `i++` gives the old value and then adds one, which is why `j` is 6 while `i` ends at 7; `++i` adds first. Code is easier to read when `++` and `--` stand on their own line.

## Bitwise operators {#bitwise}

`&`, `|`, `^`, `~` and the shifts `<<` and `>>` work on the bits of a whole number.

{{example.ops-bitwise}}

Their everyday use is a set of yes or no options packed into one number, each option one bit. `|=` turns an option on, `&= ~` turns it off and `&` tests it. A shift right by 10 divides by 1024.

{{example.ops-flags}}

Parentheses in `(perms & WRITE) != 0` are optional: `&`, `^` and `|` bind more tightly than `==` and `!=`, as in Rust and Go, so `perms & WRITE != 0` means the same. Bitwise operators accept whole numbers only.

## Which operator goes first {#precedence}

From the tightest binding to the loosest. Operators on the same row are worked out from left to right, except `**`.

| Operators                | Example                                       |
| ------------------------ | --------------------------------------------- |
| `as`                     | `x / 2 as f64` converts only the 2            |
| `**` (right to left)     | `2 ** 3 ** 2` is 512                          |
| unary `-`, `~`, `not`    | `-2 ** 2` is -4                               |
| `*`, `/`, `%`            | `2 + 3 * 4` is 14                             |
| `+`, `-`                 | `1 << 4 + 1` is 32                            |
| `<<`, `>>`               | `1 << 2 < 5` is true                          |
| `&`, then `^`, then `\|` | `6 & 3 \| 8` is 10                            |
| `<`, `<=`, `>`, `>=`     | `1 \| 2 < 4` is true; `a < b < c` is an error |
| `==`, `!=`               | `flags & 8 == 8` tests a bit                  |
| `and`                    |                                               |
| `or`                     | `true or true and false` is true              |
| `? :`                    | `ok ? 1 : 2 + 10` is 1 or 12                  |

When you have to stop and think about the order, add parentheses. They cost nothing and the next reader will not have to think either.

> [!NOTE]
> Two plus or minus signs in a row, as in `a - -b`, is an error; write `a + b`, or put the inner expression in parentheses: `a - (-b)`. Your own types can define what these operators do; see the [new types lesson](/learn/custom-types/).
