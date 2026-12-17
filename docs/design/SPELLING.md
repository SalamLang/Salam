# Name spelling fallback (E349, W175)

The standard library names its public functions and methods in PascalCase
(`ParseHeader`, `AddItem`). Older code, tests and examples wrote the same
names in snake_case (`parse_header`, `add_item`), and the standard library kept
a snake_case twin of almost every function so that code kept compiling.

The twins are going away. To keep old code working without them, a call whose
exact name is not defined is looked up under its other spelling.

## What resolves

Only call positions are resolved, and only when the exact name is missing:

| Call                  | Looked up as                               |
| --------------------- | ------------------------------------------ |
| `pkg.parse_header(x)` | `pkg.ParseHeader`                          |
| `build_name()`        | `BuildName`, a function in scope           |
| `value.add_item(3)`   | the method `AddItem` of the value's type   |
| `pkg.ParseHeader(x)`  | `pkg.parse_header` if only that one exists |

The exact name always wins. If both `total` and `Total` exist, each call
reaches the one it names. Built-ins (`len`, `char_code`, `print`, ...) are never
redirected, and neither are local variables: a variable named `count` does not
turn `count(...)` into a call of `Count`. Private names (leading underscore)
are not rewritten.

The compiler renames the call in the syntax tree during analysis, so every
backend (C, LLVM, JavaScript, interpreter) sees the canonical name.

## The error

A snake_case call that resolves to a PascalCase definition is error E349 and
stops the build:

```
error[E349]: 'parse_header' is the old snake_case spelling; write 'ParseHeader'
```

Writing the PascalCase name, or calling a snake_case function that really is
defined that way, reports nothing. `salam check --fix` renames the reported
calls in place.

With `--spelling=warn` the same finding is the warning W175 and the call still
compiles. E175 is not used for this: it already means a layout `if` that mixes
style attributes with elements.

The methods the compiler builds in on `str`, arrays and slices (`len`, `trim`,
`to_int`, `starts_with` and the rest) are reported too when written in
snake_case. They are always the warning W175, never an error, so programs that
used them keep building; `salam check --fix` renames them and `--spelling=off`
silences them. A method of your own with the same name is not reported.

`--spelling=MODE` controls it:

| Mode              | Effect                  |
| ----------------- | ----------------------- |
| `error` (default) | E349, the build stops   |
| `warn`            | W175, the call compiles |
| `off`             | silent                  |

## Bootstrap order

The compiler and the standard library are compiled by the previous release.
Nothing in `compiler/` or `std/` may rely on this fallback until a release
that contains it is the seed, so the call sites inside those two trees are
migrated to PascalCase first and the snake_case twins are removed last.

## State of the snake_case built in methods (#5510)

The 18 old method spellings on `str`, arrays and slices (`len`, `substr`,
`concat`, `find`, `split`, `trim`, `lower`, `upper`, `repeat`, `to_int`,
`to_float`, `starts_with`, `ends_with`, `includes`, `char_count`, `char_at`,
`char_substr`, `char_find`) are reported as W175 in user code and renamed by
`salam check --fix`. A scan of the tree with the warning on found no Salam call
left in `compiler/` or `std/`: every remaining `.len(`, `.split(` and similar in
those trees is JavaScript inside a string (the JS backend, the page runtime) or
the source of a test that compiles the old spelling on purpose. The last real
user was `tools/salam/check-naming.salam`, migrated with `--fix`.

Order for the removal, each step needs a release before the next:

1. Warning (W175, done) and the migration tool (`check --fix`, done).
2. Make the warning an error by default (E349 already covers PascalCase twins of
   user and std functions; the built in methods join it), and keep
   `--spelling=warn` for a cycle.
3. Remove the snake_case names from `k_sm_intr_methods`, then make `str.Len`
   count bytes on the JS backend and retire `str.ByteLen`.

The old spellings stay accepted until step 3; no code in `compiler/` may rely on
them, so the seed compiler (0.6.18) and the current one build the same sources.
