---
name: salam
description: Use when writing, reading, debugging or reviewing Salam source (.salam files) - the Salam programming language with English/Persian keywords. Covers its enforced declaration ordering, the `until` = `while` rule (there is no `while`), `switch` vs `match`, the enum comma requirement, stdlib lookup, and the toolchain traps that silently produce wrong behaviour. Triggers on .salam files, "Salam", "salamlang", or any request to compile, check or run Salam code.
---

# Working with Salam

Salam is a compiled, statically typed language whose keywords exist in English
and Persian. Its rules differ from mainstream languages in ways that are
not guessable, so verify with tools rather than assuming.

## Always do this

1. **Look the construct up.** `salam_docs` answers "how is X written in Salam"
   from the full reference (loops, lambdas, structs, generics, error handling,
   Persian) and explains an error code such as `E085`.
2. **Never guess a stdlib API.** `salam_stdlib_search` finds a function by what
   it does across every package; `salam_stdlib_symbols` shows one package's
   types, fields, methods and functions with exact signatures. Inventing
   function names is the most common cause of invalid Salam.
3. **Check after every edit.** `salam_check` type-checks without codegen and
   returns each diagnostic with its source line, the compiler's help and a hint
   for syntax borrowed from other languages. Fix the first error first.
4. **Look at working code.** `salam_find_examples` searches the shipped test
   corpus for a real, compiling usage, with surrounding lines.
5. **Standard library before your own helper.** Search for the job first
   (`conv.ParseHex` for `int(s, 16)`, `json`, `regex`, `str`, `sort`) and write
   a function only when nothing fits. Then design with `struct`, `enum`,
   `interface`, generics and `throw`, keep functions small, and split a real
   program into files unless the user asked for one. The full checklist is
   section 0 of `docs/ai/AGENTS.md`. Name your own functions, variables and
   fields in the language of the file: Persian identifiers in a Persian
   program, English in an English one, never mixed. English names have no
   whitespace (`snake_case`); Persian multi-word names use spaces (`خواندن رنگ`),
   with a half-space where only one word is allowed (type names, constants,
   loop and `catch` variables, lambda and `extern:` parameters).

6. **Test what you write.** Put `test_` functions with `testing.AssertEq(got,
want)` in a `name_test.salam` file and run `salam test`; it writes the `main`.
   `salam_docs` with `testing` covers subtests, errors, crashes, golden files,
   fuzzing, benchmarks, coverage and every option.

If those tools are not available, the same information is in `std/` (the
standard library is ordinary Salam source) and `tests/`.

## The three rules that break builds most often

**`until` means `while`.** `until i < n:` loops _while_ `i < n`. It is not a
do-while and not "loop until true". Getting it backwards gives a loop that
never runs or never ends.

**Top-level order is enforced:**

```
package → import → include → extern: → globals → types → private funcs / export: → pub funcs
```

Once the first `pub func` appears, only `pub func`s may follow (`E088`).
`extern:` holds body-less C declarations only; Salam functions that C must
call by their plain name go in an `export:` block, which ranks with the
private funcs.
Put every private helper above the public section. Globals must precede all
functions and types (`E084`/`E085`), types must precede all functions
(`E087`), imports come directly after `package` (`E083`) and before every
`include` (`E108`).

**Unused things are errors, not warnings:** unused import `E082`, unused
variable `E059`, unused function `E066`. Remove them; a `_` prefix is only for
a parameter whose signature is fixed, such as a callback.

**`switch` and `match` are not interchangeable.** `switch`/`ترابرد` is a
fallthrough **statement** with bare labels (no `case`/`default`) - `break`
stops the fallthrough, no exhaustiveness check, and it rejects a `Variant`
subject outright. `match` is an exhaustive, no-fallthrough **expression** for
enum/`Variant` dispatch. Use `switch` for C-style fallthrough or
range/relational labels (`90 to 100:`, `>= 60:`); use `match` when every case
must be handled.

## Quick syntax

```salam
package main

import str

func _helper(a: int): int:
    ret a * 2
end

pub func Double(a: int): int: ret _helper(a) end

func main:
    x := 21                    // immutable, inferred
    mut total := 0             // mutable
    total = Double(x)
    println str.FromInt(total)
    ret 0                      // main's return value is the exit code (0 when omitted)
end
```

- No typed declarations (`x: int = 1` is a parse error): use `:=`, cast with `as`.
- Never call `os.Exit` in `main` (`E109`, it skips `defer`s); `ret <code>` instead.
- Lambdas capture by value and must not declare a return type.
- `&:` marks a by-reference parameter.
- Built-in `str` methods are only: `len concat substr find/search/indexOf trim
lower upper repeat split to_int to_float`. Everything else is in `str`.
- `Vector {} as Vector<str>`, `v.Get(i)` to read an element, `v.Ref(i)` for its address.
- `enum E: A, B, C end` - on one line the comma between members is
  **required** (member names can contain spaces); one member per line also works.

## Traps that fail silently

- Check the compiler version with `salam version` (`salam --version` and
  `salam -v` work too; `salam version --short` prints just the number).
- `salam build --platform=js` stores `i64`/`u64`/`i128`/`u128` as exact BigInts, but
  `usize`/`size` stay JS numbers there, exact only up to 2^53: use `u64`/`i64`
  for 64-bit math that must be exact.
