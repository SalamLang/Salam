---
title: Loops
part: Control flow
summary: repeat with a count, a range and a step, the until loop and its traps, loops that end with break, each over arrays, vectors, maps and strings, nested loops, break N and continue
seo_title: Loops in Salam: repeat, until and each | Lesson 7 of the Salam course
description: Loops in Salam: repeat with a count, a range and a step, counting down and the empty-range trap, the until loop, do-while style loops with break, each over arrays, vectors, maps, the characters of a string and its bytes, nested loops, and break, break N and continue.
keywords:
lead: A loop does something several times: a fixed number of times, over a range, while a condition holds, or once for every item in a list. Salam has three loop words, repeat, until and each, and each one fits a different job.
---

## repeat {#repeat}

`repeat 3:` runs the body three times. Add `in i` to get a counter called `i` that starts at zero, so `repeat 4 in i` gives 0, 1, 2 and 3. The count may be any whole number expression, such as a variable or `v.len()`, and a count of zero runs the body no times at all. `repeat 1 to 10` walks a range with both ends included, `by 3` sets the step, and if the start is greater than the end the loop counts down.

{{example.loop-count}}

The counter belongs to the loop: assigning to `i` inside the body is a compile error, so the loop always runs the number of times its header says.

## Ranges and steps {#range}

The step after `by` is always written as a positive number, even when the loop counts down: the bounds alone decide the direction, so `repeat 10 to 1 by 3` gives 10, 7, 4 and 1. The step may be a variable. A step of `0`, or a negative number written in the code such as `by -2`, is a compile error (E063). A step held in a variable is only known at runtime and is not checked: if it turns out negative, the loop quietly runs zero times.

{{example.loops}}

The direction is decided when the loop starts, from the values the bounds have at that moment. That leads to a trap when a bound is a variable. `repeat from to 1` counts down from 3 as expected, but when `from` is 0 the start is below the end, so the loop counts _up_ and prints `0 1` instead of nothing:

{{example.loop-range-trap}}

If the start can fall below the end, guard the loop with an `if`, as `safe_countdown` does.

## Ranges as values {#range-value}

`a to b` is a value too, not only a loop header. `r := 3 to 7` makes a `Range<T>` with the fields `lo` and `hi` and the method `Contains`, and `each i in 1 to 5:` walks it. Both ends are included, and a range whose end is below its start counts down, the same way `repeat a to b` does.

`repeat a downto b` is the explicit way to count down: it only counts down, so it runs zero times when `a` is below `b`. That makes it the safe form when the end is computed, because `repeat 0 to n - 1` quietly counts down when `n` is 0.

{{example.loop-range-value}}

## The until loop {#until}

`until condition:` repeats **for as long as the condition holds**, and stops once it becomes false. It is the loop other languages call `while`, and `while` is accepted as another spelling of `until` (in Persian `مادام`), so use whichever reads better; the rest of this lesson says `until`. So write the condition the way you want the loop to carry on: `until n != 0` keeps going while `n` is not zero. Reach for `until` when you do not know in advance how many turns are needed.

{{example.loop-until}}

The same loop with the word `while`:

{{example.loop-while}}

The condition is checked before every turn, including the first. That is why `digit_sum(0)` gives 0: the body never runs. It is also why an inverted condition is dangerous. Write `until n == 0` by mistake and the loop runs zero times, with no error at all. When a loop seems to do nothing, check which way round its condition is before anything else.

## Loops that end with break {#forever}

Sometimes the place to decide whether to stop is the middle or the end of the body, not the top. Write `until true:` and leave with `break` where the decision falls. This is also how to write a loop that runs at least once, which other languages call do-while. The example pages through 23 search results, 10 to a page, and stops after the page that holds the last result.

{{example.loop-forever}}

`until false:`, on the other hand, is a compile error, because its body could never run.

## each ... in {#each}

`each item in list` walks every element of an array, a vector or a map. The form `each index, item in list` gives you the position as well.

{{example.loop-each}}

A map always needs two names, `each key, value in map`, and a name you do not need is written `_`, because an unused loop variable is an error. The loop variable is a copy of the element and cannot be assigned. To change the elements themselves, take the index and write through it, as the price update below does.

{{example.loop-each-map}}

A map is walked in its own internal order, not the order the keys were added, so do not rely on that order; this example only adds things up.

## Everything each can walk {#each-all}

`each` works the same way on every kind of sequence. The first name is optional and gives the position (or the key, for a map); the last name is the item.

| Walk                       | Write                                             | The item is               | The first name is            |
| -------------------------- | ------------------------------------------------- | ------------------------- | ---------------------------- |
| An array or a slice        | `each x in xs:`, `each i, x in xs:`               | the element               | the index, from 0            |
| A vector                   | `each x in v:`, `each i, x in v:`                 | the element               | the index, from 0            |
| A map                      | `each k, v in m:` (both names required)           | the value                 | the key                      |
| The characters of a string | `each ch in s:`, `each i, ch in s:`               | one character, as a `str` | the character number, from 0 |
| The bytes of a string      | `each b in s.bytes():`, `each i, b in s.bytes():` | one byte, as a `char`     | the byte position, from 0    |

{{example.loop-each-all}}

A string is walked by character, not by byte, so Persian, Arabic, Chinese and emoji come out whole: `"سلام"` is four turns even though it is eight bytes. Each character is a short `str` you can compare with `"س"` or join onto other text, and the whole string is read only once, from start to end. Use `s.bytes()` when you work with raw data such as a checksum or a file format. The [strings lesson](/learn/strings/) has more on bytes and characters.

## Nested loops {#nested}

A loop inside another loop runs completely for every turn of the outer one. Here the outer loop picks a row, the inner loop fills its columns, and `fmt.PadLeft` keeps the numbers lined up.

{{example.loop-nested}}

## break and continue {#break}

`break` leaves the loop and `continue` jumps to the next turn. Inside nested loops, `break 2` leaves two loops at once, `break 3` three, and so on; the number cannot be larger than the number of loops around it.

{{example.loop-break}}

In an `until` loop, be careful with `continue`: it jumps straight back to the condition, so if the line that moves the loop forward comes after the `continue`, it is skipped and the loop never ends. Update the counter before you `continue`.

## Which loop to use {#choose}

| You want to                                            | Write                                 |
| ------------------------------------------------------ | ------------------------------------- |
| Do something a known number of times                   | `repeat n:` or `repeat n in i:`       |
| Walk a range of numbers                                | `repeat a to b by step in i:`         |
| Visit every element of a collection                    | `each x in xs:` or `each i, x in xs:` |
| Visit every character of a string                      | `each ch in s:` or `each i, ch in s:` |
| Visit every byte of a string                           | `each b in s.bytes():`                |
| Keep going while something is true                     | `until condition:`                    |
| Decide in the middle of the body, or run at least once | `until true:` with `break`            |

## Rules worth remembering {#rules}

- `until` loops while its condition is true. An inverted condition makes the loop run zero times without any error.
- The direction of `repeat a to b` comes from the bounds when the loop starts, so a variable start below the end counts up.
- The step after `by` is positive. Zero or a negative literal is a compile error; a negative step held in a variable makes the loop silently run zero times.
- Loop variables cannot be assigned. Change a collection through its index.
- A loop that could never run, such as `until false:`, is a compile error.

> [!NOTE]
> Loops over arrays, vectors and maps come back in the lessons on [arrays](/learn/arrays/) and [collections](/learn/collections/). To pick one of several cases inside a loop, see [match and switch](/learn/match/).
