---
title: Arrays and slices
part: Data and types
summary: Arrays, indexing, arrays of a given size, searching and totals, two dimensional arrays, copies and slices that write through
seo_title: Arrays and slices in Salam | Lesson 12 of the Salam course
description: Arrays in Salam: building one, indexing and length, zero-filled arrays of a given size, walking, searching and adding up, two dimensional arrays, arrays as values that are copied, slices and passing them to functions, and index errors.
keywords:
lead: An array holds a fixed number of values of the same type one after another, and you reach each of them by its position. Arrays are the simplest and fastest way to keep a list whose length you know in advance.
---

## Building and reading an array {#basics}

Build an array with square brackets. Positions start at zero, and `len()` gives the number of elements. To change elements, declare the array `mut`. `println` prints a whole array at once, and an array may itself hold arrays, as `table` does here.

{{example.arr-basics}}

The type of `numbers` is `int[4]`: the length is part of the type and never changes. When you need a list that grows, use a `Vector` from the [collections lesson](/learn/collections/).

## An array of a given size {#sized}

When you know the length but not yet the values, declare the array with its type: `mut votes: int[4]`. Numbers start at zero and `bool` elements at `false`. Counting things by number is the classic use:

{{example.arr-sized}}

> [!NOTE]
> Do not read the elements of a `str` array declared this way before you have set them: they hold no string yet, and reading one crashes the program. Build a `str` array from a literal instead, such as `["", "", ""]`.

## Walking an array {#each}

`each item in array` visits the elements in order. With two names, `each i, item in array`, you also get the position.

{{example.arrays}}

## Searching and adding up {#search}

Most work on an array is one loop that carries a result along: a running total, the position of the largest value so far, or the first position that matches. Keep the position rather than the value when you will need both, as with `wettest` below. A search function returns `-1` when nothing matches, a value that cannot be a real position.

{{example.arr-stats}}

Two arrays of the same element type and length compare with `==` and `!=`: they are equal when every element is equal, so `[1, 2, 3] == [1, 2, 3]` is `true`. Arrays of different lengths cannot be compared, and neither can arrays with `<` or `>`; both are error E021.

## Two dimensional arrays {#grid}

An array of arrays is a table: `sales[r][c]` is row `r`, column `c`. `len(sales)` is the number of rows and `len(sales[0])` the number of columns. An array literal may span several lines, which keeps a table readable. `each` does not walk a two dimensional array (E065), so use `repeat` with indices. A single row, `sales[r]`, is an ordinary array and can be handed to a function.

{{example.arr-grid}}

To declare an empty table, give both sizes: `mut grid: int[3][4]`.

## Arrays are values {#copy}

Assigning an array to another variable copies all of it. So does passing it to a parameter with a fixed size such as `int[3]`, and so does returning one. Changing the copy never touches the original.

{{example.arr-copy}}

That makes arrays safe to pass around, but copying a large array on every call costs time. When a function should only read an array, or should change the caller's array, give it a slice instead.

## Slices {#slices}

`array[start: end]` makes a slice over the elements from `start` up to but not including `end`. It is not a copy: it points at the same data. `[: 2]` takes from the beginning and `[4:]` runs to the end. A parameter of type `int[]` accepts any array or slice of ints, whatever its length, and an array passes to it directly, with no copy.

{{example.arr-slices}}

## Slices write through {#write}

Because a slice points at the caller's data, a function that changes elements of an `int[]` parameter changes the caller's array. Pass a slice of part of the array and only that part changes.

{{example.arr-slice-write}}

A function that returns a slice must not return one that points into its own local array, since that array is gone once the function returns; the compiler rejects it (E012).

## Slices of vectors and strings {#copy-slices}

`v[a:b]` also works on a `Vector` and on a `str`, but there it makes a new value: a copy of the elements from `a` up to `b`, or a new string of those bytes, so later changes to the vector do not show in the slice. Like `Substr`, a string slice counts bytes. A bound outside `0..len`, or a start above the end, is the compile error E168 when the numbers are written in the code and a runtime stop otherwise.

{{example.slice-copy}}

## Index errors {#bounds}

Reading or writing past the end of an array is always a mistake, and Salam catches it. When the index is a constant, the build stops: `a[3]` on a three element array gives "index 3 is out of bounds for an array of length 3" (E168). When the index is only known at runtime, the program stops with "array index 5 out of bounds \[0,3)" instead of reading memory that is not part of the array.

> [!NOTE]
> A build with `--release` leaves out these run time checks to save time, so an index error there is no longer caught. Test without `--release` first.

## Rules of thumb {#rules}

- Use an array when the length is known and fixed, and a `Vector` when it is not.
- Take an array parameter as `int[]` (a slice) unless the function needs its own copy.
- Remember that a slice writes through to the array it came from.
- Walk a two dimensional array with `repeat` and two indices.
- Return `-1` from a search that finds nothing, and check for it.