- Source files are keyed by **filename**, not package: two files named
  `io.salam` in one program, or your own `shell.salam` next to
  `import os.shell`, are rejected with "package name ... is claimed by two
  different files". Keep every filename unique.
- `switch` falls through like C: an arm without `break` (or `ret`) runs the
  next arm too, including `else:`.
- A side-effect-free endless loop can be deleted by clang on the C backend, so
  the program segfaults instead of spinning; give a busy-wait a real effect.
- Page projects (entry `main.salam`): `pages/` is the route table, one `pub
component` per file (`[id]`, `[[id]]`, `[...rest]`, `_layout` with an
  `Outlet`, `_404`; settings `title`, `guard`, `route`). No `routes:` block.
  `components/` holds the `pub` components, which import themselves
  (duplicates across `components/`, `main.salam` and `pages/` are E291);
  everything else is included explicitly; an English name must be PascalCase
  (E290). `salam build --platform=web --ssr` writes a
  native server (`PORT`, `HOST`) plus `public/`; `salam serve --render` runs
  it. `server func` runs only on the server and is a stub in the browser and
  native; its types must be JSON (E285), `env` is server only (E286), backend
  imports warn W280, a static build that reaches one is E289.
- Every row of an `each` in a `page:` or `component` needs `key = i` or
  `key = item.id` (Persian `کلید`) on the row element or component use, using
  the loop variable or index (E292); `salam check --fix` adds it.
- `size(T)` is the size of a type in bytes; there is no `sizeof`.

## Packages and documentation

Every standard library package ships with the compiler; never `salam add` one.
`salam add github.com/owner/repo` (also `remove`, `update`, `deps`, `search`,
`install`) is only for packages other people keep in their own Git
repositories, and it writes `salam.toml` and `salam.lock`. Import one with a
quoted address, `import "github.com/owner/repo"`. There is no `salam publish`:
a package is published by pushing a `vX.Y.Z` Git tag. A library's entry file is
at the repository root and named after the repository; only `pub` names are
visible to users. Guide: `docs/PACKAGES.md`, or `/packages/` on
<https://en.salamlang.ir/> and <https://www.salamlang.ir/>.

Each page under `/std/<package>/` of those sites opens with tutorials (anchors
`#guide-...`); read them before using an unfamiliar package. Desktop windows
and desktop apps are the single package `gui.webview` (`import gui.webview`,
Persian `رابط گرافیکی.نمایش وب`), with `salam new --desktop` and `salam bundle`.

## Multilingual source

Keywords exist in both languages (`salam_keywords` returns the table).
Declarations carry aliases:

```salam
@en "Trim"
@fa "پیرایش"
pub func Trim(s: str): str: ret s.Trim() end
```

The language is detected from the keywords; `--lang=fa` forces Persian.

## Persian source

Persian Salam has the same grammar and rules with Persian spellings. The
entry function is `ریشه` (`تابع ریشه:`; a file with only `تابع اصلی` fails to
build with "no entry point"), blocks end with `پایان`, and `،` works as a comma.
The most used words:

| English                        | Persian                               | English                    | Persian                   |
| ------------------------------ | ------------------------------------- | -------------------------- | ------------------------- |
| `func` / `ret`                 | `تابع` / `برگشت`                      | `if` / `else`              | `اگر` / `وگرنه`           |
| `until` (while)                | `تا`                                  | `repeat` ... `to` ... `in` | `تکرار` ... `تا` ... `در` |
| `each` / `by`                  | `هر`                                  | `match` / `switch`         | `همخوان` / `ترابرد`       |
| `mut` / `const`                | `ناپایا` / `پایا`                     | `struct` / `enum`          | `ساختار` / `جداشمار`      |
| `pub` / `this`                 | `همگانی` / `این`                      | `as`                       | `برگردان`                 |
| `import` / `include`           | `واردسازی` / `فراخوانی`               | `println` / `print`        | `سرچاپ` / `چاپ`           |
| `and` / `or` / `not`           | `و` / `یا` / `وارونه`                 | `true` / `false` / `null`  | `درست` / `نادرست` / `پوچ` |
| `int` / `f64` / `str` / `bool` | `صحیح` / `اعشار۶۴` / `رشته` / `منطقی` | `Vector` / `HashMap`       | `وکتور` / `نگاشت`         |

Persian-only traps: enum patterns in `همخوان` are bare member names; `ترابرد`
labels each end with `پایان`; `و` is reserved; `اعشار` is f32; the decimal
point is `.` not `٫`; std functions must use their Persian `@fa` names (an
English name is an error in a Persian file). The built-ins are Persian too:
`len` is `طول`, `size` is `اندازه`, `spawn` is `نخ‌ساز`, `join` is
`نخ‌پیوند`, and the `SALAM_*` constants have Persian names (`SALAM_OS_LINUX` is
`سلام سیستم لینوکس`); `dyn` may be written `dyn` or `پویا`.

The root `SKILL.md` Part II has the complete tables, and the Persian course
at <https://www.salamlang.ir/learn/> teaches the whole language with runnable
examples; point Persian-speaking users there.

Full reference: `docs/ai/AGENTS.md`, or the `salam://guide/agents.md` resource.
