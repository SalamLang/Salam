# Compile-time memory safety without lifetime annotations

Status: **phases 1 to 5 implemented** (`compiler/semantic/sema_own.salam`,
`sema_strfree.salam`, `sema_summary.salam`). Phase 6 (moves) is in: a
`Vector` or `HashMap` moved on every path is E259 by default, while string
moves, escaping captures and moves on some paths warn by default and are
errors under an explicit `--ownership=error` (see "Moves (phase 6)"). This document supersedes
`DROP.md`, which stalled on exactly the question this design answers.

## The problem

Salam frees memory by hand. `Vector`, `HashMap` and `dyn` are C structs that
hold raw heap pointers, and `str` is a bare `char*`. A copy (`b := a`, or a
by-value argument) shares the heap buffer. After that:

- `free()` on one copy leaves every other copy dangling;
- `push` on one copy can `realloc` the buffer, so every other copy, every
  `.Ref(i)` pointer and every live iterator can dangle;
- `mem.Free(s as void*)` on a string leaves every other name for it dangling.

Nothing caught these. `SKILL.md` said it plainly: "Salam does not
borrow-check".

## The goal

Catch use-after-free, double free and dangling interior pointers **at compile
time**, with:

- **no annotations**: no lifetimes, no ownership keywords;
- **no new syntax**, so `std/` and `compiler/` keep building with the previous
  release (see "new syntax lags the seed");
- **no runtime cost**: the analysis only reads the program.

## How it works

