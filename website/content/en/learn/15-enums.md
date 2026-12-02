---
title: Enums
part: Data and types
summary: A closed set of cases, chosen values, enums in structs, enums that carry data, generic enums, and keeping a result as a value
seo_title: Enums in Salam | Lesson 15 of the Salam course
description: Enums in Salam: cases and their values, name() and Count(), exhaustive match, enums as struct fields and converting from int safely, enums that carry data, generic enums, and keeping a result as a value with the ? operator.
keywords:
lead: An enum is a type with a closed set of cases: a traffic light is red, green or yellow and nothing else. Because the compiler knows every case, it can tell you when your code forgets one. A case can also carry data of its own, which makes enums the natural way to say "one of these kinds, with these details".
---

## A plain enum {#basic}

Cases are separated by commas and numbered from zero. You can give a case a value of your own, and the cases after it carry on from there. `as int` gives you the number behind a case.

{{example.enum-values}}

`.name()` gives the name of a case as a string, and `.Count()` on the enum itself gives the number of cases:

{{example.enum-name}}

## Enums and match {#match}

`match` on an enum lists the cases by their bare names. It must cover every case or end with `else`; leave one out and the program does not compile: `E080: non-exhaustive match on enum 'Light': missing member Yellow`. That check is the main reason to use an enum instead of plain numbers or strings. When you add a case later, the compiler points at every `match` that has to learn about it.

{{example.enum-state}}

Each function describes one fact about every state, and `Light.Count()` makes the loop go round exactly once, however many cases there are. A small state machine like this, where each state knows the next one, turns up everywhere: order processing, game turns, connection status.

> [!NOTE]
> Write `else` only when the remaining cases really share one answer. A catch-all `else` also swallows the cases you add later, and the compiler can no longer remind you about them.

## Enums in structs and stored values {#fields}

An enum is a good type for a struct field with a fixed set of states. Printing the struct shows the field as its number, so use `name()` when a person will read it.

{{example.enum-order}}

The number is what you store in a file or a database, and `code as Status` turns it back into a case. That conversion is checked: no case has the value 9, so `9 as Status` is a compile error, and a 9 that arrives while the program runs stops it with a panic. When the number comes from outside the program, check it first, as `status_from` does with `Status.Count()`. When the cases have values of their own, such as `Published = 10`, compare against those instead.

## Enums that carry data {#data}

A case can carry named data, such as a radius for a circle. Build one with `Shape.Circle(2.0)`, and use `match` to tell the cases apart and pull the data out. A branch may add a condition with `if`. A guarded branch does not count as covering its case, so keep an unguarded branch for the same case after it.

{{example.enum-data}}

In a pattern, `_` skips a value you do not need, and `Voucher v` binds the whole case to one name, so you can read its fields as `v.code`. Cases with data compare with `==` on all of their values, and `name()` and `Count()` work as they do on a plain enum:

{{example.enum-payment}}

An enum with data needs at least two cases, and its cases cannot also have `= value`.

## Methods on an enum {#methods}

An enum can declare methods after its members, the same way a struct does. Inside a method `this` is the value, so `this == Dir.Up` and `match this:` work, and the call reads `d.Flip()`. A method may not be `mut func`, because an enum value cannot change in place; return a new value instead. An enum with type parameters takes its methods in an `impl` block.

{{example.enum-methods}}

## Generic enums {#generic}

An enum that carries data can be generic too. `Maybe<T>` either holds a value or holds nothing: a safe way to say "there is no result" without a null.

{{example.enum-generic}}

Type parameters themselves are covered in [generics and interfaces](/learn/generics/).

## Keeping a result as a value {#result}

Errors are usually thrown and caught (see [the rules lesson](/learn/rules/#exit)), but sometimes you want to keep a result as a value, store it, or pass it around before you look at it. Declare your own two-case enum, `Ok` with a value and `Err` with an error, the same shape as `Maybe<T>` above but with data on both cases. Inside a function that returns such an enum, writing `?` after a call unwraps the successful value, and on an error returns that error straight away; the `?` has to be the whole value of its statement: `x := f()?`, `x = f()?`, `f()?` or `ret f()?`. A `defer` in the function still runs when `?` returns early.

When the cases are really just a choice of plain, unrelated types rather than one idea with variations, `A or B` is usually the clearer tool than an enum; see [or types](/learn/custom-types/#or) in the next lesson.

## Rules of thumb {#rules}

- Use an enum whenever a value is one of a known, fixed list. A string can be misspelled or written in the wrong case (`"shipped"` where the code expects `"Shipped"`) without anyone noticing, while a wrong enum case does not compile.
- Prefer `match` without `else` on your own enums, so the compiler finds every place a new case must be handled.
- Check numbers that come from outside the program before converting them with `as`.
- Give each case the data that belongs to it, instead of one struct with fields that are only sometimes used.
- Make functions that can fail `throw`; declare your own `Ok`/`Err` enum only for results you want to store or pass around as values.
- Reach for `A or B` when a value is any of several plain, unrelated types; reach for an enum when the cases are one idea with variations.
