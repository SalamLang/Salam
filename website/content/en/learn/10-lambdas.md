---
title: Anonymous functions
part: Functions
summary: Functions as values: anonymous functions, the function type, sorting with a comparator, functions that return functions and what a lambda captures
seo_title: Anonymous functions (lambdas) in Salam | Lesson 10 of the Salam course
description: Anonymous functions (lambdas) in Salam: short and block bodies, the function type and type aliases, passing a named function, sorting with a comparator, returning a function, capture by value and keeping functions in a Vector.
keywords:
lead: In Salam functions are values too: you can build one without a name, keep it in a variable, hand it to another function or get one back as a result. That is how you tell a sort how to order things or a loop what to do with each item.
---

## An anonymous function {#lambda}

`(parameters): body end` builds a function with no name, often called a lambda. The body is an ordinary block, so a single `ret` fits on one line and a longer body spreads over several lines and closes with `end`. You call it like any other function.

{{example.lambda}}

Never write a result type on a lambda: `(x: int): int: ret x end` does not parse. Salam works the type out from the `ret` statements. A lambda that returns nothing simply has no `ret` with a value.

## The function type {#type}

The type of a function is written `func (parameter types) result type`. `func (int) bool` takes one `int` and gives back a `bool`; `func (int)` takes an `int` and gives back nothing. Use such a type for a parameter, and the function accepts any compatible function. When a type is long or used often, give it a name with `type`.

{{example.lambda-type}}

The rule can be a lambda kept in a variable, like `hot`, or written straight into the call. Either way `count_where` does not know or care what the rule checks.

## Passing a named function {#named}

The bare name of a named function is its address, typed `i64`, not a value of a function type, so `apply_all(prices, with_tax)` is rejected with E012, "cannot pass 'i64' to 'func(i32) i32'". Wrap the function in a lambda that calls it:

{{example.lambda-named}}

The `i64` form exists for C-style callback slots, such as the routes of a web server. Inside Salam code, the lambda wrapper is the way to go.

## Sorting with a comparator {#sort}

A comparator is a function that takes two items and answers "should the first come before the second?". `sort.SortBy` sorts a `Vector` with it, so you decide the order: by name, by score, highest first, or anything else. `sort.StableSortBy` also keeps items that compare equal in the order they already had.

{{example.lambda-sort}}

Lena and Arash both have 85. Because the second sort is stable, they stay in the alphabetical order the first sort left them in. The [collections lesson](/learn/collections/) covers `Vector`, and the [sort package](/std/sort/) has the full list of sorting functions.

## Returning a function {#return}

A function may build a lambda and return it. The lambda keeps a copy of the values it uses, so every call to the outer function produces a different function. This is a neat way to make a family of related functions from one recipe.

{{example.lambda-make}}

## What a lambda captures {#capture}

A lambda copies the outside variables it uses at the moment it is created. Changing the variable afterwards does not reach the lambda, and a lambda that changes a captured variable changes only its own copy. That copy lives as long as the lambda, so a lambda can count across calls, but the caller never sees the count.

{{example.lambda-capture}}

To let a lambda change something outside it, use a `mut` global, as below, or have the lambda return the new value and assign it at the call.

{{example.lambda-share}}

Notice that a lambda can be the last argument of a call and still span several lines; the call's closing parenthesis comes right after its `end`.

## Keeping functions in a Vector {#store}

A function type can be the element type of a `Vector`, so a list of steps can be built at runtime and then applied in order. Here each step changes the value and passes it on to the next.

{{example.lambda-pipeline}}

## Leaving out the parameter types {#infer}

When the call already fixes the type, a lambda does not have to repeat it: `apply((x): ret x * 2 end, 3)` works when `apply` takes a `func (int) int`. For a generic function the earlier arguments decide, so in `map(nums, (n): ret n * n end)` the type of `n` is the element type of `nums`. It works when every parameter is left out; write `(x: int)` anywhere else, and where nothing fixes the type the compiler names the parameter it could not type.

{{example.lambda-infer}}

## Rules of thumb {#rules}

- Use a lambda for a short piece of behaviour that belongs to one call; give it a name with `func` once it grows or is needed in several places.
- Name long function types with `type`.
- To pass a named function, wrap it: `(p: int): ret with_tax(p) end`.
- A lambda works on copies. Share state through a return value or a global.
- Every time a lambda that captures variables is created, it allocates room for its copies, and that memory is not freed. Create such a lambda once, outside a loop, rather than in every round.
