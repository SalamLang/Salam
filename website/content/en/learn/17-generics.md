---
title: Generics and interfaces
part: Data and types
summary: Generic functions and containers, interfaces, impl, bounds and dyn collections
seo_title: Generics and interfaces in Salam | Lesson 17 of the Salam course
description: Generic functions and structs in Salam, a reusable generic container, several type parameters, interfaces with default methods, impl on built-in types, bounds like T: Shape, and mixed collections with dyn.
keywords:
lead: Generics let you write a function or a container once and use it with any type. Interfaces describe what a type can do, so that different types can be handled by the same code.
---

## Generic functions and structs {#generic}

Write `<T>` after the name and the function or struct works for any type `T`. For every type you actually use, the compiler builds a separate, fully specialised copy, so generic code runs as fast as code written by hand for that type.

{{example.generics}}

The type of a generic function comes from its arguments: `larger(3, 9)` uses `int` and `larger("a", "b")` uses `str`. You can also name the type at the call, `larger<i64>(3, 9)`. Written without a call, `larger<int>` is a function value of type `func (int, int) int` that you can store in a variable or pass to another function (a bare `larger` has no type yet and is an error). A generic struct takes its type from the cast, as in `Box { ... } as Box<str>`.

The body has to make sense for every type you call it with. `larger` compares with `>`, which works for numbers and strings. Call it with two structs and the compiler stops with `E021: cannot compare 'P' and 'P'`.

## A generic container {#container}

Most generic code you write will be a container: a struct that holds values of some type and offers a small, clear set of operations on them. This stack keeps its items in a `Vector<T>` and exposes only what a stack should do. The same code serves as an undo history of strings and as a list of page numbers.

{{example.generics-stack}}

The struct owns a Vector, so it also gets a `free` method, and each stack is released with `defer` right after it is created. That is the same habit as for a plain Vector; the [memory lesson](/learn/memory/) explains why.

## Several type parameters {#several}

A generic can take more than one type, separated by commas. `Pair<A, B>` holds two values of different types, and `swap` turns a `Pair<A, B>` into a `Pair<B, A>`. Printing a generic struct shows the types it was built with.

{{example.generics-pair}}

## Interfaces {#interface}

An `interface` is a list of method signatures. A struct that has all of those methods implements the interface automatically; there is no "implements" line to write. A parameter of type `dyn Shape` accepts any value whose type implements `Shape`.

{{example.interface}}

An interface method may carry a default body. A struct that does not write that method gets the default, and a struct that does write it keeps its own. The default can call the other methods of the interface through `this`.

{{example.interface-default}}

If a type is missing a method, the compiler says so where the value is used as the interface: `E002: 'Box' does not implement interface 'Scored': missing method 'score'`.

## impl: an interface for an existing type {#impl}

`impl Interface on Type` gives the methods of an interface to a type you did not write, even a built-in one like `int` or `str`. Inside those methods, `this` is the value itself. The `<T: Ranked>` in this example is a bound: the function accepts only types that implement `Ranked`.

{{example.impl}}

## Bounds: generics that call methods {#bounds}

A plain `<T>` knows nothing about `T`, so the body cannot call methods on it. A bound such as `<T: Scored>` promises that every `T` has the methods of `Scored`, and the body is free to use them. Bounds work on structs too: `Board<T: Scored>` is a leaderboard for players, bids or anything else that has a score.

{{example.generics-bound}}

Each `Board` holds a single type: a `Board<Player>` cannot also hold a `Bid`. That is the other side of the speed of generics, and it is exactly the problem `dyn` solves.

## Built-in bounds and generic methods {#builtin-bounds}

Four bounds need no interface of your own: `Ordered` accepts numbers, `str` and `char`, `Numeric` accepts numbers, `Equatable` accepts numbers, `str`, `char`, `bool` and enums, and `Hashable` accepts integers, `str`, `char`, `bool` and enums. A type that does not fit is an error at the call.

A method of a generic struct can have type parameters of its own: `Map<U>` below turns a `Box<T>` into a `Box<U>`, and `U` is worked out from the function you pass. The type arguments of a struct literal come from its fields, so `Box { v = 21 }` is a `Box<int>`; write them after the name, `Box<i64> { v = 7 }`, when you want another type.

{{example.generic-bounds}}

## Interfaces with type parameters {#generic-interface}

An interface can take a type parameter too. `interface Container<T>` is filled in where a type is written, as in `dyn Container<int>` or a bound `<C: Container<int>>`, and a struct satisfies it by having methods with the filled-in signatures. `impl Container<int> on X`, `use Container<int>` and default methods in a generic interface are not supported yet.

{{example.generic-interface}}

## Mixed collections with dyn {#dyn}

`dyn Notifier` is a value of any type that implements `Notifier`, decided at runtime. With it, one list can hold different types: the `Vector<dyn Notifier>` below holds an email sender and two SMS senders, and one loop sends through all of them. A struct field can be `dyn` as well, so an alert can be wired to whichever channel you choose.

{{example.interface-dyn}}

A `dyn` value lives in a small box on the heap. Storing a value copies it into the box, so changing the original later does not reach the stored copy. Freeing a `Vector<dyn ...>` frees the list but not the boxes in it, which is why the example frees each element before the Vector itself. A `dyn` field is released the same way, with `field.free()`.

## Generic or dyn? {#choose}

|                                   | `<T: Shape>`                                        | `dyn Shape`                                         |
| --------------------------------- | --------------------------------------------------- | --------------------------------------------------- |
| The type is chosen                | While compiling, with one copy of the code per type | At runtime, with one copy of the code for all types |
| Calls                             | Direct, as fast as hand-written code                | Through a small dispatch step                       |
| Different types in one collection | No, one type per instance                           | Yes, `Vector<dyn Shape>`                            |
| Memory                            | Values are stored directly                          | Each value is boxed, and the box has to be freed    |
| Good for                          | Containers and algorithms                           | Handlers, plugins, lists of different things        |

## Rules of thumb {#rules}

- Use a generic when the same code works for many types, and add a bound as soon as the body needs a method.
- Use `dyn` only when one collection or field must hold different types.
- Keep interfaces small. Two or three methods are easy to implement and easy to give defaults.
- Use `impl ... on` to teach an existing type, even `int` or `str`, a new interface without touching its code.
- A generic container that owns a Vector or a HashMap needs a `free` method, and boxed `dyn` values are freed one by one.

> [!NOTE]
> Generic enums such as `Maybe<T>` and `Result<T, E>` are covered in the [enums lesson](/learn/enums/), and the built-in generic containers `Vector` and `HashMap` in the [collections lesson](/learn/collections/).
