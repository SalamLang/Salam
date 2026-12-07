# Ranges and slices as values

Status: implemented. The parser keeps `a to b` as a binary operator
(`compiler/parser/parser_expr.salam`), the checker turns it into a struct literal
(`check_range_lit` in `compiler/semantic/sema_tuple.salam`), `each` over it is
lowered to a `repeat` (`each_range` in `sema_stmt_lower.salam`), and the types
and helpers live in `std/core/core.salam`.

## Ranges

`a to b` is a value of `Range<T>` (Persian `بازه<T>`), a generic struct of
`core` with the fields `lo` and `hi` (Persian `ابتدا`, `انتها`) and the method
`Contains(x)` (Persian `شامل`).

- Both bounds are integers of the same type. A literal takes the type of the
  other bound, so `1 to n` works for any integer `n`. Mixed types are an
  error, like `a + b`; cast one side.
- It includes both ends and counts down when `b < a`, the same as
  `repeat a to b in i`. `0 to n - 1` on an empty collection therefore counts
  down to -1, as the `repeat` form does (see the notes in RANGES.md).
- `to` binds looser than `or`, so `1 to n + 1` and `0 to f(x)` need no
  parentheses. Inside a `repeat` header and a `switch` label the old meaning
  stays: the parser does not read `to` as an operator there.
- `each i in r:` becomes `repeat r.lo to r.hi in i:` over a temporary, so the
  loop variable has the bound type and the range checks of the `repeat` pass
  apply. `each i, x in r` is an error: a range has no index.
- Persian `تا` is already `until` at the start of a statement and `to` after a
  value; the lexer picks by position, so `r := ۱ تا ۵` is a range.

The type is visible by name without an import (`func f(r: Range<int>)`), the
same way `Error` is, and a user type called `Range` shadows it.

## Slices of `str` and `Vector`

`s[a:b]`, `s[a:]`, `s[:b]`, `s[:]` on a `str` call `SliceStr`, `SliceStrFrom`,
`SliceStrTo` of `core`; on a `Vector<T>` they call `SliceVec`, `SliceVecFrom`,
`SliceVecTo`. The checker rewrites the node into that call, so every backend sees
an ordinary function call.

- A `str` slice counts bytes, exactly like `s.Substr(start, n)`. A cut inside a
  multi-byte letter splits it; slice at positions you found with `Find` or
  `Len`. Behavior of `Substr` itself is unchanged.
- A `Vector` slice is a new vector holding a shallow copy of the elements
  (`collections.Slice` does the same with a start and a count). It is not a
  view, so writing to the original later does not change it. The caller frees
  it like any other vector.
- A start above the end with literal bounds is E168 at compile time. Otherwise
  a bound outside `0..len`, or a start above the end, stops the program with
  `string slice [a:b] is out of range for a length of n`.
- Slices of arrays and `T[]` are unchanged views.
