---
title: Vector and HashMap
part: Data and types
summary: Growable lists with Vector, key and value pairs with HashMap, sorting, and Set, Stack and Queue
seo_title: Vector, HashMap and collections in Salam | Lesson 13 of the Salam course
description: Collections in Salam: Vector (a growable list) with insert, remove and sort, a Vector of structs, HashMap for lookups and counting, Set, Stack and Queue from the collections package, copying versus sharing, and freeing memory.
keywords:
lead: An array has a fixed size. A Vector is a list that grows and shrinks, and a HashMap connects every key to a value. Between the two you can hold most of the data a program works with, and the collections package adds a Set, a Stack and a Queue for the jobs they fit better.
---

## Vector {#vector}

Build one with `Vector {} as Vector<type>`. `push` adds an element at the end, `Get` and `Set` read and replace one by its position, `pop` takes the last one off and returns it, and `Len` gives the count. `each` walks the elements in order.

{{example.vector}}

> [!NOTE]
> A Vector and a HashMap both allocate memory. Write `defer name.Free()` on the line after creating one, so the memory is released when the function ends, however it ends.

## Inserting and removing {#edit}

A Vector is not limited to its end. `insert(i, x)` puts a value at position `i` and moves the rest along, and `remove_at(i)` takes one out and gives it back. `first()` and `last()` read the two ends, `clear()` empties the Vector and `is_empty()` tells you whether anything is left. Square brackets work as they do on an array: `v[i]` reads and `v[i] = x` writes.

{{example.vector-edit}}

Positions start at 0 and end at `len() - 1`. Reading past the end is not quietly ignored: the program stops with `Vector.Get: index out of bounds`. Inserting or removing near the front moves every element after it, so on a very long Vector, work at the end when you can.

## A Vector of structs {#structs}

The element type can be anything, and most real programs keep a list of records: tasks, orders, players. `each i, t in tasks` gives you the position and the element together.

{{example.vector-structs}}

The loop variable `t` is a copy of the element. Changing `t.done` inside the loop would change only the copy and leave the Vector as it was. To change an element in place, take a pointer to it with `ref(i)` and write through that, as the example does with the first task. The other way is to read the element, change it and put it back with `set(i, x)`.

The [next lesson](/learn/structs/) covers structs themselves.

## Sorting {#sort}

The `sort` package sorts a Vector in place. `sort.Sort` puts numbers and strings in ascending order and `sort.SortDesc` in descending order. For structs, or for any order of your own, `sort.SortBy` takes a function that answers one question: should `a` come before `b`?

{{example.vector-sort}}

The comparison here is `a.score > b.score`, so higher scores come first. `sort.SortBy` does not promise to keep equal elements in their original order. When that matters, for example when a list already sorted by name is sorted again by score, use `sort.StableSortBy`, which takes the same arguments. The package also has `sort.Sorted` (a sorted copy), `sort.BinarySearch`, `sort.Min` and `sort.Max`; see the [sort reference](/std/sort/).

## HashMap {#map}

A HashMap connects keys to values: `Put` stores a pair (and replaces the value if the key is already there), `Get` returns the value for a key, `Has` tests whether a key is there, `Remove` takes it out and `Size` gives the number of pairs. `each key, value in map` walks all of them.

{{example.hashmap}}

`Get` on a missing key does not fail; it returns the zero value of the value type, such as 0 or an empty string. When 0 could be a real value, check with `Has` first, or use `GetOr(key, fallback)` to choose what comes back for a missing key.

## Counting with a HashMap {#count}

Counting how often something occurs is the job a HashMap is made for. Here every word of a sentence is a key and its count is the value. `GetOr(w, 0) + 1` covers both the first time a word is seen and every time after that.

{{example.hashmap-count}}

A HashMap does not remember the order in which keys were added, and walking it gives them in an order that has nothing to do with your data. When the output needs an order, collect the keys into a Vector, sort it, and look each key up, as the example does.

## Set, Stack and Queue {#more}

The `collections` package (`import collections`) has a few more containers, each for a narrower job:

| Type               | Use it for                                                 | Main methods                          |
| ------------------ | ---------------------------------------------------------- | ------------------------------------- |
| `Set<T>`           | Remembering which values you have seen, without duplicates | `add has remove size is_empty`        |
| `Stack<T>`         | Last in, first out: undo history, nested brackets          | `push pop peek size is_empty`         |
| `Queue<T>`         | First in, first out: jobs and requests in arrival order    | `enqueue dequeue peek size is_empty`  |
| `Deque<T>`         | Adding and removing at both ends                           | `PushFront PushBack PopFront PopBack` |
| `PriorityQueue<T>` | Always taking the smallest element next                    | `push pop peek`                       |

A Stack is the natural way to check that brackets are balanced: every opening bracket is pushed, and every closing one must match the bracket on top.

{{example.coll-stack}}

A Queue serves things in the order they arrived. In this example a Set sits next to it, so a customer who is already waiting is not added a second time:

{{example.coll-queue}}

Like a Vector, all of these allocate and need `free()`. Their full method lists are in the [collections reference](/std/collections/).

## Sharing and copying {#copy}

Assigning a Vector to another variable does not copy its elements: `same := prices` moves the storage to `same`, and using `prices` afterwards is `E259`. When you need an independent copy, for example a snapshot to compare with later, call `copy()`. The copy has its own memory, so it needs its own `free()`.

{{example.vector-copy}}

The same goes for parameters. A function that only reads a Vector can take it by value, but a function that adds to the caller's Vector must take it with `&:`, as `add_fee` does; elements pushed onto a by-value parameter never reach the caller. A HashMap behaves the same way and has a `copy()` too.

> [!NOTE]
> Free each piece of storage exactly once. In the example, `saved` is separate from `prices` and is freed on its own.

## Rules of thumb {#rules}

- Use an array when the size is fixed, a Vector when it grows, and a HashMap when you look things up by a key.
- Write `defer x.Free()` on the line after every Vector, HashMap or collection you create, including the ones returned by functions such as `str.Split`.
- The loop variable of `each` is a copy. Change elements with `ref(i)`, `set(i, x)` or `v[i] = x`.
- Do not rely on the order of a HashMap. Sort the keys when the order matters.
- `b := a` moves a Vector to `b` and `a.copy()` makes a new one. A function that pushes to the caller's Vector takes it with `&:`.
