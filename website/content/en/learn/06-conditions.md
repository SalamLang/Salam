---
title: Conditions
part: Control flow
summary: if, else cond and else, the short else form, and and or, early returns, comparing floats and the rules a condition follows
seo_title: if and else in Salam | Lesson 6 of the Salam course
description: Conditions in Salam: if, else cond and else, one line conditions, the short else form, short-circuit and and or, choosing a value, early returns, comparing floats safely and the rules a condition has to follow.
keywords:
lead: Conditions are how a program decides, from its data, which way to go. Salam keeps them strict: a condition is always a real bool, and the compiler points out branches that could never run.
---

## if, else cond, else {#if}

The body of an `if` runs only when its condition holds. Test further conditions with `else cond:`, and cover everything that is left with `else`. The conditions are tried from the top, and only the first one that holds runs, so put the narrowest test first.

{{example.conditions}}

A score of 95 is also at least 70, but the program prints only `excellent`: once a branch has run, the rest are skipped.

## Short conditions, and joining them {#inline}

A short condition fits on one line, with `end` at the end of the line. Join several conditions with `and` and `or`.

{{example.cond-inline}}

## Comparisons and chained conditions {#words}

In English Salam comparisons are written with the symbols `==`, `!=`, `<`, `>`, `<=` and `>=`; the word forms belong to Persian Salam. The example also shows how a chain continues: `else` followed directly by a condition, with no `if` after it.

{{example.cond-words}}

## and, or and not {#logic}

`and` and `or` stop as soon as the answer is known. If the left side of `and` is false, the right side is never evaluated, and the same goes for `or` when the left side is true. That makes the left side a guard for the right: test that a count is not zero before dividing by it, or that an index is in range before reading the array.

{{example.cond-short}}

`not` binds tighter than a comparison. `not stock > 5` would mean `(not stock) > 5`, which is an error because `stock` is not a `bool`. Write `not (stock > 5)`, or simply `stock <= 5`. There is no `&&`, `||` or `!` in Salam; the compiler names the word to write instead.

## Choosing a value {#value}

A variable declared inside a branch disappears at that branch's `end`. When each branch decides a value, declare the variable with `mut` before the `if` and assign it in the branches. For a choice between just two values, the ternary operator `condition ? a : b` is shorter, and both sides must have the same type. The same choice can be written with words as an expression, `if condition: a else: b end`, which may span several lines and chains with `else condition2: c`; the final `else` is required.

{{example.cond-scope}}

The same chain, written as one value with the `if` expression:

{{example.cond-if-expr}}

## Returning early {#guard}

Deeply nested ifs are hard to read. Inside a function, check for each problem in turn and `ret` as soon as one is found. What is left at the bottom is the normal case, with no nesting at all.

{{example.cond-guard}}

## Comparing floats {#float}

Most decimal fractions cannot be stored exactly in binary, so a little rounding error creeps into arithmetic. `0.1 + 0.2` comes out as `0.30000000000000004`, and `==` against `0.3` is false. Compare floats by asking whether their difference is small enough. For money, keep amounts in whole units (cents, rials) as integers, or use the [decimal](/std/decimal/) package.

{{example.cond-float}}

## The rules a condition follows {#rules}

- A condition has to be a `bool`. `if number:` is an error; write `if number != 0:`.
- `if x = 3:` is an error that tells you to write `==` (or `eq`).
- `if x == 1 or 2:` is an error too, because `2` is not a `bool`. Write `x == 1 or x == 2`.
- A condition that is always true, or always false, such as `if 2 > 1:`, is rejected, because one of the branches would never run.
- No branch may be empty. Instead of an empty branch, invert the condition with `not`.
- A variable declared inside a branch cannot be used after the branch's `end`.

> [!NOTE]
> When one value is compared against many possible cases, a long `else cond:` chain gets tiresome. The next lessons cover [loops](/learn/loops/), and then [match and switch](/learn/match/), which are made for exactly that.