The check is a flow-sensitive dataflow pass that runs once per function. Each
function is registered right after definite initialization
(`sema_check_fn.salam`) and checked once the summaries are ready
(`SemaOwnPost`). It only runs on functions that free something, call a
function whose summary says it always frees an argument (see "Function
summaries"), free in a `defer` and return a value, or (in warn mode) take a
`.Ref()` or `.Iter()`, so most functions cost nothing.

### Control-flow graph

`sema_own.salam` builds a small CFG over statement node IDs. It models what the
AST walk in `sema_definit.salam` cannot:

- `switch` fallthrough (an arm without `break` runs the next arm);
- `break` and `continue`, including `break` out of a `switch` inside a loop;
- `defer`: block scoped, run in reverse at block exit and on every `ret`,
  `break` and `continue` that leaves the block;
- loops, solved to a fixpoint.

Expression-level `match`, ternaries and short-circuit `and`/`or` are joined
locally.

### Access paths and buffer tokens

Every value is reached through an **access path**: `x`, `x.f`, `this.items`,
`p.*`. Each path maps to a set of **tokens**, abstract heap buffers:

| Token        | Made by                                                            |
| ------------ | ------------------------------------------------------------------ |
| init         | a parameter, global or `this` read before any write                |
| fresh        | an allocation site: a literal, a call result, a declaration        |
| field        | the buffer held in field `f` of a token                            |
| element `[]` | what `.Ref(i)` points at, inside a container's buffer              |
| old          | earlier allocations from a site that ran again (see recency below) |
| null         | a `Vector`/`HashMap` after its own `free()` nulled the header      |

`b := a` makes `b` point at `a`'s tokens. That is how a free through one name
is seen through every other name.

### Events

- `mem.Free(p)`, and `free()` on a `dyn`, free `p`'s tokens and leave `p`
  dangling.
- `free()` on a `Vector`/`HashMap` frees the buffer and nulls that header, so
  reusing the same variable is fine but any _copy_ now dangles. Reading it
  again (`v.len()` is 0) or freeing it again (a `defer v.Free()` after an
  explicit `v.Free()` frees a null pointer) is defined on every backend, so
  neither is reported; the same through a copy is E139 or E140.
- `.Copy()` and `.DeepCopy()` build a new buffer, so `b := a.Copy()` neither
  shares nor moves `a`'s buffer.
- `push`, `insert`, `reserve`, `ResizeSet`, `zeros`, `alloc` and `put` _may_
  move the buffer, which invalidates copies, `.Ref()` pointers and iterators.
- Passing a path to a `&:` parameter, or calling a method on it, may give it
  new contents, so its freed state is forgotten. This keeps phase 1 free of
  false positives at the cost of missing bugs that cross calls (phase 3).

### Precision

Each (path, token) pair carries its own freed flag, so a join only reports a
pairing that really existed on some path. Four techniques keep the false
positive count at zero on `std/` and `compiler/`:

- **Recency.** When an allocation site runs again, older pointers from that
  site are renamed to an `old` token. A swap such as
  `t := ...; mem.Free(q); q = t` inside a loop then sees two different buffers,
  not one.
- **Strong and weak updates.** A free is definite only when the path has
  exactly one possible buffer and that buffer is a single object. Frees through
  `old`, `[]` or a collapsed recursive field (`e.next.next...`) are weak and are
  never reported.
- **Stale-bit collection.** A freed bit on a buffer that nothing on that path
  can reach any more is dropped before a join.
- **Relational copies.** `b := a` copies `a`'s per-path flags, not the
  per-buffer summary.

## Diagnostics

| Code        | When                                                                                                                                 | Mode                       |
| ----------- | ------------------------------------------------------------------------------------------------------------------------------------ | -------------------------- |
| E139        | a path is used after its storage was freed on every path                                                                             | on, warn, error            |
| E140        | storage is freed twice on every path                                                                                                 | on, warn, error            |
| E141        | a returned value is freed by the function's own `defer`                                                                              | on, warn, error            |
| E256 / W142 | used after free on some paths                                                                                                        | error (default) / on, warn |
| E257 / W143 | freed twice on some paths                                                                                                            | error (default) / on, warn |
| E258 / W144 | a copy, `.Ref()` pointer or iterator used after a call that may have moved the buffer, or growth through a by-value copy (see below) | error (default) / warn     |
| E259 / W163 | an owned value used after it was moved (see "Moves (phase 6)")                                                                       | error (default) / warn     |
| E347 / W346 | an owned value used after it was moved on some paths only                                                                            | error (default) / warn     |
| E176        | a call that returns a new heap string is a bare statement, so the result is dropped                                                  | on, warn, error            |
| E250        | a local holds a struct whose fresh heap string field is never freed or handed on                                                     | on, warn, error            |
| W343        | an owned struct field is overwritten, or left unfreed at a return, on some paths only                                                | on, warn, error (warning)  |
| E345 / W344 | a local owns heap memory that is not freed, returned or handed on along some path                                                    | error (default) / on, warn |

### Growth through a copy

A `Vector` or `HashMap` handle is a header that names its storage. Binding,
passing by value and returning copy the header, so growing one copy can free the
storage the others name. E258 reports it in four places:

- a use of the original after a copy of it grew. A function or method whose
  every `ret` hands back the same field, parameter, global or element is
  summarized, so `w := shelf.Items()` makes `w` a copy of `shelf.items`;
- growth of a temporary that still shares storage: `shelf.Items().Push(1)`,
  `m.Get(k).Push(1)`, `add(shelf.Items())` or `add(shelf[0])` where `add` grows
  its parameter and does not keep or return it. A temporary that is a new
  container is not affected;
- a return (or the end of a function) while `this`, a `&:` parameter, a by-value
  parameter or a global still names the storage that a copy grew away from. The
  caller's original is the one left behind;
- a struct passed by value to a function that grows one of its fields: the
  caller's struct still names the old storage.

The fix is always one of: grow the original (directly or through `&:`), store
the grown copy back, or grow a `.Copy()`.

Growth behind a pointer (`this.cache.ips.Put` where `cache` is a `Cache*`) is
not counted as growth of a copy: every copy reads the one header behind the
pointer. The return rule reports a path only when every buffer it may hold there
was grown away from, so rotating generations (`old = cur`, `cur = HashMap {}`,
then `cur.Put`) stays legal.

`Pop`, `Clear` and `RemoveAt` change only the header's count and never move
storage, so they are allowed through a copy. The original keeps its own count,
and after `RemoveAt` it reads the shifted elements. JavaScript emits a `Vector`
as a plain array and a `HashMap` as a `Map`, which have one length, so there the
original sees the new one.

An element of a `Vector` or `HashMap` that is itself a `Vector` or `HashMap` is
tracked the same way. `row := grid.Get(i)`, `row := grid[i]`, `First`, `Last`,
`GetOr` and the variable of `each row in grid` bind `row` to that element, with
one token per binding site. Growing `row` leaves the element in the outer
container pointing at the old storage, so a later read of the container's
elements (`grid.Get(j)`, `grid[j]`, `each`) is E258, and so is returning from a
function that got the container through `this`, a `&:` parameter, a by-value
parameter or a global. Writing the grown row back with `grid.Set(i, row)`,
`grid[i] = row` or `m.Put(k, row)` clears it; `Pop`, `Clear`, `RemoveAt` and
`Truncate` clear it too. Growing the outer container (`grid.Push(other)`) keeps
the state, because the new storage copies the stale headers. A row stored with
`Push`, `Insert`, `Set` or `Put` is tied to its slot, so growing the row after
storing it is reported at the next read of the container. The tracking is per
site, not per index, so it can say that some element is stale without saying
which, and `Free` or `Get` in a loop over different elements is never reported.
Elements that are not containers, struct elements and pointer receivers are not
tracked.

A field of a struct literal is bound like a name: after
`h := H { items = grid.Get(0) }`, growing `h.items` is growth of that element,
also when the literal sits in a field of another literal.

The result of a function or method that hands back a struct value (`ret
this.cfg`) is a copy of the source struct: growing `c.items` afterwards is
reported when `shelf.cfg.items` is read, like the container results above.

A call through a `dyn` value uses the join of the summaries of every method
that can run there: the methods of each `impl` of the interface, and of each
struct that is converted to that `dyn` type somewhere in the program. If one of
them grows a container argument, the call counts as growing it, also when it
happens inside a function that only passes the container on. If every one of
them only reads the argument, a by-value container is not moved by the call.
Only growth and this read-only case use the join. What the compiler frees by
itself does not: a string passed to a `dyn` method is still treated as kept.
The program is checked after all its files and packages are loaded, so it does
not matter in which file the conversion is. A warm build also checks the
standard library on its own, before it gets the program.

A local callback has one known callee: a name bound once, without `mut`, to a
lambda, and only ever called in the same function. Its calls use what the
lambda body does (`sema_owncb.salam`):

- growing a `Vector` or `HashMap` parameter counts as growth of the argument,
  and a parameter that is only read does not move the argument;
- a lambda captures by value, so a captured container is a copy of the header
  made where the lambda is written. Growing it inside the lambda leaves the
  outer name on the old storage, and a later use of the outer name is E258, as
  is returning while `this`, a parameter or a global still names that storage.

A local of the lambda that copies the parameter or capture (`mut r := row`) is
followed too, so `r.Push(n)` counts as growth of `row`. The local needs a name
that is declared once in the lambda and is not assigned again.

A parameter or capture that the lambda assigns, uses in a nested lambda or
shadows is not followed.

A captured struct that holds a `Vector` or `HashMap` is followed through its
fields: `holder.items.Push(n)` in the lambda counts as growth of
`holder.items`. Calls are followed too: a method of the struct
(`holder.Add(n)`), a function that takes it by reference or by value, and the
functions those call, each one read once. Setting another field, such as
`holder.count = n`, changes nothing. These are not reported:

- growth of a field that the lambda, a method or a function that gets the
  struct by reference has assigned before, because it may then belong to the new
  container. "Before" means earlier in the source: an assignment inside an `if`
  counts also when it does not run, so growth after it can be missed;
- growth that the lambda itself stores back with `Set` or `Put`, as in
  `grid.Set(0, holder.items)`. The store has to run every time after the growth
  (the same block or the one around it, with no `ret`, `break` or `continue` in
  between), and it has to go to the element that the struct was made from: the
  same container and the same slot, written as the same literal or the same name
  that never changes. The lambda may set the field to an empty value after the
  store.

The struct is not followed when the lambda assigns it as a whole, copies it to
another name, takes its address, uses it in a nested lambda, or passes it to a
function that keeps it or whose body is not known (a function value, `dyn` or
C). A field reached through a pointer is shared with the outer name, so growing
it is not a problem.

Structs passed by value are followed through four calls inside each other. A
deeper call, or a function that passes its copy to itself, ends the check: for
the whole struct no growth in the lambda is reported, for a field only the
growth of that call is not.

A callback parameter is followed when the program shows every value it can get
(`sema_ownpass.salam`): the function is private, not generic, not a method and
not `throw`, its name appears only in direct calls, the parameter is only ever
called in its body, and every call passes a lambda or a name bound once to one.
Then

- a call such as `run(fill, row)` uses the effect of the lambda it passes, on
  the arguments that `run` hands to its callback. Another call that passes a
  lambda which only reads is not affected;
- inside the function, where the lambda depends on the caller, `f(v, n)` counts
  as growth or as a read only when all the lambdas agree;
- `run(fill, grid.Get(0))`, where the lambda only reads or grows the row and
  `run` does not keep it, is E258 like growth of any other temporary that
  shares storage.

A callback in a struct field is followed when the struct is a local built from
a literal that gives the field a lambda, and is only used to read fields, to
call them and, for a `mut` struct, to assign other fields. Assigning the struct
again or assigning the callback field ends this. A container that the lambda of
such a field captures and grows is moved when the field is called.

A lambda passed to a function or method declared in the program is also checked
for the containers it captures. The lambda may be written at the call
(`visit((k: int): row.Push(k) end, 1000)`) or bound once to a name first
(`visit(grow, 1000)`). When its body grows a captured Vector or HashMap, what
that container points into is treated as moved at the call, as for a local
callback called directly.

Growth is also followed when the lambda is known at the call but the function is
not one of those above, for a row bound to a name (`row := grid.Get(0)`, then
`run(fill, row)`). The call passes a lambda or a name bound once to one, and
the function, or a function it hands the callback and the row on to (eight calls
deep at most), passes the row to that callback. The function may be public,
generic, `throw` or a method here, because only the lambda of this call is
used. This only reports growth; it never turns a kept argument into a read. A
temporary such as `grid.Get(0)` passed this way is E258 too, when every
callback it reaches only reads and grows the row.

The lambda of the handing call may also be a parameter of the calling function,
as in `apply(f, row)` where `f` was passed in. That function must be private,
not generic, not a method and not `throw`, only called directly, every call must
pass a lambda, a name bound once to one, or its own callback parameter that
follows the same rules (any number of steps) for `f`, and `f` may only be called
or passed by value to a declared function. A direct call `f(row)` in such a
function is followed too, also when `f` is passed on elsewhere in it. The growth is reported when every one
of those lambdas grows the row.

Not covered: growth through any other function value (a parameter or a field
outside these cases, a `mut` or reassigned variable) is not
summarized, because the callee is not known, so passing a row to one is treated
as a read.

E176 covers user code only (not `std/`). `input`, `trim`, `upper`, `lower`,
`repeat`, `substr` and `concat` count as returning a new string, so
`s := x.Trim()`, `s := input "p"` and `s := x.Trim().Upper()` are freed for
you, including the intermediate strings of a chain. A bare statement such as
`x.Trim()`, `x.Trim().Upper()` or `input "p"` is rejected, because nothing
holds the result.
Keep the result in a variable that is used, or free it with `mem.Free`.
`--ownership=off` skips the check.

E250 follows a struct that owns a fresh heap string through function returns:
`u := ask()` where `ask` returns `User { name = answer }` (with `answer := input "n"`) makes `u` the
owner of `u.name`. If every use of `u` only reads that field, the string is
never freed and the compiler rejects the declaration. A `mut` struct that gets
a fresh string through `u.name = ...` is checked the same way, unless `u` is
reassigned or used as a whole. Only functions written in user code are
followed; a struct returned by a `std/` function is never reported. Free the
string with `mem.Free(u.name as void*)` or with a method of the struct that
does, or return or store `u` so its new owner frees it. Any use of `u` as a
whole (passing it, returning it, copying it) counts as handing it on.
A bare statement that calls such a function (`ask()` on its own) is rejected
the same way, because nothing holds the result.

### Structs that free their own fields

A struct declared in user code owns a `str` field when one of its methods
frees it with `mem.Free(this.field as void*)`, directly or through another
method of the same struct:

```salam
struct User:
    pub name: str = "guest"

    pub func Free():
        mem.Free(this.name as void*)
    end
end
```

A value of such a struct must be freed: E250 fires for every owned field that
no call such as `u.Free()` releases, and names only the fields the method
leaves out. So that the method is always safe to call, the compiler stores a
private heap copy in an owned field whenever the value is not already a new
string: a literal, the declared default, a parameter or another variable. A
string that is already new (a concatenation or a call that returns a fresh
string) is stored as it is. The same happens to struct literals in global
initializers, to field defaults and to literals nested inside field defaults,
also with `--ownership=off`. Because the field gets its own copy, a function
that only stores a parameter there does not keep it, so the caller still frees
the temporary it passed. `str` is never null, so the method needs no check
before it frees a field.

Assigning to an owned field does not free the old value; free it first. E250
reports an assignment, or a method call, that drops the string an owned field
holds. The check runs once per function over the control-flow graph of phase 1,
so branches, loops, `break`, `continue`, early `ret` and `defer` are followed
the same way as for use after free. It tracks every pair of a local struct and
one of its owned fields, plus the owned fields of `this` inside a method:

- the field owns a string after a struct literal, a call whose summary says it
  returns the struct with that field set, or an assignment to the field;
- it no longer owns one after `mem.Free(x.field as void*)`, a method that frees
  it, or anything that hands the string or the struct on: storing or returning
  the field, passing the struct to a function (other than `print` and its
  variants), copying it, or calling a function that keeps the field;
- assigning to the field, or calling a method that assigns to it without
  freeing the old value, while it still owns a string, is a leak.

When the field owns a string on every path that reaches the assignment, the
leak is certain and E250 is an error. When only some paths reach it with a
string (a free in one branch only, for example), the compiler gives W343
instead: correlated conditions can make such a path impossible, so it stays a
warning in every mode. Both messages point at the allocation ("allocated
here") and at the assignment ("overwritten here without freeing"). For an
assignment E250 also offers a fix that inserts `mem.Free(x.field as void*)` on
the line before it, written in the language of the file. The fix is offered
only when `mem` is imported, the right side does not read the struct (`b.name =
b.name + "!"` would read freed memory) and the assignment starts its own line
(in `if c: b.name = s end` the free would run on both paths). Otherwise E250 is
reported without a fix. The fix is not applied by `check --fix`, because it
frees memory.

The same pass looks at the returns. A local struct whose owned field is freed
or handed on along some paths to the end of the function, but still owns its
string on others, gets W343 on its declaration, with "never freed on this
path" on each `ret` that leaks. A local that is never freed on any path, one
declared inside a loop, and one that escapes on some path are left alone, so
the warning only fires where the function already shows how the struct should
be released.

Methods get a summary per owned field, computed by running the same analysis on
the method body with the field holding the caller's string: the method leaves
it alone, frees it, replaces it after freeing it, or replaces it without
freeing it on some or all of its paths. Calls to other methods of the same
struct are followed through their own summaries; a recursive call, a method
that captures `this` in a lambda, or anything the analysis cannot follow makes
the field unknown, and an unknown field is never reported. So
`b.Touch()` that only counts calls keeps `b.name` owned, `if b.Ready():` reads
it, `b.Rename(s)` that frees before it assigns is fine, and `b.Set(s)` with
`this.name = s + "!"` is reported at the call, with a second label on the
assignment inside `Set`. The assignment inside the method is not reported by
itself, because the value the caller passes in may already be handed on (a
getter that returns `this.name`, then `Set`).

Conditional parts of an expression (a ternary arm, the right side of `and` or
`or`, a `match` arm) free or hand on the field only on the paths that run them,
so a later assignment is W343, and they make the field unknown when they would
give it a new string. A local whose name is also
bound by `each` or `repeat`, that is declared more than once, or that a lambda
captures is not tracked.

A local `Vector` or `HashMap` that receives such structs is reported when
nothing ever frees the elements' strings: the function only fills it, reads
fields of its elements, frees the container itself, and

- iterates it with `each x in v`, or binds an element with `x := v.Get(i)`,
  where `x` is only read (its owned fields are read, it is printed, or a
  method is called whose summary leaves every owned field alone);
- passes it to a function that does no more than that with its parameter,
  followed up to three calls deep.

`each x in v: x.Free() end`, a `mem.Free(x.field as void*)` in the loop, or a
callee that does either counts as freeing the elements, and returning,
storing or handing the container to anything else counts as handing it on.
Neither is reported.

Both checks stay silent when they cannot be sure. They do not follow fields
reached through a pointer, a parameter passed with `&:`, a `HashMap` that is
iterated, or elements reached with `.Ref()`. A struct that
is assigned as a whole (`b = make()`) starts over from the new value; the old
value's strings are not reported there.

`--ownership=off|on|warn|error` picks the mode; `error` is the default since
2026-11-20, so every memory issue stops the build. Some move checks that are
new in phase 6 are the exception for now: a moved string, a capture by an
escaping lambda and a move on some paths only are warnings by default, and
only an explicit `--ownership=error` turns them into errors. A `Vector` or
`HashMap` moved on every path is E259 by default (see "Moves (phase 6)"). The four checks that are
warnings in the other modes get their own error codes there (W142 is E256,
W143 is E257, W144 is E258, W163 is E259), because E142 already names the
`try` check. `warn` keeps them as warnings for code that is being migrated;
`on` reports the errors plus W142 and W143; `warn` adds W144, which needs a
wider relevance scan. Measured on 2026-11-03: `salam check` on typical test
programs that import std took 0 to 9% longer (0.77s to 0.84s for
`image_demo`), and on `compiler/main.salam`, which is unusually heavy on
containers, 10.2s to 15.1s.

W144 became the default once `--ownership=warn` reported nothing on
`compiler/`, `std/` and the test programs. Two fixes in the stale-bit
collection got it there (28 false W144 in `compiler/nativegen` and
`compiler/nativelink`):

- the first state to reach a join was copied without collection, so a
  moved bit from a branch that had rewritten the struct leaked into the
  other branch;
- a field token counted as live whenever its root token was, so the copy
  that `each x in g.field` makes kept every other field of `g`'s old buffer
  alive. A token is now live only if some path holds it or holds a token it
  is a field of. Messages exist in English and Persian (`compiler/i18n.salam`).

On the day phase 1 landed, `on` reported nothing across `compiler/`, every
`std/` package reachable from the test suite, and all 3,129 test programs.

### Leaks the compiler cannot free (W344, E345)

The automatic frees below (phases 2 and 4) cover a local when every use of it
is a read, and with a drop flag when the other uses hand it on as a whole
statement. A local the rewrites cannot cover used to leak in silence. A
separate pass,
`compiler/semantic/sema_ownleak.salam`, now runs after those rewrites and
reports what is left:

- a `str`, `Vector` or `HashMap` local that holds new memory (a join, a call
  whose summary says it returns a fresh value, or an empty container literal
  once something is pushed into it) and reaches the end of its scope, a `ret`,
  or the next pass of a loop without being freed or handed on;
- a `mut` local that gets a new value while it still owns the old one.

Handing on is anything the compiler cannot prove to be a read: `ret`, storing
it in a container, a field or another variable, passing it to a parameter the
callee keeps or frees, passing it by reference, capturing it in a lambda, or
freeing it by hand (`mem.Free`, `.Free()`, `defer`). The pass is a forward
dataflow over the same control-flow graph as phase 1, so a `ret`, `break` or
`continue` that skips the free is seen. The diagnostic points at the
allocation (`allocated here`) and at the `ret` or the end of the scope where
the path leaks. When nothing ever hands the local on, it carries a fix that
adds `defer x.Free()` or `defer mem.Free(x as void*)` (the latter only when
`mem` is imported). Locals the earlier passes already free, locals whose
flag-guarded frees come from the reassignment rewrite, names declared twice in
one function, locals inside `match` arms that yield a value, and `std/` files
are left alone. A lambda body is checked on its own, like a function, so a
local declared inside a lambda is reported the same way. Structs that own
strings stay with E250.

The graph follows `break N` to the loop it names, so the error path of a
`try` inside a loop inside a `try:` block leaves both. A `repeat 1:` loop,
which is also how a `try:` block is lowered, runs its body once and has no
edge back to its head; before, a value handed on inside the block looked
like it was handed on again on a second pass (E259).

The code is W344 in the default mode, `warn` and `on`, and E345 only when
`--ownership=error` is written on the command line, so existing programs keep
building while `std/`, `compiler/` and the tests are migrated. Making it an
error by default means passing `true` for an unset `--ownership` in
`cli_api.salam` (`sm.SetLeakCheck`). `SALAM_LEAK_STD=1` also checks `std/`,
which is how the library is swept.

A bare call statement whose result is a fresh `Vector` or `HashMap`, or a
fresh `str` inside `std/` (user code gets E176 for that instead), is now kept
in a hidden local and freed at the end of the block, like `_ := f()`.

### Elements inside a container (issue #5507)

`Vector.Free()` and `HashMap.Free()` release only the container's own
arrays. When the elements are themselves owned heap values — the pieces
of `str.Split`, `Fields` or `Graphemes`, lines from a file, keys and
values put into a map as fresh strings — freeing only the container
leaks every element, in silence: the auto-free pass managed the
container, and the leak pass above skips locals the auto-free pass
manages, so integer containers were fine and string containers leaked
about 160 bytes per `Split`/`Free` pair in a server hot loop.

A pass in `compiler/semantic/sema_strfree.salam`
(`sf_report_shallow_frees`) now reports that shallow free: E345 in the
default (error) ownership mode, W344 under `--ownership=warn` and `on`,
pointing at the `Free()` call. It fires only for a local container whose
elements are known owned — a `Split` call, a call whose summary says it
returns a fresh container of fresh elements (`sum_elemf`), or an empty
container that had owned values pushed or put into it — and only when
the elements were not otherwise disposed of. Accepted, and reported
nowhere, are:

- `FreeAll()` (new on `Vector` and `HashMap`, Persian `آزادسازی همه`),
  which frees every element and then the container;
- freeing the elements by hand in a loop: `mem.Free(parts.Get(i) as
void*)` or `mem.Free(parts[i] as void*)`, an `each` loop that frees
  its loop variable (directly or through a callee that frees its
  parameter), a temporary taken from `Get(i)`/`parts[i]` and then freed
  in the loop, or `Get(i).Free()` in a loop for elements with a `Free`
  method. A `FreeAll()` in only one branch of an `if`, and a single
  element freed outside a loop, dispose of the rest on the other paths,
  so neither suppresses the report;
- for a `HashMap`, freeing the keys with `each key, _ in m` when the
  values own no memory;
- handing the whole container on (returning it, storing it, passing it
  to a callee that keeps it).

`FreeAll()` reads its elements as raw pointers, so it is only for
elements that are heap pointers the container owns (`str`, `T*`):
calling it on literals, borrowed strings or plain numbers frees those
values as if they were pointers and crashes, and on struct elements it
frees the first field's bits as a pointer with no check at all (free
the structs with their own `Free()` first, then call `Free()`). The same limit applies to a `Vector<Vector<str>>`:
free the inner vectors first.

Known limits, deliberately conservative (no report rather than a false
one): a container whose elements come from a freshly returned container
that merely rearranges a caller's elements (`Shuffle`, `Reverse`, a
shallow slice) is not reported, because its summary has `elemf` off;
elements handed out one by one with `Get` while the rest leak are only
reported when the container itself is also freed shallowly; and files
under `std/` and under `compiler/` are left alone, as with the leak
pass's std exemption. Reporting a container that is never freed at
all, and elements handed out one by one while the container leaks, is the
W344 report above (#5509); an `E345` error for it would need every `std/`,
`ai/backend` and site file to be clean first.
`SALAM_LEAKCHECK=1` runtime reporting is not
implemented; `salam memcheck` / AddressSanitizer remain the way to find
leaks the static passes cannot prove.

## String temporaries (phase 2)

Two changes stop the string garbage that `+` used to leave behind, with no
change to what a program means:

A local container whose elements are known owned (a `Split` call, or a call
whose summary says `elemf`) and that is never freed or handed on is reported as
W344 ("is never freed or handed on"). When the compiler can free only the
backing array because a piece is handed out (`parts := str.Split(line, ",")`
then `ret parts.Get(0)`), it frees that array and warns that the other pieces
leak. Both are errors (E345) in the default ownership mode and warnings (W344)
under `--ownership=warn`, and both skip `std/` and `compiler/`. To keep a leak on purpose, put `@leak "reason"` (Persian `@نشت`)
before the function: the leak checks and these two reports skip it. Copying the
piece you keep with `str.Clone` and calling `FreeAll()` on the container is the
fix that frees everything.

- **Fused chains.** `a + b + c + ...` on strings is flattened and built by one
  call, `salam_strcat_v` in C or inline IR in LLVM. It measures every part,
  allocates once, copies, and frees the parts it created itself: the
  number, `char` and `float` to string conversions. Before, every `+` allocated
  its own result and the intermediates were never freed.
- **Auto-free of fresh locals.** `x := a + b` (immutable, declared directly in
  a block) gets a synthesized `defer` that frees `x` at the end of its scope,
  but only when every use of `x` is one that cannot keep the pointer:
  - an operand of `+` or a comparison;
  - an index read, or a `switch`/`match` subject;
  - an argument to `print`/`println`;
  - a `str` method returning a non-string, `substr` or `concat`;
  - a `str` package function returning a non-string.

  Returning, storing, assigning, capturing or passing `x` anywhere else keeps
  today's behavior. JS and the interpreter see the deferred statement as a
  bare read, so their garbage collectors stay in charge.

`--ownership=off` turns the auto-free off along with the checks.

Measured on a one-million-iteration loop that builds a five-part string:
0.40s to 0.16s (C), 0.35s to 0.12s (LLVM); 157 MB leaked to 0. The compiler
itself, built with these changes, leaks about 9% fewer blocks for `salam build`
(193,185 to 175,468).

Temporaries that are never named get the same treatment. A fresh `a + b`, or
a call whose summary says it returns a fresh string, written directly as an
argument of a call, is hoisted into a synthetic local right before its
statement and then freed by the rules above. That happens only when:

- the statement is an expression statement, a declaration, an assignment, a
  `ret`, or an `if` (its first condition only, never a loop condition or an
  `else cond:`);
- the callee's summary says it only reads that parameter, or the callee is a
  `pure` function that returns a number or a `bool` (so it cannot keep or
  return the argument); `print` and `println` already split chains and are
  skipped; externs and unknown callees keep today's behavior;
- the temporary is evaluated whenever its statement runs: not in a ternary arm
  or a `match` arm of that statement, and not inside a lambda (`and`/`or` and
  statement `match` arms are covered below);
- hoisting does not reorder side effects: everything evaluated before it in
  the statement is a pure expression; if the temporary itself calls an impure
  function, only literals and local variables may come before it, and nothing
  in it may pass a variable by reference, build a lambda or hold a `match`
  (then only literals may come before it).

In a function that throws, a plain `ret f(x + "a")` hands its value to the caller inside an `Ok` result.
The hoisting looks through that wrapper, so `ret size("p" + i)` and `ret size(try fresh(i))` free their
temporaries like they do in a function that does not throw. A `try` call whose result is a new `str`,
used as one side of a join (`size(try fresh(i) + "x")`), is hoisted into a local the same way.
A function value (a parameter or a field of type `func (..) str`) that is called in an argument position
is still not freed: the callee is unknown, and a lambda may return a text it does not own.

Results of `str.FromInt` and the other `numfmt` conversions are still not
freed: `numfmt` allocates with libc `malloc` (it sits below `mem`), so its
results are not `mem.Free` blocks.

An `else cond:` condition gets the same hoisting. The `else cond:` is wrapped in an
`else` block that holds the temporary, which is freed at the end of that
block.

A string expression counts as new, and is freed under the same rules, when it
is a concatenation, a call that returns a fresh string, a ternary whose two
arms are new, a `match` expression whose every arm ends in a new string, or
the value of `try f()` where every successful `ret` of `f` returns a new
string. A bare `try f()` statement keeps the value in a hidden local so that
it is freed too.

When the right operand of `and` or `or` holds a temporary, the compiler first
splits the expression into `mut c := left` and `if c: c = right end` (`if not
c` for `or`), so the temporary exists only when the right operand runs. This
happens under the ordering rules above, in the same statements and in
`else cond:` conditions.

Statement `match` arms are handled like any other block. The arm blocks of a
`match` that yields a value, and of a statement `match` inside such an arm, are
left alone; blocks nested deeper inside them are handled.

In a statement `match` arm a local can also be assigned or passed to an out
parameter, like in any other block. A function that returns a local which it
filled through an out parameter counts as returning new text, so the caller
frees it.

A condition of an `until` loop that holds such a temporary is moved into the
body: the loop becomes `until true` and starts with `if not cond: break end`,
so the hoisting above applies to it and the temporary is freed on every pass,
including `continue`, `break` and `ret`.

A ternary where only some arms are new strings, when it initializes a local,
is assigned to a local, or is an argument the callee only reads, gets the other
arms copied (`arm + ""`), so the whole ternary is new and is freed like any
other. The copy costs one allocation per evaluation of a borrowed arm.

A ternary whose arm holds a temporary, such as `c ? width("x" + i) : 1`, is
written out as `mut r := <zero>` followed by `if c: r = a else: r = b end`, so
each arm is a plain statement and its temporaries are freed right after it. This
needs the same ordering rules as `and` and `or`, and a result type with a zero
value: `bool`, `str`, an integer or a float. A declaration `x := c ? a : b` is
rewritten in place so that `x` itself is the managed local.

For `try f() catch fallback` with a `str` result, the fallback is evaluated
before the call, so a new fallback was dropped whenever the call succeeded. If
either side is a new string, the compiler frees the fallback before the success
value replaces it, and copies a borrowed success value or a borrowed fallback
(only when the fallback is used), so the result is always a new string and the
local that receives it is freed.

A call through a local that is bound once, without `mut`, to a lambda counts as
new when every `ret` of the lambda is a new string.

A local only counts as holding a new string when every use of its name is inside
its own scope. A function that also reads a global or a parameter of the same
name elsewhere is treated as returning a borrowed string, so nothing is freed.

A `match` that yields a value, where only some arms are new strings, gets the
other arms copied the same way as the ternary above, when it initializes a local
that is only read, is assigned to a local that is never handed on, or is an
argument the callee only reads. An arm that holds a lambda or another `match`
turns this off.

A `throw` function returns a new string when every successful `ret` does: a
join, a call that returns a new string, `try` of another such function, or a
local that holds one and is only read or returned. A `ret` inside a `match` that
yields a value is the value of that arm and is not counted.

Still not freed: results of a `throw` function that returns a borrowed string on
some path, calls through function values that are parameters, fields or
reassigned, a partly new `match` whose local is also stored or returned, and a `str` passed by
reference to a function that does not assign it first on every path, unless that function is in the
"owned in, owned out" class (see "Out parameters"). A function
assigns it first when the first statement that names it is a plain assignment of
a new string, or an `if` chain with an `else` where every branch does that, with
no `ret` before it and no condition reading it.

A `match` arm that yields a value is freed when it is plain: its last statement
is the yield, and nothing else in the arm returns, breaks, continues, throws,
uses `try`, defers, or holds a nested `match` or lambda. The yielded value is
first stored in a temporary, then the arm's fresh `str` locals and call
temporaries that are only read are freed before the yield. No backend runs
defers at a yield, so these are plain frees placed in the arm. A local that is
yielded or handed on is left alone.

Lambda bodies are rewritten as units of their own, once per lambda even when
copies of a component share its statements. Variables captured from the
enclosing function are never freed from inside the lambda, and a lambda local
that a nested lambda captures is left alone.

### Out parameters

A `str` local passed by reference stays managed when the callee is a plain
function (not `throw`) whose first use of the parameter is an unconditional
`out = <new string>` before any `ret`, and which only reads or assigns new
strings to it afterwards. A local or a parameter does not count as a new string
here, even when it holds one. The call must be a statement of its own that names
the local once. The caller frees the old value before the call and owns the new
one after it.

A callee that reads the old value, or assigns the parameter on some paths only,
belongs to a second class, "owned in, owned out" (`sema_ownio.salam`). The
caller always hands over a buffer it owns and owns whatever comes back:

```
if not __own12: s = s + "" end
maybe_set(s, i)
__own12 = true
```

and the callee frees the old buffer at each assignment, after the new value is
built, and copies a value it only borrows (a literal, another parameter, a
global, a field):

```
__io40 := out + "." + i
free(out)
out = __io40
```

The contract only holds when every call site follows it, so a function joins
the class only when all of these are proven, and otherwise nothing changes:

- it is a private function of user code, not a method, server or generic
  function (a `throw` function may be one: every exit leaves the variable with
  a buffer the caller owns, the old one or the new one), and its name appears nowhere except as the callee of calls
  the compiler resolved (no `&name`, no function value, no generic body);
- in the callee, the parameter is only read, assigned in a plain statement, or
  passed on to a function of the same class. Copying it to another name,
  storing or returning it, capturing it, or an `each`, `switch` or `match` over
  it turns the class off, and so does assigning another local to it;
- each call is a statement of its own (or the hidden statement that `try` makes
  of a throwing call) that names the argument once, outside
  lambdas and `match` arms, and the argument is a managed `mut` local (see
  "Reassigned string locals") or the caller's own parameter of this class.

One call site that passes a global, a field or an element keeps the function on
the old behavior. The pass runs after all other rewrites and removes functions
from the class until nothing changes, so recursion is handled. Any other callee
keeps today's behavior.

### Errors caught from std

`OwnMessage` and `OwnPath` hand a heap string to an `Error`, and `Release()`
frees it. The code that receives an owned error owns it, copies share the same
text, and only one copy may release it. Throwing one stored owned `Error` more
than once is not supported.

A program that adds an `impl` on `Error` gets no automatic release at all,
because its own `ToStr`, `KindName`, `Is` or `Release` may keep one of the
strings. Otherwise a `catch e:` block calls `e.Release()` by itself, as its last
step, when both of these are proven:

- Every failure that can reach it comes from a direct call to a function in
  `encoding.binary`, `npy`, `data`, `ai.gguf`, `ai.tensor`, `ai.nn` or `jwt`,
  or to a function or method of your own that has no `try` of any kind and
  whose every `throw` is a text literal or a join that starts with one
  (`throw "bad id " + id`). Such an error is built at the `throw`, so nothing
  else holds it. A function of your own that only passes errors on counts the
  same when every `try` in its body is a plain `try f()` of such a function,
  however many levels deep: `try:` blocks, `try ... catch` fallbacks, calls to
  std, `dyn` values, function values, generics and lambdas turn it off (the
  `try:` blocks that only rethrow are described below). A `throw` in the block,
  or any other throwing call in it (one of your own functions that throws a
  stored `Error`, a call on a `dyn` value or through a function value, a generic
  function), turns this off, because that code may have kept a copy of the error.
- The catch body keeps nothing of `e`. It may read `e.kind`, `e.offset`,
  `e.line` and `e.column`, call `e.Is`, `e.ToStr` and `e.KindName`, pass
  `e.message`, `e.code`, `e.context` or `e.path` straight to `print` and its
  variants, and join or compare those strings with other text, or call `Len`, `Includes`,
  `StartsWith` or `EndsWith` on them (they return a number or a bool). It uses only
  plain statements, `if`, `until` and `repeat`.

Anything else leaves the error as it is, including any other method call on one of
its strings such as `e.message.Trim()`: copying or passing on `e`, storing one
of its strings, freeing one by hand, calling `Release()` yourself, `throw`,
`match`, `switch`, `each`, `defer` or a lambda. A path that leaves the body with
`ret`, `break` or `continue` releases the error just before it, as described
below.

`throw "a" + b` (a `str` made by a join) builds its `Error` with `OwnMessage()`,
so the message is heap text that `e.Release()` frees. After `Release()` the
message is `""`: do not also `mem.Free(e.message)` it. A message that is a
literal or a variable is not owned and is left alone. A catch that does not call
`Release()` still leaks the message, as before, unless the auto release above
applies.

`Wrap` on an error that already has a context joins the two texts into a new
heap string and `Release()` frees it with the other strings. In a chain of three
or more calls with literal texts, such as `e.Wrap("a").Wrap("b").Wrap("c")`, the
compiler joins all but the last text itself (`e.Wrap("b: a").Wrap("c")`), so no
middle context is built. A middle context is still dropped, and leaks, when the
error already had a context before the chain or a text is not a literal.

`e.Wrap(what)` where `what` is a local made as `what := "a" + b`, never reassigned, named nowhere
else in the function and not inside a loop or a lambda, hands the text to the error as `Wrap` of a
join does: the error owns it and `Release()` frees it. A local with any other use (read again,
passed on, built by a call) keeps the old behaviour: the context borrows the text and nothing
frees it.

The messages that `encoding`, `encoding.value`, `encoding.url`, `conv`, `time`,
`csv`, `toml`, `serde`, `msgpack`, `protobuf`, `xml`, `xpath` and `onnx` build at
runtime are marked with `OwnMessage()`, so `e.Release()` frees them too. An
`xml` or `xpath` parser that records its failure before throwing keeps a flag beside the text, so
only a text it built itself is marked and a literal one is never freed. The
messages of `json`, `query`, `envfile` and `regex` are literals.

A function of your own whose only `try:` blocks are of this shape also counts as one that passes
errors on: the block holds calls to functions of your own that pass on or throw fresh text (or to
the std functions listed above), and every `throw` in its `catch e:` body is `throw e` or
`throw e.Wrap(...)` (also chained) where the `Wrap` texts do not mention `e` and hold no `try`,
`throw` or lambda. The throws may sit at the end of the body or in the branches of an `if`, and a
path may also end without a throw. Everything else in the body only reads `e` the way the auto
release above allows: one branch that stores `e` turns the whole function off. So
`catch e: throw e.Wrap("loading " + name)` through any number of functions leaves one error that the
outermost `catch` releases. In that shape the first `Wrap` on `e` also frees the context that `e`
carried, but only when every call in the `try:` block is proven fresh, because `e` dies at the
`throw`. If any call can hand back a stored `Error` (or comes from a `dyn` value or a function
value) nothing is freed there and the old contexts leak.

Such a block may sit inside another `try:` block of the same function: what its `catch` throws then
counts in the outer block as a call to the functions of the inner one. Functions that call
themselves or each other count too. The compiler starts from every function of this shape and drops
the ones with a call it cannot prove, and the functions that call those, until nothing changes. An
error always starts at some `throw`, so a group of functions that is left over only throws fresh
errors.

An error also counts as built where it is thrown, so a function that throws only such errors is
fresh, when the compiler can see after type checking that the thrown expression is one of these:

- Any `str`: `throw name + " not found"`, `throw text`. Only a join is owned by the error; a text
  that comes from a variable is borrowed, and releasing the error does not free it.
- `Error.New(...)`, `Error.At(...)` or `Error { ... }` written in the `throw`, also under `Wrap`,
  `WithCode`, `WithPath`, `WithPosition` and `Locate`. `OwnMessage()` and `OwnPath()` are accepted
  there only over a join or a literal written in the same expression. Over a variable they are not,
  because that text may have another owner.
- A local that cannot be reassigned, is built that way and is named nowhere else in the function:
  `made := Error.New(...).OwnMessage()` and then `throw made` outside any `try:` block. The error
  moves out, with no copy and no new allocation.

A `throw` of this kind inside a `try:` block also lets the `catch` of that block release it. A
function may also hold a `try:` block whose `catch` throws nothing, or a `try f() catch fallback`:
their errors stop there and say nothing about what the function throws. The message of `throw Error.New(kind, "a" + b)` (also
`Error.At`) is a join built at the `throw`, so it is handed to the error with `OwnMessage()` like `throw "a" + b`.
A message that is a variable, or a join inside a longer chain such as `.WithCode(3)`, is not owned and stays as it was.

An error that nobody sees is released too. `try f() catch fallback`, and a `try:` block whose
`catch:` has no name, release the error where the failed call hands it over, when every call in the
tried code is proven to throw fresh errors by the rules above. One call that can throw a stored
`Error`, a `dyn` value or a function value there turns the release off for the whole expression.

In a named `catch e:` the release runs before each `ret`, `break` or `continue` that ends the body
or a branch of an `if` in it, and at the end of the body when that is reached, also in a body that
rethrows on its other paths. A `ret` that reads `e` is handled when its value is a number or a bool that cannot refer to the
error's texts: `ret e.message.Len()`, `ret e.message.StartsWith("x")`, `ret e.Is(kind)`, `ret e.kind`,
`ret e.line`, or a comparison or `and`/`or` of such values. The compiler evaluates the value into a local,
releases the error and returns the local. Any other `ret` that reads `e` (`ret e.message`, `ret e.ToStr()`)
is left alone and still leaks on that path, and so is a body that declares another variable with the name of
the error.

Throwing any other stored `Error` (`throw held`) is never released and never cloned by the compiler: the
texts belong to `held`, whoever caught a copy must not free them, and every context that is built
on the way (`over: ...`) stays allocated. Write `throw held.Clone()` instead when the error should
leave without a second owner. `Clone()` copies the message, path and context into new strings that
the copy owns, so a function whose every throw is a join, a text literal or a `Clone()` (also under
`Wrap`) counts as one that throws fresh text, and the `catch` that receives it releases it. This is
the rule for a stored error: the thrown value is either the one owner of its texts (a fresh join or
a clone) or a shared copy that nothing frees. The compiler checks that the `Clone` it recognises is
`Error.Clone` from the core package, so a method of your own with that name does not count.

Calls to `time`, `conv` and `encoding.url` count as fresh like the other std packages listed above:
their errors are built where they are thrown and nothing else keeps them.

Still not freed: errors that pass through your own functions that do not meet the conditions above (a stored `Error`, a `try:` block, a call on a `dyn` value or through a function value, a generic function).

### Parameter returned as is

A function whose `str` parameter is only ever returned as it is (`ret s`,
`ret c ? s : "x"`, or `ret g(s)` where `g` does the same) is marked
returned-only for that slot. At `r := f(p)` the result `r` then counts as a
second name for `p`, like `b := a`: `p` is freed at the end of its scope when
every use of `r` only reads it, and kept alive when `r` is stored, returned or
freed by hand. This is what frees the text argument of a server function that
returns it.

The same holds for a `throw` function: in `r := try f(p)` the result `r` is a
second name for `p` when every successful `ret` of `f` returns that parameter
as it is. A result that is stored, returned (also as `ret try f(p)`) or freed by
hand keeps `p` alive, as before.

The second name is followed through nested calls (`try f(try g(p))`,
`dg(lit_or(p))`), through `try f(p) catch fallback`, and through `d = try f(p)`
in a `try:` block when `p` is a local, no other local in the function has its
name, and `d` is declared after it, in the same block or a block inside it. In
every other case (`d` declared before `p` or in an outer block, or a global, a
field or a parameter) `p` is kept alive.

A temporary passed to a callee that may return it (`size(dg("x" + i))`) is
hoisted like one passed to a callee that only reads it, and is freed when the
result is only read. A temporary argument of a `try` call is still kept when the
`try` has a `catch` fallback, or stands in a `try:` block and the result is
assigned to a variable declared outside it.

In `size(a()) + size("x" + i)` the left operand of an arithmetic or comparison
operator is a call that returns a number or a `bool`, and the right one holds a
temporary. The left result is stored first, then the temporary is built, so the
two calls still run from left to right.

### Optional text parameters

A `str?` parameter counts as read only when every use is `IsSome()`, `IsNone()`,
`present`, or `UnwrapOr(..)`, `Unwrap()` or `value` whose result is only read,
stored in a local that is only read, or joined into a new string. Returning,
storing or handing on the option, or the text taken out of it, keeps it. A `str`
passed for such a parameter (`f(s)` wraps it in an option) is then freed after
the call like any other fresh local. Only the option type of the core package
is recognized: a type of your own that is called `Option_str`, or a generic
`Option` of your own, keeps today's behavior.

A server function with a `str?` argument decodes the text and, when the
argument is present, makes one clone and passes it as an option, so the clone is
freed after the call when the function only reads it. The generated code calls
the function from one branch per present or absent argument (up to three
optional text arguments), so a request without the argument allocates nothing.
When the function returns the text taken from the option (`ret x.UnwrapOr(w)`),
the text still leaks: there is no returned-only mark for options.

### Component state of a server rendered page

A component state in a page built with `--ssr` (`names := Names() as
Vector<str>`) lives in a global that every request assigns again. The generated
code frees what the last request left there: before each assignment it asks the
page runtime whether the old value is still marked as owned, and a function that
runs after the response frees what is still marked.
A function in user code that returns a by-value `str` parameter on some paths
and a new string (`s + "!"`, `s.Trim()`, `s.Upper()`) on all the others makes
a copy on the parameter paths (`ret s + ""`), so every result is a new string
and the caller frees both the argument and the result; before, the new half was
never owned by anyone. Literals that are not empty do not matter among the
returns. A function with any other kind of `ret` (`""`, a global, a call) is left
alone, and `std/` is not rewritten.

A function whose returns are string literals on some paths and new text on all
the others (`if n == 0: ret "none" end`, then `ret "*".Repeat(n)`) copies the
literals, so its result is always new. This holds for `cond ? "none" : built`,
for functions that `throw` and in `std/` too. A function that only returns
literals keeps returning them as they are. So does a function with a `ret ""`:
code that frees by hand often skips empty text (`if s.Len() > 0`), and a copied
empty text would leak there. The caller frees such a result itself when it only reads
it: the compiler adds `if text != "": free text`. It adds nothing when the caller frees,
returns or stores the text.
Strict mode copies `""` too in user code, where text is not freed by hand.

The runtime marks a state when the compiler proves that the assigned value is
new: a `str` that is a new string or a `Vector` that is a new container.
Everything else keeps today's behavior and is never freed. That includes a
struct state, whose owned strings still leak once per request, and the elements
of a Vector. The marks are one list per request, and the page mutex already
keeps requests apart.

### Reassigned string locals

`out += chunk` and `s = f(s)` drop the old value of a
`mut` string local on every step. Freeing it needs proof that the old value is
heap owned by that local, and a literal initial value (`mut out := ""`) is not.
No runtime check can tell a literal from a heap block, so the proof is a flag
the compiler keeps next to the variable:

```
mut out := ""
mut __own12 := false
...
__ac40 := out + chunk
if __own12: free(out) end
out = __ac40
__own12 = true
```

The flag is `true` exactly when `out` currently holds a block that this local
allocated. A declaration sets it from its initializer (a fused chain or a call
whose summary says it returns a fresh string, else `false`). An assignment
sets it to whether the right side is fresh (again a chain or a fresh call).
The new value is computed into a temporary first, because the right side
reads the old one. Nothing is freed unless the flag is set, so a literal, a
borrowed parameter value (`mut t := s`) and any other non-fresh value are
never freed.

A local qualifies when:

- it is declared directly in a block with a `str` initializer and is `mut`;
- it is declared once in the function and is not captured by a lambda;
- every use only reads it (the read-only rules of the immutable case), or is
  `ret` of it, or is an assignment `x = e` / `x += e` that is a statement of a
  block (not an arm of a `match` that yields a value). `x += e` needs a `str`, number, `char` or `bool`
  right side, which the rewrite joins as `x + e`;
- an assignment whose right side reads `x` must have a fresh right side, so
  the new value can never alias the one being freed;
- it is never passed by reference (`&:`), and any `ret x`, store
  (`v.Push(x)`, `y := x`, `y = x`, a struct field), hand-written free or call
  that keeps or returns its argument is a whole statement of a block after
  the declaration, outside lambdas and `match` arms.

Each such hand-off sets the flag to `false` right before its statement, so
neither the next reassignment nor the scope-end `defer` frees a value that
now belongs to someone else. A `defer` frees the final value at the end of the
scope if the flag is still set. Reassignments
inside loops, `break`, `continue` and `switch` arms need nothing special: the
free sits right before the assignment it belongs to, and the scope-end `defer`
already runs on every exit.

Measured on 2026-11-04, compiling `compiler/main.salam`: the compiler rewrites
547 locals at 934 assignment sites. Peak memory of `build --emit-c` fell from
1037 MB to 854 MB, `--backend=native --emit-asm` from 2032 MB to 1892 MB and
`--backend=llvm --emit-llvm` from 1459 MB to 1378 MB. The ASan leak counts for
`salam build hello.salam` fell from 175,730 to 172,030: most of what is left is
not an overwritten string but a finished value that nobody frees.

What this does not cover: parameters (`mut s: str` reassigned in the callee),
fields and elements (`this.buf = this.buf + x`), a name declared twice in one
function, and the final value of a local that is returned (it leaks only if
the caller drops it).

The remaining string leaks come from call results (`f() + "x"`, or a
`str.FromInt` result stored in a local). Whether a function returns a fresh
string is an interprocedural fact, so they wait for phase 3 summaries.

## Function summaries (phase 3)

Lifetime annotations exist so a compiler can see what a call does to its
arguments without looking inside the callee. Salam infers that instead.
After type checking, `sema_summary.salam` computes these facts for every
function, std and generic instances included, solved to a fixpoint over the
whole call graph:

- **fresh result**: every `ret` returns a newly allocated string, so the
  caller owns it;
- **keeps** parameter _i_: the argument may be stored, returned or captured;
- **frees** parameter _i_: some path frees it; **must free** when an
  unconditional top-level statement does;
- **grows** parameter _i_: some path pushes into a container reachable from
  it, which may move that buffer;
- **returns an alias** of parameter _i_: for example
  `At(a, id): Node* ... ret a.nodes.Ref(id)`.

- **fresh lists in the result** (`sema_apiown.salam`): every `ret` hands back
  a `Vector` or `HashMap` that the function made, or a struct whose list
  fields are all made there: a literal whose lists are fresh, a call that has
  the fact, or a local that is only read, grown and returned. A list held by
  `store/` or a global, passed to a function that keeps it, assigned into a
  field from something not fresh, captured by a lambda or copied into another
  name has no fact. The only user is the wrapper of an API handler, which
  frees `items` of an `api.Page<T>` or the `Vector<T>` it got after the
  answer is sent, when the fact holds (`docs/design/API_SHAPE.md`, section 12).

Sema records the resolved target of every call, so overloads, methods, package
functions and generic instances all map to the right summary. Interface (`dyn`)
calls and externs are unknown. A short list of libc readers (`memcpy`,
`strlen`, ...) is known not to keep its arguments, and so are the libc and
POSIX calls that take a path or a command and only read it (`access`, `stat`,
`open`, `fopen`, `opendir`, `mkdir`, `rename`, `unlink`, `realpath`, `getenv`,
`setenv`, `system`, `popen`, `strtol`, ...). That is what lets a string
passed to `os.Exists` or `io.ReadFile` be freed by the caller. A string that
only appears in an arm of a ternary on the right of `+=`, as in
`out += ok ? part : "-"`, is a read too, since `+=` copies it.

What the summaries buy:

- **Leaks.** `"x" + f()` frees `f()`'s result when `f` returns fresh, and
  `x := f()` is auto-freed under the phase 2 rules. A local whose every use
  passes it to a parameter that is only read counts as non-escaping.
- **Errors across calls.** A use after a call that must free the argument is
  E139, even several calls deep (`forget(s)` calls `release(s)`, which frees
  it).
- **Warnings across calls**: a may-free callee gives W142. In warn mode, a callee
  that grows a container gives W144 on every copy and `.Ref()` pointer taken
  before the call, including results of alias-returning functions such as
  `at.At`.

The first sweep found real bugs in std:

- `std/telegram/bot`: `_put_chat_id(params: HashMap<str, str>, ...)` took the
  map by value. Its `put` resized the callee's copy, so every request built
  through it silently lost `chat_id`. It now takes `params &:`.
- `std/net/socketio`: `_resolve_ack` kept scanning after the matching waiter.
  A second waiter with the same id would reuse `bins` after they were freed or
  queued. It now stops at the match.
- `std/archive/rar`: the free and the later use of an entry name tested the
  same condition twice; it is now computed once.

## Automatic drop of owned containers (phase 4)

A `Vector` or `HashMap` local is freed at the end of its scope, with nothing
written by hand, when all of the following hold:

- it starts as an empty literal (`Vector {} as Vector<int>`, `HashMap {}`) or
  as the result of a call whose summary says it returns a fresh container;
- it is declared directly in a block, not in a `match` arm;
- every use only reads it or grows it: method calls, `each`, passing it to a
  parameter that is only read or grown;
- it is never reassigned, returned, stored, captured, freed by hand, or passed
  to something that keeps or frees it.

So the usual shape below needs no `defer v.Free()`:

```salam
mut v := Vector {} as Vector<int>
fill(v, 10)
println total(v)
```

Code that already frees by hand keeps working unchanged: a hand-written
`free()` or `defer v.Free()` disqualifies the variable, so nothing is freed
twice. The drop frees what `free()` frees (the buffer, not the elements). C
frees the header fields directly and LLVM loads them through the local's
address. JS and the interpreter see a bare read.

### Drop flags for locals handed on along some paths

A non-`mut` string or a container that is returned, stored, freed by hand or
passed to a keeper along some paths, and only read along the rest, gets a
flag instead of being left alone:

```salam
v := str.Trim(raw)
mut __own12 := true
defer if __own12: free(v) end
if str.StartsWith(v, "v"):
    ret str.Substr(v, 1, str.Len(v) - 1)
end
__own12 = false
ret v
```

A `ret` of a ternary whose arm is a local, `ret ok ? v : ""`, is split into
`if ok: ret v end` and `ret ""` first, so each `ret` hands on a whole value
and the flag covers the other path.

The flag is cleared right before each statement that hands the value on, so
the deferred free only runs on paths where the local still owns it. Clearing
before the statement is the safe side: a statement that only hands it on
under a condition leaks on the other branch, it never frees twice. A local is
left alone when a hand-off sits inside a lambda, a `match` arm, a
reassignment or a write through an index or field, when the name is declared
twice in the function, and for split results and lambdas.

`b := a` on an owned container is a move since phase 6: the container is no
longer dropped at the end of its scope, and using `a` afterwards is reported
(see "Moves (phase 6)").

## Moves (phase 6)

An owned value has one owner. These values are owned:

- a `Vector` or `HashMap` local that starts as an empty literal or as the
  result of a call whose summary says it returns a fresh container;
- a `str` local that starts as a new string: a concatenation, a call that
  returns a fresh string (`input`, `Trim`, `Upper`, a function whose every
  `ret` is new), or a ternary whose two arms are new.

A plain assignment of such a value to the local makes it owned again, and any
other assignment makes it borrowed.

Handing an owned value to someone else moves it:

- `b := a` and `b = a`. An arm of a ternary (`b := c ? a : d`) moves `a` on
  the paths that pick it, so a later use of `a` is the some-paths case below;
- `x.f = a`, and `S { f = a }` in a declaration or an assignment;
- passing a `Vector` or `HashMap` to a parameter that the callee keeps
  (stores, returns or captures, per its summary), or as a field of a struct
  literal that goes straight into `Push`, `Insert`, `Set` or `Put` (a callee
  that copies the struct it is given often looks like a keeper to the
  summaries). A `str` passed to a call does not move: a second `Vector`
  or `HashMap` often holds the same string as a borrowed index
  (`names.Put(k, v)` next to `order.Push(k)`), and nothing in the types says
  which of them frees it;
- capturing `a` in a lambda that escapes: one that is returned, assigned,
  or stored with `Push`, `Insert`, `Set` or `Put`, directly or through the
  local it is bound to. A lambda passed to any other call borrows what it
  captures, even when the callee keeps it.

`ret a` hands the value to the caller too, but nothing can use `a` after it.

After a move both names share one buffer, so any later use of `a` (a read, a
method call, `each`, passing it on, freeing it) is reported, once per variable:

```
error[E259]: 'a' is used after its buffer was moved on line 3; both names now share one buffer, so take 'a.Copy()' where both are needed
 --> moves.salam:4:13
  |
3 |     b := a
  |          - value moved here
4 |     println a.Len(), b.Len()
  |             ^ used after move
  |
  = help: use the new name from here on, or copy the Vector or HashMap before handing it over
  = fix: Add '.Copy()'
```

The fix inserts `.Copy()` at the move, so the new owner gets its own buffer.
It is not offered for a lambda capture, or when branches move the value at
different places, since one `.Copy()` would not clear the report. Often the better fix is to use `a` before handing it over, or to keep using
only the new name. Assigning a new value to `a` ends the move, so `a` can be
used again. Uses inside a `defer` are not reported.

The check follows the control-flow graph of phase 1. A use that follows a move
on every path is W163, or E259. A use that follows a move on some paths only
(the move sits in one branch of an `if`, or in a loop body that runs again)
is the softer W346, or E347, labeled "used after a move on some paths".

What stops the build:

| Case                                           | default | `--ownership=error` | `warn` |
| ---------------------------------------------- | ------- | ------------------- | ------ |
| `Vector`/`HashMap` moved on every path         | E259    | E259                | W163   |
| `str` moved, or captured by an escaping lambda | W163    | E259                | W163   |
| moved on some paths                            | W346    | E347                | W346   |

`on` and `off` skip the move check. The default mode is `error` too; the
middle column applies when `--ownership=error` is written out, the same switch
that turns W344 into E345 (`ownership_explicit` on the driver options, passed
to the checks through `SetLeakCheck`). Making the stricter column the default
once `std/` and `compiler/` stay clean means passing `strict` as true there.

Limits: state is tracked per variable name, so a shadowing declaration in an
inner block ends the move of the outer variable, and only plain locals (not
fields, elements or parameters) are owned. A lambda bound to a local escapes
when the local does; a lambda stored through a pointer or a global the
summaries do not see is missed. A lambda handed to a handler registration,
a timer or a thread (`pool.ParallelFor`, `pool.Submit`) is not a move either,
so a capture that such a callee keeps past a later `Push` on the outer
`Vector` is not caught. Ownership is joined by intersection: a `mut` local
that holds a borrowed value and gets a fresh one in only one branch is not
owned after the join, so handing it on there is not a move. A ternary whose
two arms name the same local moves it on some paths only, so a later use is
W346 rather than E259.

## Freeing a literal

A string literal was never allocated, so freeing it crashes. E378 reports a
free whose value is certainly a literal: the literal itself, a variable that
only ever holds literals, a literal passed to a function that always frees that
parameter, or `FreeAll()` on a local list or map that still holds a literal. A
`Free()` that runs before it, a `Put()` that may replace the value first, or a
push in an arm that cannot reach it keeps it quiet. A deferred call counts where
its block exits, a `switch` arm that falls through reaches the next one, and a
literal pushed late in a loop body is reported when the next round frees it,
unless the loop is left, the container is reset, or it is declared inside. W378 reports freeing a value that may be
a literal: the result of a function with a `ret "..."` path (also through an
immutable local), or a ternary with a literal in one arm, whether it is freed
directly or by a function that always frees its parameter. An empty literal
does not count there, since `if s.Len() == 0: ret` guards are how such results
are normally used. A `mut` local that is given both a literal and a built string
is not reported, since that needs the order of the assignments.

## Keys kept by maps and sets

A `HashMap`, `Set`, `Counter` and `OrderedMap` keep the `str` pointer they are
given as a key, as a `Vector<str>` keeps the strings pushed into it. Copying
every key instead would allocate on each insert, leak the copies of every
program that frees only with `.Free()`, and leave the caller's string behind in
programs that hand keys over to `.FreeAll()`. The checker therefore remembers
which string each container took as a key, and reports W379 when the container
is used, or returned, after that string was freed. `Remove`, `Free` and a new
value of the container end the tracking. A key that reaches the container
through a function call or a field of another object is not tracked.

## What is not checked yet

Each item below is a phase on the roadmap, or a deliberate limit:

- **Globals and indirect calls.** Effects through global variables are not
  summarized, and neither are calls through a function value, except a local
  callback, a callback parameter or a struct field whose lambdas are known. A `dyn` call is summarized for growth of its
  container arguments and for arguments that are only read, not for frees.
- **Element ownership.** Freeing a `Vector<str>` frees the buffer only, as
  today.
- **Raw pointers from `mem.Allocate`/`extern`.** Tracked like any other token,
  but no ownership rules apply to them.
- **Closures.** Captures are checked as uses where the lambda is created;
  lambda bodies are not analyzed (phase 5).

## Roadmap

1. **Phase 1 (done).** Local use-after-free, double free, returned value freed
   by `defer`; warnings for may-paths and buffer moves.
2. **Phase 2 (done).** Fused concatenation chains and auto-free of
   non-escaping fresh string locals; see above.
3. **Phase 3 (done).** Inferred function summaries in place of lifetime
   annotations; see above.
4. **Phase 4 (done).** Automatic drop of owned `Vector`/`HashMap` locals;
   see above.
5. **Phase 5 (done).** A capturing lambda that never escapes its scope costs
   no heap allocation: its environment lives on the stack (C backend) or is
   freed at scope exit (LLVM). This covers a local bound to the lambda and a
   lambda written straight into a call whose parameter does not keep it;
   sema hoists the latter into a synthetic local first, unless something in
   that statement writes a captured variable. Escaping lambdas keep a heap
   environment, as before.
6. **Phase 6 (in progress).** Moves, as described above:
   - Done: `b := a`, field stores, keeping parameters and escaping lambda
     captures move an owned `Vector`, `HashMap` or new `str`; the check is
     path sensitive, labels the use and the move, and offers a `.Copy()`
     fix-it. String moves, escaping captures and moves on some paths warn
     by default and are errors under an explicit `--ownership=error`.
   - Done: `std/`, `compiler/` and `examples/` are clean under
     `--ownership=error`, and the tests too apart from three deliberate
     aliases in `tests/en/stdlib/own_alias_reassign` and
     `own_field_escape` (#4591 to #4596, #4599). Each fix is a `.Copy()`
     where both values are needed, otherwise a reorder or a dropped alias.
   - Next: make the stricter column the default.
   - Each flip lands with the `tests/*/errors/own_*` expectations updated in
     both languages.
