# Strict memory safety

Status: **phases 1 to 4, opt-in**. `--ownership=strict` enforces rules 1, 3, 4,
6, 7 and 8 below, with the gaps listed under "Not checked yet", and `--ownership=strict-report` shows the same findings as warnings.
The promise in this document is the goal of all phases together. Strict mode
does not give it yet; see [What strict mode does today](#what-strict-mode-does-today).
[OWNERSHIP.md](OWNERSHIP.md) describes the checks that always run.

## Why

The checks in `OWNERSHIP.md` find bugs. When they cannot follow a value they
report nothing, because a false report on correct code was judged worse than a
missed bug. So a program without errors is not proven safe.

Strict mode turns that around: what the compiler cannot prove is an error.

## The promise

A program accepted in strict mode has no use after free, double free, invalid
free, leaked owned value, out-of-bounds access, uninitialized read or data
race, provided that these are correct:

- the compiler, including the frees its code generators emit by themselves;
- the functions marked `@trusted`, and `std/` and `compiler/` until they are
  migrated;
- external C libraries.

Not covered: a container that keeps growing while the program can still reach
it, deadlocks, and running out of memory or stack. Some correct programs are
rejected and need a small rewrite.

## The model

**Storage owns, parameters borrow, `ret` gives away.** There are no lifetimes
and no new keywords.

1. **Storage owns.** Fields, elements and globals own what they hold, and are
   dropped recursively. Storing moves the value, and `.Copy()` keeps both. A
   literal or borrowed `str` is copied when it is stored. `Free()` stays
   shallow, so calling it on a container with owned elements is an error.
   Operations that discard an element (`Clear`, `RemoveAt`, `Truncate`, `Set`,
   `Put` on an existing key, `Pop`) drop it or hand it over.
2. **Parameters borrow.** A function reads a parameter, or changes it through
   `&:`. Keeping it is a move, inferred from the body.
3. **References are temporary.** The results of `.Ref()`, iterators and `Get`
   of an owned element live in locals. A function returns a reference only into
   `this` or a parameter, and the caller then treats the result as part of that
   argument. The container cannot grow, be freed or be reassigned while a
   reference into it is in use.
4. **No overlap.** `&:` arguments do not overlap each other, `this`, or a
   global that the function touches.
5. **Unknown calls borrow.** A function value or `dyn` method may not keep or
   free its arguments. This is checked where the lambda or `impl` is converted.
6. **Threads.** A value that enters `spawn`, `go` or `pool` is moved, read-only
   or a sync type. A task cannot reach a plain `mut` global.
7. **Indices are proven.** `each`, `repeat v.Len() in i`, `if i < v.Len()` and
   `GetOr` are enough. An index that is not proven is an error.
8. **Raw memory is trusted code only.** `mem.*`, `void*`, pointer casts,
   pointer indexing and `extern` calls need `@trusted "reason"` on the function.
9. **Graphs use handles.** `Slab<T>` holds the values and links are handles
   with a generation number, so there are no pointer cycles to leak.

Signed overflow is trapped in strict builds, also with `--release`. A proof
about `a + b` would otherwise be false once the sum wraps.

A call to a `@trusted` function is assumed to borrow its arguments and to
return an owned value, unless its summary says otherwise. A call whose summary
is unknown is rejected.

## What strict mode does today

`compiler/semantic/sema_verify.salam` runs at the end of `SemaOwnPost`. It
walks each function in source order and treats every statement between a
reference and its last use as if it runs, so branches and loops are covered
without a control-flow graph. This is simple, and it rejects some correct code.

| Code | Rejects |
| --- | --- |
| E490 | raw memory outside a `@trusted` function |
| E491 | a reference that is stored, captured, or returned from the wrong place |
| E492 | a reference or element used after its container may change or free it, or a container used after a copy of its element was freed or changed |
| E493 | one value given twice to a call that changes it |
| E494 | an index, slice, `Pop`, `First` or `Last` that may be out of range |
| E495 | state that a task and other code can use at the same time |
| E496 | a container that is not freed on every way out of its function, or new text that nobody frees |

### Indices

The proof comes from the value ranges in `compiler/semantic/sema_range.salam`.
The same pass also gives the ordinary range warnings, where a wrong guess only
costs a missed warning. In strict mode it has to be right, so there it also
forgets what it knows when a call, a write through a pointer, a lambda or a
global may have changed the container. When it gives up on a function, every
index in that function is rejected.

These forms are proven: `each`, `repeat v.Len() in i`, a guard such as
`if i >= 0 and i < v.Len()`, an early return for the opposite case, `i + 1` or
`i - 1` after its own guard, and `n % k` with a known sign. `v.GetOr(i, x)`
needs no proof.

Facts also cross calls (`compiler/semantic/sema_callfacts.salam`). A private
function can only be called from places the compiler sees, so its parameters may
assume what holds at every one of those calls: the range of a number, the least
length of a container, and how a number relates to the length of another
argument. `func at(s: str, i: int): int: ret s[i] as int end` is accepted when
each caller passes an index it has checked. A `pub` function, a function used as
a value and a function called from code that is not analysed get no such facts,
so they need their own guard. A returned number carries its range back, and for
a `str` parameter also its relation to the length, so a helper that skips blanks
or finds a character can be used directly. The facts start from "not called" and
grow until nothing changes, which covers recursion; if that takes too long, all
of them are dropped.

A returned container carries its least length back, `Split` always gives at least
one part, and a helper that only adds to a `&:` container keeps what the caller
knew about it.

Two things are given up on purpose. A name that hides another one with the same
name in the same function is not followed, and unsigned arithmetic that may wrap
around says nothing about its result.

Not proven, even when it is correct: two containers that always have the same
length, the number of parts after `Split`, and an index kept in a field or a
global. Use a guard, `GetOr`, or one container of structs.

A guard has to be in the function that reads the element. The compiler does not
yet infer what a private function requires from its callers.

The checks inside `std` containers also stay on with `--release`, because `std`
is trusted code. The checks in your own code are left out there, since they are
proven. That includes your own `@trusted` functions.

The signed overflow traps stay on with `--release`, and
`--no-overflow-trap` is refused, because a proof about `i + 1` is false once the
sum wraps.

### Leaks

`compiler/semantic/sema_release.salam` follows each local that owns a container:
a `Vector` or `HashMap`, a struct with one in a field, or a container whose
elements own one. On every way out of the function, also through `break`, `throw`
and `try`, it has to be freed, returned, stored or moved. Giving it a new value
while it still owns the old one is an error too.

A call is judged by what the called function does to each field of its argument
on all of its own paths. `s.Free()` counts for the fields that its body always
frees, so a function that frees only under a condition does not count. A loop
counts as freeing the elements when it visits all of them, without `break`,
`continue`, `ret` or `throw`, and frees every owned field of each.

The loop has to reach every element exactly once. The compiler reads the start,
the condition, the step (`++` or `--`) and the index as sums of the loop variable,
`Len()` and a number, and checks that the index covers `0` to `Len() - 1`. Counting
down works, and so does popping until the container is empty. `Len() / 2`,
`i < v.Len() - 1`, a second condition that stops early, an `if` around the free
that is not always true, or a call in the loop that changes the length is refused.

`rows.Set(i, x)`, `rows[i] = x`, `rows.RemoveAt(i)` and a `rows.Pop()` whose result
is not used drop one element. When that element owns memory, a statement before it
in the same block has to free it (`rows.Ref(i).Free()`) or keep it
(`mut old := rows.Get(i)`, and then `old` has to be freed). A loop that fills a new
container for the first time drops nothing.

The same holds for a `HashMap`: `m.Put(k, x)` and `m[k] = x` drop the old value of
the key, and `m.Remove(k)` drops the entry. `Put` needs no free when the key is
proven to be new: inside `if not m.Has(k)`, after `if m.Has(k): ... continue end`,
with a literal key that no earlier `Put` used on a map made in this function, or as
the only `Put` of `repeat n in k` on such a map.

A container taken out of a field and put back is not a leak: `old := s.list`, then
`s.list = Vector {}`, then `s.list = old`. Between the last two, `old` is the only
owner, so changes to `s` do not touch it. In the same way
`mut one := s.log`, a change to `one`, and `s.log = one` hands the memory back.
A function that copies a parameter and frees or stores the copy has released the
parameter, unless one of the two gets a new container in between.

A global lives until the program ends, so it needs no free at the end. Giving it a new
value is different: `current = load()` loses the old memory unless `current.Free()` runs
first, the old value is kept (`mut old := current`, and then `old` is freed), or it was
moved to another place. Every function starts with the assumption that the globals it uses
hold memory. In `main` the initial value counts instead, so the first assignment there
needs no free; in other functions the extra `Free()` on an empty container does nothing.
A call is followed into the functions it reaches, to see whether they free or fill the
global. `rows.Free()` on a global whose elements own memory needs the elements freed first.
A global of another package, `store.rows`, follows the same rules, except in packages of
`std`.

The plan was to insert these frees. For now a missing one is an error, because an
inserted free is only right when it is certain that nothing else frees the same
storage. The compiler still frees simple local containers by itself.

### Elements that are copied out

`rows.Get(i)`, `rows.First()`, the variable of `each` and a function that returns
one of these give a copy of the element, and both share the memory inside it. When
the copy is freed, grown or stored somewhere else, the container still holds the old
memory. `compiler/semantic/sema_slot.salam` finds every such place and looks at what
happens next to the container. Until one of these is reached, only `Len()`, `Size()`,
`IsEmpty()`, `Has()` and the capacity may be used:

- the element is put back in the same place, with `Set`, `Put` or `rows[i] = x`;
- it is taken out, with `RemoveAt`, `Remove` or `Pop`;
- the container is freed, cleared or gets a new value.

Reading an element, passing the container to a function or returning it in between is
E492. The index or key must not change on the way. A copy whose place was already
overwritten or removed is on its own, so
`mut old := rows.Get(0)`, `rows.Set(0, x)`, `old.Free()` is accepted. A loop may free or
move every element when the container is freed right after it.

`rows.Copy()`, `Slice`, `Reverse` and other `std` functions that build a container from
another one share the elements too. After an element of one of them changes, only the
shape of the others may be read until they are freed. `DeepCopy()` shares nothing.

`rows.Ref(i)` changes the element in place and needs none of this. Two elements change
places with `Swap`.

The same rule covers a whole container. When a function frees or grows the copy it got,
as in `drop(rows)`, or when `mut copy := box.items` is freed or grown, the name that was
copied still points to the old memory. It is an error (E492) unless that name gets a new
value next, or is a local that is not used again. A global, or a field reached through
`this` or `&:`, always needs the new value. `defer drop(rows)` runs last, so uses after
that line are fine.

A struct, tuple or array literal keeps the containers it is built from. After
`same, n := counted(v)`, where `counted` returns `(v, v.Len())`, freeing `v` while `same`
is still used is E492. Storing one container twice, as in `[a, a]` or
`Pair { x = a, y = a }`, is E492 too. The names in `a, b := two()` are separate values:
one may be freed while the other is in use, and each must be freed (E496). Only the part that
is freed counts: after `same, own := mixed(v)`, where `mixed` returns `(v, filled())`,
freeing `own` leaves `v` alone.

The value after `catch` in `try f() catch make()` is computed before `f` runs. When `f`
succeeds nobody frees it, so a new container there is E496. An empty literal, as in
`catch Vector {} as Vector<int>`, is fine. A call is not, even when the function returns
an empty container.

`FreeAll()` frees every entry as one block of memory. It is refused (E490) when the
entries are not `str` or pointers, and for a local container of `str` when some text in
it is a literal, is borrowed, or was put there by a function that got the container
through `&:`. New text may be stored directly, as in `v.Push(a + b)`, or through a local
that is given away once: `s := a + b`, then `v.Push(s)` in the same loop as `s`, with no
use of `s` after it. Storing the same `s` twice is refused.

`std` builds some lists from raw memory, where the compiler cannot see who owns the texts.
For these it has a list of functions whose texts belong to the result, in `sf_new_texts` of
`sema_strfree.salam`: `Args`, `ListDir`, `ListDirs` and `Walk` of `os`, the listing functions
of `fs.dir`, `io.Lines`, `fs.ReadLines`, `diff.Lines`, `str.Fields`, `str.Chars`,
`str.Graphemes`, `json.Keys`, `json.Items`, and the find and split functions of `regex`. Such
a list is freed with its texts when it is only read. `Free()` alone leaves the texts behind
and is refused (E345). Add a function to the list only when `tests/en/stdlib/lists_own_texts`
calls `FreeAll()` on its result: `query.Keys`, for example, returns borrowed text.

In strict mode the compiler frees a local `Vector<str>` with its texts when the list starts
empty, is given only new text and is otherwise just read. When it cannot, for example
because an element is returned, the program must call `FreeAll()`, return the container or
store it. Otherwise it is E345.

The list may also be filled by a function that takes it as `v &: Vector<str>`, when that
function only pushes new text into it, reads it, or passes it on to another function of this
kind.
When it also gives the list literals or borrowed text, or empties it, the caller gets E345:
put a `str.Clone()` of those into the list.

A local `HashMap` with text keys, text values or both is freed with its texts in the same
way, when it is filled with `Put()` only and otherwise read with `Get()`, `Has()`, `GetOr()` of a number,
`Size()` or `each`. A map keeps the key it already has, so the compiler also frees the new
key of a second `Put()` with the same key, and the value it replaces. After `Remove()` or
`Clear()`, or when a literal is put next to new text, it is E345. `FreeAll()` is no way out
for a map with numbers, because it would free the numbers as pointers.

The same holds for a map that a function returns, a map passed to a function that only reads it,
and a map with text keys and number values that a function fills through `m &:`. When such a function puts
text values into the map it is E345 for the caller, because a second `Put()` with the same key could
replace a text that the caller does not own. A map whose values are structs with new text is
E345 too: keep the structs in a list and put their index into the map.

A list or map in a struct field is not freed by the compiler. When some function puts new text into
that field, `Free()` on it is E345, because the texts stay behind. Free them in a small
`@trusted` function.

A local list of structs, such as `Vector<Row>` where `Row` has text fields and numbers, is
freed with those texts when it starts empty, every `Push()` builds the struct in place, and
the list is only read. Each text field has to get new text or a literal in every `Push()`;
the literal is copied when other pushes give that field new text. When the struct is built
elsewhere, a field gets borrowed text, or `Free()` is called by hand, it is E345.

The same holds for a list that a function returns, when every `ret` gives back such a list or
an empty one: the caller frees it with its texts. The list, or one of its structs, may be passed to
a function that only reads it, and a method of the struct that only reads its
fields may be called on an element.

A single struct with new text is freed the same way when it is only read: a local filled where it
is declared or returned by a function, and a struct built inside a call, as in
`show(Row { name = a + b })` or `make(i).Size()`. It is E345 when that is not proven: a function
returns one of its texts, a text field is set again, the struct is assigned to another local, or
the function that builds it gives a field new text on one path and borrowed text on another.
A struct built inside a call whose other arguments have side effects needs its own local.

Structs inside structs are followed by their path, as in `Page { head = Row { name = a + b } }`.
A struct may also be kept in a local first (`r := Row { ... }`, then `rows.Push(r)`) when it is
given away once and only read before that. Like a list of texts, a list of structs may be
filled by a function that takes it as `rows &: Vector<Row>`.

Only a local that the function fills, or gets from a call that hands over owned text, can
be proven. On a global, a field, a parameter or an element of another container it is
refused too: call it where the container is filled, or in a small `@trusted` function.

### Function values and `dyn`

The compiler does not know which function `f(x)` runs when `f` is a value, but it knows the whole
program. The call can only run a lambda, or a function used as a value, with exactly the type of
`f`. A method of a `dyn` value can only be a method of a struct that is turned into that `dyn`
somewhere. What holds for all of them holds for the call:

- new text, a struct with new text or a list that is passed to the call is freed by the caller when
  all of them only read it. When one of them keeps or returns it, it is E345;
- the result is freed by the caller when all of them return new text. When only some do, it is
  E345: put a `str.Clone()` around the literal or the borrowed text;
- a struct that is turned into a `dyn` value is copied to the heap. That copy is freed when it is
  kept in a local or built inside a call, and is only read. The new texts of the struct are freed
  as well when no method of it keeps or returns one, and nothing takes the struct out of the `dyn`
  value again; otherwise it is E345;
- a function that returns a lambda with captured values on every path hands their memory to
  the caller, who frees it when the lambda is only called.

A `dyn` value owns its heap copy like a list owns its elements, wherever it is kept
(`compiler/semantic/sema_dyn.salam`). In a list, a map, a field, a variable that gets a new
value or a function result it has to be freed with `d.Free()`, returned, stored or moved, or
it is E496. Handing the same `dyn` value to two places, or freeing it twice, is E492.
`d.Free()` frees the copy and not the lists inside the struct, so a new struct that owns a
list cannot become a `dyn` value directly: that is E496 too.

A local list of `dyn` values or of lambdas that is only filled with new ones and then read is
freed with everything in it, also when a function returns the list. A lambda with captured
values that is kept anywhere else has no `Free()`, so nobody could free it: that is E496.

### Structs that own lists

A new struct that only owns lists and maps of plain values, such as `Vector<int>` or
`HashMap<int, f64>`, is freed by the compiler (`compiler/semantic/sema_drop.salam`). That covers structs of your own and structs of
`std` such as `bigint.Int`, `decimal.Dec`, `matrix.Matrix` and `tensor.Tensor`, and structs
inside structs:

```salam
price := decimal.FromInt(7)
println decimal.ToStr(decimal.MulInt(price, 3))
```

Both values are freed at the end of the block. This happens when the struct is new (the result of
a function, or a literal of new parts) and stays where it is: it is read, filled through `&:` or
through its own methods, or passed to functions that do not keep it. As soon as the program
frees, returns, stores, copies or replaces it, or passes it to a function that frees a part of
it, the compiler adds nothing and the usual rules hold: free it on every path, or it is E496.

A field may not have a global list as its default value: every struct that leaves the field out
would share that list, and freeing one would free it for all. Such a literal is E491.

Nothing is freed either when the struct also owns something else, such as a list of texts or of lists,
when a lambda captures it, and in the condition of a loop or an `else`.

A function may give back what it gets, as it came or inside a new struct. When every `ret` does
so with the same parameter, `same(fill())` and `boxed(fill())` own the new list like `fill()`
does. When only some do, or when only a part comes back, as in `items(row())`, nobody can free
the rest: that is E496, and the argument needs its own variable.

### Values without a name

A new list, map or struct with one of them that is only read inside a call, as in
`size(fill())`, is freed after the call. Where the compiler cannot insert that free, or where
nothing uses the value at all, it is E496. `try f()` counts like `f()`: a dropped result is
E496, and so is a local that is alive when a later `try` leaves the function.

The value of a `match` is what its arms give, also with a `ret` inside an `if` of the arm. An
arm that names a stored value shares its memory, so that value may not be freed while the
result is used (E492). When one arm makes a new value and another shares a stored one, nobody
can say whether to free the result: that is E492 as well, and the second arm needs a
`Copy()`.

### Byte buffers

`compress.ByteBuf` holds a raw pointer, so strict mode follows it like a `Vector`:

- a buffer that is never given to `compress.BufFree`, returned or stored is E496;
- using a copy after the buffer was freed or grew is E492. `BufSet` and `BufReset` work
  in place, so copies stay valid;
- what `ReaderFromBuf`, `BitReaderFromBuf` and `binary.ViewOf` return points into the
  buffer: it may not outlive it (E491), and the buffer may not grow or be freed while it
  is still used (E492);
- setting `data`, `len` or `cap` by hand, or building a buffer from them, is E490. An
  empty `compress.ByteBuf {}` is fine;
- `gguf.ParseGguf(b)` takes the buffer over. When it throws it does not, but strict mode
  cannot see that, so using `b` after a failed parse is refused too.

Use the functions that take the buffer itself, such as `GzipCompressBuf(b)`, instead of
`b.data` and `b.len`.

### New text

The compiler frees new text (`a + b`, the result of a function that returns new
text) by itself when it can see that it is only read. Strict mode looks again
after those frees are inserted: new text that is still only read, and that nobody
frees, returns or stores, is E496. That is text a lambda captures, text in an
array literal, such as `[name(1), name(2)]`, and text passed straight to a call in
a place where the compiler cannot insert the free. A `Vector` with `FreeAll()` holds
new text safely.

In strict mode, a function in user code that gives back a literal, a parameter or a field
of one (`ret p.name`) on one path and new text on another copies the first kind, so its
result is always new text. Other text, such as a global or an element of a container, is
not copied, and then nobody can free the new text: that is E496 too. Write
`ret title + ""` there. Without strict mode only literals that are not empty are copied,
because code that frees by hand may skip empty text or compare the result with what it
passed in.

### The memory report

`salam check main.salam --memory` prints, for each function of the program:

- every container that a local owns, with its fields;
- whether it can grow: a fixed number of additions, the loop that adds to it, or
  the call that fills it;
- who releases it: the compiler, a `defer`, a line that frees, returns or moves
  it, or `no free found`;
- a call to itself, because then the stack has no fixed limit.

It also lists the containers in globals and every `@trusted` function with its
reason, which is the code that has to be read by a person. The report works
without strict mode and does not change the result of the check. It describes the
source and does not count bytes. A container listed with a free may still miss it
on some path; strict mode (E496) is the check for that.

### Tasks

A task is a lambda or function given to `spawn` or to a function in `std/pool`
or `std/thread`. It may not reach a global that can change, and what it captures
may not change until `pool.GoWait()` or a similar wait. A call that waits by
itself, such as `pool.Map`, needs no extra wait. Sync types can be shared.

Not checked yet, so a program that strict mode accepts can still have these:

- text (`str`) in a map whose values are containers, in a struct that is built from a list or stored
  whole in a field, and in lists from `std` functions that the compiler does not know,
  unless the ordinary ownership checks find the leak;
- the new key and the replaced value of a second `Put()` with the same key, in a map that the
  program frees itself with `FreeAll()`;
- text from the few `std` functions that hand out text the compiler cannot follow, such as the
  strings inside a value from `json.Decode`;
- new text that is freed on some ways out of a function only, or whose old value is
  lost when the name gets a new one while another name still holds the old;
- elements that own a container inside a `std` type other than `Vector` and
  `HashMap`, such as `Slab`: only the outer value is followed;
- an element stored in a field, a global or a new struct inside a function value
  (phase 3);
- data races inside a `@trusted` function, which has to do its own locking;
- other `std` structs that hold raw memory or a handle and have no `Free` method, such as
  `compress.BitWriter`, `archive.Archive` and the archive file types;
- `std/`, which is trusted, and the frees that the compiler inserts itself;
- the code generated for pages, which is recognised by the names `salamWs*`,
  `__salam_ws_*` and `__salam_ro_*`. Strict mode refuses those names in
  source files (E426), so no other code gets this trust.

## Phases

| Phase | Content |
| --- | --- |
| 0 | this document, unknown markers are errors, the cost is measured |
| 1 | the verifier with rules 3, 4 and 8, `--ownership=strict` and `strict-report` |
| 2 | ownership of fields, elements and globals, recursive drop |
| 3 | function values, `dyn` and threads |
| 4 | proven indices |
| 5 | `Slab<T>`, `salam check --memory` |
| 6 | the default for user code, after one release of warnings |
| 7 | `std/` and `compiler/` migrated package by package |

The evidence is random testing: programs that strict mode accepts are generated
and run under the address sanitizer. Any report is a bug in the verifier. The
leak and thread sanitizers join with the phases that cover those errors.
