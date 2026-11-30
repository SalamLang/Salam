---
title: New types and operators
part: Data and types
summary: Type aliases, distinct types with their own methods and operators, operator overloading in structs, and or types
seo_title: Custom types, operator overloading, and or types in Salam | Lesson 16
description: Building new types in Salam: another name for a type, distinct types that cannot be mixed up (money, units, email addresses) with their own methods and operators, operator overloading in a struct including indexing and unary minus, and or types such as int or str.
keywords:
lead: An int can be a price, a distance or a user id, and the compiler cannot tell them apart. Salam lets you build new types so that code says what a value means, and so that mixing up two kinds of value becomes a compile error instead of a bug.
---

## Aliases and distinct types {#alias}

`type Id = int` is only another name for `int` and mixes freely with it. `type Meter: int`, on the other hand, builds a new type on top of `int` that cannot be confused with a plain int, and that can carry its own methods and operators in a body closed by `end`.

{{example.type-alias}}

An alias is useful for a long type you write often, or to give a name to an enum from another place: after `type Paint = Color`, `Paint.Red` is the same case as `Color.Red`. A type error that involves an alias names it too, as in `cannot pass 'str' to 'i32' ('Age' is an alias of 'i32')`.

## Distinct types for meaning {#distinct}

A distinct type keeps every operator of its base type, and the result has the new type: adding two `Cents` gives `Cents`, and `<` and `>` work as before. What it does not do is mix with plain numbers. `price + 4` with `4` in an int variable stops with `E021: operator cannot be applied to 'Cents' and 'i32'`; a conversion with `as` has to be written out, so it is always visible. When an operation with another type makes sense, declare it, as `*` by a count does here:

{{example.type-money}}

`println total` prints the underlying number, so the example asks for the formatted text with its own `text()` method. A number literal adopts the type it meets, so `price + 100` needs no cast, while `price * 3` uses the `*` declared in the type.

The base can also be `str`, `bool`, `char` or a float. An `Email` is still text, but a function that takes one can no longer be handed any string by mistake (`E012: argument 1: cannot pass 'str' to 'Email'`):

{{example.type-email}}

## Operator overloading {#operators}

A method whose name is the operator itself, such as `func +(other: Vec): Vec`, defines that operator for the struct. It is called when the struct is the left operand. The operators you can define are `+ - * / % ** == != < > <= >= not [] []=`; inventing a new symbol is an error.

{{example.operator}}

## Indexing, negation and the rest {#more-operators}

The number of parameters decides the kind of operator. `func -: Vec` with no parameters is negation (`-pos`), and `func -(other: Vec)` would be subtraction; define both if you need both. `[]` takes the index and `[]=` takes the index and the new value, which lets a struct be used with square brackets like an array:

{{example.operator-more}}

Some operators come for free. `a += b` uses your `+`, and `!=` uses your `==` when you have not written a `!=`. The right operand of `*` does not have to be the same type: here a `Vec` is scaled by an `int`.

> [!NOTE]
> Define an operator only when its meaning is obvious to a reader. `+` on two vectors is clear; `+` that saves a record to disk is not, and a method with a name is the better choice.

## Or types {#or}

`int or str` is a value that may be any one of several types. Write the member types joined by `or` wherever a type is expected: a parameter, a return type, a struct field, a local's declared type. Match on the type names to get the value back with its real type; the match has to cover every type in the list.

{{example.variant}}

An `or` type is often a field: a setting whose value may be a number, a switch or a name. Assign a value of one of the listed types directly, without a cast:

{{example.variant-settings}}

A value of an `or` type cannot be printed as it is (`E002: cannot print value of type 'Variant<i32, str>' directly` - the error names the type's internal form); match on it and print the part you got, as `show` does. When the choices need names of their own or carry several values, an [enum with data](/learn/enums/#data) is usually the clearer tool.

{{example.enum-or-types}}

> [!NOTE]
>
> - In a type position, a parameter, a return type, a struct field or a local's declared type, no parentheses are needed: `func f(v: int or str): ...` is fine as it stands.
> - After `as`, parenthesize the union: `x as (int or str)`. Without the parentheses, `x as int or str` parses as `(x as int) or str`, a boolean expression built from a cast and a type name, which is not an error and silently does the wrong thing.
> - An `or` type needs the compiled backend: `salam run --generator=vm`, the tree-walking interpreter, does not support matching on one yet.
> - Up to 64 members are allowed.

## Which one to use {#choose}

| You want                                                 | Use                          |
| -------------------------------------------------------- | ---------------------------- |
| A shorter or clearer name for an existing type           | `type Name = T`              |
| A number or string that must not be mixed up with others | `type Name: T ... end`       |
| Several named fields together                            | [a struct](/learn/structs/)  |
| One of a fixed list of cases, perhaps with data          | [an enum](/learn/enums/)     |
| A value of one of a few existing types                   | `A or B`                     |
| One function or struct that works for many types         | [generics](/learn/generics/) |

## Rules of thumb {#rules}

- Give a distinct type to values that are easy to confuse: money, units, IDs, already-escaped text.
- Convert in and out with `as` at the edges of the program, and keep the distinct type everywhere in between.
- Overload operators only where they read naturally, and keep them free of side effects.
- Prefer an enum with data to `A or B` when the cases have meanings beyond their types.
- Write `A or B` in a type position with no parentheses, but parenthesize it after `as`: `x as (int or str)`.
