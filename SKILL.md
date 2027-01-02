---
name: write-salam
description: >-
  Convert, rewrite, port, or redesign software from another language (PHP,
  TypeScript/JavaScript, Python, C, Go, Rust, Java, C#, …) into idiomatic,
  full-feature Salam: write new Salam code, and port C to Salam (including
  self-hosting the Salam compiler itself). Use whenever the request mentions
  "Salam" (the programming language / زبان سلام), a `.salam` file, "convert/port/
  rewrite X to Salam", "rewrite the compiler in Salam", the Salam layout DSL, or
  building with the `salam` compiler. Covers both English Salam (Part I) and
  Persian Salam, سلام فارسی (Part II: every keyword, type, method and std
  package name). This is the authoritative, up-to-date reference for Salam's
  current syntax, its standard library, its strict compiler rules, the layout
  DSL, and porting low-level C. The tutorial books under `books/` are OUT OF
  DATE. Trust this file, `std/`, `tests/`, and the Persian course at
  https://www.salamlang.ir/learn/ instead.
---

# Writing Salam

Salam is a statically typed, compiled, general-purpose systems language. The
**general language transpiles to C** and builds to a native executable; embedded
**`page:`** blocks describe a user interface once and compile to two targets, a web
page (HTML, CSS and JS) or a native desktop window. It can also be run with an
interpreter (`salam run --backend=vm`, pure compute only) that compiles each function to register bytecode on first
call (`--backend=tree` selects the plain tree-walker), and cross-compiled via LLVM. Source can be written in English or Persian, with the same grammar and
the same compiler rules in both.

This skill has two parts:

- **Part I (§1 to §12): English Salam.** The full language, stdlib, rules and
  porting guide, with English keywords.
- **Part II (§13 to §19): Persian Salam (سلام فارسی).** Every Persian keyword,
  type, method and std package name, the Persian-only rules, and complete
  Persian programs. Read Part I for semantics and Part II for spelling; the
  semantics never differ.

There is also a 47-lesson human tutorial of the language, in Persian at
**<https://www.salamlang.ir/learn/>** and in English at
**<https://en.salamlang.ir/learn/>** (one page per topic, every
example compiled and run), and a reference page for every std package under
`/std/<slug>/` on both sites (see §5), and a package manager guide at `/packages/` (see §10).

> **Source of truth.** When a detail is missing here, read real code:
> `std/<pkg>/*.salam` for exact stdlib signatures, and
> `tests/en/{apps,basics,data,features,games,interop,stdlib,types,api}/**`
> for idioms. Do **not** invent APIs.

## Contents

1. Conversion workflow
2. Core syntax crib
3. Types & data
4. Generics, interfaces, polymorphism
5. Standard library catalog
6. Compiler rules & top pitfalls ← **read this before writing**
7. Translating from PHP / TS-JS / Python / C-Go-Rust
8. FFI, concurrency, conditional compilation
9. Layout DSL (one page language: web, desktop, Android, iOS; shadcn design system)
10. Tooling & verification (downloads, what Salam can do, Cloudflare Workers)
11. When a detail is missing
12. **Porting C → Salam & self-hosting the compiler** (bit ops, unions, the module map)
13. **Persian:** source basics (digits, commas, detection, the entry `ریشه`)
14. **Persian:** keywords
15. **Persian:** types, built-in methods and std package names
16. **Persian:** syntax crib (every construct side by side)
17. **Persian:** rules and traps
18. **Persian:** complete programs
19. **Persian:** the tutorial on salamlang.ir (lesson map)

---

## 1. Conversion workflow

When asked to convert program `X` (in some other language) into Salam:

1. **Understand `X`**: its entry point, data types, control flow, external I/O,
   and dependencies.
2. **Map constructs** to Salam using §7 (class→`struct`, interface→`interface`,
   generics→`<T>`, exceptions→`throw`/`try`/`catch`, dict→`HashMap`,
   list→`Vector`, etc.).
3. **Pick stdlib packages** from §5 rather than reimplementing (`str`, `json`,
   `http`, `regex`, `math`, `sort`, `collections`, `db`, …). This comes before
   writing any helper: Python's `int(s, 16)` is `conv.ParseHex(s)`, not a digit
   loop. Search §5 and `std/` for the job, and write your own function only
   when nothing fits. Unless the user asked for a single file, also design
   with `struct`, `enum`, `interface` and generics, report failure with
   `throw`, keep functions small, and split a real program into files (see
   `docs/ai/AGENTS.md` section 0 and the learn lesson "Best practices").
   Name your own identifiers in the language of the file: Persian names in a
   Persian program, English names in an English one, never mixed. English
   names never contain whitespace (`snake_case`, `PascalCase` types); Persian
   multi-word names are written with spaces (`خواندن رنگ`), or with a
   half-space where only one word is allowed (type names, constants, loop and
   `catch` variables, lambda and `extern:` parameters).
4. **Write idiomatic Salam** using §2 to §4, obeying the strict rules in §6
   (unused = error, `until` = while, manual `.Free()`, integer `/` truncates,
   errors through `throw`/`try`, `mut` to reassign, `pub` to export, top-level ordering).
5. **Verify** with `salam run file.salam --backend=vm` (interpreter) or `salam build
file.salam --output=app` (§10). Fix every warning; most are hard errors.

Keep the program's structure and names recognizable, but produce _idiomatic_
Salam, not a transliteration.

---

## 2. Core syntax crib

```salam
func main:
    println "Hello, Salam!"          // print + newline; comma args are space-joined
end
```

Blocks open with `:` and close with `end`; braces do not open blocks
(`func main {` and `if x {` are parse errors: "expected ':' to open block"). A
single-statement body may follow the `:` on the same line: `if n < 2: ret n end`.
Comments: `//` to end of line, `/* … */` across lines.

### Declarations & variables

```salam
name := "Sara"           // immutable, type inferred (str)
mut count := 0           // mutable
count += 3 * 4           // compound assignment; count is now 12
total := 250 as i64      // pick a type with `as`
x := 3.14                // f64
const MAX := 100         // compile-time constant
```

`:=` declares (immutable by default). Reassigning a non-`mut` variable is a
**compile error**. `mut` makes it reassignable; `const` is a compile-time value.
**Typed declarations were removed**: `total: int = 250` and `x: auto = 3.14`
are parse errors ("declarations with a type annotation were removed"). Write
`name := value` and use `as` when the inferred type is not the one you want.
`name: Type = value` survives only for struct fields and parameters.
A `const` name must be a single word (a spaced name such as `MAX VALUE` is a parse
error); `mut` globals, locals and functions may still have multi-word names in
Persian files.
A top-level `const` must be known at compile time: literals, other constants,
operators and `size`. A function call there (`const R := math.Sqrt(2.0)`)
is E167; drop `const` (`R := math.Sqrt(2.0)`) to compute it at start-up.

### Printing

`print`/`println` (stdout) and `printerr`/`printerrln` (stderr) take
comma-separated arguments and space-join them. They are statements, not calls:
never wrap the whole argument list in parentheses. They always need a value:
a bare `println` is an error, so write `println ""` for an empty line.

`input` reads one line from stdin (without the newline) and follows the same
rules: it always takes a prompt and never parentheses. Write `input ""` or
`input "prompt"` (Persian `ورودی ""` / `ورودی "پیام"`); a bare `input` and
`input()` are errors. The prompt is printed first, with no newline. A
variable works as the prompt (`input label`). The whole expression after
`input` is the prompt, so `input label + "x"` prints `label` and then `x`, and
the line read is not changed; a computed prompt is written the same way
(`input "> " + label`). `input` may only appear as `name := input "p"`,
`mut name := input "p"` or `name = input "p"`; anywhere else (`println input "p"`,
`if input "p" == "y":`, an argument, `ret input "p"`) is error E296. Store the
answer in a variable first, then use it: `line := input "> "`, then
`line + "x"`.

```salam
println ""
name := input "Name: "
line := input ""
```

Any **struct, array, slice, `Vector` or `HashMap`** can be printed directly:
the compiler derives a stringify function for the type and prints what it
returns, recursing into fields and elements.

```salam
struct Point:  x: int  y: int  end

p := Point {x = 10, y = 15}
println p                                   // Point {x = 10, y = 15}
println [p, Point {x = 20, y = 25}]         // [Point {x = 10, y = 15}, Point {x = 20, y = 25}]
println ["ali", "reza"]                     // ["ali", "reza"]
```

Rules worth knowing:

- Nested `str` values are quoted (`"ali"`) so an empty one stays visible; a
  top-level `println s` on a `str` is unquoted as always.
- A `HashMap` prints as `{"a": 1, "b": 2}`, in iteration order. That order is
  unspecified and differs by backend: hash order on native, C, LLVM and the VM,
  insertion order in the JS build. Sort the keys, or use `OrderedMap`, when the
  order matters (for example in a test's expected output).
- Every field is shown, `pub` or not - the derived function is compiler-written
  and is not held to the privacy rule.
- Pointer fields print as `null` or `<ptr>`; they are never followed, so a
  cyclic structure still terminates. Enum fields print as their integer value.
- Give a struct `pub func to_str(): str` to control its own rendering; the
  derived function calls that instead.
- Anything with no derivable form (a `File` handle, a function value) is still
  the old error, and inside a struct renders as `<its type>`.

### Operators

`+ - * / %`, `**` (power, float result), `== != < > <= >=` (Persian files may
also write the words `برابر نابرابر کوچکتر بزرگتر کوچکتربرابر بزرگتربرابر`;
`کوچکتر برابر` and `بزرگتر برابر` with a space work too; English files have no
comparison words, `eq` and `lt` are errors there), the logical words
`and or not` (Persian `و یا وارونه`), ternary `cond ? a : b`, the `if`
expression `if cond: a else: b end` (Persian `اگر شرط: الف وگرنه: ب پایان`; the
`else` is required, `else cond2: c` chains, both branches must have the same
type, E021 otherwise; it may span lines), compound
`+= -= *= /= %= **=`, `++`/`--`. Integer `/` **truncates**. Power is `**`,
right-associative and tighter than unary minus (`2 ** 3 ** 2 == 512`,
`-2 ** 2 == -4`). `T**` in a type is a pointer to a pointer; after `as`,
`x as i64 ** 2` is a cast then a power. There is no `&&`, `||`, `!` or `^^`:
the compiler rejects them and names the word to write instead.
`^` on its own remains bitwise XOR.
**Update a variable in place, never by assigning it to itself.** Add or
subtract exactly one with `x++` / `x--` (Persian `ک++`), and use `x += n`,
`x -= n`, `x *= n`, ... for every other amount. The long forms are compile
error `E162`: `x = x + 1`, `x = 1 + x`, `x += 1`, `x -= 1` (write `x++` /
`x--`); `x = x + n`, `x = n + x`, `x = x * n`, `x = x << n`, `x = x | n`, ...
(write `x += n`, `x *= n`, ...); and the statements that do nothing, `x = x`,
`x = x + 0`, `x = x - 0`, `x = x * 1`, `x = x / 1`, `x += 0`, `x |= 0`,
`x <<= 0` (remove them). It applies to numbers and to `str` (`s = s + t`
becomes `s += t`; `s = t + s` is a prepend and stays), to plain variables,
fields (`this.n`, `p.x`), arrays and pointers (`a[i]`, `p[0]`). `x = y - x`,
`x = x * y + z` and `x = x + y + z` are not self-updates and stay legal.
**Warnings that never fail a build.** They are reported and the program still
builds; most are always on, a few are opt-in with `salam check --lint=NAME`.

- **W330**: a lambda writes a captured `mut` local that the code outside the
  lambda (or another lambda) also uses, so the write only changes the lambda's
  own copy. A lambda that is the only user of its state is not reported. Keep
  shared state in a one-element `Vector`, behind a pointer, or return the new
  value. When the lambda only assigns the variable and never reads it, the
  write is lost for certain and it is error **E348**.
- **Opt-in checks** are named with `salam check --lint=NAME[,NAME]` or
  `lint-NAME = true` under `[build]` in `salam.toml`. `all` turns on every one.
  `--lint=no-fallthrough` is still accepted and does nothing: the rule it
  opted into is now always on (see Switch, E339).
- **W332**: `repeat 0 to n - 1` counts down when `n` is 0 (`repeat a to b` runs
  backwards when `b` is below `a`), and the end is not a constant. Count with
  `repeat n in i:` or guard the loop with an `if`. A loop whose body uses its counter as an array index is left to W147 to W158.
- **W333**: a `pub` function, field or global of a package uses a private type
  of that package in its signature or type. Other packages receive values of
  that type but cannot name it: mark the type `pub`, or keep it out of the
  public signature. Standard library and library files are not checked.
- Printing a struct (`println a`) from another package skips its private
  fields, so a value never prints what the package keeps hidden. Inside the
  package, and for `pub` fields, the output is as before.
- **W334**: a call whose result is dropped, when the function carries
  `@must_use "reason"` (Persian `@نتیجه‌لازم`) and returns a value. Use the
  value, or write `_ := f()` to ignore it on purpose. No standard library
  function is marked yet.
- **`shadow`** (opt-in, W335): a `:=` in an inner block that hides a local or
  parameter of an enclosing block. Use another name so the outer value stays
  reachable.
- **W336**: a function started with `go f()` or `spawn(f)` assigns a `mut`
  global directly and has no lock or atomic call. A read or an update on
  another task can see a stale value: guard the write with a mutex, use an
  atomic add, or give each task its own result and combine them after
  `pool.GoWait()`. It is conservative: it follows plain calls to functions of
  the same file up to three levels deep, and stays quiet when anything on the
  way takes a lock, calls an atomic function or uses a channel or `sync` call.
- **`this-readonly`** (opt-in, W337): a method that changes `this` without
  being `mut func`, in a struct that has no `mut func` yet. Declare it
  `mut func` so callers see that it changes the value; once one method is
  `mut func` the compiler enforces it for the whole struct.
- A struct or an `enum` with payloads used as a `HashMap` key gets a derived
  `hash` and `==` over its fields, the same on every backend. Calling
  `hash(x)` on one gives the same value. **E338** is the error when a field
  cannot be hashed or compared (a `Vector`, a map, a function, a type with a
  `free` method): key by a `str`, an integer or a plain enum instead.

**Negate with `-x`, never by subtracting from zero.** `0 - x`, `0 - 1` and
`0.0 - v` are compile error `E304`: write `-x`, `-1` and `-v`, and
`-(a * b)` for a longer right side. `salam check --fix` rewrites them. A typed
zero such as `(0 as u64) - x` is allowed.

**Bitwise operators** (integer operands only): `& | ^ ~` and shifts `<< >>`, with
compound forms `&= |= ^= <<= >>=`. Precedence follows Rust and Go: shifts bind tighter
than `&`, then `^`, then `|`, and all of them bind tighter than comparisons
(so `flags & 8 == 8` means `(flags & 8) == 8` and `1 << 4 + 1 == 32`). Comparisons
do not chain: `1 < n < 9` is an error, write `1 < n and n < 9`. `+` on `str` concatenates and coerces
numbers to text (`"n=" + 3` → `"n=3"`).

### Control flow

```salam
if x > 0:  println "positive"
else x == 0:  println "zero"          // "else <cond>" is else-if
else:  println "negative"
end

until i < n:  i++  end               // loops WHILE the condition holds - "while" doesn't exist, see box below
repeat 3:  println "hi"  end          // do 3 times
repeat n in i:  println i  end        // i = 0 .. n-1 ("in" binds the index)
repeat 1 to 5:  ...  end              // 1..5 inclusive
repeat 1 to 5 in i:  ...  end         // ...binding the loop variable
repeat 10 to 1 in i:  ...  end        // descending: the *bounds* pick the direction
repeat 0 to 20 by 2:  ...  end        // step with "by"; must be POSITIVE even descending
each x in xs:  println x  end         // iterate a collection/array/your own type
each i, x in xs:  println i, x  end   // index + value (or key, value for a map)
each ch in s:  println ch  end         // a str: one UTF-8 character (code point) per step, ch is a str
each i, b in s.Bytes():  println b  end // the bytes of a str: b is a char, i the byte index
// break: exit the innermost loop (or switch, see below); break N: exit N levels;  continue: next iteration
```

> ### ⚠ `until` is Salam's only loop-while keyword. There is no `while`.
>
> `while` does not exist in Salam; `until` is the sole spelling, and it
> **runs its body while `C` is true**, stopping when `C` becomes false. Read
> `until C:` as "loop while C" - not as "loop until C happens" and not as a
> do-until - which is the single most common porting mistake. (Persian's `تا`
> already reads correctly as "while".) When porting a loop from C/Python/JS/Go,
> **copy the condition verbatim**:
>
> | source loop              | Salam                                    | NOT                                                 |
> | ------------------------ | ---------------------------------------- | --------------------------------------------------- |
> | `while (v != 0)`         | `until v != 0:`                          | ~~`until v == 0:`~~                                 |
> | `while (i < n)`          | `until i < n:`                           | ~~`until i >= n:`~~                                 |
> | `while (v)` (truthy int) | `until v != 0:`                          | ~~`until v:`~~ (no truthiness; needs a real `bool`) |
> | `while (p)` (pointer)    | `until p != null:`                       | ~~`until p == null:`~~                              |
> | `for (;;)`               | `until true:` + `break`                  |                                                     |
> | `do { B } while (c);`    | `until true: B  if not c: break end end` |                                                     |
>
> **An inverted `until` fails silently.** `until v == 0:` with a nonzero `v`
> runs **zero times** and produces no error, so the function just returns its
> zero-value/empty result (this is exactly how a bit-length helper silently
> returns 0 and truncates a buffer). The compiler only rejects a _literally_
> constant-false condition (`until false:` → `E068`). So when a loop "did
> nothing", check its condition polarity **first**.
>
> **`repeat a to b` direction is decided at runtime by the bounds**, so
> `repeat n to 1 in i` counts _up_ `0, 1` when `n` is `0` instead of not
> running. Guard the count (`if n >= 1: repeat n to 1 in i: … end end`) when
> the start bound can fall below the end bound.

### Switch

`switch`/`ترابرد` is a **statement** (not an expression like `match`), with
C-style fallthrough that must be written: an arm that can reach the next arm
(no `break`, `ret`, `continue` or `throw` at its end) is compile error `E339`
unless it ends in `fallthrough`. There are no `case`/`default` keywords - each label is a bare
value (or comma-list, range, or relational test) closed by its own `end`,
the same shape as a `match` arm:

```salam
switch score:
    100:       println "perfect"  fallthrough  end   // runs on into the next label only because it says so
    90 to 99:  println "A"  break  end        // break exits the switch (only), not an enclosing loop
    70, 80:    println "round"  break  end    // comma list
    > 60:      println "passing"  break  end  // leading relational operator: > >= < <= == !=
    else:      println "low"  end             // wildcard; must be the LAST case
end
```

- **`break` exits the switch only**; `continue` is not caught by a switch and
  passes straight through to an enclosing loop (`continue` with no enclosing
  loop is still an error, same as everywhere else).
- **`break N` exits N levels** of enclosing loops and switches, so `break 2`
  inside a switch inside a loop leaves the loop too (`break 1` is `break`).
  Deferred statements of every level left still run. N must be between 1 and
  the number of enclosing loops and switches, or it is a compile error.
- **`switch true:`** with boolean labels replaces an if/else chain that tests
  different conditions (`x < 0:`, `x == 0 or name == "zero":`, ...): the first
  true label wins.
- **Enum subjects must be covered** - a `switch` on an enum (or on an alias
  of one, `type Paint = Color`) with no `else` must list every member, or it
  is compile error E103 naming the missing members. Members may be written
  through the enum or the alias (`Paint.Red`, `Color.Green`). For other
  subjects, a `switch` with no matching label and no `else` does nothing.
- **Not usable on a `Variant`** subject - that is a semantic error that tells
  you to use `match`'s type patterns instead (see §3).
- **W313** - a declared name that mixes Latin letters with Cyrillic or Greek
  letters (lookalikes such as a Cyrillic `a` inside `pass`) is a warning; pure
  Cyrillic, pure Greek and Persian names are never flagged.
- **W145 (opt-in lint)** - `salam check --switch-lint=warn` flags a run of
  tests (4 or more by default, `--switch-lint-min=N`) that compare the same
  side-effect-free `x` with constants and could be one `switch`: `x == K`,
  `str.Equals(x, "K")`, an enum member, `x >= K` style comparisons on integers,
  and `lo <= x and x <= hi` (which becomes `lo to hi`). `or` joins labels. Only
  a _contiguous_ run counts: a call, a bit test, `!=` or a different subject
  ends the run, because moving a test across such a test could change which
  branch wins. `--switch-lint=error` makes it an error, `--switch-lint=fix`
  makes `salam check --fix` rewrite it, and the editor offers the rewrite as a
  quick fix. No rewrite is offered when an arm has a `break` meant for an
  enclosing loop, when two equality labels are equal, when a comment sits
  between the tests, or for an enum run that has neither an `else` nor every
  member. Details: `docs/design/SWITCH_LINT.md`.
- **`fallthrough` (Persian `عبور`)** is a statement that stands alone on the
  last line of an arm and says the run into the next arm is intended (E331
  anywhere else, or in the last arm). An arm that can reach the next arm
  without it is **E339**, and so is an empty arm that only stacks labels (write
  `1, 2:` instead). `salam check --fix` adds `fallthrough` to such arms, which
  keeps the program exactly as it behaved. Do not use it inside the compiler or
  std sources until a release has the keyword. `match` has no fallthrough.
- Prefer `switch` for C-style fallthrough or open-ended relational/range
  labels; prefer `match` when the subject is an enum or `Variant` and you want
  the compiler to check every case is handled (see §12.2 for the C
  `switch (x) { case … }` mapping).

### Functions

```salam
func add(a: int, b: int): int:  ret a + b  end   // ": type" before the block colon = return type
func greet(name: str):  println "Hi,", name  end // no return type = void
func greet(name: str, prefix: str = "Hello"):     // default arguments allowed
    println prefix, name
end
```

- **Named arguments.** After the positional ones, arguments may be written
  `name = value` in any order: `area(h = 5.0)`, `box.Move(dy = 2, dx = 1)`,
  `pkg.Draw(10, color = 3)`, and a lambda held in an immutable variable
  (`area := (w: int, h: int): ... end` then `area(h = 3, w = 4)`) takes its
  names from the lambda. A parameter or field of a `func` type has no names,
  so naming an argument there stays E334. A named argument may skip a parameter whose default
  is made of literals (`1`, `-2.5`, `"x"`, `true`, `2 * 3`); a default that uses
  a name must be passed too. Calls through an interface value take the names
  from the interface declaration, and overloads are told apart by the names
  given (the candidates must accept every name and leave no required parameter
  unfilled). The intrinsic methods of `str`, `Vector` and `HashMap` have no
  declared names, so naming an argument there is E334. Errors: E330 no parameter of that name, E331 the same
  argument twice (by position and by name or twice by name), E332 more
  positional arguments than parameters, E333 a positional argument after a
  named one, E334 not a call of a `func` or method (function values, built-ins,
  interface methods and overloads that stay ambiguous), E335 a required
  parameter missing, E336 a skipped parameter whose default is not a literal.
  Existing positional calls are unchanged.
- **Pass by value.** Overloading by parameter types is allowed. Functions may
  call each other in any order, but every `struct`/`enum`/`type`/`interface`/
  `impl` must come **before the first function** of the file (E087), and
  constants and globals before both (E084/E085).
- **Default values are constants or expressions of globals**; a default may not
  refer to another parameter (`func f(a: int, b: int = a)` is E001 unknown
  identifier `a`). Use an overload instead.
- **Multi-word names**: an English name is one word joined with `_`:
  `func make_counter()`, `func is_weekend(d: Day)`, `pet_name: str`. Spaces in
  an English name are the compile error E234. Persian names are written with
  spaces: `تابع روز تعطیل(ر: روز)`, a call is `روز تعطیل(ر)`, a field access
  `سگ.نام حیوان`.
- **Modifiers**: `pub inline noinline pure noret deprecated` (combine freely),
  e.g. `pub inline pure func Area(w: f64, h: f64): f64: ret w * h end`. They
  work on struct methods too, in the same order:
  `pub inline func len(): int: ret this.count end`.
- **Reference parameters** (`name &: Type`) pass by reference so the callee can
  mutate the caller's value (in/out params, and to avoid copying big structs):

  ```salam
  func bump(c &: Counter):  c.n++  end   // caller's Counter is modified
  func push_all(dst &: Vector<int>, src: Vector<int>): ... end
  ```

  This is how much of the stdlib mutates its argument (`str.BufAppend(b &: StringBuilder, …)`).

- **`defer stmt`** runs at scope exit, LIFO, which is great for cleanup:
  `defer v.Free()`.
- **Closures/lambdas** are first-class typed values, always written
  `(params): ... end` with an explicit `ret` for the value:
  `(x: int): ret x * 2 end`, or several statements
  `(): n++  ret n  end`. Salam has no `=>` at all; it was removed in
  0.5.0. Function-typed parameters: `func () int`, `func (int, int) bool`.
  - **Lambdas capture by value.** Each lambda gets its own copy of the outer
    variables at creation time: after `mut n := 1  g := (): ret n end  n = 5`,
    `g()` is still `1`, and a block lambda that does `n++` changes its
    own copy (it counts across calls), never the caller's `n`. Share state
    through a pointer, a heap collection or a `mut` global.
  - **Never write a return type on a lambda.** `(x: int): int: ... end`
    fails to parse; the return type is inferred from the `ret`
    (`(x: int): ret x * 2 end`).
  - **A lambda's parameter types may be left out when the call fixes them.**
    `apply((x): ret x * 2 end, 3)` works when `apply` takes a `func (int) int`;
    for a generic function the earlier arguments decide (`map(v, (x): ret x * 2 end)`
    with `v: Vector<int>`). It works for a call argument of a function, a package
    function, a method of a local value, or a function-typed variable. Typed and
    untyped parameters may be mixed, `(a, b: int)`, when the callee fixes the
    untyped ones. The same holds for a struct literal field of a `func` type
    (`Op { f = (a, b): ret a + b end }`), the right side of an assignment to a
    `func`-typed variable or field, and a `ret` in a function whose result is a
    `func` type. A `x := (a): ... end` has no expected type, so write `(a: int)`
    there. Where nothing fixes the type, the error names the parameter (E001).
  - **A bare named function decays to its address**, typed `i64` - the slot
    C-style callback registries take (e.g. the `net.router` router):
    `router.Get(r, "/", home)`. For a `void*` slot, or to cast to a typed C
    function pointer, use **`&fn`** instead. For a _typed_ Salam callback
    (`func (int) int`), pass a **lambda**: `apply((x: int): ret inc(x) end, 3)`.
    `&fn as func (int) int` is E023: a `func` value is not a plain address.
  - **A generic function becomes a typed value when its type arguments are
    written:** `f := id<int>` is a `func (int) int` (so `f(3)`, `apply(id<int>, 4)`,
    a struct field or `Vector<func (int) int>` all work, on every backend). The
    type arguments must be explicit (`pair<int, str>`); a bare `id` with no
    arguments is still E073. Functions with a reference parameter or an inferred
    return type cannot be used this way.
  - **A variable may not reuse a function's name.** With a bare name being a
    value, `test := 5` next to `func test` is rejected (E090), in both
    directions, so an identifier always means exactly one thing.

**Multiple return values are tuples.** A return type `(A, B)` (2 to 8
elements), `ret a, b` builds one, and `a, b := f()` takes it apart:

```salam
func divmod(a: int, b: int): (int, int):
    ret a / b, a % b
end

q, r := divmod(17, 5)         // destructuring declaration
q, _ := divmod(17, 5)         // '_' drops an element
q, mut r := divmod(17, 5)     // 'mut' is per name
t := divmod(17, 5)            // or keep the tuple whole
println t.0, t.1              // element access: t.0, t.1, w.0.1 (nested)
mut x := 1
mut y := 2
x, y = y, x                   // assign several targets at once (swap)
```

- A tuple is a value type that works wherever a type does: parameters,
  struct fields (`pos: (int, int)`), `Vector<(int, str)>`,
  `HashMap<str, (int, int)>`, nested `((int, int), str)`, and with `throw`
  (`func f(): (i64, bool) throw`, then `a, b := try f()`). Lambdas can return
  one: `(x: int): ret x, x * 2 end`. `ret 1, 2` takes the declared element
  types, so it fits `(i64, u8)`.
- Destructuring needs exactly as many names as elements (E158); the usual
  unused-name rule applies to every name, so drop the ones you do not need
  with `_`. Names are `mut` only where written.
- There is no implicit spreading: `f(g())` passes one tuple argument, never
  several. Destructure first.
- `match` takes tuple patterns: literals test, names bind, `_` ignores, and
  a guard may follow. A pattern may nest: `(1, (x, 2))`.

  ```salam
  ret match p:
      (0, 0): "origin" end
      (0, y): "on the y axis at " + y end
      (x, y) if x == y: "diagonal" end
      else: "elsewhere" end
  end
  ```

- Destructuring nests: `a, (b, c) := t`, `(p, q), (r, s) := pairs`, with `_` and
  `mut` allowed at any depth. A group needs at least 2 names.
- Under the hood a tuple is the generic struct `Tuple2` ... `Tuple8` from
  `core` (fields `f0`, `f1`, ...), so it copies like a struct and every backend
  handles it as one.

**Struct destructuring** takes named fields out of a struct value. The type
name is optional; a field is renamed with `field = name`; fields you do not list
are ignored; the value is evaluated once:

```salam
P { x, y } := p                    // x := p.x, y := p.y
P { y = height } := p              // rename: height := p.y
{ mut x, y } := p                  // no type name: the type comes from the value
Person { name, home = { x, y } } := person   // nest with { ... } or ( ... ) for a tuple field
```

The name must match the value's struct (E075), and the value must be a struct
(E076). Listed fields need `pub` outside their package, as for `p.x`.

**Ranges are values.** `a to b` builds a `Range<T>` (Persian `بازه<T>`) with
integer bounds of one type; it counts from `a` to `b` inclusive and counts down
when `b` is smaller, exactly like `repeat a to b in i`. It is a plain value
(`r.lo`, `r.hi`, `r.Contains(x)`) that `each` walks:

```salam
r := 1 to 5
each i in r:  println i  end           // 1 2 3 4 5
each i in 0 to n - 1:  ...  end        // a range can be written in place
func total(r: Range<int>): int: ...    // and passed around
```

Inside a `repeat` header and a `switch` label, `to` keeps its old meaning.
`each i, x in r` is an error: a range has no index.

**Slices of `str` and `Vector`.** `s[a:b]`, `s[a:]`, `s[:b]` and `s[:]` work on a
`str` (a new `str`) and on a `Vector<T>` (a new `Vector<T>`, a shallow copy that
the caller frees like any other vector). A `str` slice counts **bytes**, like
`Substr`, so a cut inside a multi-byte letter splits it. Bounds are checked: a
start above the end is E168 at compile time for literals, and a bound outside
`0..len` stops the program with a "slice [a:b] is out of range" message. (A
slice of an array or a `T[]` is still a view, not a copy.)

---

## 3. Types & data

**Primitives:** `i8 i16 i32 i64 i128`, `u8 u16 u32 u64 u128`, `usize size`,
`f32 f64`, `bool`, `char`, `str`, `void`. Aliases: `int`=`i32`, `uint`=`u32`,
`float`=`f32`. Literals: `42` (int), `3.14` (f64), `true`/`false`, `null`.
**One promotion rule:** an arithmetic or comparison expression with two numeric
operands is computed in the wider of the two types: an `f64` operand gives `f64`,
else an `f32` operand gives `f32`, else the integer type with the larger width
(`3 * 2.5` is `f64`, `1 as i8 + 300 as i64` is `i64`). Integers of different
signedness have no common type: cast one side (`a as i64 + b`). Promotion only
widens: an assignment, argument or `ret` never narrows, so a float cannot go
into an integer variable, and `y += 1.5` on an integer `y` is E002 for the same
reason, with a hint to convert (`y += 1.5 as i64`) or to declare `y` as `f64`.
**Float to integer:** `x as T` for any integer `T` truncates toward zero and
saturates: a value above or below the range of `T` gives its max or min, and
NaN gives 0 (`1e20 as i32` is 2147483647, `-1.5 as u8` is 0), the same on every
backend and in constant expressions.
**128-bit integers:** `i128` and `u128` work on every backend and target, with
the same operators as the other widths: `hi := ((a as u128) * (b as u128)) >> 64`
compiles to one `mul` on 64-bit targets. A literal above `u64` takes the
smallest of `i128`, `u128` that holds it; `x := 1 as u128 << 100`, `0xFF_FF as
u128`. Mixed widths follow the usual rule (same signedness widens implicitly).
Shift counts mask to 0-127. A float cast saturates like the other widths. They cannot
index, size or bound a `repeat` (E159: cast to `i64` first), `json` derive
refuses them, and an `extern` function can use them only on 64-bit targets
(E160). On `salam build --platform=js` they are exact BigInts, like `i64` and `u64`.
**Pointer-width integers:** `usize` is unsigned (C `size_t`; Persian
`اندازه مثبت`), `size` is signed (C `intptr_t`; Persian `اندازه`). Both are 64
bits on 64-bit targets and 32 bits on 32-bit ones (wasm32, arm32). On
`salam build --platform=js` they are JS numbers, exact up to 2^53, while `i64`
and `u64` are exact BigInts there.
`size(T)` is the size of a type in bytes and returns `usize`. In a file that declares
its own `size` function, only built-in type names (`size(i32)`) still reach the built-in.
**Integer bases:** decimal `255`, hex `0xFF`, binary `0b1010`, octal `0o17` (all
verified). **`str` is UTF-8 bytes**: `str.Len(s)` is the byte count,
`str.CharCount(s)` the codepoint count; classify with `str.IsDigit(code)` etc.
Iterate a string with `each`: `each ch in s` gives each code point as a `str`
(`"س"`, `"👋"`), `each i, ch in s` adds the character number `i` (0, 1, 2, ...,
the same index `s.CharAt(i)` takes), and `each b in s.Bytes()` /
`each i, b in s.Bytes()` walk the raw bytes as `char` with the byte index. It is
one linear pass, so prefer it over `repeat s.CharCount() in i: s.CharAt(i)`,
which rescans from the start on every step. Invalid UTF-8 bytes come out one
byte at a time, so joining every `ch` gives back the original string. A
character is a code point, not a grapheme cluster: `"👋🏽"` is two steps; use
`str.Graphemes(s)` for user-perceived characters. `s.Bytes()` is only valid as
the target of `each` (E065 otherwise); read single bytes with `s[i]`.

**String/char literal forms** (values go into text with `${{ expr }}` inside a
string or a ` ``` ` text block, see below, or with `+` and `fmt.Sprintf`):

| Syntax       | Type                     | Escapes (`\n \t \" \\ \xHH \uHHHH \UHHHHHHHH` …) | Multiline | Notes                                                                                                                                                                                            |
| ------------ | ------------------------ | ------------------------------------------------ | --------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `"text"`     | `str`                    | yes                                              | no        | normal string; raw newline in source is an error                                                                                                                                                 |
| `"""text"""` | `str`                    | yes                                              | **yes**   | multiline, still processes escapes; for code or long text prefer a ` ``` ` text block                                                                                                            |
| `'c'`        | `char`                   | yes                                              | -         | one raw byte unless escaped, not UTF-8 safe for non-ASCII                                                                                                                                        |
| `` `text` `` | `str`                    | **none, fully raw**                              | **yes**   | backtick string; every byte up to the next `` ` `` is taken literally, including `"`, `'`, `\`, and real newlines. Only a literal backtick can't appear inside it (no escape exists for `` ` ``) |
| `u'c'`       | `char` (UTF-8 codepoint) | no                                               | -         | must decode to exactly one Unicode codepoint; use for non-ASCII single chars, e.g. `u'م'`, `u'中'`, `u'€'`                                                                                       |
| `u"c"`       | `char` (UTF-8 codepoint) | yes                                              | -         | same as `u'c'` but escapes are processed first, e.g. `u"\U0001F600"`                                                                                                                             |

An escape the table does not list is the compile error E260 (`"\d"` is not
`"d"`: write `"\\d"` or a backtick string, which is what `regex` patterns
want). `\x` takes exactly two hex digits, `\u` four and `\U` eight; a
surrogate (`\uD800`) or a value above `\U0010FFFF` is E260 too, and so is a
`\u` escape above 7F in a one-byte `'c'` literal (write `u"\u0645"`).
`\e` is the ESC byte (27), as in `"\e[1mbold\e[0m"`, and `\u{...}` takes one to
six hex digits and a closing brace (`"\u{1F600}"`, `"\u{41}"`); both work in
strings, `\e` in char literals too, and `\u{...}` in a char literal only up to
`\u{7F}` (a larger value is E260: write `u"\u{...}"`).

**Interpolation in strings.** A `"..."` string (and a Persian `«...»` string)
takes `${{ expr }}` holes with the same rules as a text block: any expression,
free spaces inside the braces, `str`, numbers, `bool` and `char` convert like
`+` on a string, and an unclosed or empty `${{ }}` is an error. It lowers to a
`+` chain, so `"n=${{n}}"` means `"n=" + (n)`. `$${{` writes the characters
`${{`; a lone `$`, `{{`, `}}` or `${x}` is plain text. A hole must close on the
line it opens, and strings inside a hole may hold quotes (`"x=${{ f("a") }}"`).
`"""` strings interpolate the same way (newlines and indentation are kept as
written; a hole still closes on its own line). Backtick strings (raw means raw)
and `u"..."` do not interpolate. Before this change a string holding `${{` was
plain text: write `$${{` to keep it literal.
`std/` and `compiler/` can use it only once a released seed understands it.

**Prefer backtick strings for any text containing literal `"`**: JSON blobs,
`regex` patterns, shell commands, HTML/CSS fragments, instead of escaping:

```salam
data := `{"name": "salam", "version": 2, "active": true, "pi": 3.5, "tags": ["a", "b"]}`
```

not

```salam
data := "{\"name\": \"salam\", \"version\": 2, \"active\": true, \"pi\": 3.5, \"tags\": [\"a\", \"b\"]}"
```

Only fall back to `"..."` with escaped quotes when the string must also contain
a literal backtick, or when it needs an escape sequence (`\n`, `\uXXXX`, …)
that backtick strings don't process.

**Text blocks** (` ``` `) hold multi-line text, such as generated C, LLVM IR,
SQL, HTML or help text, without `"\n" + "..."` chains. The opening ` ``` ` ends
its line; the closing ` ``` ` starts its own line, and its indentation is
removed from every line, so the block sits indented in the code. The first and
last line breaks are not part of the value. The text is raw like a backtick
string: `\n`, `"` and `'` are kept as typed.

````salam
const OB_SIZE := 65536

func header(name: str): str:
    ret ```
        #define SALAM_OB_SZ ${{ OB_SIZE }}
        #define HALF ${{OB_SIZE / 2}}
        /* built for ${{ name }} */
        static int nl(void) { return '\n' == 10; }
        ```
end
````

- `${{ expr }}` puts the value of any expression into the text: `str`,
  numbers, `bool` and `char`, the same as `+` on a string. Spaces inside are
  free (`${{x}}`, `${{ x }}`), but `$`, `{{` and `}}` must be written without
  spaces in them, so `$ {{x}}` and `} }` are plain text.
- When every injected value is a constant, the whole block folds into one
  literal at compile time; otherwise it becomes a `+` chain.
- `$${{` writes the characters `${{`. A lone `$`, `{{`, `}}` or `$$` is plain
  text, so C, JS and shell code need no escaping.
- An injection must close on the line it opens. Errors: text after the opening
  ` ``` `, a missing closing ` ``` `, a line indented less than the closing
  ` ``` `, an unclosed `${{` and an empty `${{ }}`.
- It works the same in Persian files: `${{ نام }}`, and `salam translate`
  translates the code inside `${{ }}` while keeping the text as it is.
- `std/` and `compiler/` can only use text blocks once a released seed
  compiler understands them (see the seed lag rule).

**Type aliases:** `type NodeId = int`, `type Bytes = u8*` gives a new name for an
existing type (declared at top level, before functions). An alias is the same
type as its target, so values mix freely; type errors that involve a written
alias name it, e.g. `cannot pass 'i32' to 'Age' ('Years' is an alias of 'Age')`.
An alias of an enum reaches its members too: `type Paint = Color` then
`Paint.Red`.

**Casts & typed literals with `as`:**

```salam
b := 250 as int as u8
n := fib(i) as i64
arr := [1, 2, 3]                 // already int[3]; `as int[3]` is E093 "useless cast"
big := [0 as i64, 5, 7]          // the first element picks the element type
v := Vector {} as Vector<int>
m := HashMap {} as HashMap<str, int>
```

**Integer literals follow the expected type.** A literal, or an expression made only
of literals (`2 * 3`, `-5`), is accepted where a narrower integer type is expected
when its value fits: a call argument (`f_u8(200)`), a struct field, an array element
(`[1, 2, 3] as u8[3]`), an assignment, a `ret`, and the `ret` of a lambda passed where a
`func () i64` is expected (`pool.Async(p, (): ret 42 end)`). A value that does not
fit (`f_u8(300)`), or any variable, is still an error; arithmetic keeps its own
types, so `n + (100 + 100)` with `n: u8` is still an `i32`.

**Arrays (fixed size) & slices:**

```salam
a := [1, 2, 3]                        // int[3], indexed 0..2
grid := [[1, 2, 3], [4, 5, 6]]        // int[2][3], 2-D
mid := a[1: 3]                        // slice (view) of a[1] and a[2]; writes through to `a`
whole := a[:]  head := a[: 2]  tail := a[1:]   // omitted bound = that end of `a`
func sum(view: int[]): int: ... end   // int[] = slice parameter, any length
sum(a)  sum([4, 5])  sum(a[1:])       // an array passes as a slice directly, no copy
len(a)                                // length builtin: arrays, slices, str (a Vector uses v.len())
```

**Structs (fields + methods):**

```salam
struct Account:
    pub balance: int = 0              // pub = visible/usable outside; default value
    pub func deposit(n: int):  this.balance += n  end
end
mut a := Account { balance = 100 }    // struct literal; omitted fields use defaults
a.deposit(50)
println a.balance
```

Fields and methods are **private by default**; add `pub` to expose. `this` is the
receiver.

A field with no default is **required**: a literal that omits it fails with
`E028`. A field with a default is optional: `pub host: str` must be set in every
literal, `pub port: int = 443` can be left out. The check runs on struct literals
only, so `mut c: Client` and generic `T {}` still zero the field.

**Conditional fields:** a struct can state which fields depend on each other.
The compiler checks every struct literal against the rules, using which fields
the literal writes, not their values.

```salam
struct Client:
    pub host: str
    pub user: str = ""
    pub pass: str = ""
    pub token: str = ""
    pub cert: str = ""
    pub key: str = ""
    rule user needs pass          // user given: pass must be given too
    rule allornone(cert, key)     // both or neither
    rule anyof(user, token)       // at least one
end
```

Forms: `rule a needs b, c`, `rule allornone(a, b)`, `rule oneof(a, b)` (exactly
one), `rule anyof(a, b)` (at least one), `rule atmostone(a, b)`. Persian: `قاعده`,
`نیازمند`, `باهم`, `فقط یکی`, `دست کم یکی`, `حداکثر یکی`. `rule` stays a legal field
name. `E159` is a literal that breaks a rule, `E160` an invalid rule (unknown
field, or a private field in a `pub` struct), `E161` rules no literal can satisfy,
`W159` a rule that can never fail.

A literal must carry the whole group: `Client { user = "u" }` is an error even if
`c.pass = "p"` follows, and assigning to a field later is not checked.
`Client { user = "" }` counts as given. When a guarantee must survive mutation,
use an enum with data (`Basic(user: str, pass: str)`) or a constructor.

A `needs` rule can test a value: `rule use_key == true needs key_pem`, also with
numbers, strings and plain enum members (`rule mode == Mode.Tls needs cert`). The
value on the right must be a literal or an enum member. An omitted field uses its
default. If the literal's value is not a constant, the compiler assumes it may
match and requires the field.

`json.Unmarshal` enforces the same rules, a field with a default that a rule names
is an optional key, and `json.Schema` emits `dependentRequired`, `oneOf`, `anyOf`
and `not`. `UnmarshalLenient` ignores them.

**`Self`** is the enclosing type, usable anywhere inside a `struct`, an
`impl ... on T` block or a distinct type's body: as a return type, a parameter
type, a field type, in a cast and as a struct literal. On a generic struct it
means the struct with its own type parameters, so `Self` stands for
`Pair<A, B>` without respelling it. It works in a `static func` too, which is
where constructors live. Persian spells it `خود`, and each file accepts only its
own spelling: `Self` and `this` are errors in a Persian file (the message names
`خود` and `این`), and `خود` and `این` are errors in an English file. There is no
`Self` in an `interface` (that would be an associated type, which Salam does not have).

```salam
struct Node:
    pub v: int = 0
    pub func With(n: int): Self:          ret Self { v = n }      end
    pub static func Make(n: int): Self:   ret Self { v = n * 2 }  end
end
```

**Static members:** `static func` and `const` inside a struct belong to the type,
not to a value. Call them through the type name, also across packages
(`pkg.Color.Hex(...)`). A static func has no `this`, but it can read and set the
struct's private fields, so it is the place for constructors. On a generic
struct the type parameters come from the arguments or the expected type:
`Box.Of(42)`, `ret Box.Empty()`, `Box.Empty() as Box<f64>`.

```salam
struct Color:
    pub r: int  pub g: int  pub b: int
    pub const Max := 255
    pub static func Gray(v: int): Color:  ret Color { r = v, g = v, b = v }  end
end
w := Color.Gray(Color.Max)
```

**`mut func` (read-only `this`):** once any method of a struct is declared
`mut func`, the compiler checks the whole struct. Its other methods get a
read-only `this` (E105 when one assigns to a field or calls a `mut func` on
`this`), and a `mut func` can only be called on a `mut` binding or a `&:`
parameter (E106). Writes that go through a pointer, slice, `Vector` or
`HashMap` field change the heap data, not the struct, so they stay allowed.
Structs with no `mut func` keep the old rules. `mut` goes right after `pub`
(`pub mut inline func`), is also allowed on interface methods, and cannot be
combined with `pure`.

```salam
struct Counter:
    n: int = 0
    pub func Count(): int:  ret this.n  end     // this is read-only here
    pub mut func Tick():  this.n++  end
end
mut c := Counter {}
c.Tick()
```

**Iterating your own type with `each`:** `each` works on any struct that has
one of two shapes, so you do not write an index loop by hand. No interface and
no registration: the compiler checks the method shape.

- **Sequence** - `len()` (or `size()`) returning an integer, plus
  `get(i: int)`. `each x in it` walks `0 .. len()-1`, and `each i, x in it`
  also binds the index.
- **Cursor** - `iter()` returning a struct with `has_next(): bool`, `value()`
  and `next()`. Add `key()` to that cursor and `each k, v in it` binds both;
  without a `key()`, `each` over it takes a single binding.

```salam
struct RangeIter:
    pub cur: int = 0
    pub stop: int = 0
    pub func has_next(): bool:  ret this.cur < this.stop  end
    pub func value(): int:      ret this.cur              end
    pub func next():            this.cur++   end
end
struct Range:
    pub lo: int = 0
    pub hi: int = 0
    pub func iter(): RangeIter:  ret RangeIter { cur = this.lo, stop = this.hi }  end
end
each v in Range { lo = 2, hi = 5 }:  println v  end      // 2 3 4
```

The method names are the usual built-ins, so a Persian file spells them
`طول`, `بگیر`, `پیمایش`, `داردبعدی`, `مقدار`, `کلید` and `بعدی`. Every std
container now has one of the two shapes, so `each x in set`,
`each x in stack`, `each x in queue`, `each x in deque`, `each x in list` and
`each k, v in ordered_map` all work. `PriorityQueue` is the exception: its
heap order is not its sorted order, so it has no `iter()` - pop from it
instead.

**Embedding (`use`):** composition instead of inheritance. `use Animal` inside a
struct adds a field named `Animal` and promotes its fields and `pub` methods,
so `d.name` means `d.Animal.name` and `d.Describe()` forwards to it. Promoted
methods count for interfaces, `<T: I>` bounds and `dyn I`. The outer struct's
own members win over promoted ones; two embeds that both provide a name are
E107. Literals may set promoted fields directly (`Dog { name = "Rex" }`); an
omitted embed defaults to `Animal {}` when all of its fields have defaults.
`pub use` exposes the embed outside the struct; plain `use` keeps it private.
Print and JSON show it as a nested object. The Persian spelling is `شامل`. A
generic struct embeds with its type arguments (`use Stack<str>`); a pointer
cannot be embedded.

```salam
struct Animal:  pub name: str = ""  pub func Describe(): str:  ret "I am " + this.name  end  end
struct Dog:
    pub use Animal
    pub breed: str = ""
end
d := Dog { name = "Rex", breed = "lab" }
println d.Describe()
```

**Operator overloading:** declare a method whose name is the operator itself,
`func +(o: V): V:`. It is called when the left operand is the struct. `!=` falls
back to `not (a == b)` when there is no `!=`, and `a += b` uses your `+`.
**Unary `-` and binary `-` share the symbol, overloaded by arity**: `func -: V:`
(no parameters, empty parentheses optional) is negation, `func -(o: V): V:` is
subtraction - define both if you need both:

```salam
struct Vec2:
    pub x: f64
    pub y: f64
    pub func +(o: Vec2): Vec2: ret Vec2 { x = this.x + o.x, y = this.y + o.y } end
    pub func -(o: Vec2): Vec2: ret Vec2 { x = this.x - o.x, y = this.y - o.y } end
    pub func -: Vec2: ret Vec2 { x = -this.x, y = -this.y } end   // unary -v
    pub func ==(o: Vec2): bool: ret this.x == o.x and this.y == o.y end
end
```

Only Salam's own operators can be overloaded: `+ - * / % ** == != < > <= >=
not [] []=`. A new symbol (`***`, `+-`, `&`) is an error. The parameter count
decides unary or binary and is checked:

- binary operators take exactly one parameter, the right operand
- `-` takes none (negation, `-v`) or one (subtraction)
- `not` takes none
- `[]` takes one (the index), `[]=` takes two (the index and the value)

**Distinct types (`type X: T`)**: `type Age = int` is a plain alias, the same
type as `int`. `type Meters: int` creates a _new_ type built on `int`. It
supports every `int` operator (the result is `Meters`), can declare its own
operators and methods in a body closed by `end`, and never mixes silently with
plain `int`:

```salam
type Meters: int
    func +(other: Meters): Meters:
        ret ((this as int) + (other as int)) as Meters
    end
    func *(k: int): Meters:             // overload by the operand's type
        ret ((this as int) * k) as Meters
    end
    func -: Meters:                     // unary minus, no parameters
        ret (-(this as int)) as Meters
    end
    func km: f64:                       // ordinary method: m.km()
        ret (this as f64) / 1000.0
    end
end

a := 5 as Meters                        // literals adopt the type: a + 3, 3 + a
b := a + 10                             // your operator +
println (a * 4).km(), a < b             // built-in '<' still works
n := a as int                           // conversions are explicit
```

- The base type must be a number, `bool`, `char` or `str`; a struct already
  has its own operators.
- `Meters + int_variable` is an error unless you declare an operator for it.
- `a != b` uses your `==` when there is no `!=`.
- `a += b` uses your `+`.
- An alias of a distinct type (`type Length = Meters`) shares its operators.
- From another file included as `units`, write `units.Meters`; its operators
  work there too.

**Sign runs are errors:** two `+`/`-` operators in a row are rejected, whether
spaced or not. That covers `- -x`, `a - -b`, `a + -b`, `a---b`, `n++ + 1` and
`+x` (Salam has no unary `+`). Put the inner one in parentheses (`a - (-b)`,
`(n++) + 1`) or simplify (`a + b`, just `x`).

**Enums & `match`:**

```salam
enum Day: Mon, Tue, Wed, Thu, Fri, Sat, Sun end   // Mon=0 … Sun=6
enum Color: Red, Green = 5, Blue end               // explicit values (Blue=6)
d := Day.Sat
println d as int                                   // 5
println d                                          // Sat (a plain enum prints its member name)

grade := match score / 10:                         // match is an EXPRESSION
    10, 9: "A" end
    8: "B" end
    else: "F" end
end
```

**A match arm is always `pattern: … end`.** The older `pattern => expr` form
was removed in 0.5.0, along with `=>` itself: the token is not part of the
language any more. An arm's block may hold statements, and its value (when
`match` is used as an expression) is the bare expression it ends with.

**A comma (`,` or Persian `،`) is required between enum members** - a bare
newline is not enough, because Persian member names may contain
spaces and a newline alone can't tell where one multi-word name ends and the
next begins (`enum Status: not_started, in_progress, done end`). Leaving out the
comma is a compile error (`'end'`/EOF right after a member with no comma
before it).

**Methods inside an enum:** write `func` (or `pub func`) after the members, with
`this` as the value. It is the same as an `impl` block for that enum, so a plain enum and
an enum with data both work: `enum Dir: North, South  pub func Flip(): Dir: ... end end`
then `Dir.North.Flip()`. `mut func` is an error (`this` is a copy), and an enum with type
parameters takes its methods in an `impl` block.

**Enums with data** (sum types): a member may carry named values. Build one
with `Enum.Member(values...)` (or `Enum.Member` when it has none) and take it
apart in `match` with `Member(a, b)` (use `_` to skip a value) or
`Member whole` to bind the whole case. `match` must cover every member (or
have `else`). Such enums print as `Circle(r = 2)` and compare with `==` when
every value can. They work across packages (`geo.Token.Num(4)`). An enum with
data needs at least two members, and members cannot also have `= value`.
`value.name()` gives the member's name and `Enum.Count()` the number of members.
A `match` on an integer, `char` or `str` cannot list every value: without an
`else` arm a value that matches nothing aborts the program at runtime, so the
compiler reports error `E342`; `salam check --fix` adds `else: end` to a statement
`match`, and an expression `match` needs an `else` arm with a value you choose.

```salam
enum Shape:
    Circle(r: f64)
    Rect(w: f64, h: f64)
    Empty
end
func area(s: Shape): f64:
    ret match s:
        Circle(r): 3.14 * r * r end
        Rect(w, h): w * h end
        Empty: 0.0 end
    end
end
println area(Shape.Rect(3.0, 4.0))
println Shape.Circle(2.0)          // Circle(r = 2)
```

**Errors: `throw`, `try`, `catch`.** Add `throw` after the return
type (or after the parameters when there is none). `throw` takes an `Error`, or
a `str` that becomes one of kind `ErrorKind.Other`. `Error` and `ErrorKind`
need no import (`import error` only for `KindName`, `RetryPolicy`, ...).

```salam
func parse_port(text: str): int throw:
    if text == "":
        throw Error.New(ErrorKind.InvalidArgument, "empty port")
    end
    ret text.to_int()
end

func load(text: str): int throw:
    p := try parse_port(text)          // passes any error to the caller
    ret p * 2
end

func load_config(text: str): int throw:
    try:
        ret load(text)
    catch e:
        throw e.Wrap("loading config")  // rethrow with context
    end
end

func main:
    port := try parse_port("") catch 8080   // fallback value on error
    try:                                 // calls inside need no 'try'
        println load_config("80"), port
    catch e:                             // e: Error (kind, message, code, path, line, column)
        println e.ToStr()
    end
end
```

`try` covers everything to its right (`try v.field("a").int()` marks both
calls) and may appear anywhere in an expression of a statement, except where
it would run conditionally or repeatedly: the right side of `and`/`or`, a
`?:` branch, an `until` or `else` condition, a `defer`, or a match expression
arm (E156; store the value first). `func main throw:` prints
`error: <message>` to stderr and exits 1. `continue` cannot leave a `try:`
block yet; `break` can. Methods and interface methods may be `throw`;
`extern` functions cannot. Lambdas can: `(n: int) throw: ... end` (after the parameters, like `func f throw:`), with `throw`/`try` inside; the type is `func (int) int throw`, calling one needs `try` or a `try:` block (E155), a plain lambda passes where a `throw` function type is expected but not the reverse (E012), and a lambda passed to a `func (...) T throw` parameter needs no marker. A `throw` before the first `ret` of an unhinted lambda is fine. `E237` the removed spelling `throws` (write `throw`), `E155` unmarked throwing call, `E156`
`try` in a spot that runs conditionally or repeatedly, `E157` `throw` outside a
`throw` function or a `try:` block, `E142` `try` with nothing that can throw.
(E139 to E141 are ownership errors: use after free, double free, returning a
value the function's own `defer` frees. The same mistakes on only some paths
are E256 and E257, a pointer or copy kept across a call that may grow its
Vector or HashMap is E258, and a container used after it was handed to another
name is E259; take `.Copy()` where both names are needed, or use the value
before handing it over. A new `str` handed on, or a value captured by a lambda
that escapes, is the same move (W163 by default for now), and a move on only
some paths is W346; an explicit `--ownership=error` makes both errors (E259,
E347). `--ownership=off|on|warn|error`, error by default; `warn` turns E256 to
E259 back into W142, W143, W144 and W163. See `docs/design/OWNERSHIP.md`.)
Freeing a string literal is E378, and freeing the result of a function that
returns a non-empty literal on some path is W378.
A `HashMap`, `Set`, `Counter` or `OrderedMap` keeps the `str` pointer passed as
a key without copying it; freeing that string while the container still holds
it is W379.

**Generic enums and `?`:** an enum with data may take type
parameters (`enum Maybe<T>: Some(v: T), Nothing end`). A generic member is
built where its type is known - returned from a function, or with `as`:
`Maybe.Nothing as Maybe<int>`. There is no stdlib `Result` type; declare your
own `enum Result<T, E>: Ok(value: T), Err(error: E) end` where it is needed
(or use `throw`/`try`/`catch`, §-on-throw, which covers most error-return
cases without an enum at all). Inside a function that returns an Ok/Err-shaped
enum, a postfix `?` unwraps `Ok` and returns any `Err` early
(running `defer`s): it must be a statement's whole value - `x := f()?`,
`x = f()?`, `f()?` or `ret f()?`.

```salam
enum Result<T, E>:
    Ok(value: T)
    Err(error: E)
end
func parse(s: str): Result<int, str>:
    if s == "7": ret Result.Ok(7) end
    ret Result.Err("bad " + s)
end
func sum(a: str, b: str): Result<int, str>:
    x := parse(a)?
    y := parse(b)?
    ret Result.Ok(x + y)
end
```

**Struct patterns:** `Point{x = 0, y}` matches a struct (or an enum member,
`Rect{w, h = 1.0}`) by field name: `name` binds the field, `name = expr`
requires it to equal `expr`. A struct pattern with tests acts like a guard,
so keep a final pattern without tests or an `else`.

**Match guards:** any arm may add `if cond` after its patterns
(`Circle(r) if r > 10: "big" end`, `7 if ready:`). The guard sees the arm's
bindings and runs only when the pattern matches; if it is false, matching
continues with the next arm. A guarded arm does not count toward
exhaustiveness, so keep an unguarded arm (or `else`) for that case.

**`A or B or …`** (Persian `A یا B یا …`) is a tagged union type: a value whose
type is exactly one of the listed members (one slot sized to the largest
member). Write it as a chain of member types joined by `or` wherever a type
is expected - a parameter, a return type, a struct field, a local's declared
type:

```salam
func describe(v: int or str or bool): str:
    ret match v:
        int n: "int " + n end
        str s: "str " + s end
        bool b: "bool " + b end
    end
end
```

A plain value whose type is exactly one of the members coerces in
automatically, in struct literals, assignments, arguments, returns and
defaults (`Reading { value = "offline" }`). Narrow it back with `match` on
**type-name** patterns (`int n: ... end`, `str s: ... end`). `match` on a
union works on every backend, `salam run --backend=vm` included.

In an expression position (after `as`), parenthesize the union so it is not
read as the boolean `or` operator: `x as (int or str)`, not `x as int or str`
(the latter parses as `(x as int) or str`). No parentheses are needed in a
type position (`func f(v: int or str): ...`), since there is no expression to
be ambiguous with there. Use `T?` below for "maybe absent", and a local
`Result<T, E>` enum (or `throw`) for error returns.

**`Option<T>`** (in `std/core`, `import core`) for maybe-absent values:

```salam
import core
o := core.Some(99)
println core.UnwrapOr(o, 0)         // Some/None/IsSome/IsNone/Unwrap/UnwrapOr/Expect
```

**`T?`** is short for `core.Option<T>` and needs no import by itself (only the
free functions above need `import core`). A struct field of
type `T?` may be omitted from a literal (it starts empty, unless it has its own
default such as `retries: int? = 3`). Plain values wrap automatically in struct literals, assignments, arguments, returns and defaults,
and `null` means empty. Locals: `x := 5 as int?`, or `mut x: int?` assigned before
it is read (reading it first is `E089`). In Persian `صحیح؟` works the same. Read
with `IsSome()`, `IsNone()`, `UnwrapOr(f)`, `Unwrap()`, or the fields `present`
and `value`. Check `IsSome()` before using `value`: on an empty one it means
nothing, and a `str` from `core.None()` is a null pointer that crashes. A `&: T?`
parameter needs a `T?` variable, not a plain value. JSON:
a `T?` field is an optional key, `null` decodes to empty, and an empty one
encodes as `null` (or is left out with `@json "" "omitempty"`).

```salam
struct Client:
    pub host: str
    pub timeout: int?
end
c := Client { host = "x", timeout = 30 }
println c.timeout.UnwrapOr(5)
```

**Pointers & `null`:** `T*` is a pointer, `p[0]` dereferences, `null` is the
null pointer. Used with FFI and `mem`: `p := mem.Allocate(8 as u64) as i64*`;
`p[0] = 0`; `mem.Free(p as void*)`.

---

## 4. Generics, interfaces, polymorphism

```salam
func Max<T>(a: T, b: T): T:  if a > b: ret a end  ret b  end   // generic function
struct Stack<T>:  pub items: Vector<T> = Vector {}  pub count: int = 0  end  // generic struct

interface Shape:
    func area(): f64
    func name(): str
end

// A struct satisfies an interface structurally by having matching pub methods:
struct Circle:
    pub r: f64 = 0.0
    pub func area(): f64:  ret 3.14159 * this.r * this.r  end
    pub func name(): str:  ret "circle"  end
end

func describe<T: Shape>(s: T):  println s.name(), s.area()  end   // static bound (monomorphized)
func show<T: Shape + Named>(s: T):  println s.name()  end        // several bounds with '+'
func draw(s: dyn Shape):  println s.area()  end                  // dynamic dispatch
shapes := [ Circle { r = 1.0 }, Rect { w = 2.0, h = 3.0 } ] as dyn Shape[3]
reg := Vector {} as Vector<dyn Shape>                            // heterogeneous collection
```

**Errors inside a generic body** are reported where the body is written, with
a trailing `instantiated from file:line` that names the call that created the
instance, so a mismatch found only for one type argument points at its cause.

**Built-in constraints:** four bounds need no interface. `<T: Ordered>` accepts
numbers, `str` and `char` (so `a > b` works on `T`), `<T: Numeric>` numbers,
`<T: Equatable>` numbers, `str`, `char`, `bool` and enums, data enums included (`==`), and
`<T: Hashable>` integers, `str`, `char`, `bool` and enums (usable as a
`HashMap` key). A struct fails them with E002 naming the constraint. Persian:
`مرتب`, `عددی`, `برابرپذیر`, `هش‌پذیر`. An interface of the same name in your
program wins over the built-in one.
**Type arguments are inferred, or written explicitly.** `Box { item = 5 }` is a
`Box<i32>`: each type parameter is taken from the fields that use it (`Pair { first = 1,
second = "x" }`, `Bag { items = Vector {} as Vector<int> }`). When a parameter appears
in no field value, write it: `Box<i64> { item = 5 }` (the same as `Box { item = 5 } as
Box<i64>`) or `Box { ... } as Box<i64>`. A generic function infers its parameters from
its arguments, including from a lambda's parameters and result (`map(v, (x: int): ret
"n" + x end)` is a `Vector<str>`); write them with `map<int, str>(v, f)` or `pkg.Fn<T>(x)`
when you want them explicit. The explicit form needs the `<` to touch the name and the
first type to look like a type (a primitive name, a container, or a capitalised name);
otherwise `f<a>(b)` stays a comparison.

**Getting the concrete type back from a `dyn`:** match on it with type patterns,
`match a:` then `Dog d:` ... `end`, `Cat c:` ... `end`, `else:` ... `end` (each arm names
one concrete struct and a variable that holds a copy of it; no guards, no `else` needed, and
it is a statement, not an expression), or write the checked cast `a as Dog`, which stops the
program with a message when the value holds another type. Every vtable carries a type id,
so the test costs one load and a compare, and code that never downcasts pays only 8 bytes
per vtable. Only structs can be downcast targets (not `impl ... on int`), and the target must
implement the interface. This works on every backend (native, LLVM, C, vm, tree, JS).

**`dyn` fields:** a struct field can hold any implementation, e.g.
`pub shape: dyn Shape = Square {}`. Storing a value copies it into a box, so
changing the original afterwards does not reach the field. Copying the
struct shares the box, the same way copying a Vector shares its storage, so a
method that changes state through one copy shows in the other. Release the
box with `field.Free()` when you are done with it. `copy()` shares the box
too, while `deep_copy()` boxes a deep copy of whatever value the field holds
(a concrete type that holds a raw pointer is copied as a value, so the
pointer itself is shared).
That works for interfaces declared in your program; for an interface from
another package `deep_copy()` refuses, so give the struct its own
`deep_copy()`.

**Bodies are checked at the declaration.** In a generic function or method, a
call on a parameter whose type is a type parameter (or on the element of a
`Vector<T>` parameter) is checked against the bound: a method the bound does
not declare is E017, and a method called on a parameter with no bound at all is
error E341 (an unbounded `T` has no methods; declare an interface with the
method and write `<T: Interface>`). Other uses of `T` are still checked when an instance is made.

**One interface can `use` another** - the same keyword structs embed with
(Persian `شامل`). The base's methods, defaults included, become part of the
using interface, so `<T: Solid>`, `dyn Solid` and `impl Solid on T` all see the
full set. Two bases that provide the same method name is E107, and a cycle is
E107 too.

```salam
interface Shape:  func Area(): f64  end
interface Named:  func Name(): str  end
interface Solid:
    use Shape
    use Named
    func Volume(): f64
end
```

**Generic methods:** a method of a generic struct may declare its own type
parameters, `pub func Map<U>(f: func (T) U): Vector<U>`. `U` is inferred from the
arguments at each call, so `s.Map((x: int): ret x + 1 end)` on a `Stack<int>`
makes (and reuses) one specialization per distinct `U`; the result is an
ordinary method of that instance. Type arguments cannot be written at the call.

**Default methods:** an interface method may carry a body. A struct that
provides all of the interface's methods without bodies gets a copy of every
default it does not define itself, and so does an `impl I on T` block, so
defaults work with `<T: I>`, `dyn I` and direct calls.

```salam
interface Shape:
    func Area(): f64
    func Describe(): str:
        ret "area " + this.Area()
    end
end
```

**Generic interfaces:** `interface Container<T>: func Get(i: int): T end` is a
template. Give it type arguments where a type or bound is written:
`dyn Container<int>`, `<C: Container<int>>` (a bound may also use the
function's own parameters, `<T, C: Container<T>>`). Each distinct argument list
is one interface, and a struct satisfies it structurally by having methods with
the substituted signatures. Not supported yet: `impl Container<int> on X`,
`use Container<int>` inside another interface, and default methods in a generic
interface.

`impl` adds interface methods to **any** type, including primitives:

```salam
interface Ranked:  func rank(): int  end
impl Ranked on int:  func rank(): int:  ret this  end  end
impl Ranked on str:  func rank(): int:  ret len(this)  end  end
```

**An `impl` block is checked against its interface.** Whatever the block
supplies, the type must end up with every method the interface declares, with
matching signatures, or the `impl` line itself is E002. So an **empty** block
is the way to say "this struct implements this interface" and be told at the
declaration site instead of at some distant `dyn` cast:

```salam
struct Circle:
    pub r: f64 = 1.0
    pub func Area(): f64:  ret 3.14159 * this.r * this.r  end
end
impl Shape on Circle:  end      // asserts conformance; E002 here if it drifts
```

---

## 5. Standard library catalog

Import a library by name, never quoted: `import str`, `import math`. Dotted
subpackages: `import db.sqlite`, `import encoding.json` (called as `json.X`,
the last part of the path; a bare `import json` or `import yaml` does not
find it). Your **own files** use `include` with a quoted
path (Persian `فراخوانی`): `include "util.salam"` (relative to this file),
`include "@/lib/util.salam"` (from the project root, the entry file's folder),
`include mx "math.salam"` (aliased; call `mx.Square(…)`). `import "x.salam"`,
`include str` and a path starting with `./` are all compile errors, and a missing
or unreadable include stops the build. A file may declare `package <name>`
(default `main`).
Only `pub` symbols are importable. **Function and method names are
`PascalCase`; a call written in the old `snake_case` spelling is error
`E349` (`--spelling=warn` makes it the warning `W175`).**

**Everything below is real; signatures come from `std/`.** When unsure of
an exact signature, grep the package file.

**Reference pages.** Every package has a page with guides, a "things that
catch people out" list and a checked example for each function:
`https://www.salamlang.ir/std/<slug>/` (Persian) and
`https://en.salamlang.ir/std/<slug>/` (English), where the slug is
the import path with its dots kept as folders: `str`, `db/sqlite`, `net/http`,
`encoding/json`, `gui/webview`. The index is `/std/` on both sites. Nearly every
page opens with short tutorials, sections whose anchor starts with `guide-`
(for example `/std/net/httpd/#guide-...`, and the guides of `audio` and its
`wav dsp codec aiff au flac tag music synth midi mp3`, `net/httpd`, `net/httpd/conf`,
`net/fastcgi`, `db/clickhouse`, `dependency`, `net/nats`, `events`, `gui/webview`,
`gui/webview/pack` and `gui/webview/bundle`); read the guide before calling
the functions. The `/learn/` course on both sites teaches the language only,
not the libraries.

**Rules that hold across the whole library:**

- A `str` ends at its first zero byte. Binary data (images, archives, keys,
  packets) passed through any `str` function or field is silently cut there:
  use the `*Bytes`/`Raw`/`ByteBuf`/pointer-and-length forms the package
  offers (`fs.ReadAllBytes`, `crypto.Sha256Bytes`, `tcp.ReadBytes`,
  `aws.S3GetBytes`, `Message.data`).
- Overflow helpers in `math` (no optional types): `CheckedAdd(a, b, out)` returns `false` instead of overflowing and sets `out` only when the result fits (`CheckedSub`, `CheckedMul` likewise); `WrappingAdd/Sub/Mul` wrap; `SaturatingAdd/Sub/Mul` clamp to the `i64` range.
- A runtime panic in a development build names the place: `salam: array index 5 out of bounds [0,3) at main.salam:7`, `runtime error: division by zero at main.salam:4`, `salam panic: Vector.pop: empty at main.salam:6`, `salam panic: no match arm matched at main.salam:5`. The path is relative to the folder you run in. A `--release` build keeps the short messages.
- Signed integer overflow traps in a development build: `+ - *`, unary `-`, `++ --`, the compound assignments, and `/ %` of the minimum value by -1 on `i8 i16 i32 i64` (and `size`) stop the program with `runtime error: signed integer overflow in addition at main.salam:4` (also subtraction, multiplication, negation, division, modulo; exit code 1). Unsigned types and explicit casts (`x as i32`) keep wrapping, so hashes and generators use `u32`/`u64` or `math.WrappingAdd/Sub/Mul`; `math.CheckedAdd/Sub/Mul` and `Saturating*` test or clamp. A `--release` build emits no checks and wraps. The C, LLVM, native, vm, tree and JS backends trap (JS prints no file and line and does not check `size`).
- Almost nothing panics. Failure is an empty string, `0`, `-1`, `false`, an
  empty vector, a `0x0` matrix or an `err &:` out-parameter, so check the
  result: a missing file, an unknown JSON key and a server that refused a
  command all look like empty data.
- `int` is 32 bits. Helpers that return `int` (`json.GetInt`,
  `yaml.GetInt`, `"..".to_int()`) clamp or give 0 for anything larger, and
  `conv.Atoi` throws `OutOfRange`; use the `i64` form (`conv.ParseInt`, `json.Unmarshal` into an `i64` field)
  for IDs, sizes and timestamps.
- Std functions that return a `str` hand you a fresh string you may free;
  arguments are never modified.
- Packages that keep state in globals are not thread-safe: `regex`, the
  one-shot `http.Get`/`Post` client, `log` settings, `testing` counters,
  `debug`, `grpc.ServeConn`. Values with a `New...` constructor (`sync`,
  `atomic`, `chan`) crash when used as a zero `{}` literal.
- `b := a` on a heap value (`Vector`, `HashMap`, `bigint.Int`,
  `decimal.Dec`, `matrix.Matrix`, a struct holding one) shares the storage;
  take a real copy with `v.Copy()`, `collections.Clone(v)` or the package's
  `Clone`.

### Text & formatting

- **`str`**: `Upper Lower Title Trim TrimLeft TrimRight TrimPrefix TrimSuffix Reverse Repeat Concat Substr Split Join Fields Chars CharAt Contains Find IndexOf IndexFrom LastIndex Count StartsWith EndsWith StartsWithFold EndsWithFold StartsWithAny EndsWithAny CutPrefix(s, p, ok) CutSuffix(s, p, ok) StartsWithBytes EndsWithBytes Equals EqualFold CompareFold Compare Replace Len CharCount CharSubstr CharFind CodePoints FromCodePoints Graphemes GraphemeCount ReverseGraphemes NFC NFD NFKC NFKD Clone FromInt(i64) FromFloat(f64) ToInt ToInt64(s, ok) ToFloat IsEmpty IsDigit IsAlpha IsAlnum IsSpace IsPunct ToEnglishDigits ToPersianDigits ToArabicDigits DigitValue IsAnyDigit IsPersianDigit IsArabicDigit HasEnglishDigits HasPersianDigits HasArabicDigits`; plus a `StringBuilder` (`NewBuilder`,
  `BufAppend`, `BufAppendChar`, `BufAppendCp`, `BufAppendInt`, `BufStr`,
  `BufReset`, `BufFree`). `Len`, `Substr`, `IndexOf` count **bytes**;
  `CharCount`, `CharSubstr`, `CharFind` count code points; use those for
  Persian. `Upper`/`Lower` change **ASCII only** (`Upper("café")` is
  `CAFé`; use `unicode.ToUpper` per code point, or `EqualFold` to compare),
  and `Trim` strips only ASCII space, tab, CR and LF (a no-break space
  stays). `ToInt` returns a 32-bit `int` and clamps; for
  IDs above 2147483647 use `str.ToInt64(s, ok &)` (or `conv.ParseInt(s)`,
  which throws on bad input).
  For prefix, suffix and substring tests write `s.StartsWith(p)`, `s.EndsWith(p)`
  and `s.Includes(sub)` (no import, same on every backend), not
  `s.Substr(0, n) == p`, `s.Find(p) == 0` or a byte loop; an empty affix
  always matches. `CutPrefix`/`CutSuffix` return the rest and set an `ok`
  flag, the `*Fold` forms ignore case, `*Any` take a `Vector<str>`.
- **`fmt`**: `Sprintf(tmpl, Vector<str>)` (`{}` placeholders), `Fprintf`,
  `PadLeft PadRight Center` (count characters), and `Int Float FloatPrec Bool Hex Uint` to build the string args you pass to `Sprintf`. There are no
  verbs (`%d`, `{:.2}`): format the value first with `FloatPrec`/`PadLeft`.
  A literal `{}` cannot be written in a template. `Hex`/`Uint` take a `u64`:
  `fmt.Hex(n as u64)`.
- **`conv`**: `FormatInt FormatUint FormatHex FormatBool FormatFloat`
  (shortest round-trip) `FormatFloatShort` (6 digits, like `%g`)
  `FormatFloatPrec IsNaNF`. The parsers `ParseInt` (i64), `ParseUint` (u64), `Atoi` (int),
  `ParseFloat`, `ParseBool` and `ParseHex` all `throw` (context `conv`):
  `Syntax` for an empty string, a sign with no digits or any stray character
  (`12abc`, `1,5`, `1_000` and `12.5` in `ParseInt`, `"True"`; `ParseFloat` takes `_` between digits like a float literal, so `1_000.5` is fine but `1__0`, `_1`, `1_` throw), with
  offset/line/column of that character; `OutOfRange` (`conv.overflow`) past
  64 bits, or 32 for `Atoi`. Codes: `conv.empty`, `conv.no_digits`,
  `conv.invalid_char`, `conv.not_bool`, `conv.overflow`. Spaces around, one
  sign and Persian/Arabic digits are accepted; `ParseBool` reads
  `true 1 yes on` / `false 0 no off`. For a default use `ParseIntOr(s, fallback)`,
  `ParseUintOr`, `ParseUintBytes(data, n, fallback)` (a field inside a buffer), `AtoiOr`, `ParseFloatOr`, `ParseBoolOr`, `ParseHexOr`. The string methods
  `to_int`/`to_float` stay lenient (0).
- **`text`**: `ToUtf16(str): void*` (yours to `mem.Free`), `FromUtf16(void*): str`,
  `Utf16Len` (what JavaScript and browsers count), `Utf16UnitAt` (no bounds
  check). For Windows/UTF-16 FFI.
- **`template`**: `Render(tmpl, ctx)` (no escaping) `RenderHTML` (escapes
  `& < > " '`) `NewContext Var EscapeHTML`. Only `{{name}}`,
  `{{#if name}}...{{else}}...{{/if}}` and `{{! comment }}`: no loops,
  filters or dotted paths, and the context holds strings only. Escaping is
  not enough inside `<script>` or for a `href` (`javascript:` passes).
- **`unicode`**: one code point at a time. `Category CategoryName IsLetter IsAlphabetic IsUpper IsLower IsDigit IsNumber IsAlnum IsPunct IsSymbol IsSpace IsControl IsMark ToUpper ToLower ToTitle ToFold Script ScriptName BidiClass PairedBracket CombiningClass Compose GraphemeBreak`. Case maps
  are the simple 1:1 ones (`ß` stays `ß`).
- **`arabic`**: Persian/Arabic normalisation for search. `Normalize(s, flags)` with the flags `FoldLetters StripHarakat StripTatweel FoldDigits FoldAlef FoldTehMarbuta StripZWNJ FoldPresentation`, the presets
  `NormalizePersian SearchKey EqualLoose`, and `IsArabicScript IsHaraka IsTatweel`. `SearchKey` removes the ZWNJ (`هوش‌مند` matches `هوشمند` but
  not `هوش مند`), lowers ASCII only, and runs NFKC, which also rewrites
  `²` and `ﬁ`. Show the original text, never the key.
- **`bidi`**: the Unicode bidirectional algorithm. `ParagraphLevel(s, DirAuto|DirLTR|DirRTL) Levels VisualOrder Reorder`. It does not mirror
  brackets, shape letters or break lines; reorder one line at a time.
- **`i18n`**: `New(fallback) Set Has T Tf Interpolate Plural LoadLocale DetectLocale Free`. `Plural` knows only `.one` (exactly 1) and `.other`;
  an empty translation counts as missing; `DetectLocale` reads
  `SALAM_LOCALE`, then `LANG`, then `LC_ALL`.
- **`types`**: classify text: `IsInt IsFloat IsNumeric IsBool KindOf KindName` (`TypeKind*`). `IsInt` checks characters only (a 20-digit number
  passes, then overflows); only `true`/`false` are bools.

### Numbers

- **`math`**: consts `PI E TAU`; `Sqrt Cbrt Pow(**) Hypot Exp Log Log2 Log10 Sin Cos Tan Asin Acos Atan Atan2 Sinh Cosh Tanh Floor Ceil Round Trunc Abs Sign Min Max ClampF Lerp Radians Degrees Mod IsNaN IsInf NaN Inf`; integer:
  `MinI MaxI AbsI ClampI Gcd Lcm Factorial Pow10` and `MinI64 MaxI64 AbsI64 GcdI64`. `Round` rounds halves toward +infinity (`Round(-2.5)` is -2),
  `Mod` keeps the sign of the first argument like `fmod`, `Factorial` (i64)
  is exact only up to 20.
- **`bigint`**: arbitrary-precision signed integers, one `Int` type (sign +
  base-2^32 magnitude). Build: `Zero One FromInt FromUint Parse ParseBase ParseOr FromBytes Clone`; inspect: `Sign IsZero BitLen Bit IsOdd IsEven Cmp CmpAbs Equals Less Greater Min Max`; arithmetic: `Add Sub Mul Sqr Neg Abs AddInt SubInt MulInt Shl Shr`; division in **both** conventions - `DivMod Div Rem` truncate toward zero (matching Salam's `/` and `%`), `FloorDivMod FloorDiv FloorMod` round toward minus infinity, and `Mod` always lands in
  `[0, |m|)`; number theory `Pow Pow10 ModExp Gcd Lcm ExtGcd ModInverse Sqrt Factorial`; two's-complement bitwise `And Or Xor AndNot Not PopCount TrailingZeros`; out: `ToStr ToStrBase ToHex ToInt ToIntClamped ToFloat ToBytes ByteLen`. In-place forms (`Set SetInt AddTo SubFrom MulBy AddIntTo MulIntBy NegateIn ShlBy ShrBy`) mutate `x &: Int` and free the old value, for loops that
  should not allocate per iteration. **Every returning function hands over a
  fresh value the caller frees** (`defer x.Free()`); operands are taken by
  value and are never mutated, so `Mul(x, x)` is fine. Not constant-time - for
  a secret exponent use the blinded routine in `std/ssh/bigint.salam`.
  `b := a` shares the limbs (an in-place call on `b` then frees what `a`
  points at): `Clone` for a second number. `Div Rem Mod ModExp` by zero
  return 0 (use `DivMod`, which returns false); a negative `Pow` exponent,
  `Sqrt`/`Factorial` of a negative and a `ToStrBase` base outside 2..36
  give 0 / `""`.
- **`decimal`**: exact fixed-point decimal - **this is the money type**. A
  `Dec` is a `bigint.Int` plus a scale, so `0.1 + 0.2` is exactly `0.3` and
  nothing overflows. Build: `Zero FromInt FromScaled(1999, 2)` → 19.99 `New Parse ParseOr FromFloat` (lossy, documented); `Add Sub Mul` are **exact and
  never round** (Add/Sub take the larger scale, Mul the sum); `Div` cannot be,
  so it requires a scale _and_ a `Rounding` mode - `Div DivRound DivInt Pow MulInt AddInt SubInt Percent Sum`. Rounding: `Rounding.{Down,Up,Floor,Ceil, HalfUp,HalfDown,HalfEven}` with `Rescale Round`(HalfEven) `RoundHalfUp Truncate Trim`. Compare `Cmp Equals Less Greater Min Max Sign IsZero IsNegative Scale Unscaled` (1.0 equals 1.00). Out: `ToStr` (**always plain
  notation, never exponential**) `ToStrFixed FormatGrouped ToInt ToFloat`.
  Money splitting that cannot lose a cent: `Split(total, n)` and
  `Allocate(total, ratios)` guarantee the parts sum back to the total exactly
  (100.00 by 3 → 33.34, 33.33, 33.33); free the result with `FreeAll`.
  Pitfalls: each `Mul` adds the scales, so round after every step a
  statement shows; `ToStrFixed FormatGrouped Round Percent` round half to
  **even** (2.345 shows as 2.34, call `RoundHalfUp` first); `Div DivRound DivInt` by zero return 0; `b := a` shares digits (`Clone`).
- **`rand`**: `Seed SeedAuto Int Int32 IntN IntRange Int32Range IntWithLength FloatRange Float Bool BoolP Choice{Int,Str,Char} Shuffle{Int,Str} Bytes TextFrom Alpha Alnum Digit Text UUID Hash`. **Not for secrets** (clock
  seeded, predictable): tokens and keys come from `crypto.RandomToken`/
  `RandomBytes`. `IntN(0)` and a `Choice*` on an empty vector stop the
  program (modulo by zero); `IntRange(lo, hi)` with `lo > hi` returns
  numbers outside the range; `ChoiceChar`/`TextFrom` pick bytes, so Persian
  letters break (use `ChoiceStr` over whole letters); `Bytes` never yields
  0, so it is not key material.
- **`stats`**: `Sum Mean Median Min Max Variance PopVariance Stdev PopStdev Geomean Percentile(v, p)` over `Vector<f64>`. An empty vector gives 0, which
  looks like data; `Variance`/`Stdev` are the sample (n-1) forms.
- **`matrix`**: dense `f64` linear algebra, one row-major `Matrix` for
  matrices and vectors. Build `Zeros Ones Full Eye Diag FromArray RowVector ColVector Arange Linspace Clone`; elementwise `Add Sub MulElem DivElem Scale Neg AddScaled` (+ `...InPlace`), `AddRowVector`-style broadcasts and
  ufuncs `Abs Sqrt Exp Log Round Clip Chop`; products `MatMul TransposeMul MulTranspose MatVec Dot Outer Kron MatPow Trace`; shape `Reshape Row Col SubMatrix HStack VStack Triu Tril`; reduce `Sum Mean Min Max Var Std Median ArgMin ArgMax`; norms `Norm1 Norm2 NormInf NormFrobenius Cond2`; solve and
  factor `Det Solve Inverse LeastSquares Decompose QRDecompose Cholesky SVDecompose EigSym EigVals MatrixRank PseudoInverse NullSpace RREF`,
  `Expm Sqrtm`, iterative `SolveCG SolveJacobi PowerIteration`, statistics
  `Covariance Correlation PCAFit LinearRegression`, named `Hilbert Vandermonde Toeplitz Random`, output `ToString ToStringPrec Print ToCSV`.
  Shape errors and singular systems return a `0x0` matrix rather than
  panicking: check `is_empty()`. Compare with `AllClose`; `free` results in
  loops.

### AI and machine learning

One family of packages, all pure Salam, seeded and deterministic (a fixed
seed gives the same result on every machine at any thread count). The deep
learning half is `f32` on `std/ai/tensor`; the classical half is `f64` on
`std/matrix`. Shape errors return the empty tensor / `0x0` matrix.

- **`ai.tensor`**: n-d `f32` arrays, contiguous row-major, no views. `Tensor {data: Vector<f32>, shape: Vector<int>}` with `rank numel dim at SetAt at2 SetAt2 Reshape free`; build `Zeros(shape) Zeros1..4 Ones Full Scalar FromArray Arange Clone CopyFromto Shape1..4`. `Add Sub Mul Div` broadcast
  (equal, scalar, trailing `[N,D]+[D]`, `[N,1]`; `BroadcastShape Expand` for
  the general case), plus `AddScalar Scale Neg Exp Log Tanh Sigmoid Relu Gelu Sqrt Square PowScalar Clip` and `*InPlace`/`*Into` forms; shape `Reshape Permute SliceAxis0 Narrow Concat2 Stack2 Pad2D`; reduce `SumAll MeanAll MaxAll ArgMaxAll SumAxis MeanAxis ArgMaxAxis Softmax LogSoftmax`; products
  `MatMul MatMulInto BatchMatMul MatVec Dot Transpose2D`; conv
  `Conv2DForward MaxPool2DForward Im2Col`; random `NewRng FillUniform FillNormal RandNormal`; masks and gathers `Greater EqualMask Where MaskedFill IndexSelect Gather OneHot TopK Tril Cumsum`; `SetThreads`,
  `ToMatrix FromMatrix WriteTensor ReadTensor AllClose ShapeString`.
- **`ai.autograd`**: tape-based reverse mode. `NewTape(seed)`, leaves `Input`
  (constant) `Watch` (tape-owned grad) `Param(val, grad)` (accumulates into the
  caller's buffer), recorded ops `Add Sub Mul Div Neg Scale AddScalar Exp Log Tanh Sigmoid Relu Gelu Sqrt Square PowScalar MatMul BatchMatMul Sum Mean SumAxis MeanAxis Softmax LogSoftmax Reshape Transpose2D Permute Embedding Dropout LayerNorm RMSNorm BatchNorm GroupNorm Narrow SliceAxis0 Concat2 RoPE Silu Conv2D MaxPool2D AvgPool2D`, `Constant` (an untracked tensor on the tape),
  losses `MSELoss CrossEntropyLogits BCEWithLogits`, then `Backward(tp, loss)`, `Value Grad`,
  `tp.reset()` per step, `tp.Free()`. `GradCheck` does central differences.
- **`ai.nn`**: `ParamStore` (owns values and grads; layers hold int handles)
  with `add at ZeroGrad free`, `Bind`; layers `Linear Conv2D MaxPool2D AvgPool2D LayerNorm BatchNorm GroupNorm RMSNorm Embedding Dropout LSTM GRU MultiHeadAttention TransformerEncoderLayer` (`New*` constructors,
  `forward(tp, ps, x)`; `NewTransformerDecoderLayer` sets `attn.causal`, and
  `CausalMask(seq)` is the additive mask it adds), recurrent helper
  `LastStep`, the `Layer` interface with `Sequential` and the
  `ReluLayer GeluLayer TanhLayer` wrappers, `Flatten SinusoidalPositions`,
  init `XavierUniform XavierNormal KaimingUniform KaimingNormal`, checkpoints `SaveCheckpoint LoadCheckpoint`
  (SLMT, `.gz` aware) and the `*Buf` forms; training data `MatrixDataset.batches` → `BatchIter`
  (`next next_tensor reset`), `XTensor YLabels LoadImageFolder` (also reachable through `data`, deprecated); the loaders `throw` (`nn.crc`,
  `nn.param_count`, `nn.shape`, ...) and write nothing unless the whole file matches.
- **`ai.optim`**: `SGD` (momentum, nesterov, weight decay) `Adam` `NewAdamW`
  `RMSProp` with `step(ps)`, `ClipGradNorm ClipGradValue`, schedules `StepLR CosineLR WarmupCosine`.
- **`ai.ml`**: struct-per-estimator over `matrix`; `fit(x, y): bool`, `predict`,
  `PredictProba`, `transform`, `score`, `free`, hyperparameters as fields
  (`ml.KMeans { k = 3, seed = 7 }`). Preprocessing `StandardScaler MinMaxScaler LabelEncoder OneHotEncoder SimpleImputer PolynomialFeatures`;
  models `LinearReg Ridge Lasso NewElasticNet LogisticRegression KNNClassifier KNNRegressor GaussianNB MultinomialNB DecisionTree RandomForest AdaBoost GradientBoosting HistGradientBoosting LinearSVM SVC LDA QDA KMeans MiniBatchKMeans DBSCAN Agglomerative GaussianMixture PCA TruncatedSVD TSNE` (+ `KDTree`, `workers` on KNN/KMeans); metrics
  `Accuracy ConfusionMatrix Precision Recall F1 RocAuc RocCurve LogLoss MSE MAE RMSE R2Score SilhouetteScore ...`; selection `TrainTestSplit KFold StratifiedKFold CrossValScore GridSearch`; seeded toy data `MakeBlobs MakeMoons MakeCircles MakeRegression MakeClassification` (also forwarded by `data`, deprecated). Labels are a one-column matrix of
  0, 1, 2...; `fit` returns false on bad shapes; fit scalers on the training
  rows only.
- **`data`**: `LoadCsv LoadCsvFile` → `Table` (`kinds ToMatrix SplitXy cat_levels`), `LoadIdx LoadMnist ParseIdx`. `LoadCsv LoadCsvFile LoadIdx LoadMnist ParseIdx` are `throw`.
- **`npy`**: `ReadNpy ReadNpyFile WriteNpy WriteNpyFile ToMatrix FromMatrix NpzList NpzRead NpzWrite`;
  every reader and `ToMatrix` `throw` (`npy.bad_magic`, `npy.dtype`, `npy.truncated`, `npy.missing_key`).
- **`ai.onnx`**: `LoadOnnx ParseOnnx Run` for MLP, CNN and transformer-style
  graphs (`Conv Gemm MatMul` activations, pooling, the norms, shape ops,
  reductions, `Gather Slice Where Cast` and more, about 65 ops); anything
  else fails with the op named in `model.error`.
- **`ai.gguf`**: `LoadGguf ParseGguf` (metadata, tensor directory),
  `LoadTensorF32` dequantizing `F32 F16 Q8_0 Q4_0 Q4_1`; all three `throw`
  (`ParseGguf` owns the buffer only on success). `tensor.ReadTensor` throws too.
- **`ai.llm`**: decoder-only models (Llama layout: RMSNorm, RoPE, GQA,
  SwiGLU). `Config Model RandomModel NewKVCache(cfg) Forward(m, cache, tokens)` (positions continue from `cache.len`), `LogitsRow Greedy`,
  `Sampler` (`temperature top_k top_p repeat_penalty`) with `GenerateIds Generate`, `NewTokenizer` (`TOK_SPM`, `TOK_BPE`; `encode decode`), and
  `LoadGgufModel ModelFromGguf TokenizerFromGguf`.
- Pitfalls across the family: a shape mismatch silently yields an empty
  tensor (check `is_empty()`); the `*InPlace`/`*Into` forms do not
  broadcast; `tp.reset()` frees every value and gradient the tape made, so
  `tensor.Clone` what you keep; gradients accumulate (`ZeroGrad` every
  step; `step` does not clear them); set `tape.training = false` to
  evaluate; a checkpoint saves the `ParamStore` only (no BatchNorm running
  stats, no optimiser state); `Adam` defaults to lr 0.001, `SGD` 0.01.
  `gguf`/`llm` read files under 2 GB with `F32 F16 Q8_0 Q4_0 Q4_1` weights
  only (no K-quants such as `Q4_K_M`, no BF16), expand every weight to f32
  (Qwen2.5 0.5B needs about 3 GB), support Llama-layout models (Llama,
  Qwen2, Mistral; not Phi), and `encode` does not recognise special tokens
  like `<|im_start|>` (insert their IDs). `onnx` runs about 65 ops, all in
  f32, with no grouped/dilated `Conv` and no external-data models.

### I/O, OS, filesystem

- **`io`**: `ReadFile WriteFile AppendFile Lines WriteLines Input Read Write ReadAll Readline Seek Close Copy EPrint EPrintln Flush`. A missing file is
  not an error: `ReadFile` gives `""` and `Lines` one empty line (check
  `os.Exists`). Lines split on `\n` only (a Windows `\r` stays), `Readline`
  returns `""` for a empty line and at EOF alike, and everything is `str`,
  so text only. `print`/`println` to a pipe or file are buffered:
  `io.Flush()` pushes the buffer out; `printerrln`, a panic and `os.Exit`
  write out what is still in it first (`printerrln` is unbuffered).
- **`os`**: `Args Env Cwd Chdir Exit Abort Pid Run RunCapture Output Exists IsDir FileSize Stat ReadFile WriteFile AppendFile Copy CopyTree Move Remove RemoveAll Mkdir MkdirAll Rmdir ListDir ListDirs Walk TempDir Open`.
  `Run`/`RunCapture`/`Output` hand the whole string to `/bin/sh` (never
  splice user input in); `RunCapture` captures stdout only (add `2>&1`).
  **`RemoveAll` and `Walk` follow symlinks to directories**, so `RemoveAll`
  deletes the link target's contents and `Walk` never ends on a loop.
  `Move` is a rename and fails (-1) across file systems. `Exit` skips
  `defer` (E109 inside `main`; use `ret`). `Args()[0]` is the program.
- **`os.process`**: `Start(path, args) StartCaptured Wait Kill Terminate ReadStdout ReadStderr Cleanup ExitCode Pid IsRunning`. `IsRunning` is a
  flag, not a live check; `Kill` only signals, so `Wait` after it (zombie);
  `Wait` has no timeout; `Cleanup` a captured run (two temp files).
  For live pipes use `Command` (`NewCommand Arg Env Unset Piped`, fields
  `cwd stdin_mode stdout_mode stderr_mode clear_env new_group`, modes
  `Inherit Pipe Null Merge`) and `Launch(cmd): Child`; `Child` has `Write
WriteBytes CloseStdin ReadAvailable ReadLine Read ReadUntil ReadFor
ReadBytes ReadErr* Wait(ms) Poll Signal Kill Terminate SignalGroup
KillGroup Close`. Reads take a time in ms (0 only looks, negative waits
  for ever) and return a `Chunk` (`data len eof timed_out`, `Free` it);
  `Wait(ms)` returns a `Status` (`exited code signaled signal timed_out`,
  `Success ReturnCode`). `RunTimeout(program, args, text, ms)` and
  `RunCommand` capture stdout and stderr without deadlock and kill on
  timeout (`RunResult`, `Free` it). `max_output` on the `Command` keeps at most
  that many bytes of each stream and sets `truncated`. **`os.pty`** `Open(cmd, rows, cols):
process.Child` runs a program on a pseudo terminal (POSIX only; type
  `\r` for Enter), `Resize GetSize Supported`.
  **`os.signal`** (POSIX signals; Windows has safe stubs): block, then
  wait. `NewSet AddSignal DelSignal IsSignal FillSet Block Unblock SetMask
CurrentMask` (sets are `void*`, `mem.Free` them), `WaitSignal(set)`
  returns the number, `Wait`/`WaitTimeout(set, out, ms)` return
  `WaitArrived WaitTimedOut WaitInvalid WaitFailed WaitBusy`, `Raise`,
  `Install(sig, handler)`/`Restore(sig, snapshot)`, and `SigInt SigTerm
SigHup SigUsr1 SigWinch` etc. (USR1/USR2/CHLD/CONT/STOP/TSTP differ by OS).
  Block in `main` **before** spawning threads, which inherit the mask; one
  waiter per process; `WaitTimeout` needs an `Install` first. SIGWINCH:
  `InstallWinchHandler NewWinchSet WaitWinch WakeWinch WinchSupported`.
  **`os.shell`** `Run Exec System` (code, stdout and stderr together),
  **`os.temp`** `File Directory Remove RemoveDir` (`Directory` returns `""`
  on failure; `File` always returns a path), **`os.user`** `Username HomeDir ConfigDir CacheDir` (env based; never for permissions), **`os.platform`**
  `IsLinux IsWindows IsMac IsWasm OS Arch IsX64 IsArm64`, **`os.error`**
  `Last LastCode LastMessage HasError Clear` (the last file/process error).
- **`fs`** (one `import fs` is enough for files): `Open Close ReadText ReadAll ReadBytes ReadAllBytes ReadLines WriteText WriteBytes WriteAllBytes Append AtomicWrite Size ModTime AccessedTime CreatedTime Chmod Permissions Stat Copy Move Rename Delete Exists Extension MimeType Md5Hex Sha1Hex Sha256Hex Sha512Hex` (`CreatedTime` is 0 on most Linux file systems). `import fs.file` still works but is deprecated: it forwards every function to `fs`. **Binary data**: the `str` reads and writes
  (`ReadText ReadAll ReadBytes WriteText WriteBytes Append`) stop at the
  first NUL; use `ReadAllBytes(path): Vector<u8>` (free it; empty when
  missing) and `WriteAllBytes(path, v)`. The `*Hex` digests hash the real
  bytes and return `""` for an unreadable file. `Exists` is true for directories too; `AtomicWrite`
  resets permissions to the default.
- **`fs.dir`**: `Mkdir MkdirAll Remove RemoveAll List ListDirs ListFiles Walk Copy Move Exists IsDir Size`. `Exists` is true only for a directory;
  `Copy`/`Move` merge into an existing target; `RemoveAll Walk Size Copy`
  follow symlinks.
- **`fs.path`** (`Join Split Clean Normalize IsAbs Abs Rel Parent Dirname Filename Basename Ext Stem IsSafe Validate`) and **`filepath`** (the same
  work, never touching the disk: `Join Dir Base Ext Stem Clean Normalize IsAbs Abs Rel IsSafe Validate Separator`). `Join` does not clean
  (`Join("a/b", "../c")` is `a/b/../c`) and an absolute second part is
  appended, not substituted; `Ext` is only the last extension; check user
  paths with `IsSafe` before using them.
  Globbing: `filepath.Match(pattern, name)` (`* ? [a-c] [!a-c] \`, and `**` crosses `/`), `HasMeta`, `fs.dir.Glob(pattern)` and
  `fs.dir.WalkMatch(root, pattern)` (sorted, free the vector).
- **`text.diff`** `Lines Unified UnifiedText Opcodes GroupedOpcodes Ratio RatioText` (output equals `difflib.unified_diff`; equal inputs give
  nothing, not even a header), **`encoding.html`** `Unescape Escape EscapeText` (same answers as Python's `html.unescape`),
  **`encoding.binary`** `View` getters and setters at an offset (`GetU32LE(v, off)`, `PutU16BE`, `CStringAt`, `FixedStringAt`; out of range
  reads 0), **`os.mmap`** `Alloc Protect Free PageSize` (`PROT_READ|PROT_WRITE|PROT_EXEC`; map writable, then `Protect` to execute) and
  **`os.dl`** `Open OpenSelf Sym Close Error Call(fn, args: size[])` (up to 8 integer or pointer arguments, no floats or varargs; POSIX only).
- **`env`**: `Get GetOr Has GetInt GetFloat GetBool Set Unset Mask GetMasked Profile IsProduction IsDevelopment Load Overload LoadDotEnv LoadProfile Expand`. `GetInt` turns `abc` into 0 and `12px` into 12; `GetBool` accepts
  only lower-case `true 1 yes on`; `Load` never overrides a set variable
  (`Overload`/`LoadDotEnv` do).
- **`flag`**: `New(name, desc) AddStr AddInt AddBool AddFloat Parse(fs, args) GetStr GetInt GetBool GetFloat WasSet HelpWanted Positional Usage Error Free`. `Parse` takes the arguments without the program name; a value
  flag takes the next argument whatever it is (`--name --verbose`); a
  negative positional needs `--` first.
- **`cli`** (subcommands): `New Register Dispatch RemainingArgs Usage RequireFlags Confirm Prompt PromptOr`, `CmdHelp CmdVersion CmdUnknown`.
  `Dispatch` wants `RemainingArgs(os.Args())`; it owns `help -h --help version -v --version`.
- **`config`**: INI/env/YAML settings with dotted keys: `LoadINI LoadEnv LoadYAML Parse* Get GetOr GetInt GetFloat GetBool Has Set Remove Keys Section Merge Format* Free`. Nothing reports an error (a missing file is an
  empty config); in INI/env a `#` after a space starts a comment, so quote
  passwords.
- **`log`**: `Debug Info Warn Error Fatal` + `*f` and `*KV` variants, `KV Field FieldInt FieldBool`, `SetLevel SetPrefix SetFormat(FormatText| FormatJSON) ShowTime ToFile ToStdout ToStderr SetRotation CloseFile StartAsync StopAsync Flush IsAsync`. A
  file log is buffered (call `CloseFile` on every exit path); settings are
  unlocked globals (set them at startup); text format does not escape line
  breaks (use JSON for user input). Sink writes are serialized, so threads
  can log at once; `StartAsync(n)` additionally sends lines through a channel
  of capacity `n` to one writer thread (a full queue waits), and `Flush` /
  `StopAsync` wait for what was emitted.
- **`debug`** `Assert Enter Exit Stack Trace StartTimer StopTimer MemStats`
  (`Assert` runs in release builds too), **`runtime`** `OS Arch CpuCount TotalMemory AvailableMemory UsedMemory MarkStart UptimeMs BuildFlags`
  (machine-wide figures, -1 when unknown, each call on Windows starts
  PowerShell), **`error`** structured errors: `New Newf Wrap WrapKind WithMeta Kind Is Message RootMessage Format Ok IsNil Free`, `Kind*`
  constants, `IsNotFound IsTimeout IsRetryable ...`, `NewRetryPolicy DelayForAttempt ShouldRetry` (you do the sleeping; `Wrap` of a nil error
  makes a real one, so check `Ok` first). **`core`**: `Panic(msg)` (abort,
  exit 134, `defer` does not run).

### Terminal & TUI

- **`term`**: everything ANSI. **Never hand-roll `\x1b[` sequences** - this
  package is the one place they belong.
  - Terminal: `IsTTY IsTerminal Size Cols Rows Write WriteErr Emit Flush Bell SetTitle EnableAnsi`. Raw mode: `MakeRaw` / `MakeCbreak` (Ctrl-C
    still works) / `Restore`; **always `defer term.Restore(st)` on the next
    line**, or the user's shell stays raw.
  - Colour: `Red Green Yellow Blue Magenta Cyan White Gray Bright* On* Bold Dim Italic Underline Inverse Strike Style Paint Color256 RGB OnRGB`, raw
    `Sgr Seq{Fg,Bg}256 Seq{Fg,Bg}RGB`. All honour
    `SetColorMode(ColorAuto|ColorAlways|ColorNever)`; ColorAuto obeys
    `NO_COLOR`/`CLICOLOR_FORCE`/`TERM=dumb`/isatty, so one code path serves a
    terminal and a pipe. Probes `SupportsColor Supports256Color SupportsTrueColor`.
  - Escape-aware `Strip Width Truncate PadRight PadLeft Center`: use these,
    not `len`/`fmt.PadRight`, on coloured text. `Width` counts one column per
    code point (CJK and the ZWNJ are miscounted).
  - Cursor/screen, each a pure `Seq*` builder plus a write-now twin: `MoveTo Up Down Left Right Column Home Save/RestoreCursor Hide/ShowCursor ClearScreen ClearLine ClearBelow Scroll{Up,Down} SetScrollRegion Enter/ExitAltScreen Enable/DisableMouse`; build a frame with `Seq*` and
    write once.
  - Input: `Decode DecodeMouse` (pure, testable without a tty), `ReadKey GetKey ReadByte KeyReady ReadPassword`, `Key`/`MouseEvent`, `Key*` codes.
  - Progress: `NewBar BarSet BarAdd BarDraw BarFinish`, `NewSpinner SpinnerTick SpinnerStop SpinnerFree`, `FormatBytes FormatDuration`; off a
    terminal they write one plain final line.
- **`tui`**: retained-mode full-screen terminal UI on top of `term`.
  `NewTerminalScreen(root)` then `start()` and **`defer screen.Close()` on
  the next line** (restores the terminal); loop `until screen.next_event(ev):
screen.dispatch(ev) ... screen.present() end`, or `run()`. A widget is a
  struct with `pub use tui.BaseWidget` overriding `render(buf, bounds)` /
  `HandleEvent(ev): bool` / `focusable()`; add with `screen.Add(parent, w)`
  (`RootId`), get back with `screen.widget(id)`. Widgets: `NewText NewInput
NewButton NewCheckbox NewList NewProgress NewSeparator NewTable
NewTableView NewModal`, `Panel {}`; layout `NewRow NewColumn NewGrid
NewStack` with `add` and `set_width(i, LayoutSize {...})`. Draw with
  `buf.put_str(x, y, text, tui.Style { fg = tui.Cyan, bold = true })`,
  `fill`, `DrawBorder`. Focus: `focus focus_next push_focus pop_focus`,
  keys via `set_keymap(NewDefaultKeymap())`. Headless (tests, previews):
  `NewScreen(root, w, h)`, `post`/`dispatch`, `draw()`,
  `buffer.row_text(y)`; never `start()` without a terminal. Resizes come
  from SIGWINCH (`os.signal`), polled on Windows.

```salam
import term
func main:
    mut st := term.MakeCbreak(term.StdinFd)
    defer _ok := term.Restore(st)
    term.Emit(term.SeqHideCursor() + term.SeqClearScreen() + term.SeqMoveTo(1, 1))
    println term.Bold(term.Green("ready")), term.Dim("(q to quit)")
    until true:
        k := term.ReadKey()
        if k.code == term.KeyChar and k.ch == "q": break end
        if k.code == term.KeyUp: println "up" end
    end
    term.ShowCursor()
end
```

### Collections (heap-allocated: call `.Free()`, idiom `defer x.Free()`)

- **`Vector<T>`** (built-in; also `import collections`): `push pop get(i) ref(i) set(i,x) len is_empty first last insert remove_at reserve clear iter copy free`; index via `v[i]` (read) / `v[i] = x` (write); free functions
  `contains index_of last_index_of count_of slice clone reverse swap extend`.
- **`HashMap<K,V>`**: `put(k,v) get(k) GetOr(k, def) has(k) remove(k) size is_empty iter copy free`; iterate with `each k, v in m:`. `get` of a
  missing key returns the zero value (a **null** `str` that crashes when
  used), so test `has` or use `GetOr`. Iteration is in hash order, which
  changes as the map grows; sort the keys when order shows. `get` returns a
  copy of a struct value: change it and `put` it back.
- **`Set<T>`** (`add has remove size`), **`Stack<T>`** (`push pop peek size is_empty`), **`Queue<T>`** (`enqueue dequeue peek size`),
  **`Deque<T>`** (`PushFront PushBack PopFront PopBack FrontVal BackVal`),
  **`PriorityQueue<T>`** (`push pop peek`, a **min**-heap on `<`),
  **`LinkedList<T>`**, **`Counter<K>`** (`add add_n count distinct`),
  **`OrderedMap`** (str to str in insertion order: `set get GetOr has remove key_at val_at len`), **`Pair`**, **`CircularList`**,
  **`Slab<T>`** (`Add` gives a `SlabId`, `Has Get GetOr Set Remove Size Ids`; for trees, graphs and caches: store handles, not pointers).
- Pitfalls: `b := a` shares the elements (`b.Set(0, x)` changes `a`, a push on
  one can move the other's memory); copy with `v.Copy()`. `pop peek dequeue first last` and an index past the end stop the program on an empty
  structure (a `--release` build reads garbage instead).
- **`sort`**: `Sort SortDesc SortBy StableSortBy Sorted SortedBy IsSorted SortIndex BinarySearch LowerBound UpperBound Min Max Reverse Swap` + named
  algorithms (`QuickSort MergeSort HeapSort IntroSort …`). Comparators:
  `func (T, T) bool` (less). **`Sort`, `SortDesc`, `SortBy` and `SortIndex`
  are not stable** (use `StableSortBy`), and `SortBy` goes quadratic on
  many equal keys. `BinarySearch`/`LowerBound` on an unsorted vector answer
  wrongly without error; `Min`/`Max` of an empty vector stop the program.
  Strings sort by code point, which is wrong for Persian (`پ چ ژ ک گ` after
  `و`).
- **`core`'s `Option<T>`**: `Some None IsSome IsNone Unwrap UnwrapOr Expect`, fields
  `.present .value` (and the methods under `T?` above). Never read `.value`
  unchecked: on an empty `Option<str>` it is a null pointer and printing it
  segfaults. No `match` and no `?` on an Option.
- **`dependency`**: dependency injection, google/wire style. Providers are keyed by a
  name you choose (no runtime type identity): `New()`,
  `Provide(c, "Service", "Repo", Service {}, (cx: dependency.Container): ... end)` (the
  second string lists the needs, the value only fixes the type), `Value`,
  `Bind(c, "Store", "MemStore")`, `OnClose(c, name, T {}, (v: T): ... end)`,
  `Build(c)` (returns "" or a missing/duplicate/cycle message), `Get(c, name, out)`
  (lazy singleton), `Built Count Error`, `Close` (cleanups in reverse build order).
- **Error returns**: there is no stdlib `Result`. Prefer `throw`/`try`/`catch`
  (see the throw section above); for an explicit `Ok`/`Err` value, declare
  your own `enum Result<T, E>: Ok(value: T), Err(error: E) end` - postfix `?`
  works on any such enum (error types must match). For "one of several
  shapes" that are not an error/success pair, prefer an `or` type instead
  of a hand-rolled enum.

### Data formats

- **`json`** (`import encoding.json`):
  `Valid Get GetInt GetFloat Has Keys Minify Indent Escape`
  `Object(members) Array(items)`
  `Member/MemberInt/MemberBool/MemberFloat/MemberRaw Str`. Typed codecs the
  compiler derives per type:
  `Marshal(v) MarshalIndent Unmarshal(text, out) UnmarshalLenient` (both `throw`),
  with `@json "wire"` to rename a field, `@json "-"` to drop it, and
  `@json "" "omitempty"/"optional"/"string"` for the rest. A Persian file
  spells the marker `@جیسون` and an English file `@json`; the other spelling is
  an error that names the right one. An enum with data
  is written with its member as the key, `{"Circle":{"r":1.5}}`, and a member
  without data as a bare string, `"Empty"`.
  `Schema(v)` derives the type's **JSON Schema** (2020-12, `$defs`/`$ref`)
  from the same declaration and markers (the argument's value is unused); a
  `@doc "..."` marker on a struct, enum or field becomes its `description`
  (one `@doc` per definition); `SchemaEnvelope`/`SchemaMerge` give the parts.
  Also `GetPath(text, "a.b.0.c")`, `Items Unquote`, and the dynamic tree
  `Decode(text): value.Value throw` / `Encode(v, opts)` / `EncodeDefault`.
  Pitfalls: **`GetInt` returns a 32-bit `int` and clamps** (3000000000 reads
  as 2147483647): read IDs and timestamps by `Unmarshal` into an `i64`.
  `Get GetInt Has` see only the top level (`GetPath` for nested). `Unmarshal`
  fails on a missing field, an unknown key or a wrong type;
  `UnmarshalLenient` keeps defaults and skips unknown keys. Every decoder in
  the encoding family throws a core `Error` on bad input: `kind` is
  `Syntax`, `UnexpectedEnd`, `TypeMismatch`, `MissingKey`, `OutOfRange` or
  `Unsupported`, `offset` is the byte position and `line`/`column` are filled
  in (`e.to_str()` gives `json: expected ':' (line 2, column 7)`); trailing
  text after the value is code `json.trailing_data`. `JSONDecoder.Decode()`
  throws too. TOML and XML errors also carry a `code` (`toml.duplicate_key`,
  `xml.unclosed_tag`, `xml.mismatched_tag`, `xpath.unknown_function`, ...).
- **`xml`** (`import encoding.xml`): two models in one package.
  - **Simple tree** `XMLNode` (`tag attrs children text`): `Decode Valid Encode EncodeIndent Child Children Attr HasAttr SetAttr AppendChild NewXMLNode ToValue FromValue EscapeText EscapeAttr` (`Decode` throws; it reads through the strict parser, namespaces off), plus the
    tokenizer `NewXMLTokenizer`/`NextToken` (checks nothing; run
    `WellFormed` first). Ignores namespaces and mixed-content order: fine
    for a config file.
  - **Full `Document`** (an arena of `int` node handles, strict parsing with
    line/column errors, namespaces, bounded entity expansion): `Parse(text) ParseWith(text, opts)` (both `throw`), `WellFormed(text): bool`, `ParseOptions`
    (`preserve_whitespace keep_comments namespaces expand_entities max_depth`; whitespace-only text is dropped by default). Read `Root Kind Name LocalName NamespaceURI Parent ChildCount ChildAt Elements ElementsNamed FirstElementNamed Descendants NextSibling AttributeValue AttributeValueNS Text Line Column`; edit `NewDocument CreateElement CreateText Append InsertBefore RemoveChild SetAttribute SetText`; write
    `Write WriteIndent WriteNode Canonical`. `Free(d)`, `FreeList(list)`.
  - **XPath 1.0**: `Select(d, context, expr): NodeList` (context `-1` =
    document) `SelectFirst SelectString SelectNumber SelectBoolean Evaluate`,
    all `throw` on a bad expression (context `xpath`, column inside it);
    all axes and the core function library, no variables, no namespace axis.
    Name tests match the name as written, prefix included: use
    `local-name()`/`namespace-uri()` when the prefix may vary. Attributes
    come back as negative handles (`IsAttributeRef ReferencedAttribute`).
  - **DTD validation**: `ParseDTD Validate ValidateInternalSubset CheckNamespaces ApplyDefaults` returning a `Report` (`ok`, `items` of
    `Violation`, `ReportText`, `FreeReport FreeDTD`).
- **`yaml`** (`import encoding.yaml`): `Valid Get GetInt GetFloat GetBool Has Keys Len TypeOf Parse Decode ToJSON Encode Dump DumpWith SplitDocuments`
  plus the `Object Array Member*` builders; `Decode` throws on bad input. No anchors or aliases (`&a`,
  `*a`, `<<:`; an anchored map silently drops the rest of the document);
  `yes`/`no`/`on`/`off` are strings; `GetInt` is 32-bit and wraps; every path
  call reparses, so `Decode` once for many reads.
- **`csv`** (`import encoding.csv`): `ReadLine(str): Vector<str> throw`,
  `WriteLine(Vector<str>): str`, `ReadAll ToValue` (`throw`) `WriteAll FreeTable FromValue`, and the
  `ReadLineWith ReadAllWith WriteLineWith WriteAllWith ToValueWith FromValueWith` forms taking
  `CSVOptions { header separator keep_blank }` (`separator = ";"` or `"\t"`). RFC 4180: quoted
  fields may hold line breaks. Broken input throw `Syntax` with line/column and a code:
  `csv.unterminated_quote`, `csv.text_after_quote` (`"Pen" ,blue`), `csv.bare_quote` (`5'11"`),
  `csv.multiple_rows` (`ReadLine` got two rows), `csv.duplicate_header` (`ToValue`). Empty lines
  are skipped unless `keep_blank`; spaces are kept; writers never fail.
- **`toml`** (`import encoding.toml`): `Decode(text): value.Value throw`,
  `Valid`, `Encode(v): str throw`. `Decode` is strict: duplicate keys and
  tables, bare words (`mode = fast`), bad escapes and numbers and text after a
  value all throw with the line and column. Triple quoted strings throw
  `Unsupported` and dates stay strings; `Encode` throws `Unsupported` for a
  non-object top level or a null in an array, and loses comments.
- **`value`** (`import encoding.value`): the dynamic `Value` every format
  shares: `ValueNull ValueBool ValueInt ValueFloat ValueString NewValueArray NewValueObject Is* As* ArrayLen ArrayGet ArraySet ArrayPush ObjectGet ObjectGetOk ObjectSet ObjectHas ObjectDelete ObjectKeys ValueClone ValueFree Equal`. `As*` never checks the kind (`AsInt` of a string is 0);
  the checked methods `v.field(k) v.at(i) v.int() v.float() v.str() v.bool()`
  throw instead (`MissingKey`, `OutOfRange`, `TypeMismatch` naming both
  kinds), so `try v.field("db").field("port").int()` reads a nested value;
  `ObjectGet` of a missing key is null (chains are safe) but `ArrayGet` past
  the end stops the program; a copy shares its map/elements (`ValueClone`);
  keys come back in hash order; `Equal(1, 1.0)` is false.
- **`serde`** `Detect DetectFormat Transcode TranscodeStrict` (detection is a
  guess and almost any text is YAML: pass the format when you know it),
  `TranscodeStrict` throws, **`msgpack`**
  `Marshal Unmarshal UnmarshalBytes` (the two readers throw; no bin/ext types, string map keys
  only, trailing bytes ignored), **`binary`** `WriteU32BE ReadI64LE ...`
  (every `Read*` `throw` `UnexpectedEnd`, code `binary.unexpected_end`, with the
  offset, and leaves the reader in place; `ReadU32*` comes back in a
  signed `int`, so widen with `(v as i64) & 4294967295`; writers truncate
  silently), **`protobuf`** (`.proto` parser, wire helpers `WriteVarint ReadVarint WriteTag ReadTag SkipField ZigZag*` and Salam code generation;
  the readers, `ParseFile Tokenize GenerateSingle GenerateWithServices ServiceSummary` throw, `ReadTag(r, num, wire)` fills
  its out-params; generated `Unmarshal<Msg>(data, n)` throws and rejects packed repeated fields).
- **`parquet`** (`import encoding.parquet`): Apache Parquet. `Open(path)`/`FromBytes(p, n): Reader`
  with `Rows Groups GroupRows Len At Find Meta Read(name) ReadGroup(g, name) Stats(g, name) ToJson(first, count)`;
  `Spans(name, low, high)` lists the rows that may hold a value in a range (text, inclusive, empty for no
  limit) and `ReadRows(first, count, name)` reads just those. `Read` gives a `Column` (`IsNull Bool Int Long Double Text Data Size`, `Rows Start End` for lists).
  `Create(path)`/`NewWriter(): Writer`: `Column(name, Type)`, `Optional`, or `Define(Field { ... })` for
  lists and decimals, return a column number for `Add AddNull AddBytes OpenList CloseList`; `Finish`
  throws the first mistake. `Struct List Map(name, nullable, parent)` nest: pass their number as the
  last argument (`parent`) of an inner definition (a map takes its key, then its value).
  `AddJson(text)` adds an object as one row or an array as many. Inner columns read through
  dotted names (`author.name`) or `ToJson`. `SetKey(Key { data, size, prefix })` before the first row
  encrypts the file (16 or 32 byte key); give the same `Key` to `Open`/`FromBytes`. `SetBloom(column)` helps later lookups of single values. Free every `Reader`, `Writer` and `Column`.
- **`url`** (`import encoding.url`): `Parse(s): URL HostPort Hostname Query SetParam RemoveParam KeepParams Join Domain Subdomain PublicSuffix IsIP`.
  `Parse` throws on text that is not a URL (empty, space, bad scheme,
  missing host, bad port or host character, unclosed `[` IPv6, a `%` not
  followed by two hex digits); relative references (`../a`, `?q=1`) still
  parse, with no scheme or host. `Join`, `Query`, `DecodedPath`,
  `DecodedUserinfo`, `ParamNames`, `SetParam`, `RemoveParam`, `KeepParams`
  throw too. Nothing is lower-cased, and editing one parameter re-encodes
  the whole query. **`query`** (`import encoding.query`): `Get GetAll Has`
  on the text (never fail: a bad `%` escape is kept as written), or
  `Decode`/`DecodeWith` (throw on a bad escape) to a `QueryMap` with
  `Set Add Remove Retain Encode`; missing and empty look the same to `Get`. **`envfile`** (`import encoding.envfile`): `Parse ParseStrict ParseRaw Get GetOr Set Format Expand RefNames`; `Parse` drops bad lines silently (use `ParseStrict`, which throws with the line and column),
  and `${NAME}` only sees lines above it.
- **`slug`** (`import encoding.slug`): `Make(text)` and `MakeWith(text, opts)` turn a title in any language into a URL slug (Persian, Arabic, Cyrillic, Greek, Latin accents, Hebrew, Hindi, Thai, kana and Hangul are transliterated by tables; emoji dropped; `&` `%` `@` spelled as words). `Transliterate(text, lang)`, `DetectScript`, `Unique(slug, exists)` and `Numbered`, `IsSlug` and `IsSlugWith`. `Options` has `separator lowercase max_length lang keep_unicode keep_han trim collapse allow symbols identifier fallback` plus `AddStopWords` and `AddReplacement` (free with `FreeOptions`); presets `DefaultOptions URL Filename Snake Identifier Unicode`. Pure and thread-safe; every returned `str` is the caller's. `max_length` cuts between words; Persian short vowels are not guessed.
- **`encoding`**: `Base64Encode Base64EncodeBytes Base64Decode Base64DecodeBytes HexEncode HexDecode URLEncode URLDecode`. The four decoders
  throw: `Base64Decode(s): str` reads both alphabets (`+/` and `-_`),
  optional padding and whitespace, and throw `Syntax` (bad character, data
  after `=`, too much `=`) or `UnexpectedEnd` (one char into a group,
  missing `=`); `Base64DecodeBytes(s, out, cap): int` also throws
  `OutOfRange` when `cap` is too small; `HexDecode` throws on an odd length
  or a non-hex character; `URLDecode` on a `%` not followed by two hex
  digits. `Base64Decode`/`HexDecode` return a `str`, so binary is cut at
  the first zero byte (use `Base64DecodeBytes`). `http.UrlDecode` stays
  lenient.
- **`compress`**: `ByteBuf` (`NewByteBuf BufPush BufGet BufLen BufFree BufFromStr BufToBase64`), `Compress/Decompress(method)` over `Method*`,
  `DecompressMax(method, p, n, max, ok)` and the per-method `RLE/Huffman/LZ77/LZW/Deflate/BWTDecompressMax` (damaged or oversized input gives `ok` false and an empty buffer), `DeflateCompress GzipCompress GzipDecompress Bzip2Compress Bzip2CompressLevel Bzip2Decompress Bzip2DecompressMax CRC32 Adler32`. Gzip decoding
  verifies the CRC-32 and length and bzip2 decoding every block and stream CRC (`ok` is false on mismatch; `*Max` caps the output size); the method is not stored in the output; free every buffer.
  `XzDecompress(p, n, ok)` and `LzmaDecompress` read `.xz` (LZMA2, BCJ and delta filters, CRC-32/CRC-64/SHA-256 verified) and `.lzma`; `...Max` variants cap the output, dictionaries over 1 GiB are refused. `XzCompress(p, n)`, `XzCompressLevel(p, n, level 0-9)`, `XzCompressCheck(p, n, level, XzCheckNone|XzCheckCrc32|XzCheckCrc64|XzCheckSha256)`, `LzmaCompress` and `LzmaCompressLevel` (plus `...Buf` and `...Str`) write `.xz` (one LZMA2 block, default CRC-64) and `.lzma`; the result is a `ByteBuf` that `xz`/`unxz`/7-Zip read.
  `ZstdCompress(p, n)`, `ZstdCompressLevel(p, n, level)` (0 stores, 1 to 22) and `ZstdDecompress(p, n, ok)` read and write `.zst` frames (every block type, repeated offsets, XXH64 checksum verified, skippable and multiple frames); `ZstdDecompressEx(p, n, max, dict, dn, status)` also takes a dictionary and reports a `ZstdErr...` code, `ZstdDecompressMax` caps the output. The writer is simple (greedy/lazy search, predefined tables, no dictionaries), valid for every reader but a quarter to a half larger than `zstd`. `XXH64` is the hash.
- **`archive`**: one front door for every format: `Open(p, n, password)` / `OpenFile(path, password)` sniff ZIP, tar, tar.gz/bz2/xz/zst, gz, bz2, xz, zst, rar, 7z and give an `Archive`; then `List`, `Read(arc, name)`, `Extract`, `ExtractAll(arc, dir)`, `Close`, with one `Entry` model and one `ARCHIVE_*` status (`ArchiveStatusText`). `ExtractAll` checks `Limits` (`OpenWith`, `DefaultLimits`: entries, entry size, total, bomb ratio), zip-slip, absolute paths, link escapes and device entries before it writes anything. `Create(path, files)` / `CreateBuf(Format*, files, status)` pick ZIP, tar, tar.gz, tar.bz2, tar.zst, rar or 7z (stored), gz, bz2 or zst from the name (`DetectName`) with `FileInput`s. Per-format functions: `ZipCreate ZipCreateFile ZipList ZipExtractAll ZipExtractByName ZipExtractVerified ZipVerify ZipCreate64 TarCreate TarList TarExtractAll TarGzCreate TarGzList TarGzExtractAll MakeTarSymlink RarCreate RarCreateFile RarList RarExtract RarExtractByName RarExtractAll RarStatusText GzipCompressFile ZstdCompressFile ZstdDecompressFile TarZstdCreate TarZstdList TarZstdExtractAll XzCompressFile XzDecompressFile LzmaCompressFile LzmaDecompressFile Bzip2CompressFile Bzip2DecompressFile ReadBinaryFile WriteBinaryFile`. Zip64 is read and
  written but sizes are `int` (under 2 GB; bigger entries report `ZIP_TOO_BIG`),
  ZIP methods 0, 8, 12 (bzip2), 14 (LZMA) and 93 (zstd) are read and written (`ZipMethodStore/Deflate/Bzip2/Lzma/Zstd`, `ZipFileInput.level`, `MakeZipFileInputLevel`; LZMA and zstd entries need 7-Zip or Python to read), `ZipExtractByName` does not check the CRC while
  `ZipExtractVerified(p, n, name, max, status)`, `ZipVerify` and `ZipExtractAll` do,
  non-ASCII names get the UTF-8 flag, `ZipFileInput.mtime` sets the date, tar reads ustar, PAX and GNU
  long names and links (`Entry.kind`, `Entry.link`), `TarGz*Max` cap the inflated size. RAR 1.5 to 5 are read fully (CRC checked, `RarExtract` reports a
  `RAR_*` status); passwords through `RarOpen(p, n, password)` with
  `RarEntries`/`RarRead`/`RarReadAll` (RAR 1.5 to 5, encrypted names too); multi-volume
  sets through `RarReadVolumes`/`RarOpenVolumes`, encrypted and split too;
  `RarReadAll` restores modes and times and makes safe symlinks; entries must be
  under 2 GB (`RAR_TOO_BIG`); `RarCreate` writes stored RAR 5.
  Big zips: `ZipOpenFile(path)` reads only the central directory; `ZipFileEntries`, `ZipFileExtractTo(zf, name, dest, cap)` and `ZipFileExtractAll(zf, dir, cap)` stream to disk in 64 KiB pieces with 64 bit offsets (zip64), memory stays small; `cap` is a byte limit (0 none), `ZIP_TOO_BIG` only past it; `ZipFileClose`. `ZipFileSetPassword(zf, pw)` unlocks encrypted entries (old ZIP encryption, WinZip AES-128/192/256; `ZIP_BAD_PASSWORD`, `ZIP_ENCRYPTED` without one); stored, DEFLATE, DEFLATE64 and LZMA entries stream, bzip2 and zstd unpack in memory.
  Split zips: `ZipOpenFile` takes any piece (`a.zip`, `a.z01`, `a.zip.001`), finds the rest next to it and reads them in place as one file (disk numbers and zip64 end records included); `ZipCreateFileSplit(files, out, part_size, ZipSplitDisk | ZipSplitByte)` writes `.z01 ... .zip` or `.zip.001 ...` (part size 65536 to under 4 GiB; the whole archive is written to a temp file first).
  Big tars: `TarFileOpen(path)`, `TarFileNext(tf, e)` (64 bit sizes and offsets, `FreeEntry`), `TarFileExtractTo(tf, e, dest, cap)`, `TarFileExtractAll(path, dir, cap)`, `TarGzFileExtractAll`, `GzipDecompressFileCap(in, out, cap)` stream in 64 KiB pieces; `TAR_*` status, `TAR_TOO_BIG` only past your `cap`.
  Compressed tars stream: `TarGzFileExtractAll(path, dir, cap)`, `TarBz2FileExtractAll`, `TarCompressedFileExtractAll(path, format, dir, cap)` and `TarCompressedFileEntries(path, format, status)` (`FormatTarGz`, `FormatTarBz2`) inflate in pieces straight into the tar reader, no temp tar; `TarXzFileExtractAll` and `TarZstdFileExtractAll` do the same for `.tar.xz` and `.tar.zst` (`FormatTarXz`, `FormatTarZstd`); `compress.Bzip2FileToSink(fp, off, len, sink)` decodes bzip2 block by block and `compress.XzFileToSink(fp, off, len, sink, memcap)` xz block by block from the index (Delta/BCJ filters fall back to memory); `compress.ZstdFileToSink(fp, off, len, sink, memcap)` decodes zstd with a sliding window (memory is the frame window); `XzDecompressFileCap`, `ZstdDecompressFileCap` stream too and ZIP zstd entries use it; bzip2 entries in `ZipFileExtractTo` use it.
  Big RARs: `RarFileOpen(path)` (or `RarFileOpenWith(path, password)`, `RarFileOpenVolumes(first, password)` for `.part1.rar`/`.r00` sets) reads RAR 5 headers only (older formats load whole, under 2 GB); `RarFileEntries`, `RarFileExtractTo(rf, name, dest, cap, memcap)`, `RarFileExtractAll(rf, dir, cap, memcap)` unpack to disk in pieces with CRC check (solid, filters, encrypted data and names, files split across volumes, modes, mtimes, safe symlinks); RAR 5 memory = one block of packed data plus the window, no packed or unpacked size limit; RAR 1.5 to 4.x stream both ways (VM filters, PPMd, passwords, encrypted names, volumes, 64 bit sizes; an entry or volume over 4 GiB works in a few MiB) except the RAR 1.5/2.0 ciphers, which hold the entry's packed data in memory (under 256 MiB); `RAR_TOO_BIG` only past `cap`, `RAR_WINDOW_TOO_BIG` only when the data points back past the window (`memcap` or 1 GiB; a 6 GiB-dictionary RAR 7 archive with near matches unpacks); `RarFileClose`.
  Over a size limit is not corruption: `compress.GzipDecompressWhy/Bzip2DecompressWhy/XzDecompressWhy/LzmaDecompressWhy(p, n, max, why)` set `why` to `DecodeOk`, `DecodeCorrupt` or `DecodeTooBig`; `XzDecompressFileCap/LzmaDecompressFileCap/Bzip2DecompressFileCap(in, out, cap)` return an `ARCHIVE_*` status (`ARCHIVE_TOO_BIG` past `cap`); `Open` reports `ARCHIVE_TOO_BIG` for a gz/bz2/xz/zst over `max_total`. `ZipStatusText`, `RarStatusText`, `SevenZipStatusText`, `TarStatusText` use the `ArchiveStatusText` wording.
  7z: `SevenZipCreate(files)`/`SevenZipCreateFile` write stored archives from `SevenZipFileInput` (`MakeSevenZipFileInput`; modes, mtimes, symlinks). Reading: `IsSevenZip`, `SevenZipList`, `SevenZipExtractByName`, `SevenZipExtractAll`, and `SevenZipOpen(p, n, password)` (also finds a self-extracting prefix) or `SevenZipOpenVolumes(vols, password)` for `.7z.001` sets (`SevenZipReadVolumes`, `SevenZipClose`) with `SevenZipEntries`/`SevenZipRead`/`SevenZipReadAll` (restores modes, mtimes, symlinks) (LZMA, LZMA2, PPMd, BZip2, Deflate, Deflate64, BCJ2, branch/swap/delta filters, AES; `SEVENZIP_*` status, CRC checked).
  Big 7z files: `SevenZipOpenFile(path, password)` keeps only the header in memory; `SevenZipFileEntries`, `SevenZipFileExtractTo(sf, name, dest, cap, memcap)` and `SevenZipFileExtractAll(sf, dir, cap, memcap)` stream every method straight to disk: LZMA/LZMA2/DEFLATE/DEFLATE64/bzip2/PPMd/copy through a window or block, delta/swap/the branch filters (BCJ, ARM, ARM64, RISC-V...) and BCJ2 as stages, AES-256 as a reader in front of the next coder (AES then LZMA2 then BCJ chains work, encrypted headers too), so entries past 2 GiB work and memory is the window, one bzip2 block or the PPMd model; solid blocks are decoded once; `cap` is a byte limit per entry and `memcap` limits decoder memory (`SEVENZIP_TOO_BIG` past either), 0 for none; `SevenZipFileClose`. Lower level: `compress.LzmaFileToSink` / `Lzma2FileToSink` / `Bzip2FileToSink` with `compress.SinkCallback`, `compress.BcjStep` (a branch filter step with state), and `compress.CallbackOpenRead` (a file handle backed by a read function, which the file decoders accept). Pass `name.7z.001` and the following volumes are read in place as one file (`compress.MultiOpenRead`), never joined in memory.
  `OpenFile(path, password)` keeps ZIP, tar, tar.gz, 7z and RAR 5 on disk (`arc.disk != 0`, `arc.data` is null): `List`, `Read`, `Extract`, `ExtractAll`, `ListFile` and `ExtractFile` then go through the `*File` readers in pieces, so any size works; other formats are read whole as before.
- **`excel`**: xlsx, ods and csv workbooks: `Open Save New NewWorkbook NewSheet` with sheet methods `set_string set_number get_cell get_string row_count ...`, `CellRef ParseCellRef SheetToJSON SheetToCSV`. No `.xls`
  (`IsXLS` detects it); the format comes from the file extension; formulas
  are not evaluated; rows and columns count from 0.
- **`regex`**: `Compile Match Find Replace ReplaceAll` (`Regex` handle) and
  one-shot `MatchStr FindStr ReplaceStr ReplaceAllStr`. `Compile` and every
  `...Str` function `throw` `Syntax` (code `regex.invalid`, `offset` where the
  pattern breaks); functions taking a `Regex` cannot fail. Captures: `FindMatch`
  returns a `MatchResult` value (`.ok .start .stop .count`) to read with
  `Group GroupStart GroupEnd GroupOk GroupByName GroupIndex GroupCount`, plus
  `FindSubmatch FindAll FindAllN FindAllMatches Split SplitN` (all
  `Vector`-returning, so `defer v.Free()`) and `$1`/`${name}` rewriting with
  `Expand ReplaceExpand ReplaceAllExpand`; `IsValid` checks a pattern. Syntax:
  `. [] \d \w \s \D \W \S ^ $ | (…) (?:…) (?<name>…) (?P<name>…) * + ? {n,m}`
  and the lazy `*? +? ?? {n,m}?`. **No `\b`** (it means `b`), **no `(?i)`**,
  no lookaround, no back references; an unsupported pattern is invalid
  (`Compile` throws, `IsValid` is false). The engine works on **bytes**: `\w`
  never matches a Persian letter, `[آ-ی]` does not work and `ب+` repeats
  only the last byte (write `(ب)+`). `^`/`$` anchor the whole text, never a
  line. At most 16 groups and `{n}` up to 64; a match over 400000 steps is
  reported as no match. Global state: one thread at a time.
- **`crypto`**: `Sha1Hex Sha256Hex Sha512Hex Md5Hex`, `Sha256Bytes/Sha384Bytes/ Sha512Bytes` (+ streaming `Sha256New/Update/Final`), HMAC
  `HmacSha256Hex/HmacSha384Hex/HmacSha512Hex` and the byte-oriented
  `HmacSha256Bytes/HmacSha384Bytes/HmacSha512Bytes` (write into a caller
  buffer) / `HmacSha256Raw/HmacSha384Raw/HmacSha512Raw` (pointer+length, for
  binary keys), `HashPassword VerifyPassword Pbkdf2HmacSha256Hex`,
  `RandomHex RandomToken RandomBytes SecretEquals`. **`HashPassword` uses
  600000 PBKDF2 rounds** (about half a second); `NeedsRehash` finds older,
  weaker hashes and `HashPasswordRounds(pw, 1000)` keeps tests fast
  (`VerifyPassword` reads the rounds from the string). Password hashing does
  not work in a `--platform=js` build.
  Compare secrets with `SecretEquals`, never `==`.
  `Sha256Hex` of a `str` hashes only up to the first NUL. `HashStr HashBytes HashInt` are hash-table hashes, not cryptographic.

### Time, memory, testing

- **`time`**: `Now NowMillis NowMicros NowNanos Sleep(ms) Format FormatISO FormatDate FormatTime Year Month Day Hour Minute Second Weekday Since Until ElapsedMs MonoNanos MonoMillis` and `YearUTC MonthUTC DayUTC HourUTC ...`;
  `DateTime` type. An instant is an `i64` of Unix seconds. `Year Month Day Weekday Format FormatDate FormatISO` use the **local** zone (servers
  differ from laptops: use the `...UTC` forms and `FormatISOUTC`/
  `FormatRFC3339` for anything stored); `Now` has whole seconds and follows
  clock changes, so time code with `MonoNanos`; `Days(30)` is not a month;
  `FromUTCParts` rolls over (30 February is 1 March) while the parsers
  throw on impossible days. `Sleep` takes milliseconds.
  - **`Duration`** (nanoseconds, so it cannot be read in the wrong unit):
    `Nanoseconds Microseconds Milliseconds Seconds Minutes Hours Days SecondsF ZeroDuration`, methods `nanos millis secs seconds minutes hours days add sub mul div ratio neg abs truncate round cmp less equals is_zero`; `FormatDuration` ("1h30m0s") and `ParseDuration(s): Duration throw`/
    `ParseDurationOr(s, fallback)`; `SleepFor SinceDuration DurationBetween AddDuration`.
  - **Parsing**: `ParseISO ParseISOIn ParseHTTPDate ParseFormat(pattern, s)` (strftime `%Y %m %d %H %M %S %f %b %a %z %Z`)
    return the `i64` epoch and `throw` (`Syntax`, `UnexpectedEnd`, or `OutOfRange`
    for month 13 / hour 25 / 30 February, with `offset` and a `time.*` code;
    a bad layout is `InvalidArgument`); `ParseISONanos` keeps the fraction
    (nanoseconds since the epoch); `ParseISOOr(s, fallback)` never throws. An unzoned string is
    **local** time. `FromLocalParts` (DST-correct) / `FromUTCParts`,
    `LocalOffsetMinutesAt`.
  - **Timers** (monotonic): `NewTimer` (`expired remaining wait reset stop`),
    `NewTicker` (`fired wait remaining reset stop advance`, a slow body drops
    ticks and counts them in `dropped`), `AfterFunc Every RepeatEvery WaitUntil`; a lambda captures locals by value, so callbacks share state
    through `mut` globals.
- **`calendar`**: Gregorian, `Jalali` (Persian solar) and `Hijri` (tabular
  Islamic) dates through one Julian Day Number: `GregorianToJalali JalaliToGregorian GregorianToHijri HijriToGregorian JalaliToHijri HijriToJalali`, `*ToJDN`/`JDNTo*`; per calendar `IsLeap* DaysIn*Month IsValid*Date *MonthName{En,Fa,Ar} WeekdayName{En,Fa,Ar} Compare*`, the
  system clock `Today{Gregorian,Jalali,Hijri} NowClockTime`, from an epoch
  `EpochTo{Gregorian,Jalali,Hijri,ClockTime} *ToUnixUTC`, text `Format* FormatJalaliLongFa FormatHijriLongAr FormatGregorianLongEn`; arithmetic
  `AddDays* AddWeeks* AddMonths* AddYears* DaysBetween* StartOfMonth* EndOfMonth* NextWeekdayOnOrAfter` (days are exact, **months and years
  clamp**: 2024-01-31 + 1 month = 2024-02-29). Types `GregorianDate JalaliDate HijriDate ClockTime`.
  - Zones: real IANA zones from the host tzdata, `LoadZone(name) LocalZone FreeZone ZoneOffsetSeconds ZoneIsDST ZoneAbbrevAt TimeZoneAt ZoneAt(name, epoch) ZonedToEpoch` (no tzdata on Windows: `ok = false`). The fixed
    `TimeZone` values `TZUTC TZTehran TZKabul TZRiyadh TZDubai TZIstanbul TZLondon TZNewYork TZTokyo FixedOffsetZone TZLocal` with
    `WallClock{Gregorian,Jalali,Hijri,Time} ConvertZoned*` are
    **standard time**: `TZLondon` is UTC+0 all year, so use
    `ZoneAt("Europe/London", epoch)` for DST zones.
  - Pitfalls: `TodayJalali`/`EpochToJalali` use the machine's zone (a UTC
    server is still on yesterday until 03:30 Tehran time): use
    `WallClockJalali(time.Now(), TZTehran())`. `JalaliWeekday` counts from
    Saturday = 0 and takes a JDN, the other `Weekday*` count from Sunday = 0.
    Conversions do not validate (month 13 gives a wrong date): check with
    `IsValidJalaliDate` first.
- **`mem`**: `Allocate AllocateZeroed AllocateArray Reallocate Free Copy Set MemMove` (these return null on failure), `MustAllocate MustAllocateZeroed MustReallocate OutOfMemory` (these abort with `salam: out of memory`), arenas `NewArena ArenaAlloc ArenaReset ArenaFree`, fixed-size
  pools `NewPool PoolAlloc PoolFree PoolDestroy`; leak tooling `CheckLeaks LiveBytes AllocCount PeakBytes`. Nothing is checked (overruns and double
  frees corrupt silently; `salam memcheck` finds them for `Allocate`
  blocks), every allocator except the `Must*` forms can return null, and memory from a C library
  goes back to that library's free, never `mem.Free`.
- **`testing`**: assertions (`AssertEq AssertNe AssertLt AssertLe AssertGt AssertGe AssertNear
AssertLen AssertEqVector AssertContains AssertTrue AssertThrows ...`), `Require*`, `Fatal`,
  `Skip`, `Run`, `TempDir`, `Cleanup`, properties, fuzzing and benchmarks. Run them with
  `salam test`; the full list is under "Testing: `salam test`" in §10. In a plain program end
  `main` with `ret testing.Summary()`. Counters are unlocked globals: assert from the main thread.

### Networking & web

- **`net.http`** (`import net.http`, called `http.`), client: `Get Post Put Patch Delete Head Options` (+ `*With(..., headers)` taking a
  `HashMap<str,str>` from `NewHeaders`), `Request(method, url, headers, body)`, then `Status Body Error Ok GetHeader Headers SetCookieLines` (or the
  fields `.status .body .err`); `NewClient()` keeps cookies (`c.Get`,
  `c.Post`, `c.SetHeader`). Redirects are off unless `RequestOptions.max_redirects` (or `c.SetMaxRedirects`) is set; every call has a 10 s idle timeout (`http.GetTimeout(url, ms)` sets idle and total) and a 256 MB body cap, and
  `Do(method, url, headers, body, opts)` or `c.SetTimeout(ms)` bounds the whole request (errors read `the request timed out`); `Post`/`Put`/`Patch` label the body as
  a form unless you pass `Content-Type`; `Status` 0 means unreachable;
  `Ok` is 2xx; the one-line calls keep no state, so threads may call them freely, and a `NewClient()` client is safe to share between threads
  (`Free` it at the end; a `Client {}` literal has no lock). Cookies go back only to the host that set them.
- **Server** (`net.http` + `net.router`): `mut r := router.NewRouter()`,
  `router.Get/Post/Put/Patch/Delete(r, "/books/:id", handler)`, `Group Static`; `mut s := http.NewServer(port)`, `http.Use(s, r)`, then `Run(s)`,
  `RunTLS(s, cert, key)` or `RunBackground(s)` (returns once bound, serves on
  its own thread, so one process can run several servers). Limits
  `SetMaxBodyBytes SetMaxHeaderBytes SetKeepAliveIdle EnableAccessLog`. A
  handler is `func h(ctx: i64)` passed by bare name, using `Text`, `Html`,
  `Json`, `SetStatus`, `SetHeader`, `Redirect`, `Param`, `Query`, `Form`,
  `Body`, `Header`, `Method`, `Path`, `Cookies`, `CookieValue`, `HasCookie`,
  `SetCookie`, `ClearCookie` and `Own`. Each of these also takes a
  `Context`, so `c := http.Ctx(ctx)` lets you pass `c` to the same names
  instead of the raw id. Pitfalls: **register every
  route before `Use`** (the server copies the router; a later route is a
  404); **strings read from a request are freed when the handler returns**,
  so `str.Clone` what you keep in a global or session (`Own` hands a
  string you built to the request); router params are not URL-decoded; no
  automatic 405; `Body` is a `str` (binary uploads are cut).
- **`net.router`** alone: `Dispatch` (a `Match`) `FreeMatch ParamGet EnableListing` for routing without a server. **`net.http.middleware`** `Log AllowAll Secure NoCache Cache` (`AllowAll` omits PATCH; `Secure` sets no CSP or
  HSTS), **`net.http.validate`** `Required Length IsEmail Matches Assert`
  (`Required` accepts spaces, `IsEmail` is loose, `Matches` is unanchored and
  throws on a bad pattern, and you must `ret` after a failed `Assert`), **`net.http.session`**
  `Configure Start Save Regenerate Destroy Value SetValue CSRFToken CSRFVerify` (call `Save` after changes, `Regenerate` after login; sessions
  live in process memory).
- **`net.http` raw calls**: requests with your own header text and any bytes: `ParseEndpoint SendRaw SendRawTimeout SendRawTLS FreeRaw RawText HeaderValue`
  (result type `RawResponse`, body in `.data`/`.len`, chunked bodies decoded). A call
  ends when a `Content-Length` or chunked answer is complete; an answer with neither is read
  until the server closes, so send `Connection: close` for those; `Endpoint` and the raw
  calls are in the same package as `Get`/`Post`.
- **`net.http.swagger`** (OpenAPI + a documentation page): `New(title, version) Describe Server BearerAuth ApiKeyAuth`; `Scan(doc, router)` adds
  every registered route, `Route` creates one and `At(doc, method, pattern)`
  selects one (after an `At` that finds nothing the following calls do
  nothing), then `Summary Details Tag OperationId Deprecated Secure Query QueryTyped QueryEnum Header PathParam`. `Accepts(doc, desc, NewTodo {})`
  and `Returns(doc, 200, desc, Todo {})` take a **value and read its type**
  (the schema comes from the struct and its `@json` names), plus `ReturnsText ReturnsHtml ReturnsFile ReturnsRaw ReturnsNothing ReturnsHeader AcceptsForm AcceptsRaw`. `Spec SpecIndent WriteSpec`; check with `Problems Undocumented Missing(doc, r)`; serve with `Mount(doc, r, "/docs")` or
  `Serve(doc, port)`; `Free(doc)`. **`Mount` copies the spec when called**:
  describe every route first, then `Mount`, then `http.Use`. The docs are
  public (CORS `*`).
- **`net.websocket`** (RFC 6455 client and server, `ws://` and `wss://`):
  `Listen Accept AcceptWSS Dial DialWith DialWSS DialWSSWith DialWSSUnverified`, `SendText SendBinary SendBinaryBytes Ping Close Stop`,
  `Receive` (blocks) / **`Poll(c, ms)`** (returns a `TIMEOUT` message), plus
  a `Hub` for rooms and broadcast. A binary `Message` carries `.data`/`.len`
  next to `.text` (that buffer is reused by the next message, so copy it).
  One thread reads one connection; a `Hub` has no lock (wrap it in a
  mutex); unregister with the copy you registered, since `Receive` clears
  `conn.fd` on close.
- **`net.socketio`** (`import net.socketio`): a Socket.IO v4/v5 **client**
  (polling and WebSocket transports). `Dial(url) DialWith(url, opts)`, or
  `NewManager Open Of(m, "/nsp")` for several namespaces; the URL path is the
  NAMESPACE, the HTTP path is `Options.path` (default `/socket.io`). Send
  `Emit EmitStr EmitInt EmitJSON EmitBytes EmitArgs EmitVolatile`; `EmitAck`
  blocks for the answer, `Reply ReplyStr ReplyJSON` answer `ev.ack_id`.
  Receive with `On Once Off OnAny` + `Run`/`RunFor`, or better
  **`Next(c, ms)`/`NextEvent(c, ms)`** in a loop (a lambda captures by
  value). Arguments: `NewArgs AddStr AddInt AddJSON AddBytes`, `ArgCount ArgStr ArgInt ArgValue ArgBytes`, `Ack*`; free with `ArgsFree EventFree AckFree`. **Nothing runs in the background**: the connection only advances
  inside `Pump`/`Next`/`Run`/`EmitAck`, so a program that stops pumping
  misses heartbeats and is dropped. `Next` also returns connection events
  (`EV_CONNECT`, ...). Socket.IO 2 servers are not supported. Wire helpers
  `EncodePacket DecodePacket EncodeEngine` are public for tests.
- **`net.tcp`** (`import net.tcp`): `Bind(port) Accept Dial(host, port) Read Write ReadBytes WriteBytes Close CloseServer Ok ConnOk SetDeadline SetReadDeadline SetNoDelay UpgradeTLS DialTLS`, plus a connection `Pool`.
  An empty `Read` means closed, timed out or failed (and binary is cut at a
  NUL: use `ReadBytes`); `Write` may send part (`WriteBytes` loops); TCP has
  no message boundaries, so frame them; `Bind` listens on every IPv4
  interface. **`net.udp`** `Bind Open Send SendTo Receive ReceiveBytes SetTimeout SetBroadcast JoinMulticast` (IPv4 only; a timeout looks like an
  empty packet; a short buffer drops the rest of the packet).
- **`net.dns`** `Lookup` (system resolver, one IPv4) and `LookupA LookupAAAA LookupMX LookupTXT LookupCNAME LookupPTR QueryServer` (own UDP queries to
  `/etc/resolv.conf` servers, falling back to 8.8.8.8; no TCP retry for
  truncated answers, no DNSSEC). **`net.mime`** `MimeType MimeExt ParseContentType ParamGet ParseMultipart NewMultipartWriter` (about 25
  extensions; everything else is `application/octet-stream`; case
  sensitive). **`net.proxy`** `NewHTTPProxy NewSOCKS5Proxy Dial NewChain DialChain` (no handshake timeout, no IPv6 proxy address, ignores
  `HTTPS_PROXY`). **`net.email`**: `Send` and `BuildMessage`, or drive
  `DialSMTP/DialSMTPTLS Hello StartTLS AuthPlain MailFrom RcptTo Data Quit`;
  `DialIMAP Login Select Fetch`, `DialPOP3 Retr Dele` (`BuildMessage` adds no
  Date/Message-ID and does not encode a non-ASCII subject; IMAP `Login`
  breaks on a password with `"` or `\`). **`net.http2`** frames, HPACK and
  streams (`NewConn ClientHandshake SendHeaders SendData Poll`; one thread
  per `Conn`).
- **`events`** (`import events`): an in-process event emitter, generic over the
  payload (`events.New() as events.Emitter<int>`). `On Once OnAny` take a dotted
  topic (`*` is one word, `#` the rest) and a lambda and return an id for `Off`;
  `OffTopic Count Len Emit`. Handlers run outside the lock, so they may call
  `On`/`Off`/`Emit`. `NewAsync(cap)` adds one worker thread: `EmitAsync Pending
Flush Close`. Lambdas capture by value, so share state through pointers or
  `mut` globals. `Free` releases it.
- **`tls`** (TLS 1.2/1.3 in pure Salam, no OpenSSL): `Dial WrapClient WrapServer NewConfig NewServerConfig ConnOk ConnError Read Write ReadBytes WriteBytes Close`, plus `AesGcmSeal`, `AesGcmOpen`, `HkdfSha256`, the `EcdhP256` functions,
  `P256Sign` and `P256Verify`. Check `ConnOk` after `Dial`; no client certificates;
  `handshake_timeout_ms` on `Config` and `ServerConfig` (default 10000) limits
  each wait for the peer during the handshake, and `net.transport` sets it from
  `Settings.handshake_timeout_ms`;
  about 800 KB/s for bulk transfers. **`ssl`** is an OpenSSL-style API over
  it (`NewClientContext SetHostname Wrap Connect Read Write Shutdown`;
  `SetHostname` is required before `Connect`, and `Close` does not close
  the TCP socket).
- **`net.nats`** (`import net.nats`): a NATS client over `net.tcp`, TLS
  through `tls`. `Connect(url)` / `ConnectWith(url, opts)`, `Publish PublishHeaders
PublishRequest PublishMsg Respond`, `Subscribe QueueSubscribe SubscribeHandler
SubscribeReplier` with `NextMsg(nc, sub, ms)`, `Unsubscribe AutoUnsubscribe`,
  `Request RequestMsg` (503 comes back as `no responders`), `Flush Drain Close`,
  headers (`NewHeader HeaderAdd HeaderGet HeaderValues`), and JetStream basics
  (`AddStream StreamInfo JSPublish AddConsumer Fetch Ack Nak`), push consumers
  (`AddPushConsumer NextPush`) and key value buckets (`KVCreate KVPut KVGet
KVDelete`). Reconnecting is opt in: set `opts.max_reconnects` (negative =
  never give up) with `opts.servers`, `reconnect_wait_ms`, `reconnect_buffer`;
  subscriptions are re-sent and publishes are held while the link is down.
  Nothing runs in the background: messages are read, and reconnects happen,
  inside `NextMsg`, `Flush`, `Request` and `Pump`, and handlers run there.
  Payloads are `str`, so text only.
- **`ssh`**: `Connect`/`Dial` with `NewConfig WithPassword WithKeyFile WithHostKeyMode`, `RunCommand Exec NewSession RequestPty Shell`, SFTP
  `SftpOpen Upload Download ListDir Mkdir Remove Rename Stat`. RSA keys only
  (OpenSSH format, no passphrase; Ed25519 and ECDSA are not read) and the
  server needs an RSA host key; each `Exec` is a fresh shell (a `cd` does not
  carry over). **`ftp`** `Dial DialTLS Login Binary List Upload Download Read Write Mkdir Delete Rename Quit` (call `Binary` before transfers;
  `Read`/`Write` are `str`, so text only; no resume).
- Clients: **`aws`** (S3/SQS/STS and S3-compatible: `NewConfig ForMinio ForR2 S3Put S3Get S3GetBytes S3UploadFile S3DownloadFile S3ListAll S3Delete ...`; `S3Get` is a `str`, so binary needs `S3GetBytes`;
  `S3ListPrefix` returns one page of 1000), **`google`** (service account
  `ParseServiceAccount AccessToken Authorization`), **`telegram.bot`**
  (`NewBot SendMessage SendPhoto Poll SetWebhook InlineKeyboardMarkup ...`;
  every call is a POST; `SendPhoto` and friends take a URL or `file_id`,
  `SendPhotoFile`/`SendPhotoBytes` and the document, video, audio and voice
  pairs upload; `Poll` never returns),
  **`webpush`** (`GenerateKeys KeysFrom Send`; new keys break every
  subscription), **`webhook`** (`VerifyHex VerifyBase64 CheckStripe CheckSlack`; check the raw body before parsing, `CheckStripe` takes `now` and a tolerance and returns a `Verdict`; it cannot spot a repeated event, keep the event id), **`graphql`** server (`Parse Execute SetResolver HandleHttp`; subscriptions run once; resolvers run field by field, so batch
  your loads), **`grpc`** (`Dial UnaryCall NewServer RegisterMethod Serve`;
  the server is h2c only, one call at a time), **`rpc`** (JSON-RPC 2.0 and
  MessagePack-RPC: `Register NewServer HandleText Call DialClient`).
- Browser/JS targets: there is no `dom` and no `web.canvas` package, importing
  them is an error. Change a variable and the page follows; events are
  `(e: ui.Event)`, drawing is `draw = (p: ui.Painter): ... end` on a `canvas`,
  timers are `ui.SetTimeout` and `ui.OnFrame`, saved values are in `store`; all
  of it also works in native apps. Web only: **`web.keys`**
  (`Init Track Down Pressed`), **`node`** (Node.js interop: `Require GetProp CallS1 ...`; handles are `i64`, every number is f64). **`web`** itself
  holds the `Color Length Url` value types the layout DSL uses (§9); it is
  not a server.
- **`gui.webview`** (import `gui.webview`; Persian `رابط گرافیکی.نمایش وب`) is one package for desktop windows and desktop applications. Low level: `Create SetTitle SetSize SetHTML Navigate Eval Init Run Destroy IsClosed OnMessage`; a failed `Create` returns a window that `IsClosed()` already, and `Eval` right after `SetHTML` usually hits the old page. Application layer (Tauri-like): `Init Config Command CommandAsync On Emit Open WindowOptions Allow Run Quit` plus dialogs, notifications, secrets, menus, tray and `SingleInstance`; pages call `await salam.invoke(name, args)`. `salam bundle` makes installers from the `[app]` table of `salam.toml`. The engine is the OS web view by default; `-DSALAM_WEBVIEW_CEF` (or `engine = "chromium"` in `[app]`, `--engine=chromium`) builds against Chromium instead, which has no commands yet (`webview.SupportsCommands()` is false). `webview.Engine()` and `webview.EngineName()` report the engine. Subpackages `gui.webview.pack` and `gui.webview.bundle`. Guide: `docs/DESKTOP.md`.
- Native audio: **`audio`** holds a `Clip` of interleaved **f32** samples with `rate`, `channels`, `frames` and `bits`.
  Core: `New Sample SetSample Duration Peak RMS GainToDb DbToGain`.
  Editing: `Slice Trim Concat Mix MixAt Gain Scale Normalize Clamp FadeIn FadeOut Reverse Pad Repeat Split TrimSilence`.
  Converting: `ToMono ToStereo ToChannels ToRate ToBits Channel Deinterleave Interleave`.
  Sniffing: `DetectFormat FormatFromExt FormatName FormatIsLossless`.
  `MsbReader` and `MsbWriter` are the **MSB-first** bitstream pair every codec needs; `compress`'s `BitReader` is LSB-first and will not do.
  **`audio.wav`**: `OpenWAV SaveWAV SaveWAVBits EncodeWAV EncodeWAVFloat EncodeMuLaw EncodeALaw DecodeWAV ProbeWAV ReadFormat Chunks FindChunk`, covering PCM 8/16/24/32, IEEE float, A-law and mu-law.
  **`audio.dsp`**: `FFT IFFT FFTVec Magnitude PowerSpectrum` (radix-2, power-of-two lengths only), `MakeWindow ApplyWindow BesselI0`, `LowPass HighPass BandPass Notch Peaking LowShelf HighShelf BiquadStep BiquadProcessAll BiquadResponse`, `ResampleSinc ResampleCubic ResampleTo Correlation DCRemove`.
  Effects and dynamics: `Delay Echo Reverb Chorus Flanger Tremolo CompressorProcess LimiterProcess GateProcess TimeStretch PitchShift`.
  Analysis: `STFT SpectrumAt SpectralCentroid SpectralRolloff SpectralFlatness SpectralFlux FreeSpectrum ZeroCrossingRate DetectPitch DetectOnsets DetectBPM LoudnessLUFS NormalizeLUFS TruePeakDb`.
  Shared sample conversion lives in the core so every codec uses one copy: `DecodePcm EncodePcm DecodeFloatPcm EncodeFloatPcm DecodeLawPcm EncodeLawPcm PcmDepthValid MuLawToPcm PcmToMuLaw ALawToPcm PcmToALaw`.
  **`audio.wav`**: `OpenWAV SaveWAV SaveWAVBits EncodeWAV EncodeWAVFloat EncodeMuLaw EncodeALaw DecodeWAV ProbeWAV ReadFormat Chunks FindChunk`, covering PCM 8/16/24/32, IEEE float, A-law and mu-law.
  **`audio.aiff`**: `OpenAIFF SaveAIFF SaveAIFFBits EncodeAIFF DecodeAIFF ProbeAIFF ReadCommon`. Big-endian, the `sowt` little-endian variant, and the 80-bit extended float sample rate. 8-bit AIFF is **signed**, unlike WAVE.
  **`audio.au`**: `OpenAU SaveAU EncodeAU EncodeAUEncoding DecodeAU ProbeAU ReadHeader`. A 24-byte big-endian header; 8-bit is signed here too.
  **`audio.flac`**: `OpenFLAC SaveFLAC SaveFLACLevel EncodeFLAC EncodeFLACLevel DecodeFLAC ProbeFLAC ReadStreamInfo ReadFrameHeader Blocks VerifyFLAC CRC8 CRC16`. Real lossless compression both ways; the decoder handles constant, verbatim, fixed and LPC subframes and all four channel assignments. `FreeStreamInfo` releases the MD5.
  **`audio.mp3`**: `ParseHeader FindSync CountFrames Headers FrameAt SeekToSecond ReadVbrInfo ProbeMP3 AudioStart IsMP3`. Frame and VBR-header parsing only; **mp3 audio decoding is not implemented**, and `codec.CanDecode(FormatMP3)` says so.
  **`audio.opus`**: `NewEncoder(rate, channels)` then `SetBitrate SetFrame(ms) SetComplexity SetVBR SetLoss SetFEC SetDTX SetApplication(AppAudio|AppVoice|AppLowDelay) SetSignal(SignalAuto|SignalVoice|SignalMusic) FrameSamples Delay Encode(pcm, ok): compress.ByteBuf Reset Free`; `NewDecoder(rate, channels)` then `Decode(p, n, ok) DecodeLost(samples) DecodeFEC(p, n, samples, ok) LastSamples FinalRange Reset Free`, plus `ParsePacket IsSupported`. Interleaved `Vector<i16>` at 8 to 48 kHz to Opus packets and back; pure Salam, every target. Use `AppVoice` for calls. Files: `OpenOpus SaveOpus SaveOpusBitrate ProbeFileOpus`, in memory `IsOpus DecodeOpus EncodeOpus EncodeOpusBitrate EncodeOpusWith(clip, encoder) ProbeOpus`; a decoded clip is always 48 kHz.
  **`audio.tag`**: `ReadTags ReadTagsFile FreeTags WriteID3v1 WriteID3v2 ReadID3v1 ReadID3v2 ReadVorbisComment WriteVorbisComment ReadFlacTags StripTags AudioStart AudioEnd`. ID3v1, ID3v2.2-2.4 in all four encodings, Vorbis comments and cover art; text always comes back UTF-8. Every string is owned, so call `FreeTags`.
  **`audio.music`**: `NoteToFreq FreqToNote NoteName ParseNote Scale ScaleNotes Chord ChordNotes Transpose Interval Cents JustRatio PythagoreanRatio BeatSeconds`. Persian modes are in **cents**, not semitones: `Dastgah DastgahFreqs NoteToFreqCents KoronCents SoriCents`, because a dastgah does not fall on the twelve-tone grid.
  **`audio.synth`**: `Tone ToneEnvelope Chord NewOsc OscNext WaveValue ADSRAt ADSRTotal NoiseWhite NoisePink NoiseBrown FMTone Additive KarplusStrong NoteAt RenderNotes`.
  **`audio.midi`**: `NewSong NewTrack AddTrack AddNote AddTempo AddProgram AddControl EncodeMIDI DecodeMIDI OpenMIDI SaveMIDI TicksToSeconds Bpm TotalTicks Notes Render FreeSong`. `Render` plays a song through `audio.synth`.
  **`audio.codec`**: `Open Save Decode Encode Probe ProbeFile CanDecode CanEncode`, the format-agnostic entry points. They live in their own package because a parent cannot import its own children; it carries WAV, AIFF, au, FLAC and Opus.
  8-, 16- and 24-bit PCM round-trip a `Clip` bit for bit; a true 32-bit integer source loses its low 8 bits to the f32 significand.
  Free every `Clip` with `audio.Free` and every `ByteBuf` with `compress.BufFree`; `Blocks`, `Headers`, `Notes`, `Scale` and friends return vectors the caller frees.
- Video: **`video.vp8`** decodes and encodes VP8, the video of WebRTC calls, in pure Salam: `NewDecoder(max_width, max_height)` then `Decode(p, n, ok): Frame Ready Reset Free`, one decoder for each stream, whole frames in order.
- Video files: **`video.webm`** writes VP8 frames and Opus packets into a WebM file: `CreateFile(path, Settings { width, height, audio_channels }): Writer` or `NewWriter(settings)` in memory, then `Video(p, n, time_ms, key)`, `Audio(p, n, time_ms)`, `Close()`, `Free()`.
- **`video.mp4`** writes H.264 frames (Annex B) and AAC or Opus into an MP4 file with the same calls: `Settings { width, height, rotation, audio_channels, aac, audio_rate, audio_delay }`. No H.264 encoder is included, and `Close()` is required for a playable file.
  A `Frame` is NV12 (`pixels width height stride key shown damaged`), belongs to the decoder until its next call, and its fields go straight into `ui.VideoFrame`; skip it when `shown` is false.
  `Joiner {}` joins RTP payloads: `Push(payload, sequence, timestamp, marker)` is true when `data` is a whole frame, and after `TakeLost()` ask the sender for a key frame. `ParseFrame` and `ParsePayload` read headers only.
  Sending: `NewEncoder(EncoderSettings { width, height, frame_rate, bitrate or quality, max_frame })` then `Encode(nv12, stride, ok): Packet` (`data size key quantizer`, valid until the next call) and `Ready RequestKeyFrame SetBitrate SetFrameRate SetMaxFrame MinMaxFrame Reset Free`. No frame is larger than `max_frame`, key frames included; after a lost or unsent frame call `RequestKeyFrame`. `Splitter { picture = 100 }` cuts a packet into RTP payloads: `Split(packet)` returns the count, `Payload(i)` a vector you free, marker on the last.
- Native media: **`image`** (`Open Save SaveQuality New Resize Crop DrawText ...`, RGBA; GIF reads frame one; JPEG drops alpha), **`opencv`** (loads the
  `salam_opencv_shim` library and OpenCV 4 at runtime, path override
  `SALAM_OPENCV_SHIM`, `Available()` probes; `Color` is RGB while a `Mat` is
  BGR; free every `Mat`), **`graph`** (`Dijkstra ShortestPath PageRank Components ...`; unreachable is `GRAPH_INF`, and `Dijkstra` returns false
  on a negative weight), **`llvm`** (build, verify, JIT and link LLVM IR;
  `ParseIR`/`RunJIT` take a `.ll` **path**, call `Verify` before emitting,
  free builder, module, context in that order) and **`llvm.triple`**.
- Games and graphics: **`gui.raylib`** binds raylib 5.5 with the names of its cheat sheet (`InitWindow WindowShouldClose BeginDrawing ClearBackground DrawCircle DrawText LoadTexture DrawTexturePro IsKeyDown GetMousePosition CheckCollisionRecs BeginMode3D DrawCube LoadModel LoadSound PlayMusicStream ...`). It needs the `libraylib` shared library and a desktop session. Structs (`Color Vector2 Vector3 Rectangle Camera3D ...`) pass by value; build them with `Vec2 Vec3 Rect RGB RGBA`. Colors are functions (`Red() RayWhite()`), keys and flags are constants (`KEY_SPACE FLAG_VSYNC_HINT`). Every `f32` function also takes `f64`. Calls that change a value (`ImageResize`, `UpdateCamera`) need a `mut` variable. Unload what you load. `--backend=native` refuses these calls; use the default backend.

### JWT and API route protection

- **`jwt`**: JSON Web Tokens (RFC 7519/7515) over HMAC-SHA2, and the HTTP
  layer that uses them - one package, because the HTTP half is only useful
  with the token half and dead-code elimination means a CLI that merely signs
  a token links none of it.
  - Tokens: `NewClaims SetStr/SetInt/SetBool/SetRaw ExpiresIn NotBeforeIn ClaimsJSON`; `Sign SignHS256/384/512 SignWithKid SignJSON SignatureOf`;
    `Verify VerifyHS256 IsValid DefaultOptions OptionsFor`; `Decode` (parses,
    verifies **nothing**); claim readers `Str Int Bool Raw Has ListHas HasScope HasAudience SecondsRemaining`; `IsSupportedAlg`.
    `Decode Verify VerifyHS256 Sign* SignJSON Issue IssueFor IssuePair Check B64UrlDecode`
    are `throw` (`IsValid` is the bool form): the `Error` carries a `jwt.*`
    `code` (`malformed bad_base64 bad_json` are `Syntax`;
    `bad_alg bad_typ crit` are `Unsupported`; `empty_secret` is `InvalidArgument`;
    `alg_mismatch bad_signature expired not_yet_valid issued_in_future bad_claim`
    are `PermissionDenied`; `missing_claim` is `MissingKey`; `missing_token`
    (from `Check`) is `NotFound`),
    `path` names the claim for `bad_claim`/`missing_claim`, and `message` is
    the short reason the guards send. `Options` carries the policy (`alg issuer audience subject leeway now require_exp/nbf/iat/sub/jti`). **`alg` comes
    from `Options`, never from the token**; `"none"` and RS*/ES* are rejected
    (no asymmetric support). **`require_exp` is off by default**, so a token
    without `exp` is accepted forever unless you set it; the secret is not
    checked for strength; claims are signed, not encrypted.
  - HTTP (needs `net.http` + `net.router`): `NewGuard` bundles the secret with
    an `Options`; `Require RequireScope RequireClaim RequireSubject` verify at
    the top of a handler and, on failure, write the 401/403 themselves and
    return false. Also `Check` (verify, write nothing; branch on `e.code`), `ParseBearer BearerToken TokenFrom Unauthorized MissingCredential Forbidden`, issuing
    (`Issue IssueFor IssuePair`) and cookies (`SetSessionCookie SetSessionCookieInsecure ClearSessionCookie`).

Passwords and secrets live in **`crypto`**, not here: `HashPassword`
`VerifyPassword` (PBKDF2-HMAC-SHA256), `SecretEquals` (constant-time compare),
`RandomHex`.

```salam
func guard(): jwt.Guard:
    mut g := jwt.NewGuard(os.Env("API_SECRET"))
    g.opts.issuer = "api.example.com"
    ret g
end

func me(ctx: i64):
    mut t := jwt.Token { }
    if not jwt.Require(ctx, guard(), t): ret end     // 401 already written
    http.Json(ctx, `{"sub":"` + t.claims.sub + `"}`)
end
```

Worked examples: `tests/en/apps/auth/` (seven programs), the five REST APIs in
`tests/en/apps/*api/`, and the API project `tests/en/api/authapi/`. Package
tests: `tests/en/stdlib/jwt_demo.salam` and `jwt_errors_demo.salam` (one line per code).

### Databases (`import db`, `import db.<engine>`)

**`db` itself** is the engine-independent layer: three interfaces plus helpers
that work on any driver. Take a `dyn db.Connection` and the same code runs on
any engine (`tests/en/db/shared_iface.salam` runs one function against sqlite
and postgres and expects identical output).

- `interface Connection`: `Kind Ok Ping Exec Query Begin LastInsertId Changes Error Quote Close`
- `interface Rows`: `Ok Next ColumnCount ColumnName ColumnType IsNull Text Int Int64 Float Close` - forward-only, so the loop is `until r.Next():`, and
  `Close()` is required
- `interface Tx`: `Ok Exec Query Commit Rollback`
- Helpers: `QueryInt QueryInt64 QueryFloat QueryText CountRows Run RunAll InTx QuoteLiteral`; constants `SQLITE MYSQL POSTGRES ELASTICSEARCH OPENSEARCH` and `TYPE_NULL TYPE_INT TYPE_FLOAT TYPE_TEXT TYPE_BLOB`
- **Pool** (`NewPool Add Acquire Leased Conn Release Size Idle InUse DropDead CloseAll Free`): a fixed set of connections leased one at a time. It holds
  connections you opened; it is not a factory. No locking of its own.
- **Migrations** (`NewMigrator NewMigratorIn AddMigration MigrationCount EnsureTable SchemaVersion IsApplied PendingCount MigrateUp Rollback MigrateTo FreeMigrator SplitStatements`): each step runs in a transaction with the row
  recording it; steps split on `;` outside quotes, since MySQL rejects
  multi-statement queries.
- Pitfalls: `QuoteLiteral` only doubles `'` (on MySQL use `c.Quote`, which
  also escapes backslashes); `MigrateUp` compares version numbers, so a
  migration numbered below the highest applied one is skipped silently; a
  `$$` function body is cut apart at its `;` (run it with `c.Exec`).

Each driver keeps its own full surface, and `Conn(d)` boxes one as a
`dyn db.Connection`:

- **`db.sqlite`**:
  `Available Version Open Ok Exec Query Next Text Int Int64 Float IsNull Finish Prepare BindText BindInt BindFloat BindNull Reset LastInsertId Changes QueryInt QueryText Close Conn`. One `Database` is one connection: give each writing thread its own `Open`. There is no BLOB bind (store hex or base64), and `QueryInt`/`QueryText` take no parameters, so use them only on SQL you wrote.
- **`db.postgres`** (native wire protocol, no libpq; TCP only, SCRAM/MD5/password auth, TLS via `sslmode`): `Available ClientVersion ServerVersion Open OpenFull Ok Ping Reset Close Error Exec ExecCount Query Quote QueryInt QueryText DatabaseName UserName HostName Port Conn`. **Values go in as parameters, not in the text:** `sql.NewArgs()` + `AddInt AddFloat AddText AddBool AddNull`, then `ExecArgs(sql, args)` / `QueryArgs(sql, args)` (extended protocol: the server gets the values apart from the SQL; placeholders are `$1, $2`, not `?`), also inside a transaction through `BeginArgs`, and `SetTimeout(ms)` limits every read and write of the connection. `Quote` is only for the rare case a statement cannot take a parameter. There is **no last insert id** - use `INSERT ... RETURNING id`; `LastInsertId()` goes through `lastval()` and is 0 when the session has used no sequence. `Query`/`QueryArgs` results are materialised, so every `Rows` must be closed. For large results use `StreamArgs(sql, args)` (on `Database` and `Txn`): a `dyn db.Rows` that reads one row per `Next()`; the connection is busy (every other call on it fails) until the last row was read or the rows were closed, `Close` reads away what is left, an error in the middle shows as `Failed()`, and only `Ok()` false means the statement never returned rows. Bulk rows: `CopyFrom(db, "COPY t FROM STDIN", data): i64` (COPY text or CSV, -1 on failure) and `CopyTo(db, "COPY t TO STDOUT", ok): str`; both keep the whole data in memory. `Commit` returns -1 when the server rolled the transaction back. `ServerVersion` is major \* 10000 + minor.
- **`db.mysql`** (MariaDB/MySQL, native protocol, no libmysqlclient; TCP only, native_password and caching_sha2 auth, TLS when the server offers it, `SALAM_MYSQL_SSL_MODE` = DISABLED/REQUIRED/VERIFY_IDENTITY): `Open Ok Close Ping Error Errno Exec Query QueryOk Next Finish Text Int Int64 Float IsNull ColumnCount RowCount ColumnName AffectedRows LastInsertId Begin Commit Rollback Autocommit Escape SetCharset SelectDB QueryInt QueryText Conn`. For large results `StreamArgs(sql, args)` (on `Database` and `Txn`) gives a `dyn db.Rows` that reads one row per `Next()`; the connection is busy (every other call fails with errno 2014) until the last row was read or the rows were closed, and `Failed()` tells of an error in a later row. This API hands every value over as text, so `ColumnType` answers `TYPE_TEXT` where the others report the column's own type; DDL commits implicitly, so `Tx.Rollback()` cannot undo it. **Threading**: a connection
  cannot be used by two threads at once (it segfaults, it does not error), so
  a threaded server gives each request its own connection. Call
  `LibraryInit()` once from `main` before any thread starts, and `ThreadInit()`
  from each thread before its first query - `tests/en/apps/*api/_store.salam`
  is the worked example.
- **`db.sql`** (read and check SQL without a database, the sqlc idea with your own DDL as the schema): `DialectOf DialectNamed` give a `Dialect` for `SQLITE MYSQL MARIADB POSTGRES`; `Lint(sql, d)` parses one statement or a whole `;` separated script and returns a `Report` of `Diag` values (`code message help line col offset length`, rendered by `ReportText`/`DiagText`); `ParamCount`/`Placeholders` count and list the placeholders. With a schema: `NewCatalog(d)` then `Apply(cat, ddl)` reads `CREATE TABLE`, `ALTER TABLE`, `DROP` and `CREATE VIEW` into a `Catalog` (so the migrations are the schema), `TableCount TableName HasTable ColumnCount ColumnAt HasColumn` look around it, and `Check(sql, cat)` resolves names: unknown table or column with the nearest real name offered, ambiguous column, INSERT arity, a NOT NULL column with no default left out, a write with no WHERE. `Analyze(sql, cat)` adds what the query takes and returns - `Param { marker ordinal table column kind not_null }` and `ResultCol { name table kind nullable }`, with outer joins making a whole side nullable - and `SalamType(kind, not_null)` names the Salam type to read it into (`T?` when it can be null). Codes: `SQL0xx` lexical, `SQL1xx` syntax, `SQL2xx` a dialect rule (`?` in postgres, `AUTO_INCREMENT` in sqlite, `ILIKE` outside postgres, `::` outside postgres, `LIMIT a, b` in postgres, `ON DUPLICATE KEY` outside mysql, `TRUNCATE`/`PRAGMA` in the wrong engine), `SQL3xx` the schema. Messages are English in both language modes; match on `code`. Free with `FreeReport`, `FreeCatalog`, `FreeAnalysis`. Putting values in: prefer `ExecArgs`/`QueryArgs` on `db.ArgsConnection` (`sqlite.ArgsConn(d)`, `mysql.ArgsConn(d)`, `postgres.ArgsConn(d)`; the values are bound on all three; MySQL prepares, executes and closes on every call), so one function serves the three engines, with `?` on SQLite and MySQL and `$1` on PostgreSQL. A `db.Pool` binds too when it is built with `db.NewPoolOpenBound(limit, open)`, where `open` returns a `dyn db.BoundConnection` (`sqlite.BoundConn(d)`, `mysql.BoundConn(d)`, `postgres.BoundConn(d)`), or filled with `db.AddBound(pool, c)`: `db.ArgsConn(pool, lease)` is then the leased connection with bound values, and `db.Conn(pool, lease)` is the same connection for everything else. For a lease without binding `db.ArgsConn` returns a value whose `Ok()` is false. For the other cases `NewArgs` + `AddInt AddFloat AddText AddBool AddNull` + `Fill(query, args, d, err)` writes the values into the SQL properly - the query is lexed first, so a `?` inside a string literal is left alone, the count has to match (`SQL400`), quotes are doubled, backslashes are doubled on MySQL, and a boolean is `TRUE`/`FALSE` on postgres and `1`/`0` elsewhere. It is substitution, not a prepared statement; `ArgCount` and `FreeArgs` round it out. Code generation, the sqlc half: annotate a `.sql` file with `-- name: GetUser :one` (`:one :many :exec :execrows`), then `ParseQueries(src, err)` and `Generate(pkg, queries, cat, err)` write a row struct and a typed function per query - parameters named and typed from the column each placeholder binds against, nullable columns as `T?` read through `IsNull`, every query analysed against the catalog first so a typo stops generation with the query's name. One `dyn db.Connection` signature serves all three engines. The command is `salam sql generate queries --schema=db --output=gen/store.salam --package=store`. The `salam sql check` command runs the same checks over `.sql` files and over every SQL string literal in `.salam` files (`--schema=` a file or a directory; without `--dialect=` each file is read with the engine it imports); a literal assembled from pieces (glued with `+` or `.concat`, or one that simply stops mid-statement) is a fragment, so it is counted in the summary and skipped instead of reported.
- **The whole library is in `std/`** and ships with Salam, so no `salam add` is needed for any of it: `db.sqlite db.postgres db.mysql db.redis db.meilisearch db.elasticsearch db.typesense db.opensearch`, `audio` and every `audio.*`, `ai.tensor ai.autograd ai.nn ai.optim ai.ml ai.gguf ai.llm ai.onnx image data npy`, `net.http.swagger net.http.middleware net.http.session net.http.validate net.http2 net.websocket net.socketio net.email net.proxy`, `grpc rpc graphql ftp ssh aws google webpush telegram.bot`, `gui.webview opencv excel`. `salam add` is only for packages from GitHub and other hosts. Their API notes below still apply.
- **`db.redis`** (RESP over TCP): `Connect Ok Error Close Ping Auth Select Set SetEx Get Exists Del Expire TTL Incr IncrBy Decr Append Keys HSet HGet HDel HExists HGetAll LPush RPush LPop RPop LLen LRange SAdd SRem SIsMember SMembers Publish`, anything else via `Command` and `Reply*`. Failures come
  back as empty values (`""`, 0, false); `Command` shows the server's
  `REPLY_ERROR` text. A plain `Set` removes a key's TTL; `Auth` sends only
  the password (an ACL user needs `Command`); it can publish but not
  subscribe.
- **`db.meilisearch`** (Meilisearch over HTTP, the whole v1 API): `New WithAgent WithTimeout WithMetadata Ok ErrorString Request RequestAs Health IsHealthy GetVersion GetStats CreateIndex GetIndex ListIndexes UpdateIndex RenameIndex DeleteIndex SwapIndexes GetIndexStats CompactIndex ListFields AddDocuments UpdateDocuments AddDocumentsWith AddDocumentsNdjson AddDocumentsCsv AddDocumentsInBatches AddDocumentsOf GetDocument GetDocumentWith GetDocumentAs GetDocuments DocumentsAs DeleteDocument DeleteDocuments DeleteDocumentsByFilter DeleteAllDocuments Search Query HitsAs MultiSearch FederatedSearch FacetSearch SimilarDocuments GetSettings UpdateSettings ResetSettings Get/Update/Reset<Setting> GetTask GetTasks WaitForTask Wait CancelTasks DeleteTasks GetTaskDocuments CompactTasks GetBatch GetBatches CreateKey GetKey GetKeys UpdateKey DeleteKey TenantToken ListWebhooks CreateWebhook GetWebhook UpdateWebhook DeleteWebhook ListSearchRules GetSearchRule UpdateSearchRule DeleteSearchRule DeleteAllSearchRules ListChatWorkspaces GetChatWorkspace DeleteChatWorkspace GetChatSettings UpdateChatSettings ResetChatSettings ChatCompletion SetStderrLogs NetworkControl RenderTemplate`. Requests go over `net.http` raw calls: no timeout unless `WithTimeout(c, ms)` (then `err.code == "timeout"`), and a `Client` is a plain value that threads can share. `CompactTasks` leaves the server refusing writes until it is restarted. Struct fields have Persian names too (`ک.میزبان`, `خ.کد`), and a Persian file must use them. Runnable examples for every part of the API live in `tests/en/stdlib/meilisearch/examples` and, with Persian names throughout, `tests/fa/stdlib/meilisearch/examples`. Every call ends with `err &: meilisearch.Error` (empty `code` = success, check with `Ok(err)`). Writes return a `TaskInfo` and apply later; chain `meilisearch.Wait(c, meilisearch.AddDocuments(c, "movies", json, "id", err), err)` when the next step needs the change. Hits and documents are raw JSON strings; decode into structs with `HitsAs`/`GetDocumentAs` (lenient, extra fields like `_formatted` are ignored). `SearchRequest` sends only what you set (-1 numbers, empty strings/lists and false flags are omitted); `filter` takes an expression or a raw JSON array.
- **`db.elasticsearch`** (Elasticsearch 7/8, Elastic Cloud and OpenSearch over `net.http` raw calls; no outside library; `Distribution(c)` tells them apart and SQL/point in time switch endpoints on their own). `NewClient(Config)` takes several nodes (rotated, a node that refuses connections is skipped for `DEAD_NODE_MS`, 502/503/504 retried), basic auth, `api_key` (encoded or `id:key`), `bearer`, `cloud_id`, `ca_file`/`insecure`, `timeout_ms` and `keep_alive` (one pooled connection per node, on by default); `Connect ConnectAuth ConnectApiKey ConnectCloud` are shortcuts. Documents and query clauses are raw JSON `str`. Documents: `Index Create Get Exists Update Upsert UpdateScript Delete MGet Count` (+`...With(Options)` for `refresh`, `routing`, `if_seq_no`/`if_primary_term`). Search: build a `SearchRequest { query, size, sort, aggs, ... }` from `Match Term Terms Range Bool And Or Not Filtered MultiMatch Knn SortDesc` and `AddAgg(aggs, name, TermsAgg(...))`, then `Search`; read `res.hits`, `AggValue`, `AggBuckets`. Paging: `SearchScroll/Scroll/ClearScroll`, `OpenPit` + `search_after`. Bulk: `NewBulk`, `BulkIndex/BulkUpdate/BulkDelete(b, ...)`, `RunBulk` (check `res.items` when `res.errors`). Admin: `CreateIndex PutMapping Refresh PutAlias SwapAlias Reindex DeleteByQuery UpdateByQuery CatIndices ClusterHealth`, pipelines (`PutPipeline SimulatePipeline`), data streams (`CreateDataStream Rollover`), `PutLifecyclePolicy` (ILM, or ISM on OpenSearch), snapshots, cluster settings, background tasks (`StartReindex StartUpdateByQuery GetTask`), stored scripts and `SearchTemplate`, `SubmitAsyncSearch`, `Explain ValidateQuery FieldCaps TermVectors IndexStats`. SQL: `Sql`/`SqlWith` return `SqlRows` (a `db.Rows` that pages with the cursor), and `Conn(c)` is a read-only `dyn db.Connection` (`Exec` is -1, no transactions). Anything else: `Perform(c, method, path, body)`. Check `Error(c)`/`ErrorType(c)`/`Status(c)` after a call; a `Get` of a missing doc is `found = false` with no error.
- **`db.typesense`** (Typesense over HTTP, 29.x and 30.x): `New NewCluster SetNearestNode AddNode AddHeader Free Ok IsNotFound IsConflict ErrorString Request RequestAs Health ServerVersion Status Stats Metrics CreateSnapshot ClearCache CompactDB SchemaChanges UpdateConfig CreateCollection GetCollection CollectionExists ListCollections UpdateCollection AddFields DropFields CloneCollection TruncateCollection DeleteCollection UpsertAlias GetAlias ListAliases DeleteAlias CreateDocument UpsertDocument EmplaceDocument UpdateDocument GetDocument GetDocumentAs DeleteDocument DeleteByFilter UpdateByFilter ImportDocuments ImportJSONL ImportOf ExportDocuments Search SearchRaw MultiSearch UnionSearch HitsAs Highlight CreateKey SearchOnlyKey GetKey ListKeys DeleteKey ScopedSearchKey GenerateScopedSearchKey UpsertSynonymSet UpsertSynonymItem UpsertSynonym UpsertCurationSet UpsertCurationItem UpsertOverride UpsertPreset UpsertSearchPreset UpsertStopwords ImportStemmingDictionary CreateAnalyticsRule SendEvent FlushAnalytics CreateConversationModel CreateNLSearchModel`. Every call ends with `err &: typesense.Error` (empty `kind` = success, `Ok(err)`; `IsNotFound`/`IsConflict` for 404/409). A client holds several nodes and skips one that fails for `healthcheck_ms`, retrying `retries` times, so a 5xx or a dead node is not an error until every try failed. Build a schema with `Schema { name }` plus `NewField`/`FacetField`/`VectorField`/`EmbeddingField` (`Field.kind` is the type, `sort` is 1/-1/0 for on/off/default). `SearchParams` sends only what you set; anything without a field goes through `Set(p, key, value)`, and a query string over `MAX_GET_QUERY` bytes goes through `/multi_search` by itself. Imports answer 200 even when lines fail: check `ImportResult.failed`. Synonym sets and curation sets are Typesense 30; `UpsertSynonym`/`UpsertOverride` are the 29 per collection forms. `ScopedSearchKey` signs a browser key locally.
- **`db.opensearch`** (OpenSearch over its REST API, native TCP/TLS, no outside library; `db.elasticsearch` covers the shared core API too, pick this one for PPL, k-NN/neural/hybrid, ISM, the security plugin, alerting, ML Commons or AWS SigV4): connect with `Connect ConnectAuth ConnectInsecure ConnectAWS NewClient(Config)` (several nodes with retries and dead node skipping, basic/bearer auth, AWS SigV4 for `SERVICE_ES`/`SERVICE_AOSS`, `ca_file`, `insecure` for a self signed test server). Documents `Index IndexWith Create Get GetSource Exists Update UpdateWith Upsert UpdateScript Delete MGet Count DeleteByQuery UpdateByQuery Reindex`; bulk `NewBulk BulkIndex BulkCreate BulkUpdate BulkUpsert BulkDelete BulkSend BulkFree`; search `Search SearchWith(SearchRequest) SearchRaw SearchParamsWith MSearch SearchScroll Scroll ClearScroll CreatePit DeletePit SearchTemplate Explain Validate`; results `Buckets AggValue AggField Suggestions JsonPath`; query DSL builders return JSON text (`Match Term Terms Range BoolOf(BoolQuery{}) Nested Knn KnnFiltered Neural Hybrid ScriptScore FunctionScore SortDesc Highlight TermsAgg AvgAgg DateHistogramAgg AddAgg SubAggs`); admin `CreateIndex CreateIndexWith PutMapping PutSettings Refresh PutAlias SwapAlias PutIndexTemplate CreateDataStream Rollover CatIndices ClusterHealth WaitForStatus GetTask PutPipeline SimulatePipeline CreateSnapshot`; plugins `Sql SqlWith Ppl SqlExplain` (JDBC rows that page with the cursor), k-NN `KnnIndexBody KnnVectorField KnnWarmup`, ISM `PutPolicy AddPolicy ExplainPolicy DeleteAfterPolicy`, security `WhoAmI PutUser PutRole RoleBody PutRoleMapping ChangePassword`, `PutSearchPipeline NormalizationPipeline`, alerting monitors and `Ml*`; anything else through `Perform`. Every call records `Status Error ErrorType ErrorReason` on the client; `Conn(c)` is a `dyn db.Connection` whose `Query` runs SQL (`Exec` only does SQL `DELETE`, there are no transactions). `Get` of a missing id is `found = false` with an empty `error`. A bulk delete of a missing id counts as ok.

```salam
import db
import db.sqlite

func count(c: dyn db.Connection): int:
    ret db.QueryInt(c, "SELECT COUNT(*) FROM users")
end

func main:
    d := sqlite.Open("app.db")
    defer sqlite.Close(d)
    c := sqlite.Conn(d)
    mut m := db.NewMigrator() defer db.FreeMigrator(m)
    db.AddMigration(m, 1, "users",
        "CREATE TABLE users (id INTEGER PRIMARY KEY, email TEXT NOT NULL)",
        "DROP TABLE users")
    db.MigrateUp(m, c)
    println count(c)
end
```

---

## 6. Compiler rules & top pitfalls

Salam's semantic checker is strict. These are the rules that most often turn a
naive port into compile errors (each corresponds to a case in
`tests/en/errors/`):

1. **`until <cond>` loops WHILE the condition is true; there is no `while`.**
   `until i < n:` iterates for `i` from small to `n`; the C `while (v != 0)` is
   `until v != 0:`, **not** `until v == 0:`. This is the single most common
   porting mistake, and it is _silent_: an inverted condition runs the body
   zero times with no diagnostic (only a literal `until false:` is caught, as
   `E068`). See the box in §2.
2. **Unused = error.** An unused variable, `mut`, parameter, import, or function
   is a hard error. Remove it; a `_` prefix silences the check but leaves dead
   code behind, so keep it for a parameter whose signature is fixed (a
   callback). Only mark something `mut` if you actually reassign it.
3. **Reassignment requires `mut`.** `x := 1; x = 2` fails; use `mut x := 1`.
4. **Heap collections must be freed.** `Vector/HashMap/Set/...` allocate; call
   `.Free()` (idiom: `defer v.Free()` right after creation). Also free elements
   when they own memory.
5. **Integer `/` truncates** toward zero. **Bitwise operators (`& | ^ ~ << >>`)
   are supported on integers** (above comparisons in precedence) with compound forms
   (`&= |= ^= <<= >>=`), but they require integer operands (a bitwise op on a
   float is a compile error).
6. **Errors are thrown and caught explicitly.** A function that can fail is
   declared `throw` and fails with `throw`; every call to it is marked `try`
   (pass the error on, only inside a `throw` function) or sits in a
   `try: ... catch e: ... end` block. An unmarked call is E155. The error is
   always the prelude type `Error`; nothing is unwound, `defer` runs, and
   panics (out-of-bounds index, `Unwrap` on None) are not caught.
7. **Privacy.** Struct fields/methods and package symbols are private by default;
   expose with `pub`. Accessing a private field/method from outside is an error.
8. **Top-level ordering.** Within a file: `package` first, then all `import`s,
   then all `include`s (an `import` after an `include` is E108), then
   top-level `const`/variable declarations (E084/E085), then types
   (`struct enum type interface impl`, E087), then functions. A
   body-less `extern:` block ranks with the imports; an `export:` block ranks
   with the private functions, so it must come before the first `pub func`. A
   top-level `if` must be a **compile-time constant** condition (see §8).
   **No `if` branch may be empty** - not at top level, not in a function, and
   not in an `else cond:` branch. Instead of `if X:` with an empty body followed by
   `else:`, negate the condition: `if not X:`.
9. **`pure` functions are checked**: they may not write globals, call impure
   functions, mutate parameters, or `print`. Only mark a function `pure` if it is.
10. **`match` on an enum or a `Variant` must be exhaustive** (or have an
    `else`) - both as a statement and as an expression - and use valid type/member
    patterns. Enum `match` patterns must be real members. **`switch` is the
    fallthrough alternative** - on an enum it must still cover every member
    or have an `else` (E103); it cannot be used on a `Variant` at all (§2,
    §3, §12.2).
11. **Enum members are separated by a comma** (`,` or `،`) **or a newline** -
    on a single line the comma is required, since member names may contain
    spaces.
12. **Types are checked strictly**: no implicit narrowing; use `as`. Ternary
    branches must share a type; a condition must be `bool`. Array-literal length
    must match the declared size.
13. **Dead code is rejected**: an always-false `if/until/repeat/each`, an
    unreachable `ret`, etc. are errors, not warnings.
14. **Useless casts are rejected** (E093): `x as T` where `x` already has type
    `T`, including `[1, 2, 3] as int[3]`.
15. **`main` returns the exit code.** Write `ret 1` in `main` to fail; calling
    `os.Exit` inside `main` is E109 because it skips `main`'s `defer`s. `ret`
    alone (or falling off the end) exits with 0. Other functions may still
    call `os.Exit`.
16. **No typed declarations.** `x: T = v` is a parse error; write
    `x := v as T` (see §2).

When the compiler complains, fix the code; do not try to suppress the check.

---

## 7. Translating from other languages

General mapping that applies to all source languages:

| Source concept               | Salam                                                                                      |
| ---------------------------- | ------------------------------------------------------------------------------------------ |
| class                        | `struct` with `pub` fields + methods (`this` receiver)                                     |
| static method / constructor  | `static func` inside the struct, called as `Type.Name(...)`                                |
| interface / protocol / trait | `interface` + structural `pub` methods; add to existing types with `impl I on T`           |
| inheritance / base class     | embed with `use Base` (fields + methods promoted); override by redefining                  |
| subtype polymorphism         | `dyn Interface` (dynamic) or `<T: Interface>` (static)                                     |
| generics / templates         | `<T>`, `struct Box<T>`, `func F<T>(…)`                                                     |
| dict / map / object          | `HashMap<K,V>` (`put/get/has`)                                                             |
| list / array / vector        | `Vector<T>` (`push/get(i)/set/len`) or fixed `T[n]`                                        |
| set                          | `Set<T>`                                                                                   |
| tuple / record               | small `struct`, or `Pair`, or `A or B` for sum types                                       |
| string ops                   | `str.*` package + `+` concatenation + `len()`                                              |
| exception / error            | `func f(): T throw`, `throw`, `try f()`, `try: ... catch e: ... end` (no finally: `defer`) |
| null / nil / None            | `null` (pointers) or `core.None()`                                                         |
| lambda / closure             | `(x: int): ret expr end`; type `func (…) R`                                                |
| enum / union                 | `enum` (C-like, or members with data: `Circle(r: f64)`) or `A or B or …`                   |
| module / package / import    | `package name` + `import pkg` (only `pub` exported)                                        |
| free function                | top-level `func`; a bare name is its address (`i64`), `&fn` is a `void*`                   |
| `while`                      | **`until`** (no `while` keyword exists - same "loop while true" semantics)                 |
| `switch` / `case`            | `switch`: bare labels, no `case`/`default`, explicit `fallthrough` (§2, §12.2)             |
| `for i in range(n)`          | `repeat n in i:`                                                                           |
| `for x in xs`                | `each x in xs:`                                                                            |
| destructor / cleanup         | `defer x.Free()`                                                                           |

### From PHP

- `$var` → plain `name`; PHP arrays split into **`Vector<T>`** (lists) and
  **`HashMap<K,V>`** (assoc arrays); choose per use.
- `class`/`interface`/`trait` → `struct`/`interface`/`impl`. Visibility
  `public`→`pub`; everything else is private by default.
- String interpolation `"$a-$b"` → `"${{a}}-${{b}}"`, or `a + "-" + b`, or `fmt.Sprintf`.
- `echo` → `print`/`println`. Superglobals (`$_GET`, `$_POST`) → the
  `net.http` package's `Query`/`Form`/`Body`.
- Exceptions → return `bool`/`Option`; dynamic typing → pick concrete types or
  `Variant`.

### From TypeScript / JavaScript

- `class`→`struct`, `interface`→`interface`, `enum`→`enum`, generics carry over
  (`Array<T>`→`Vector<T>`, `Map`→`HashMap`, `Set`→`Set`, object literal→`struct`
  or `HashMap<str, …>`).
- Arrow functions `(x) => x*2` become `(x: int): ret x * 2 end` (add types;
  Salam has no `=>`). `Promise`/`async`/`await` have **no equivalent**, so use
  synchronous code, or `spawn`/`join` + `sync` (§8) for real parallelism.
- `let`/`const`→`mut`/`:=`+`const`. `null`/`undefined`→`null`/`Option`.
  `JSON.parse/stringify`→`json.*`. `throw`→`bool`/`Option`.
- Truthiness is gone: conditions must be real `bool`.

### From Python

- `class`→`struct` (`self`→`this`); `__init__` defaults → struct field defaults +
  literal `T { … }`. Duck typing → `interface` + `dyn`/`<T: I>`.
- `dict`→`HashMap`, `list`→`Vector`, `set`→`Set`, `tuple`→`struct`/`Pair`,
  `None`→`null`/`Option.None()`.
- Comprehensions → an explicit `repeat`/`each` loop building a `Vector`.
- `f"{a}"` → `a + …` or `fmt.Sprintf`. `def`→`func` (add types; Salam is static).
  `try/except`→`bool`/`Option`. Integer `/`: Python `//` == Salam `/`; Python `/`
  (true division) needs float operands.

### From C / Go / Rust

- **C**: `struct` maps directly; `malloc/free`→`mem.Allocate/Free`; pointers
  `T*` and `p[0]` carry over; call libc directly via `extern:` (§8). `printf`
  works through FFI, but prefer `println`/`fmt`.
- **Go**: `struct`+methods→same; `interface`→`interface`/`dyn`; goroutines→
  `spawn`; `sync.Mutex/WaitGroup`→`sync.*`; multiple returns → a `struct` or
  out-params via pointers; `error` return → `bool`/`Option`; slices → `Vector`
  or `T[]` slices; `map`→`HashMap`.
- **Rust**: `struct`→`struct`, `enum` with data→`enum` with data (`Circle(r: f64)`); `trait`→`interface`+
  `impl … on …`; `Option`/`Result`→`Option`/`bool`; generics + bounds
  `<T: Trait>`→`<T: Interface>`; ownership/`Drop`→manual `defer x.Free()`
  (Salam does not borrow-check). Pattern `match` maps to Salam `match`.

---

## 8. FFI, concurrency, conditional compilation

**npm packages** (any package, no bindings): `import js`, then
`import "npm:lodash"` or `import dj "npm:dayjs@^1"`; install with
`salam add npm:lodash`. Use the name like a JavaScript object:
`lodash.chunk(a, 2)`, `pkg.Class.New(x)`, `v.prop = 1`, `each x in v:`,
closures `(x: js.Value): ... end` as callbacks. Results are `js.Value`:
convert with `.Int()`, `.Float()`, `.Bool()`, `.Str()`, `.Json()`; await with
`.Await()` or `try v.TryAwait()`; catch exceptions with
`try pkg.TryCall("name", [js.Of(1)])`. Native builds need Node.js at runtime;
`--platform=js` calls `require` directly; `page:` builds bundle with esbuild
or bun. `import js` without an `npm:` import in the same file is an error
(E008), and so is an `extern` of a `salam_js_*` function. Details:
`docs/PACKAGES.md`.

**FFI (call C directly):**

```salam
link dynamic "sqlite3"                // link an external library (-lsqlite3)
extern:
    func printf(format: str, ...): int   // ... = variadic
    func sqrt(x: f64): f64
    func malloc(size: u64): void*
    func free(ptr: void*)
end
func main:  printf("%d\n", 42)  end
```

C pointer types (`void*`, `u16*`, `T*`) and `null` are available for interop.

Structs can be passed to and returned from `extern:` functions by value; the
compiler follows the C ABI of the target (System V and Windows on x86-64,
AArch64), so `func ClearBackground(c: Color)` matches a C `Color`. Field order and
types must match the C struct. The same holds for `extern func (...)` pointers, for
`export:` functions, and for `&fn` handed to C as a callback, on every backend. A
function in an extern block may be `pub`, carry `@en`/`@fa`, and then be called as
`pkg.Name`; the C symbol is always the declared name.

A `func (...)` value (a lambda, or a variable that holds one) is not a C code
address, so passing it to a `func (...)` parameter of a C function is a compile
error. For a C callback declare the parameter `void*` and pass `&name` of a
function. Externs of the JavaScript and Wasm runtimes take function values.

**Exporting Salam functions to C (`export:`):** `extern:` only _declares_
symbols defined elsewhere (no bodies). A Salam function that C code, a C
library callback, or the compiler-generated runtime must reach by a fixed name
goes in an `export:` block. It is emitted under its plain name (no mangling)
with external linkage, and it is never dropped as dead code:

```salam
export:
    func on_ready(_ctx: void*): int:    // C sees `int on_ready(void* _ctx)`; `_` because C fixes the signature
        ret 0
    end
end
func main:
    cb := (&on_ready) as extern func (void*) int
    println cb(null)
end
```

Rules: every entry needs a body. No variables, no generics, no `...`. No
`pub`, `inline` or `noinline`: an exported function is always a public,
out-of-line C symbol. Only `deprecated`, `pure` (checked against the body) and
`noret` may modify it. Persian: `درون‌داد:` = `extern:`, `برون‌داد:` =
`export:` (with ZWNJ or a space). A body inside `extern:` is an error that
points you to `export:`.

On 32-bit Windows, Win32 functions reached through a pointer (the
`GetProcAddress` pattern) need `extern stdcall func (...) R`: the call then
uses stdcall on every backend. Everywhere else `stdcall` changes nothing.
Persian: `درون‌داد فراخوان استاندارد تابع (...) R`. Releases know the word since
0.6.1. `compiler/` and what it imports need a seed that does.

`link` REQUIRES an explicit kind before the library name - there is no bare
`link "X"` and no `@link(...)` attribute form, only one way to write this:
`link dynamic "X"` (`-lX`) vs `link static "X"` (`-l:libX.a` on the
LLVM-native/JIT toolchain path; falls back to dynamic on the legacy tcc
path, since tcc's own linker doesn't support that syntax) vs `link
framework "X"` (macOS only, `-framework X`). Persian keywords:
`ایستا`/`پویا`/`چارچوب`.

**Concurrency:**

```salam
import sync
mut lock := sync.NewMutex()
mut wg := sync.NewWaitGroup()
sync.Add(wg, 1 as i64)
t := spawn(worker)                    // worker takes no arguments
t2 := spawn(work_on, job)             // ... or exactly one POINTER argument
join(t)                               // wait for it
sync.Lock(lock)  /* critical section */  sync.Unlock(lock)
sync.Wait(wg)  sync.Destroy(lock)  sync.DestroyWaitGroup(wg)
```

`go work(x)` (Persian `برو کار(x)`; each spelling works only in a file of its own language, as do `spawn`, `use`, `operator` and `throws`; the main file imports `pool` by itself,
other packages and included files still need `import pool`) runs the call as a
task on a shared bounded pool; arguments are evaluated when `go` runs;
`pool.GoWait()` waits. `pool.StartTask(p, 0, (): ret 42 end)` runs a task
that returns any type `T` (the second argument is a sample value that fixes
`T`, as in `dependency.Provide`) and gives a `Task<T>`; `pool.AwaitTask(t)`
waits and returns the value, `pool.TaskDone(t)` polls, `pool.DiscardTask(t)`
frees it. It has no error channel: return the status in `T`. Prefer `go` to
`spawn` for many small jobs. `go` is a
contextual keyword, so a variable named `go` still works. For results and
limits see `pool.New/NewElastic/Submit/Group/Async/Map`, `chan.Select/After`
and `thread.SetLimit`.

`spawn(f, arg)` is how a thread gets its own data; `arg`'s type must be a
pointer, because it travels through the OS's single thread-argument slot.
Without it a worker can only reach globals.

Concurrency pitfalls: a zero `sync.Mutex {}`, `atomic.I64 {}` or an
un-`init`ed `chan.Chan {}` crashes on first use (create with `New...`/`init`,
for globals at the top of `main`); a mutex is not reentrant (locking it
twice, or `Do` inside its own `Once`, hangs); join every thread exactly once
(`thread.JoinAll`, `thread.Collect`; a second `Join` uses freed memory);
`Destroy...` only after the last user is joined; a channel copies a
`Vector` or pointer as a handle, so both threads share it.

Rest of `sync`: `CondVar` (`NewCondVar`/`WaitCond`/`WaitCondTimeout`/`Signal`/
`Broadcast`; `WaitCondTimeout` is true when woken, false on timeout - always re-test your predicate in an `until` loop, wakeups can be
spurious), `RWMutex` (`RLock`/`RUnlock`/`WLock`/`WUnlock`, writer-preferring),
`Semaphore` (`Acquire`/`TryAcquire`/`Release`), `Once` (`Do(o, (): ... end)`),
`SleepMs`, `NowMs` (unspecified epoch - only differences mean anything).
Everything blocks on a condition variable rather than polling.

```salam
import chan
import pool
import atomic
import ctx

mut jobs := chan.Chan {} as chan.Chan<i64>
jobs.Init(64 as i64)                          // n >= 1 buffered, 0 = rendezvous
jobs.Send(v)                                  // blocks while full; false if closed
mut ok := true
v := jobs.Recv(ok)                            // ok = false once closed AND drained
v2 := jobs.RecvTimeout(ok, 500 as i64)       // ok = false: timed out OR closed
jobs.SendTimeout(v, 500 as i64)              // false if it could not be delivered
jobs.Close()   jobs.Free()                    // also: TrySend/TryRecv/Len/IsClosed
// constructor and free functions (T on the result):
c := chan.New(8) as chan.Chan<i64>            // initialized, no separate init
chan.Send(c, v)   chan.Recv(c, ok)            // Send/SendTimeout/TrySend, Recv/RecvTimeout/TryRecv
chan.Close(c)   chan.Len(c)   chan.Capacity(c)   chan.IsClosed(c)
chan.SendAll(c, values)                       // false at the first value it could not send
chan.Drain(c)   chan.Take(c, 4 as i64)        // vectors; both wait, Drain until closed and empty
// select: -1 timeout, -2 every channel closed
chan.SelectRecv(cs, v, ok, 500 as i64)        // Select plus ok (false on timeout/all closed)
chan.TrySelect(cs, v)                         // one non-blocking Select
chan.TrySelectSend(cs, v)                     // first buffered channel with room, or -1

pool.ParallelFor(n, 8 as i64, (i: i64): body(i) end)   // self-scheduling workers
pool.ParallelForAuto(n, (i: i64): body(i) end)         // one worker per CPU
pool.CPUCount()

hits := atomic.NewI64(0 as i64)
_ := atomic.Add(hits, 1 as i64)               // Load/Store/Swap/CompareAndSwap
stop := atomic.NewFlag(false)
if atomic.TestAndSet(stop): /* exactly one caller wins */ end

root := ctx.Background()                      // free the root LAST
job := ctx.WithTimeout(root, 5000 as i64)     // or WithCancel / WithDeadline
until ctx.IsDone(job):  _ := ctx.Wait(job, 100 as i64)  end
ctx.Cancel(job)   ctx.Err(job)                // "" | "cancelled" | "deadline exceeded"
ctx.Free(job)   ctx.Free(root)
```

`Init(0)` makes a rendezvous channel: `Send` does not return until a receiver
takes the value, so the two threads meet instead of queueing. `TrySend` is
always false on one - there is no way to know a receiver is parked without
waiting.

A `ctx` tree shares one lock; cancelling any node finishes everything below it,
and a child's deadline can only shorten what it inherits, never extend it.

`atomic` is lock-free everywhere except tcc. `atomic_load/store/add/swap/cas`
are **language intrinsics** on an `i64*` cell (a `__atomic_*` built-in in the C
backend, a real `atomicrmw`/`cmpxchg` in LLVM, both seq*cst; plain reads and
writes in JS, which has no threads). `atomic_add` returns the value \_after* the
add, `atomic_swap` the value before it. tcc 0.9.27 has neither the `__atomic`
nor the `__sync` family, so under `SALAM_CC_TCC` the **`atomic` package** falls
back to a mutex per cell - same semantics, higher cost, invisible to callers.
The **bare intrinsics have no such fallback**: they are always a `__atomic_*`
built-in, so on a tcc older than 0.9.28 a program that calls them fails to
build with a `#error` naming `tools/bash/install-tcc.sh`. The pinned tcc
(`tools/ci/tinycc-ref.txt`, 0.9.28rc) has the built-ins, which is why CI is
unaffected; note it does _not_ define `__ATOMIC_SEQ_CST`, so that macro is not
a usable feature test - `__TINYC__ < 928` is.
A declared function of the same name shadows an intrinsic.

There is no `async`/`await`.

**Conditional compilation** (a top-level or inline `if` on a compile-time
constant). Predefined: `SALAM_OS_WINDOWS/MAC/LINUX/UNIX/FREEBSD/ANDROID/WASM/NONE`,
`SALAM_FREESTANDING`, `SALAM_KERNEL`,
`SALAM_ARCH_X64/ARM64/X86/ARM/WASM`, string forms `SALAM_OS`/`SALAM_ARCH`; plus
your own `-DNAME` defines from the build command. The predefined `SALAM_*`
names are also ordinary constant values anywhere else - `switch SALAM_OS:`,
`println SALAM_ARCH`, `is_win := SALAM_OS_WINDOWS`, or inside a runtime
condition such as `if SALAM_OS_MAC and retries > 0:`.

```salam
if SALAM_OS_WINDOWS:  const SEP := "\\"
else:                 const SEP := "/"
end
```

**In Persian these constants have Persian names, and only those work.** Persian
has no upper case, so a leading `سلام` is what marks a name as the language's
own rather than yours; the rest of the words follow it separated by spaces, the
way multi-word names already are elsewhere:

| English                                                 | Persian                                          |
| ------------------------------------------------------- | ------------------------------------------------ |
| `SALAM_OS_WINDOWS` / `_LINUX` / `_MAC` / `_UNIX`        | `سلام سیستم ویندوز` / `لینوکس` / `مک` / `یونیکس` |
| `SALAM_OS_NONE` / `SALAM_FREESTANDING` / `SALAM_KERNEL` | `سلام سیستم هیچ` / `سلام خودایستا` / `سلام هسته` |
| `SALAM_ARCH_X64` / `_ARM64`                             | `سلام معماری ایکس۶۴` / `آرم۶۴`                   |
| `SALAM_OS` / `SALAM_ARCH`                               | `سلام سیستم` / `سلام معماری`                     |
| `SALAM_VERSION` / `SALAM_GIT_COMMIT`                    | `سلام نگارش` / `سلام کامیت گیت`                  |
| `SALAM_UI_WEB` / `SALAM_UI_NATIVE`                      | `سلام رابط وب` / `سلام رابط بومی`                |
| `defined(X)`                                            | `تعریف‌شده(X)`                                   |

These names are matched the way Persian keywords are, so a ZWNJ, a space, an
Arabic yeh for a Persian one and an Arabic kaf for a keheh are all the same
name: `سلام اشکال‌زدایی حافظه` and `سلام اشکال زدایی حافظه` both name
`SALAM_MEM_DEBUG`. Write whichever reads better.

```salam
اگر سلام سیستم لینوکس:
    سرچاپ سلام سیستم، سلام معماری، سلام نگارش
پایان
```

The two spellings do not mix, and the error names the one you wanted:
`SALAM_OS_LINUX` in a Persian file reports _this file's language writes that
built-in constant as `سلام سیستم لینوکس`_, and the reverse in an English file. Which set
applies is decided per file, by the same language detection the keywords use, so
a Persian program importing English `std/` is fine. Your own `-DNAME` defines
are never translated, in either language.

`SALAM_JS` / `سلام جاوااسکریپت` is the one flag that is only _defined_ on the JS
backend rather than defaulting to false, so test it with `defined` in either
language - `اگر تعریف‌شده(سلام جاوااسکریپت):` - the same as you would in
English. A bare `if SALAM_JS:` is an unknown identifier on a native build.
On the JS backend (`salam build --platform=js` and page scripts) `SALAM_OS` and `SALAM_ARCH`
are both `"js"` and every `SALAM_OS_*` / `SALAM_ARCH_*` flag is false, so an
OS chain falls through to its `else:` there.

Cross-compile by passing an LLVM triple: `salam build app.salam
--target=x86_64-w64-windows-gnu --output=app.exe` (routes through LLVM;
`link dynamic "user32"` → `-luser32`).

**Freestanding kernels.** A `*-none` or `*-salamos*` triple builds without libc,
crt files or `-lm`, and links the small runtime in `std/baremetal`:

```sh
salam build kernel.salam --target=i686-unknown-none \
    --entry=_start --linker-script=linker.ld \
    --link-object=boot.o --output=kernel.elf
```

`--entry` defaults to `_start`; `--link-object` is repeatable;
`--no-freestanding-runtime` leaves every symbol to your own runtime.
In a freestanding build the Salam entry function is emitted as `void main()`
with no `argc`/`argv`, so the boot stub calls `main` directly. The build
defines `SALAM_FREESTANDING`, `SALAM_KERNEL` and `SALAM_OS_NONE`
(Persian: `سلام خودایستا`, `سلام هسته`, `سلام سیستم هیچ`). `std/baremetal`
gives `Halt`, `Exit`, `Out8`, `In8`, `Clear`, `WriteAt`, `SerialWrite`,
`Panic`, `ExitQemu`, `HeapUsed` and `HeapSize`; `println` still works through
COM1, VGA text and the QEMU debug console. `tests/kernel/` is a complete
bootable Multiboot example. A `*-uefi` triple is freestanding but keeps the
UEFI object format. See `docs/FREESTANDING.md`.

---

## 9. Layout DSL (one page language: web, desktop, Android, iOS; shadcn design system)

A `page:` block (either its own `.salam` file built with `salam build --platform=web`,
or embedded after a general program) declares a UI tree. One page language, four
targets, the same file: **web** (HTML, CSS and JS, `salam build --platform=web`),
**desktop** (a native window drawn by Salam, `--ui=native`), **Android**
(`salam build --platform=android`) and **iOS** (`salam build --platform=ios`). Never write HTML, CSS,
Compose, XML layouts or SwiftUI for these: write a `page:`. Elements open with
`:` … `end`; **attributes and style properties are `name = value` pairs** (no
commas needed) written inside the element. Every element, attribute and value has
an English and a Persian name (names may contain spaces: `design tokens`,
`card header`, `طراحی`); the full lists are `docs/LAYOUT_ELEMENTS.md` and
`std/layout/{elements,attributes,values}`, and `salam_layout` in the MCP server
looks a name up. Enum values (`variant = "outline"`) are written in quotes, and
Persian values must be quoted too. **One language per page:** a Persian page
uses only Persian names, an English page only English names, for elements,
attributes, style properties and style keywords (`layout = "ردیف"`, not
`"row"`); the other language is error E301 (element), E302 (attribute or
property) or E303 (style keyword) with `write 'X'` giving the replacement, and
`salam check --fix` applies it. Colours, numbers, units, IDs, content, URLs and
`data x` / `aria x` are never checked.

**Style standard, not CSS.** Salam has its own style vocabulary in the spirit of
QML, defined in `docs/design/UI_DSL.md` and listed with values, defaults and
Persian names in `tools/salam/style-properties.tsv` (site: `/learn/layout/style/reference/`).
Every property works on both targets. Write the standard names and never raw
CSS: there is no `style:` element, no `inline style`, no `global:` rules and no
CSS strings. The web target turns the standard into CSS for you.

```salam
page:
    title = "Cards"
    box:
        layout = "grid"
        columns = repeat(fill, minmax(160, 1fr))
        gap = 12
        padding = 16
        max width = 720
        margin = 0, "auto"
        box:
            padding = 8, 16
            radius = 8
            border = 1, "solid", "#3366aa"
            background = linear(90, #eef4ff, white)
            hover background = "#ffeecc"
            transition = 200ms, "ease out"
            paragraph: color = "#1e3a8a" content = "A card" end
        end
    end
end
```

Vocabulary in short:

- Container: `layout = column|row|grid|stack|flow` (default `column`), `gap`,
  `align` (cross axis), `justify` (main axis: `start center end between around
evenly`), `wrap`, `reverse`, `columns`/`rows` (`200, 1fr`,
  `repeat(fill, minmax(140, 1fr))`), `auto flow`.
- Child: `grow`, `shrink`, `basis`, `align self`, `column`, `row`, `column span`,
  `row span`, `order`, `position = absolute`, `top`/`start`/`end`/`bottom`, `layer`.
- Box: `width`, `height` (length, `fill`, `fit`, `auto`), `min`/`max` versions,
  `aspect ratio`, `padding`, `margin` (1 to 4 values, or `x`/`y`/side names),
  `overflow`, `visible`, `clip`. Every box is border-box.
- Look: `background` (colour, `linear(...)`, `radial(...)`, `image("x.png")`),
  `border = 2, solid, red`, `radius`, `outline`, `shadow = 0, 4, 8, #00000040`,
  `opacity`, filters (`blur`, `grayscale`...), transforms (`translate`, `rotate`,
  `scale`, `skew`, and 3D `tilt = x angle, y angle, distance`, Persian `شیب`),
  `cursor`.
- Text (inherited): `color`, `font`, `font size`, `font weight`, `italic`,
  `line height`, `text align`, `decoration`, `max lines`, `ellipsis`.
- Motion: `transition = 200ms, ease out`, `transition properties`.
- States prefix any style property: `hover`, `focus`, `focus within`, `active`,
  `disabled`, `checked`, `invalid`, `placeholder`, `selection`
  (`hover background = #ffeecc`).
- Values: bare numbers use the natural unit (pixels, milliseconds, degrees);
  `50%`, `12px`, `1.5em`, `1fr`, `200ms`, `45deg`; comma lists (`padding = 8, 16`);
  `[...]` groups (`shadow = [0, 4, 8, black], [0, 1, 2, red]`); length sums
  (`100% - 20`); colours unquoted (`red`, `#3366aa`, `rgb(...)`, `hsl(...)`,
  `mix(red, blue, 30%)`, `light dark(white, black)`); any Salam expression
  (`width = w`, `gap = n * 2`). Persian names and keywords work everywhere.

Old CSS-only names (`display`, `flex wrap`, `grid template columns`,
`box sizing`, `border radius`, `box shadow`, `font family`) are not part of the
standard: both the web and the native build reject them with error E170,
which names the standard form when there is one. Use the standard form.

```salam
//! mode: layout | title: Web page        // optional editor directive
page:
    title = "My Page"
    lang = "english"                       // or "en"
    dir = "left to right"                  // or "ltr"
    header:
        background = "blue"
        color = "white"
        padding = 24px
        heading: size = 1 content = "Welcome to Salam" font size = 32 end
    end
    box:                                   // generic container (div)
        padding = 20px
        paragraph: content = "Generated from Salam." end
    end
    form:
        id = "contactForm"
        input: id = "name" type = "text" required = true end
        button: type = "submit" content = "Submit" end
    end
end
```

**Web and native targets.** Pages are built for the web by default.
`salam run page.salam --ui=native` (and `salam build ... --ui=native`) runs
the same page in a native window drawn by Salam (`std/gui/ui`,
`docs/design/UI_DSL.md`). Only web metadata (SEO, `meta`, `head link`) is web
only. The rule: handlers only change state, never the
page. State is mutable globals plus variables declared with a plain
`name := value` line at the top of a `component` body or of the page block
(Persian `شمار := ۰`; there is no keyword). The compiler classifies each one
by use: written somewhere (assignment, `++`, `push`, a handler, a callback)
and shown by the view (attribute, text, `if`, `each`, a value passed to a
child component) is state, kept per instance and re-rendered when written;
written but never shown is an instance variable (kept, never re-renders);
never written is a derived value worked out again each time the instance
runs, so `label := "Hi " + name` follows `name`. A variable neither read nor
written gets a warning. The compiler marks every write and re-runs only the
scopes that read what changed: a component instance re-runs as a whole,
outside components an element, `if` or `each` that reads state re-runs
alone, a child re-runs when only its parameters change, and a handler that
changes nothing costs no re-render. Every `each` in a page or component needs a
key (see below), and with it each component instance keeps its variables when
rows are inserted, removed or reordered. Writes it cannot see (inside another
package, through a pointer or a second name for a Vector) need
`ui.Invalidate()`; `ui.ScopeRuns()` counts re-runs for tests. A handler
that needs its event takes `(e: ui.Event)` (`e.key`, `e.code` for
shortcuts, `e.ctrl`, `e.shift`, `e.value`, `e.checked`, `e.text`, `e.local_x`,
`e.Prevent()`, `e.Stop()`), the same on web and native. Facts of an element are state too, both ways: `focused = editing`, `in view = seen`, and
`paused = stopped` on `video`/`audio` (a condition such as `focused = cur == i`
goes one way); events `view enter`/`view leave`. Numbers too: `scroll top`/`scroll
start` (box or `page:`), `selection start`/`selection end` (bytes, text field),
`play position`/`volume` (f64, media). `open = asking` on `dialog`, `alert dialog`,
`sheet`, `drawer`, `details` opens, closes and follows (a question before an
action). The window is read with `page.width`, `page.height`, `page.compact`,
`page.dark`, ... anywhere in a page (read-only, redrawn on resize). Prefer them
to `ui.ById`. A written
variable needs a visible type: a literal, a typed parameter or
`value as Type` (`items := Vector {} as Vector<str>`). It works on the web
too, in the page block built by `salam build --platform=web`: each instance renders
itself in the page script, after a handler re-renders only the instances
whose state it wrote, and patches their DOM in place (focus, typed input
values and keyed rows survive). On the web a component with variables may
sit inside `each` (they follow the row's key) and the page block may read
mutable globals; a handler inside `each` cannot read the row's loop
variable there, so declare `label := name` in the row's component and read
that.

**Row keys (E292).** Every row that an `each` renders in a `page:` or a
`component` must have a key: `key = i` or `key = item.id` (Persian `کلید`).
It applies to every target (static web, reactive web, SSR, native, mobile).

```salam
mut names := Vector {} as Vector<str>

func add_name():
    names.Push("name " + names.Len())
end

component Row(label: str):
    item:
        content = label
    end
end

page:
    button:
        click = add_name
        content = "Add"
    end
    list:
        each i, name in names:
            item:
                key = i
                content = name
            end
        end
        each other in names:
            Row:
                key = other
                label = other
            end
        end
    end
end
```

- A row is each element or component use written directly in the loop body,
  including those inside `if` / `else`: every branch that renders needs its
  key, and so does each row when one turn renders several. The first row's key
  identifies the turn.
- The value must use the loop's item or index (`i`, `item.id`, `"row-" + item`).
  A constant such as `key = "row"` is E292 (text in quotes is never filled with
  the loop variable), and `id` or `data-key` do not count. A key on an element nested inside the row does not count either.
- A nested `each` needs its own keys, built from its own item or index. When a
  loop body holds a nested `each` directly, its rows are the rows of the inner
  loop; elements written beside it still need the outer key.
- On a component use inside a loop, `key` is the row key: it is written on the
  elements the component renders. A component that declares its own `key`
  parameter receives the value as before, and it is the row key too. Outside a
  loop `key` on a use is still an unknown parameter.
- A loop body that renders no element (only attribute lines) is E292: wrap the
  content in an element.
- `salam check --fix` adds `key = <index>` to each row, and an index to the
  `each` header when there is none, which keeps the old by-position behaviour.
  Prefer an identifier of the item when rows move.
- `each` in a `func` or a handler is ordinary code and needs no key.
  `each` is the only loop a page or component body allows.

A `pub component` with an English name must be PascalCase (`MyCard`: capital first letter, no `_`), else E290; Persian names are exempt.

A component without parameters has no parentheses: `component App:` (Persian
`بخش برنامه:`). With parameters it is `component App(a: str):`. Empty
parentheses, `component App():`, are error E270. Uses stay `App:`.

**Page projects: routes, rendering, server funcs.** When the entry file is
`main.salam`, the `pages/` folder next to it is the route table, one file per
route and exactly one `pub component` in each (E282). `index.salam` is the
folder, `name.salam` a segment, `[id].salam` the parameter `id`, `[[id]].salam`
an optional one, `[...rest].salam` the rest of the path, `_404.salam` the
fallback and `_layout.salam` a component with an `Outlet` that wraps its
folder and below (E283 without one). A guard is the first line of the component
body, `page.Guard(condition)` (a false guard skips the route, a layout's guard
covers its folder; `guard = x` is E268). After it come the settings `title` and
`route = "/..."`, which replaces the path from the filename (Persian
`صفحه.نگهبان`, `عنوان`, `مسیر`); a layout takes only the guard. There is no
`routes:` block and no `redirect` setting. Navigate with `Link: to = "/p"` and
in code with `page.route.GoTo(path)`, `Redirect`, `Back`, `Forward`; read
`page.route.path`, `page.route.Param("id")`, `page.route.Query("q")` (Persian
`صفحه.مسیر.برو`, `هدایت`, `عقب`, `جلو`, `نشانی`, `پارامتر`, `مقدار پرسمان`).
File errors: E280 same route twice, E281 `[id]` without that parameter, E284
bad filename. Page project layout: `components/` holds the `pub` components
(every `.salam` file in it, recursively, imports its `pub components` by name,
no `include`; an `animation` there is read too, even in a file with no
component), `pages/` holds the routes, and everything else is included
explicitly, in one of two ways. A component file elsewhere needs the line
`include = "ui/price_card.salam"` inside the `page:` block or a component
body (Persian `بگنجان`; the path is relative to that file). Functions come from a top-level
`include "lib/format.salam"` in `main.salam`, without `=` (Persian `فراخوانی`):
the file starts with `package format` (the filename), only its `pub` names are
visible, and they are used as `format.Money(n)`. The `=` form does not load
functions and the top-level form does not import components. Without a
`components/` folder nothing is imported by name. A `pub component` name used
outside that rule is the unknown element error E111 with a hint to move it to
`components/`. Two `pub` components with one name across `components/`,
`main.salam` and `pages/` are E291. `server/` and `stores/` are read the same way (no `include`): their
declarations join the entry program, so server funcs, structs, globals and
`pub` funcs are used by name, and a func without `pub` stays private to its
file; a component or `page:` there is E307. Write every page project in this
one shape, whatever `web` says in `salam.toml` (`static`, `spa` or `ssr`, the
only difference between the three): `main.salam` holds the `page:` frame
around `Outlet`, routes go in `pages/`, one `pub component` per file named
after it in `components/`, server funcs in `server/`, shared state and the
funcs that change it in `stores/`. Warnings point at code in the wrong place:
W307 server func outside `server/`, W308 component in `main.salam`, W309 file
in `components/` not named after its one pub component, W310 helper component
in a route file, W311 mutable global in a page or component file. Router
settings live in `salam.toml` `[web]`: `router = "history"|"hash"`, `base`,
`server` (a different `mode` in `page:` is E264; `hash` with `ssr` is E310).
`salam new page|component|server|store NAME` writes a starter file, and
`salam fix --structure` moves misplaced server funcs, components and page
state into those folders (it fixes W307, W308, W310, W311).
A component reads server data with `data := load(Forecast(city))` (Persian
`بارگذاری`), never a bare call, which is W319: `data` is a `load.State<T>` with
`loading`, `ready`, `error` and `value` (Persian `در جریان`, `آماده`, `خطا`,
`مقدار`). The browser fetches without blocking and re-renders when the answer
arrives; ssr sends the answer in the page. The argument must be one direct
call of a server func (E308) that returns a value and does not throw (E309).
Handlers still call server funcs directly to change data, and every `load`
fetches again after that. Calls into `web.browser`
belong in `mount` or a handler, never in the render body of a component
(W320): a server render has no browser. `salam check` notes W328 for
`router = "hash"` (it rules out `ssr`).

```
main.salam
pages/index.salam         pub component Home
pages/product/[id].salam  pub component Product(id: int)
components/card.salam     pub component Card(title)
components/shop/badge.salam
ui/price_card.salam       page: include = "ui/price_card.salam" end
lib/format.salam          include "lib/format.salam" in main.salam
```

`salam build --platform=web --ssr[=DIR]` writes `DIR/server` (a native program) and
`DIR/public`; run it with `PORT` and `HOST` (default 8080 and 127.0.0.1).
`salam serve --render` builds, runs and rebuilds on save. The server answers
every route with finished HTML and your `_404`, embeds `<script
type="application/json" id="__salam">` and the browser hydrates the regions
in place. `mode = hash` and a user `main` are refused with `--ssr`.

`server func Name(args): T:` (Persian `سرور تابع`, after `pub`) is a function
that runs only on the front server and calls the backend over HTTP; its body
never reaches the browser or a native app, which get a stub that posts to
`/_salam/fn/Name`. Parameters and result must be JSON types (E285: no
pointers, references or closures), top level of the entry file only (E287), one per name (E288).
Read secrets with `env.Get` inside it; using `env` from browser code is E286.
A body that imports `db`, `fs`, `os`, process or router warns W280 unless
`salam.cfg` has `allow_backend = true`. A static build that can reach one is
E289 unless the page sets `server = "https://front.example.com"` (Persian
`سرور`). `ssr.Request()` gives the current request; keep the function thin.

**Components talking to each other.** A parent passes a function as a
parameter and the child calls it from a handler:
`component Counter(change): ... click = (): count++ change(count) end ...`,
used as `Counter: change = (v: int): sum += v end end` (or `change = fn_name`).
A callback the parent did not pass is skipped. For news that should travel
further, the child writes `emit("saved", value)` (Persian
`برانگیز("ذخیره"، مقدار)`) and a use site handles it with
`saved = (v: T): ... end` (Persian `ذخیره = ...`); the event goes to
the nearest handler, then to every level above up to a `saved` line at the
top of the page block, until a handler calls `stop()` (Persian `بایست()`).
Handlers take one typed parameter or none. Both are resolved at compile time
and work natively and on the web; the writes in a handler mark the instance
that owns the state, so only the instances that changed re-run. Put the
statements of a handler on separate lines when a call follows a value
(`picked = n stop()` reads `n stop` as one name).
`salam check page.salam --ui=native`
reports what a native window cannot show: E165 for things that need a browser (`script`, `style`, `iframe`,
`embed`, `object`, `template`, `slot`, `svg`, `math`, `inline style`,
`contenteditable`, `popover`, ...) and W166 for web metadata it ignores
(`meta`, `head link`, `base`, `noscript`, `srcset`, `loading`, `rel`,
`target`, `data *`, microdata, form `action`/`method`). Keep one page for
both by wrapping those parts in `if SALAM_UI_WEB:` (`اگر سلام رابط وب:`);
`SALAM_UI_NATIVE` (`سلام رابط بومی`) is its opposite. Both fold at compile time
like `SALAM_OS_LINUX`.

**Elements** (`std/layout/elements/`, one `LayoutElement` const per element or
context variant): every current HTML element, with the full list, Persian
names and placement rules in `docs/LAYOUT_ELEMENTS.md`. Common ones: `box`
(div), `paragraph`, `heading` (`size = 1..6`, required), `span`, `link`, `image`
(img), `list`/`ordered list`/`item`, `table`/`row`/`column`, `form`, `input`,
`select`/`option`, `input` (`type = "textarea"` is the multi-line box), `button`, `label`, `video`/`audio`/`source`,
`figure`, `details`/`summary`, `dialog`. Many elements also accept their HTML tag
name (`div`, `img`, `li`, ...), except the table parts that come from
context: write `header`/`main`/`footer` and `column` inside `table`, never
`thead`/`tbody`/`tfoot`/`th`/`td`. Headings and links have exactly one name
each: `heading` (`سرتیتر`) with `size` (`اندازه`) from 1 to 6, and `link`
(`پیوند`). `h1` to `h6` and `a` are error E305, a heading without `size` is an
error, and a size outside 1 to 6 is E306.

The same name can mean different tags by context. Inside `table`, `header`,
`main` and `footer` become `<thead>`, `<tbody>` and `<tfoot>`. `column` is `<th>`
inside a table header row (or with `heading = true`) and `<td>` everywhere else.
A plain `table: row: column:` emits `<table><tr><td>` with no implicit tbody.

**Attributes are scoped per element.** The same Salam name maps to the right HTML
name for each element: `url` is `href` on `link`/`head link` and `src` on
`image`/`iframe`/`script` (`source`, `href`, `src` and `نشانی` are aliases).
Global attributes (`id`, `class`, `title`, `lang`, `dir`, `hidden`, `tabindex`,
`role`, `content`, `repeat`), ARIA (`aria label` ... and any `aria <name>`), data
attributes (`data view`, or any `data <name>` which becomes `data-<name>`),
and every `on<event>` handler work on all elements. Style properties come from
the standard vocabulary above, with state prefixes (`hover color = red`).

**Style values are checked.** Every standard property validates its value
(keyword, length, number, time, angle, colour, list shape) at compile time, with
a message that shows the expected form: `border = 2, solid, #3366aa`,
`transition = 200ms, ease out`, `radius = 8`. Persian names and keywords work:
`چیدمان = ردیف`, `شکاف = 8`. A string is parsed with the same syntax
(`color = "red"` equals `color = red`). A wrong value is an error.

**Values are expressions.** An attribute value can use constants, operators
and parentheses, and a static layout folds it at compile time:
`box: content = 4 * 10 end` prints `40`; `title = SITE + " | Home"` reads a
global `const`; `width = WIDE`, `margin = -5`, `size = N > 3 ? 2 : 3`.
Word operators (`and`, `or`, `not`, `و`, `یا`) need parentheses:
`content = (A and B)`. Write subtraction with spaces (`a - b`). A static layout cannot read a
variable or call a Salam function (E129); a bad fold (division by zero,
overflow, `true + 1`) is E130. A constant named like a value word
(`const red := ...` then `color = red`) wins, with W131.

**Runtime layouts.** `page:` is a static page built at compile time. A
_named_ layout with typed parameters is a runtime page: the compiler builds
the whole document and its CSS at compile time and turns the layout into a
`pure func Name(params): str` that only fills in escaped values. There is no
template interpreter. Call it like any function, e.g. from a router handler:

```salam
import net.http
import rand

component Card(title: str, n: int):          // typed component: also Card(...) -> str fragment
    box: heading: size = 3 content = title end end
end

layout Home(user: str, lucky: int, items: Vector<str>, admin: bool):
    title = "Hi " + user
    paragraph: content = "Lucky number: " + lucky end
    if lucky > 50:
        paragraph: content = "Big!" end
    else:
        paragraph: content = "Small" end
    end
    list:
        each i, it in items:
            item: key = i content = i + ": " + it end
        end
    end
    input: type = "checkbox" checked = admin end   // bool attribute toggled at runtime
    Card: title = user n = lucky end
end

func home_h(ctx: i64):
    http.Html(ctx, Home(http.Query(ctx, "name"), rand.IntN(100) as int, items(), false))
end
```

Rules, all checked at compile time:

- The layout function is `pure`: no I/O, network, random numbers or global
  writes inside the UI (E012). Fetch data in the handler and pass it in.
  Reading a `Vector`/`HashMap` parameter is fine (`len`, `is_empty`, `get`,
  `first`, `last`, `xs[i]`, `has`, `GetOr`, `size`, `each x in xs`); a
  method that changes it (`push`, `pop`, `set`, `put`, `remove`, `ref`) is E012.
- Text and attribute values are always HTML-escaped; there is no raw-HTML type.
- A runtime value for a URL attribute must be a `web.Url`, and a runtime CSS
  value must be a `web.Color`, a `web.Length` or a number (E135). Build them
  with `web.ParseUrl(s, ok)`, `web.ParseColor`, `web.ParseLength`, `web.Px(n)`,
  `web.Rgb(r, g, b)`. Their fields are private, so they cannot be forged (E017).
- A literal `null` or an empty optional value (`T?`) on an attribute or style
  leaves it unset: no HTML attribute, no style, no text, on web and native, and
  it updates when the value changes. On a required attribute (`url` of `link` and
  `image`) a literal `null` or an optional value is E300; use `.UnwrapOr(d)`,
  `.Unwrap()` or `.value` inside `if x.IsSome():`.
- Enum-like attributes, `heading size` and state styles
  must be known at compile time (E132); pick between fixed variants with
  `if`. `if`/`each` need a runtime layout (E133). A fixed `id` inside `each`
  would repeat (E134). A runtime font `url` needs a static `type`.
- Typed components can be called directly (`Card("x", 1)`) and return their
  own `<style>` plus HTML, with class names prefixed by the component name.

**Fonts.** `font`/`قلم` declares a web font and emits only a CSS `@font-face`
rule, never an element. It sits directly under `page`; `name` and `url`
(`source`, `منبع`, `نشانی`) are required. `type` (`ttf`, `otf`, `woff`,
`woff2`, `ttc`) is optional: without it the compiler reads the extension from
the URL, then the magic bytes of a local file next to the source. A remote URL with
neither is E126, and a type that disagrees with the extension or the file is
E127. The compiler never fetches over the network. Optional: `weight`
(`300`, `"100 900"`), `style` (`italic`), `display` (`swap`), `range`
(`"U+0600-06FF"`). Several space-separated URLs become a fallback chain.

```salam
page:
    font: name = "Estedad" url = "fonts/Estedad.woff2" display = "swap" end
    box: content = "hi" font = "Estedad", "sans" end
end
```

**Safety.** URL-typed attributes reject `javascript:`, `vbscript:` and any
`data:` that is not image/font/audio/video. Style values are parsed by the
standard, so they cannot carry raw CSS or markup.

**Everything is checked at compile time**:

| code        | meaning                                                                       |
| ----------- | ----------------------------------------------------------------------------- |
| E004 / E117 | wrong direct parent / missing required ancestor (`item` outside `list`)       |
| E005        | missing required attribute (`link` and `image` need `url`)                    |
| E018        | value has the wrong type (URL, int, uint, float, color, date, MIME type, ...) |
| E111 / E112 | unknown element / unknown attribute, with "did you mean"                      |
| E113 / E114 | attribute not allowed on this element / given twice                           |
| E115 / E116 | child not allowed here / forbidden anywhere inside (link in link)             |
| E118 / E119 | void element with children / element that cannot hold text                    |
| E120        | element allowed only once (`main`, table `header`)                            |
| E121 / E122 | `for`/`aria controls` point at a missing id / duplicate id                    |
| E123        | a std generator (`std/layoutgen`) failed to compile or run                    |
| E125        | element must come first (`caption` in `table`, `legend`, `summary`)           |
| E126 / E127 | font type cannot be detected / declared type disagrees with the file          |
| W128        | a local font file is missing next to the source                               |
| E129 / E130 | value not known at compile time / a constant expression that cannot fold      |
| W131        | a constant hides a layout value word of the same name                         |
| E132 / E133 | value must be static here / `if`/`each` in a static layout                    |
| E134 / E135 | fixed id inside `each` / runtime value of an unsafe type for this attribute   |
| E136        | one `class` given different styles on two elements                            |
| E300        | null or an optional value on a required attribute                             |
| W124        | the schema in `std/layout` itself has a problem (a std bug, not yours)        |

Void elements print `<img ...>` (never `/>`). `salam build --platform=web` exits non-zero
and writes no files on any of these errors.

**Generators.** Most elements use the data-driven default generator. A
`generator` field on an element or on an enum value picks a std generator: a
plain Salam function in `std/layoutgen` that takes a `layoutgen.Node` and returns
a `layoutgen.Output { html, css, js, head, shared_css, shared_js }`. Example:
`input: type = "jalali date" end` emits `<input type="text" class="elm_1">` plus
the JS that validates and normalises Jalali dates. The schema format is
documented in `docs/LAYOUT_SCHEMA.md`.

Build for the web: `salam build page.salam --platform=web` → `page.html` + `page.css` +
`page.js`; `--inline` → one self-contained HTML file; multiple files → per-page
HTML with merged `style.css`/`script.js`. Run natively:
`salam run page.salam --ui=native`.

`salam --help` prints a short command list, `salam help <command>` the options of one command and `salam help all` everything.

**Commands per target** (all verified against `salam help all`):

| target  | command                                                                                                                                                                                                                    |
| ------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| web     | `salam build page.salam --platform=web [--inline]`, `salam serve page.salam` (live reload); `script: src=` programs are compiled into the build                                                                            |
| desktop | `salam run page.salam --ui=native`, `salam build page.salam --ui=native`, `salam check page.salam --ui=native` (E165/W166 list what a window cannot show)                                                                  |
| Android | `salam build --platform=android app.salam -o DIR -- [--id ID] [--name LABEL] [--icon PNG] [--abi LIST]`, and `salam run` instead of `build` to install and start it (needs the Android SDK, NDK and JDK; `docs/MOBILE.md`) |
| iOS     | `salam build --platform=ios app.salam -o DIR -- [--device] [--id ID] [--name LABEL]` (needs a Mac with Xcode; `docs/design/MOBILE.md`)                                                                                     |

A mobile app is the desktop native page packed with a prebuilt host shell, so
a page that passes `salam check page.salam --ui=native` is the one to ship to a
phone. `salam run` on a phone still uses the interpreter.

### Design system (shadcn, opt in)

No design system is applied unless you ask. The active design is, in order:
the page's `design = "shadcn"` (Persian code: `طراحی = "شد سی ان"`), then the
project default in `design.toml` or the `[design]` table of `salam.toml`, else
none (same as `design = "none"`). The shadcn/ui look (new-york style) is generated by the std package `layoutgen` as CSS (and a
little JS for behaviour) when the page is built for the **web**; only the
elements a page uses add CSS, and every rule has zero specificity (`:where()`),
so a style written on the element always wins. With `design = "none"` the
components keep their behaviour (open and close, keyboard, ARIA, events) and
a minimal look. Native and mobile builds accept the same page; the shadcn CSS
is a web output today. Reference: `docs/design/DESIGN_SYSTEMS.md` plus
`design-forms.md`, `design-display.md`, `design-overlay.md`,
`design-extras.md`; site lessons 52 to 56 at `/learn/layout/design/`.

```salam
page:
    design = "shadcn"                      // or "none"; no design if left out
    title = "Pricing"
    theme = "auto"                         // auto, light, dark; also on any element
    palette = "zinc"                       // neutral, zinc, stone, slate, gray
    design tokens = "primary: #2563eb; dark primary: #60a5fa; radius: 0.5rem"
    card:
        card header:
            card title: content = "Pro" end
            card description: content = "Per month" end
        end
        card content:
            paragraph: content = "Ten users" end
        end
        card footer:
            button: variant = "outline" size = "sm" content = "Choose" end
            theme toggle: end
        end
    end
end
```

Settings on `page`: `design` (`shadcn`, `none`; Persian `طراحی`), `theme`
(`پوسته`), `palette` (`پالت`), `design tokens` (`توکن های طراحی`). Tokens are the
shadcn variables (`background foreground card popover primary secondary muted
accent destructive border input ring radius chart-1..chart-5 sidebar-*`,
`font-sans`, `font-mono`): a bare name sets light and dark, `dark name` or
`light name` one side. Variants are one-word attributes written in quotes:
`variant = "destructive"`, `size = "lg"`. `button`: `variant` default,
destructive, outline, secondary, ghost, link; `size` default, xs, sm, lg, icon,
icon xs, icon sm, icon lg.

Components by group, each with the parts it nests (the exact names, English and
Persian, are in `docs/LAYOUT_ELEMENTS.md`):

- Forms: `input`, `text area`, `label`, `select`, `select box`, `combobox`,
  `switch`, `toggle`, `toggle group`, `radio group`, `field`, `field label`,
  `field description`, `field error`, `field set`, `input group`,
  `button group`, `input otp`, `keyboard`.
  `switch: name = "wifi" checked = true end`.
- Display: `card`, `badge`, `alert`, `separator`, `progress`, `meter`,
  `skeleton`, `spinner`, `avatar`, `aspect ratio`, `table`, `typography`,
  `empty`, `entry`, `breadcrumb`, `pagination`, `scroll area`.
  `badge: variant = "secondary" content = "New" end`.
- Overlay: `tabs` (`tab list`, `tab trigger`, `tab content`), `accordion`,
  `collapsible`, `dialog`, `alert dialog`, `sheet`, `drawer`, `popover`,
  `tooltip`, `hover card`, `dropdown menu`, `context menu`, `menubar`,
  `navigation menu`. Open a dialog with `open = state`, or with
  `button: opens = "dlg" end` and `closes = true`.
- Extras: `toaster` (`button: toast = "Saved"`), `command`, `calendar`,
  `date picker`, `carousel`, `resizable`, `sidebar provider` and the sidebar
  parts, `chart`, `theme toggle`.

Persian: `صفحه:` with `طراحی = "شد سی ان"` (`هیچ` for none; Persian values are
their own words, ask `salam_layout`), `کارت:`, `سربرگ کارت:`, `عنوان کارت:`,
`محتوای کارت:`, `دکمه:` with `گونه = "ثانویه"` and `اندازه = "کوچک"` (values are
quoted Persian words).

---

## 10. Tooling & verification

```sh
salam check app.salam                   # all of build before code generation, imports included: the fast loop after every edit
salam check components/card.salam       # page project: one file and what it uses; check main.salam before you finish
salam check app.salam --switch-lint=warn   # also flag if-chains that could be a switch (W145; off by default)
salam explain E013                      # what a diagnostic code means and how to fix it (also --lang=fa, --list)
salam run app.salam --backend=vm      # run with the interpreter (pure compute, no C toolchain)
salam run app.salam                     # build + run, keep nothing
salam build app.salam --output=app      # native executable (add --keep-temp to inspect the C)
salam obj app.salam                     # object file only
salam build app.salam --target=<triple> # cross-compile via LLVM
salam build page.salam --platform=web [--inline]# layout DSL → web page (run/build a window with --ui=native)
salam format app.salam                  # reformat in place (--check to verify; --lang=fa for Persian)
salam sql check src --schema=db/      # check every SQL query in .salam/.sql files against the schema
salam sql generate q --schema=db/ --output=gen/store.salam   # typed query functions from annotated .sql
salam new name                          # scaffold a project: name/main.salam + salam.toml
salam serve [dir] [--port=N]            # serve a folder over HTTP
salam serve --config=web.salam [--test] # several sites from one config (std/net/httpd); --test only checks it
salam init                              # here if empty (git files, .DS_Store, README, LICENSE ignored), else ./<name>
salam new name --desktop                # a desktop app with a web interface (gui.webview, docs/DESKTOP.md)
salam bundle [dir] [--target=T] [--format=a,b]  # installers from the [app] table of salam.toml
salam add github.com/owner/repo         # add a GitHub package (import "github.com/owner/repo"); remove/update/deps too
salam install github.com/owner/tool     # build a program into ~/.salam/bin; salam search <word> finds packages
salam update / salam update pkg@latest  # same-major updates by default; uninstall, deps clean too (docs/PACKAGES.md)
salam build --lib[=static]              # .so/.dylib/.dll (or .a) + NAME.h from the entry file's export: block
salam memcheck app.salam                # run under Valgrind if installed, else build with AddressSanitizer
salam profile app.salam -- ARGS         # Linux perf: flame graph SVG and hottest functions (docs/PROFILING.md)
salam version                           # print the compiler version (--version and -v work too)
salam upgrade [X.Y.Z] [--check]         # upgrade salam and std/ to the newest release (or X.Y.Z)
salam upgrade-std [REF] [--check]       # update only std/ from GitHub (main, or a branch/tag/commit); the compiler stays
salam inspect app.salam --emit-tokens | --emit-ast | --emit-symbol   # dump a stage as XML
```

### Installing the compiler

The newest release is whatever
<https://github.com/SalamLang/Salam/releases> lists (v0.6.2 when this was
written). Linux and macOS: `{ curl -fsSL https://raw.githubusercontent.com/SalamLang/Salam/refs/heads/main/install.sh || wget -qO- https://raw.githubusercontent.com/SalamLang/Salam/refs/heads/main/install.sh; } | sh`
(add `-s -- --version X.Y.Z` after the final `sh` to pick a release). Windows,
in Command Prompt or PowerShell: `powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/SalamLang/Salam/refs/heads/main/install.ps1 | iex"`.
Then `salam version`, and `salam upgrade` later. The standard library ships
with the compiler; `salam upgrade-std` refreshes just `std/` from GitHub, tries
it with your compiler first, and keeps the old folder as `std.prev`.

### Download links for people

Everything is published on GitHub and the site links to the same files:
releases at <https://github.com/SalamLang/Salam/releases>, the compiler page at
<https://www.salamlang.ir/install/> and the desktop agent page at
<https://www.salamlang.ir/agent/> (English under
<https://en.salamlang.ir/>).

A direct file is
`https://github.com/SalamLang/Salam/releases/download/v<version>/<file>`. File
names carry the version, so `releases/latest/download/<file>` does not work for
them. Check the release and its asset list before giving a URL: `VERSION` is
the version in development, not the last release (`VERSION` says 0.6.3 while
the newest release is v0.6.2), so never build a URL from it alone. When you
cannot check, give the releases page and name the asset.

- Compiler: Linux `x86_64` and `aarch64` have `.tar.gz`, `.zip`, `.deb` and
  `.rpm`; Linux `i686` has `.tar.gz`, `.zip` and `.deb` (no rpm); Linux
  `x86_64-musl` (Alpine) has `.tar.gz` and `.zip`; `macos-arm64`,
  `windows-x86_64`, `windows-arm64` and `windows-i686` have `.tar.gz` and
  `.zip`.
- Desktop agent: Windows `x86_64` and `i686` have `-setup.exe`, `.msi` and the
  portable `.exe`; Windows `aarch64` has `-setup.exe` and the portable `.exe`;
  macOS has `-macos-universal.dmg`, `-macos-arm64.dmg`, `-macos-x86_64.dmg`
  and `.zip`; Linux `x86_64` and `aarch64` have `.AppImage`, `.deb` and `.rpm`;
  Linux `i686` has `.deb` and `.rpm`.
- Android: `salam-<version>-android-universal.apk`. Newer versions publish it
  in their own release, tag `android-v<version>`, so the download path is
  `releases/download/android-v<version>/salam-<version>-android-universal.apk`;
  older ones carry it in the `v<version>` release or not at all (v0.6.2 has
  no APK): check the assets first and point to the releases page when it is
  absent.

Every published file has a `.sha256` beside it, and the agent release also has
`salam-agent-<version>-SHA256SUMS` and `-SHA512SUMS`.

### What Salam can do

Before calling anything impossible, look in `tests/`, `std/` and `docs/`:

- `salam help` lists every command: `build`, `check`, `test`, `obj`, `llvm`,
  `js`, `web`, `serve`, `bundle`, `run`, `new`, `init`, `add`,
  `remove`, `update`, `deps`, `install`, `uninstall`, `search`, `format`,
  `doc`, `translate`, `page`, `debug`, `memcheck`, `profile`, `inspect`, `lsp`
  (language server), `dap` (debug adapter, not on Windows yet), `cli`,
  `upgrade`, `version`, plus the two SQL commands (schema check and typed
  query generation).
- Targets: LLVM is the default backend when the compiler includes it
  (the release builds for Linux, macOS and Windows), the C backend
  (`--backend=c`, through tcc, gcc or clang) otherwise; Windows on Arm
  defaults to the native backend. `--target=<triple>` cross-compiles with
  `build`, `run` and `obj`; `salam llvm` emits LLVM IR (32-bit aware,
  `docs/PLATFORMS.md`); `--backend=native` writes machine code itself for
  x86-64, i686, AArch64, 32-bit ARM and RISC-V 64 Linux, x86-64, i686 and
  AArch64 Windows, and x86-64 and arm64 macOS (`docs/NATIVE_BACKEND.md`); `--target=wasm32-wasi`
  builds WebAssembly; `salam build --platform=js` and `salam build --platform=web` target browsers;
  `--target=<arch>-unknown-none` with `--entry`, `--linker-script` and
  `--link-object` builds freestanding kernels (`docs/FREESTANDING.md`).
- Beyond the terminal: `gui.webview` for desktop apps (`docs/DESKTOP.md`,
  `salam new name --desktop`, installers with `salam bundle`),
  `std/gui/raylib` for games, the layout DSL (`salam build --platform=web`), the
  `android/`, `ios/` and `compiler/mobile/` projects.
- Servers: `net/http` + `net/router`, middleware, cookies, sessions, swagger,
  validation, `net.ssr` (server functions at `POST /_salam/fn/<Name>` with
  origin and token checks, `ssr.Request()`, a page renderer hook), `salam serve --config` (virtual hosts, redirects, FastCGI PHP
  backends), `net.http2`, `net.websocket`, `grpc`, `graphql`, `net.proxy`, and
  the `db.*` drivers.
- Data and ML: `ml`, `tensor`, `nn`, `autograd`, `onnx`, `gguf`, `opencv`,
  `image`, `matrix`, `excel`, `stats`.
- `tests/en` is the living feature index, mirrored by `tests/fa`:
  `apps` (21 projects such as `httpbench`, `crawler`, `blogapi`, `jsonapi`,
  `swaggerapi` and the four Workers apps, plus about 40 standalone programs),
  `basics`, `features`, `types`, `stdlib`,
  `interop`, `data`, `db`, `games`, `cross`, `llvm`, `js`, `page`, `desktop`,
  `opencv`, `raylib`, `ssh`, `ssl`, `tls`, `packages`, `project`, `fmt`,
  `lint`, `errors`, `repl`, `api`, `webview_cef`; also `tests/kernel`,
  `tests/lsp` and `tests/fixtures`.

### Testing: `salam test`

`salam test` finds and runs every `*_test.salam` and `*.test.salam` file under the folder, in
parallel, each in its own process. Most of this needs a release newer than 0.7.6. The complete
document is `docs/TESTING.md`; the course is at `/learn/testing/`.

```salam
import testing

func double(x: int): int:
    ret x * 2
end

func test_double():
    testing.AssertEq(double(4), 8)
    testing.AssertEq(double(0), 0, "zero")
end

func test_rows() throw:
    rows := [1, 2, 3]
    try testing.RequireEq(len(rows), 3)
    testing.Run("first row", (): testing.AssertEq(rows[0], 1) end)
end
```

- **Where**: in the same file as `main` (run it by name: `salam test app.salam`; `build` and `run`
  drop the tests), beside the code as `calc_test.salam` with `include calc "calc.salam"`, or in
  `tests/`. Never write a `main` next to `test_` functions just to call them. A file with `main` and no
  tests is run as a whole program.
- **Names**: `test_x` (`آزمون`), `bench_x` (`محک`), `fuzz_x(text: str)` (`فازینگ`), `setup`
  (`آماده سازی`) and `teardown` (`پاک سازی`), once per file. No parameters, no result. Only
  `test_` and `fuzz_` functions may be `throw`; an uncaught error fails the test.
- **Assert, the test goes on**: `AssertEq(got, want) AssertNe AssertLt AssertLe AssertGt AssertGe`
  (numbers, `str`, `char`, `bool`; not structs, enums or Vectors: use `AssertTrue(a == b)`),
  `AssertNear(got, want, tol)` for floats, `AssertLen(v, n)` and `AssertEqVector(got, want)` for a
  `Vector` (an array literal `[1, 2]` is not one), `AssertContains(text, part) AssertNotContains
AssertStartsWith AssertEndsWith AssertTrue AssertFalse AssertMsg(cond, text) AssertNil
AssertNotNil AssertGolden(name, got)`. The last argument of `AssertEq` and the other new ones is
  an optional label. `got` comes first, `want` second.
- **Stop the test**: `try testing.RequireEq(...)`, `RequireNe RequireTrue RequireFalse`,
  `try testing.Fatal(text)`, `try testing.Skip(reason)`; the test must be `throw`. `Fail(text)`
  records a failure and goes on.
- **Errors and crashes**: `AssertThrows((): _x := try f() end)`, `AssertThrowsCode(fn, "code")`,
  `AssertNoThrow(fn)`; `testing.ExpectPanic()` before the line that has to crash.
- **Helpers**: `Run(name, fn)` (a subtest; returns whether it passed), `Log`, `TempDir()`,
  `Cleanup(fn)`. Mark your own check function `@caller_line "line"` with a last parameter
  `line: int = 0` and pass it on, so a failure shows the line of the test.
- **Random input**: `Property(name, runs, fn)`, `PropertyInt PropertyStr PropertyInts` (these
  shrink the failing input), `GenInt GenInt64 GenF64 GenBool GenStr GenText GenChar GenFaChar GenInts
GenPick Seed`. `salam test f_test.salam --fuzz=fuzz_x --fuzztime=30s` searches for a failing
  text and saves it in `testdata/fuzz/fuzz_x/`, which every later run tries again.
- **Benchmarks**: `until testing.Loop():` times only the loop body. `salam test --bench`,
  `--benchmem`, `--benchtime=2s`, `--count=5`.
- **Whole programs**: comments before the code, `// EXPECT: text`, `EXPECT-NOT EXPECT-LINE
EXPECT-STDERR EXPECT-EXIT EXPECT-FILE TIMEOUT SKIP ONLY-OS FLAGS`; or files beside `name.salam`:
  `name.out` (exact output), `name.err`, `name.in`, `name.exit`. `// EXPECT-CODE: E059` makes it a
  compile check that passes when the compiler reports that error.

```sh
salam test                            # everything below this folder
salam test math_test.salam:23         # the test that holds line 23
salam test --run='^test_add$|parse'   # by name; parent/sub for a subtest; --skip=NAME
salam test --rerun-failed             # what failed last time here
salam test --watch                    # again after every change
salam test --update                   # write golden files and EXPECT lines; read the diff
salam test --cover                    # lines of included files that no test ran
salam test --leaks                    # fail tests that leak (Linux, gcc or clang)
salam test --shuffle --count=20       # find tests that depend on order or luck
salam test --format=json              # or junit, teamcity; --report=FILE
```

Exit code 0: all passed; 1: a failure, or nothing ran; 2: a wrong command. The `[test]` table of
`salam.toml` takes `dirs`, `exclude`, `backend` and `flags`.

In Persian the package is `آزمایش`:

```salam
واردسازی آزمایش

تابع دوبرابر(ن: صحیح): صحیح:
    برگشت ن * ۲
پایان

تابع آزمون دوبرابر():
    آزمایش.ادعای برابری(دوبرابر(۴)، ۸)
پایان
```

`AssertEq` is `ادعای برابری`, `AssertTrue` `ادعای درستی`, `RequireEq` `الزام برابری`, `Run`
`اجرای زیرآزمون`, `Skip` `رد کردن آزمون`, `Loop` `حلقه محک`; `// EXPECT:` is `// انتظار:`. The table
with every name is at `/learn/testing-reference/`.

### Packages from GitHub (the package manager)

Everything in §5 ships with the compiler and needs no command. The package
manager is only for packages that other people keep in their own Git
repositories. Full guide: `docs/PACKAGES.md`, `/packages/` on both sites.

```sh
salam init                                  # main.salam + salam.toml here if empty, else in a subfolder
salam add github.com/owner/repo             # newest release; writes salam.toml and salam.lock
salam add github.com/owner/repo@v1.2.0      # exact tag; ranges @^1.2 and @~1.2, and '@>=1.2' (quote it)
salam update [pkg] / salam update pkg@latest   # newest release, same major / across majors
salam remove github.com/owner/repo
salam deps                                  # after a clone: download what salam.lock lists, verify sums
salam deps sums                             # module@version sum lines for registry/sums.txt
salam deps audit                            # re-check the lock against disk and the registry list; exit 1 on a problem
salam deps keygen alice --key=alice.key     # make a publisher signing key, print its registry entry
salam deps sign github.com/alice/t@v1.0.0 --key=alice.key   # print the registry/sigs.txt line
salam add pkg --require-signatures          # unsigned packages become errors (or [build] require-signatures = true)
salam search words                          # std library + registry/index.toml
salam test                                  # run the tests; see "Testing: salam test" above
salam bind foo.h [--link=foo] [-o foo.salam]  # extern declarations from a simple C header
salam install github.com/owner/tool         # build its main.salam into ~/.salam/bin; salam uninstall
```

```salam
import "github.com/demo/slug"               // quoted address; the last part is the name
func main:
    println slug.Make("Hello, World!")
end
```

- Commit `salam.toml` and `salam.lock`, not the downloads in `~/.salam/pkg`.
- **There is no `salam publish`.** Publishing is pushing a Git tag `vX.Y.Z` to a
  public repository (tags cannot be moved safely afterwards; release a new
  version). Listing in `salam search` is by a pull request that appends an entry
  to `registry/index.toml`; checksums go to `registry/sums.txt`.
- **Layout.** A program has `main.salam` and nothing else is its entry. A library
  has no `main`; its entry file sits at the repository root and is named after
  the repository (`slug.salam` for `github.com/demo/slug`, `package slug`); a
  package in a folder is `<folder>/<folder>.salam`. `[package] kind = "lib"`
  marks a library; `salam = ">=0.6.1"` is the oldest compiler it builds with.
- Only `pub` names are visible to users: calling a private one is `E017`
  (`'x' is not exported by package 'p' (mark it 'pub')`); importing a package
  that is not in `salam.toml` is `E008` (run `salam add`). Give public functions
  both `@en` and `@fa` names so Persian programs can call them.
- `import "github.com/owner/repo/v2"` is a separate module that takes only v2.x tags.

> **Version check is `salam version`, a subcommand.** There is no `--version`
> or `-v` flag: `salam --version` fails with `unknown command '--version'` and
> suggests `salam version`.

### Cloudflare Workers (a whole Salam web app at the edge)

A normal `net/http` + `net/router` program deploys to Cloudflare Workers
unchanged; there is no JavaScript rewrite. Build it to WebAssembly and give
wrangler a three-line entry point:

```sh
mkdir -p build
salam build main.salam --target=wasm32-wasi --release --output=build/app.wasm
```

```js
import { createWorker } from './worker-host.js';
import app from './build/app.wasm';
export default createWorker(app);
```

The examples inside the repository import the host by a relative path; from
`tests/en/apps/cloudflare-worker-router/worker.js` it is
`../../../../std/net/http/cloudflare/worker.js` (four levels up). In a project
of your own, copy `std/net/http/cloudflare/worker.js` (installed at
`~/.salam/bin/std/net/http/cloudflare/worker.js`) next to `worker.js`, name the
copy `worker-host.js`, and the import above works.

`wrangler.toml` needs `main = "worker.js"`, a `[build]` command running
`build.sh`, and `[[rules]] type = "CompiledWasm"` with
`globs = ["**/*.wasm"]`. On this target `http.Run` serves one request per
process: the raw HTTP/1.1 request arrives on stdin, the response leaves on
fd 3, `println` goes to `wrangler tail`, `os.Env("X")` reads wrangler `[vars]`
and secrets, and `http.IsEdge()` is true.

Limits: one process per request, so globals do not survive. Cookies work
directly; Workers storage (KV, D1, R2) and HTTP APIs are asynchronous bindings,
so the host `worker.js` must exchange that data with the Salam module. There is
no filesystem (`router.Static` has nothing to serve, use Workers static
assets), and no outbound sockets, so `http.Get` cannot call another server from
the module. A program that must call out uses a few lines of `fetch` in
`worker.js` or a native host. `salam build --platform=js` is for browsers, not a Worker module.

Complete examples (in the repository, not built by CI for Wasm): `tests/en/apps/cloudflare-worker-router`,
`-hello`, `-pure` (CGI style, without `net/http`) and `-telegram-bot` (webhook
answers with the Bot API call itself, so no outbound call and no token at
runtime; `setup/setup.salam` calls `setWebhook` from a native machine). The
target needs wasi-sdk (`$WASI_SDK_PATH`, `~/.salam/wasi-sdk` or
`/opt/wasi-sdk`) and `wrangler` to deploy.

**Always verify a converted program.** Run `salam check file.salam` after every
edit (exit 1 on any error, `--error-format=json` for one JSON object per
diagnostic), then `salam run file.salam --backend=vm` for a quick check of pure logic; use
`salam build … --output=…` (or `salam run`) when it uses FFI, threads, or the
full stdlib. Resolve every diagnostic; in Salam most are hard errors (§6).

> **The interpreter (`salam run --backend=vm`) is a subset of the compiled language.** Some
> features (notably `Variant` type-pattern `match`, and parts of FFI/threads)
> only work through the C/LLVM backend. If it reports a runtime error like
> "undefined variable 'i64'" on a `match` arm, that feature isn't interpreted:
> verify it with `salam run` / `salam build` instead. Treat the **compiled
> backend as the source of truth**, which is also what a self-hosting port targets.

---

## 11. When a detail is missing

Read the real code; it is the specification:

- Idioms & complete programs: `tests/en/`
  (`basics/`, `features/`, `types/`, `stdlib/`, `interop/`, `apps/`,
  `api/`, `games/`).
- Exact stdlib signatures & behavior: `std/<pkg>/*.salam`
  (`grep -rn "pub func" std/<pkg>`).
- The precise semantic rules (what is and isn't allowed): the `.salam` cases in
  `tests/en/errors/`.
- Adding to `std/`: every new package, function, struct, field, method or
  constant needs `@en`/`@fa` names, a program in `tests/en/stdlib/` and its
  twin in `tests/fa/stdlib/`, and `doc.`/`ex.` keys (plus `guide-*` sections
  for a new package) in both `website/content/{en,fa}/std/` pages. Check with
  `salam run tools/salam/check-std-coverage-docs.salam` (see CONTRIBUTING.md).

---

## 12. Porting C → Salam (and how the compiler itself was self-hosted)

**The Salam compiler itself is now self-hosted**: its ~45,000 lines of C
(formerly `compiler/src/`) were fully ported to Salam; `compiler/` now holds
one flat `.salam` file per former module (`compiler/lexer.salam`,
`compiler/semantic.salam`, `compiler/codegen.salam`, …), and
`compiler/salam` is the tracked bootstrap binary that builds new versions of
itself from `compiler/main.salam`. There is no C source left to read, so this
section is kept as **general guidance for any other large, low-level C→Salam
port** you're asked to do (the same techniques apply), and §12.4's module
map is kept as a historical record of how the compiler's own port was
sequenced. Read §1 to §11 first; the notes below are the C-specific deltas and
the hard limitations you must plan around.

### 12.1 Bitwise operators (needed everywhere in a compiler port)

Salam has **first-class bitwise operators** on integers, mapping 1:1 to C, so the
compiler's bit-heavy code (UTF-8 encoding, hashing, flag sets, `codegen/print_fmt.c`,
`codegen/codegen_type.c`) ports directly with no workarounds:

| C                                   | Salam               | notes                                                      |
| ----------------------------------- | ------------------- | ---------------------------------------------------------- |
| `a & b`                             | `a & b`             | bitwise AND                                                |
| `a \| b`                            | `a \| b`            | bitwise OR                                                 |
| `a ^ b`                             | `a ^ b`             | bitwise XOR                                                |
| `~a`                                | `~a`                | bitwise NOT (unary)                                        |
| `a << n` / `a >> n`                 | `a << n` / `a >> n` | shifts (`>>` is arithmetic on signed, logical on unsigned) |
| `a &= b`, `\|=`, `^=`, `<<=`, `>>=` | same                | compound assignment                                        |

Operands must be integers (a bitwise op on a float is a compile error). **Precedence
follows Rust**: `*  /  %` › `+  -` › `<<  >>` › `&` › `^` › `|` › `<  <=  >  >=` ›
`==  !=` › `and` › `or`. So `flags & MASK == MASK` parses as `(flags & MASK) == MASK`.
Comparisons of the same level do not chain (`a < b < c` is an error).

`not` (Persian `وارونه`) is a unary prefix that binds tighter than any binary
operator, so `not a == b` means `(not a) == b`; write `not (a == b)` to negate a
comparison. `and`/`or` are `و`/`یا` in Persian.

```salam
mut flags := 0
flags |= 1 << 3          // set bit 3
flags &= ~(1 << 3)       // clear bit 3
on := (flags >> 2) & 1   // test bit 2
hi := (cp >> 6) & 0x3F   // UTF-8 continuation byte, straight from the C
```

> `&` is still also **reference-parameter** (`x &: T`) and **function-address**
> (`&fn`) in their own syntactic positions; the parser disambiguates by context
> (prefix `&fn` vs infix `a & b`), so there is no ambiguity in practice.

Nested generics work too: `Vector<Vector<int>>`'s trailing `>>` is understood as
two closing angle brackets, not a shift.

### 12.2 C construct → Salam

| C                                            | Salam                                                                                                                       |
| -------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------- |
| `typedef struct { … } T;`                    | `struct T: … end` (fields default private → add `pub`)                                                                      |
| `union { … }` / tagged union                 | **`A or B or …`**, narrowed by `match` on type patterns                                                                     |
| `enum { A, B=5 }`                            | `enum E: A, B = 5 end` (members on one line need commas; one per line needs none)                                           |
| `#define NAME 3` (const)                     | `const NAME := 3`                                                                                                           |
| `#define MAX(a,b) …` (macro fn)              | `inline func Max(a: int, b: int): int: … end`                                                                               |
| `#ifdef` / `#if` / platform `#ifdef _WIN32`  | `@if`-style top-level `if SALAM_OS_WINDOWS:` on compile-time constants (§8)                                                 |
| `#include "x.h"` / header+source split       | `package` + `import`; export with `pub` (no headers)                                                                        |
| function pointer `int (*f)(int)`             | typed value `func (int) int` (pass a lambda); or a bare `fn`/`&fn` for `i64`/`void*` callback tables                        |
| `void*` / `char*` / `T*`                     | `void*` / `str` or `u8*` / `T*`; deref `p[0]`; `null`                                                                       |
| `malloc/calloc/realloc/free`                 | `mem.Allocate / AllocateZeroed / Reallocate / Free`                                                                         |
| `memcpy/memset/memmove`                      | `mem.Copy / mem.Set / mem.MemMove`                                                                                          |
| `strlen/strcmp/strcpy/strcat`                | `str.Len / str.Compare / str.Clone / str.Concat` (+ `StringBuilder`)                                                        |
| growable array / `realloc` buffer            | `Vector<T>` (`push/get(i)/set/len`), remember `.Free()`                                                                     |
| hash table (symbol table)                    | `HashMap<K, V>`                                                                                                             |
| `switch (x) { case … }` (fallthrough)        | **`switch x: … end`** - bare labels (no `case`/`default`), an arm runs on only with `fallthrough`, `break` exits it (§2)    |
| `switch` used for exhaustive/tagged dispatch | `match x: … end` instead - exhaustive on enum/`Variant`, no fallthrough (§3)                                                |
| `goto`                                       | not available; restructure with functions/flags/loops                                                                       |
| `break` / `continue`                         | `break` / `continue` (innermost loop **or switch** for `break`, `break N` for N levels; `continue` always targets the loop) |
| `while (c)`                                  | **`until c:`** with the same condition, **never negated** (`while (v != 0)` → `until v != 0:`)                              |
| `while (v)` / `while (p)` (truthy)           | `until v != 0:` / `until p != null:` (Salam has no truthiness)                                                              |
| `do { B } while (c);`                        | `until true: B  if not c: break end end`                                                                                    |
| `for (;;)`                                   | `until true:` + `break`                                                                                                     |
| `for (i = 0; i < n; i++)`                    | `repeat n in i:` (i = 0 .. n-1)                                                                                             |
| `for (i = n; i >= 1; i--)`                   | `repeat n to 1 in i:` (descending; guard `n >= 1`, see §2)                                                                  |
| `for (i = 0; i < n; i += 2)`                 | `repeat 0 to n - 1 by 2 in i:` (`by` is always positive)                                                                    |
| variadic `f(int, ...)`                       | only in `extern`/FFI; pure Salam passes a `Vector`                                                                          |
| `static` file-local                          | default (package-private); top level, not `pub`                                                                             |
| `static`/global mutable state                | top-level `mut` globals are allowed (`mut g_count := 0`)                                                                    |
| `const T x`                                  | `const NAME := …` (compile-time) or an immutable `:=` binding                                                               |
| `errno` / return-code error handling         | `bool` / `Option<T>` / sentinel + an error record/struct                                                                    |
| `assert()`                                   | `import testing` (`AssertTrue`, …) or an explicit `if … : print + os.Exit`                                                  |
| `int8_t … uint64_t`, `size_t`, `ssize_t`     | `i8…i64`, `u8…u64`, `usize` for `size_t`, `size` for `ssize_t`/`intptr_t`/`ptrdiff_t`                                       |
| bitfields / flag enums                       | bitwise ops on an integer (`flags & MASK`, §12.1), or a small struct of `bool`s                                             |

### 12.3 Building blocks the compiler needs (all in Salam today)

- **Reading source**: `io.ReadFile(path)` → `str`; scan bytes/codepoints with
  `str.CharAt`/`str.Chars`/`str.Len`; classify with `str.IsDigit/IsAlpha/IsSpace`.
- **Buffers/output**: `str.StringBuilder` (`NewBuilder`, `BufAppend`,
  `BufAppendInt`, `BufStr`, `BufFree`) for emitting generated C / IR.
- **Tables & lists**: `HashMap` (symbol tables, string interning), `Vector`
  (token streams, AST child lists, scope stacks), `Set`, `Stack`.
- **AST nodes**: a `struct` per node kind, or one node `struct` with a `kind`
  `enum` field plus a `Variant` payload; walk with recursion and `match`.
- **Arenas / lifetime**: `mem.Allocate`/`Free`; or lean on `Vector`/`HashMap`
  ownership + `defer x.Free()`. There is no borrow checker, so free deliberately.
- **Diagnostics**: return a `bool`/`Option` up the call chain and collect an
  error list (mirror `src/diag`); no exceptions to unwind.

### 12.4 The compiler's module map (recreate this shape)

The C pipeline is **source → lexer → token → parser → AST → semantic →
codegen** (with `llvm` and `jsgen` as alternative backends), all wired by
`driver`. Approximate sizes (from `compiler/src/`, ~45k LOC total); port roughly
in dependency order:

| Module                                | LOC                       | Role                                                                |
| ------------------------------------- | ------------------------- | ------------------------------------------------------------------- |
| `core`                                | 1.1k                      | shared utilities (arena, strings, containers)                       |
| `source` / `token`                    | 0.1k / 0.4k               | source buffer; token kinds & values                                 |
| `lexer`                               | 1.8k                      | text → tokens (numbers, strings, idents, operators, layout, trivia) |
| `ast`                                 | 0.6k                      | AST node types                                                      |
| `parser`                              | 2.7k                      | tokens → AST (decls, exprs, FFI, layout)                            |
| `semantic`                            | 8.2k                      | name resolution, type checking, the strict rules in §6, const-fold  |
| `condcomp`                            | 0.6k                      | conditional compilation (`SALAM_OS_*`, `-D`)                        |
| `codegen`                             | 4.8k                      | AST → C (the default backend)                                       |
| `llvm`                                | 5.7k                      | AST → LLVM IR (cross-compile backend)                               |
| `jsgen` / `layout` / `minify` / `web` | 2.6k / 2.5k / 0.3k / 0.4k | JS + layout-DSL → HTML/CSS/JS                                       |
| `interp`                              | 3.5k                      | interpreter (`salam run --backend=vm`)                              |
| `driver` / `cli`                      | 4.6k / 0.7k               | command dispatch, build orchestration                               |
| `diag` / `logger` / `xml`             | 0.8k / 0.3k / 0.2k        | errors, logging, `--emit-tokens/-ast/-symbol`                       |
| `i18n` / `langpack`                   | 1.6k / 0.4k               | English/Persian keyword & symbol tables                             |
| `fmt`                                 | 1.0k                      | source formatter (`salam format`)                                   |

The table is the retired C implementation, kept as the shape to port. The
self-hosted compiler in `compiler/` keeps that shape and has grown past it:
`nativegen` writes machine code with its own linker, `interp` is a bytecode VM
with a garbage collector (`SALAM_VM=0` falls back to the tree walker), and
LLVM is the default backend whenever the compiler includes it.

**Suggested port order:** `core` → `token`/`source` → `lexer` → `ast` →
`parser` → `semantic` → one backend (`codegen` C) → `driver`/`cli`, then the
remaining backends and tools. Port module-by-module, keeping the existing C build
runnable, and validate each stage against the current compiler's
`--emit-tokens` / `--emit-ast` / `--emit-symbol` output and the
`tests/` suite. The bit-heavy code (lexer, hasher, codegen) ports directly
now that bitwise operators exist (§12.1).

---

## Part II: Persian Salam (سلام فارسی)

Everything in Part I holds for Persian source: same grammar, same types, same
strict rules, same stdlib. Only the spelling changes. This part is the full
spelling reference plus the few things that behave differently because the
source is Persian. The human-facing version of this material is the Persian
course at **<https://www.salamlang.ir/learn/>** (§19 maps its lessons).

## 13. Persian source basics

- **Language detection is automatic** from the keywords in the file; pass
  `--lang=fa` to force it (`salam build app.salam --lang=fa`). Diagnostics are
  printed in Persian for Persian files. Add `--error-lang=fa` to print them in
  Persian for an English file too; the source stays English.
- **Language directive:** a Persian file may state its language with
  `// زبان: فارسی` in its first 8 lines; an English file uses `// lang: en`.
  Mixed forms such as `// lang: fa` or `// زبان: en` are a compile error.
- **The entry function is `ریشه`**, not `main`: `تابع ریشه:` ... `پایان`. There is no `اصلی`: a file with `تابع اصلی` and no `ریشه` fails to build with "نقطه‌ی ورود وجود ندارد: یک تابع 'ریشه' تعریف کنید" (no entry point), and no `بسته اصلی` line is needed.
  Its return value is the exit code, as in English (`برگشت ۱` to fail).
- **Digits:** Persian `۰۱۲۳۴۵۶۷۸۹` and Arabic-Indic `٠١٢٣٤٥٦٧٨٩` digits work in
  number literals, mixed freely with ASCII. The decimal point is always `.`
  (`۳.۱۴`); the Persian decimal separator `٫` is **not** accepted.
- **Printed numbers and booleans are ASCII**: `سرچاپ ۱۲` prints `12`, and a
  `منطقی` prints `true`/`false`. Convert digits yourself if the output must
  be Persian.
- **Separators:** the Persian comma `،` works everywhere the ASCII `,` does
  (arguments, parameters, enum members, array literals, struct literals,
  match patterns). A new line also separates call arguments and parameters.
- **Names:** identifiers may be Persian and may contain spaces or ZWNJ
  (`تابع جمع دو عدد(...)`, `تکه‌ها`). A space and a ZWNJ (U+200C) are the
  same inside a name, so `آرگومان ها` and `آرگومان‌ها` are one name. Arabic
  `ي`/`ك` equal Persian `ی`/`ک`.
- **Bidi control characters** (U+202A-U+202E, U+2066-U+2069, and the marks
  U+200E, U+200F, U+061C) are an error in code, in either language. Inside a
  string or a comment the embeddings, overrides and isolates are a warning,
  while the marks are allowed there. `check --fix` writes the escape
  (`"\u202E"`) in a `"..."`, `«...»` or `"""..."""` string and deletes the
  character from a comment. A backtick string or a text block (where `\u` is
  not decoded) and a character literal get no automatic fix. ZWNJ and ZWJ
  are never flagged.
- **Keywords with ZWNJ** (`نادرست‌چاپ`, `درون‌داد`, `بی‌کاره`, ...) may be
  written with a ZWNJ or a space, but not glued together: `نادرستسرچاپ` is an
  unknown identifier.
- Strings are UTF-8 bytes, as in English: `"سلام".طول()` is `8` (bytes);
  use `.شمارنویسه()` for the letter count (`4`).
- `salam translate fa file.salam` rewrites English source to Persian
  (`translate en` goes back): keywords, `true/false/null/this`, the entry
  function, primitive type names, and the built-in methods of §15.
  Comparisons come out as words in Persian (`بزرگتر`, `برابر`, ...) and as
  symbols in English (`>`, `==`, ...); generic `<T>` keeps its brackets.

## 14. Persian keywords

| English             | Persian             | English                   | Persian                       |
| ------------------- | ------------------- | ------------------------- | ----------------------------- |
| `func`              | `تابع`              | `ret`                     | `برگشت`                       |
| `if`                | `اگر`               | `else`                    | `وگرنه`                       |
| `until` (while)     | `تا`                | `repeat`                  | `تکرار`                       |
| `to` (in repeat)    | `تا`                | `by` (step)               | `هر`                          |
| `each`              | `هر`                | `in`                      | `در`                          |
| `match`             | `همخوان`            | `switch`                  | `ترابرد`                      |
| `break`             | `بشکن`              | `continue`                | `گذر`                         |
| `mut`               | `ناپایا`            | `const`                   | `پایا`                        |
| `type`              | `گونه`              | `struct`                  | `ساختار`                      |
| `enum`              | `جداشمار`           | `interface`               | `میانجی`                      |
| `impl`              | `کاربست`            | `on` (impl X on T)        | `بر`                          |
| `end`               | `پایان`             | `as`                      | `برگردان`                     |
| `import`            | `واردسازی`          | `include`                 | `فراخوانی`                    |
| `package`           | `بسته`              | `pub`                     | `همگانی`                      |
| `true` / `false`    | `درست` / `نادرست`   | `null`                    | `پوچ`                         |
| `this`              | `این`               | `defer`                   | `دیرکن`                       |
| `print` / `println` | `چاپ` / `سرچاپ`     | `printerr` / `printerrln` | `نادرست‌چاپ` / `نادرست‌سرچاپ` |
| `input`             | `ورودی`             | `extern`                  | `درون‌داد`                    |
| `export`            | `برون‌داد`          | `page`                    | `صفحه`                        |
| `component`         | `بخش`               | `inline` / `noinline`     | `درخط` / `نادرخط`             |
| `pure`              | `ناب`               | `noret`                   | `نابرگشت`                     |
| `deprecated`        | `بی‌کاره`           | `and` / `or` / `not`      | `و` / `یا` / `وارونه`         |
| `==` / `!=`         | `برابر` / `نابرابر` | `main` (entry)            | `ریشه`                        |
| `<` / `>`           | `کوچکتر` / `بزرگتر` | `<=` / `>=`               | `کوچکتربرابر` / `بزرگتربرابر` |
| `try`               | `تلاش`              | `catch`                   | `گرفتن خطا`                   |
| `throw`             | `پرتاب خطا`         |                           |                               |

Context words (keywords only in their position, usable as names elsewhere):
`static` `ایستا` (`ایستا تابع`, `پیوند ایستا`), `dynamic` `پویا`
(`پیوند پویا`), `dyn` `پویا` (before a type: `پویا شکل`), `link` `پیوند`,
`framework` `چارچوب`, `use` (struct embedding) `شامل`.
`page` `صفحه` is a keyword only at the start of a line that ends with `:`
(`page:`, `صفحه خوشامد(نام: رشته):`); elsewhere the word is a normal name.
`mut func` is `ناپایا تابع`.

**The built-in functions have Persian names, and a Persian file must use
them** - the English spelling is an error (`E001`):

| English          | Persian           |
| ---------------- | ----------------- |
| `len`            | `طول`             |
| `size`           | `اندازه`          |
| `lang`           | `زبان`            |
| `hash`           | `درهم`            |
| `char_code`      | `کدنویسه`         |
| `char_from_code` | `نویسه‌ازکد`      |
| `spawn`          | `نخ‌ساز`          |
| `join`           | `نخ‌پیوند`        |
| `callhandler`    | `فراخوان‌دستگیره` |
| `atomic_load`    | `اتمی‌بخوان`      |
| `atomic_store`   | `اتمی‌بنویس`      |
| `atomic_add`     | `اتمی‌بیفزا`      |
| `atomic_swap`    | `اتمی‌جابجا`      |
| `atomic_cas`     | `اتمی‌مقایسه`     |

The free functions `listdir` and `strcmp` were removed from the language:
use `os.ListDir` (or `fs.dir.List`) and `str.Equals` / the string comparison
operators instead. `open` is gone as well: file IO is `import fs`, then
`fs.Open`. `env` and `args` stay built-ins because the JavaScript target and
the interpreter implement them in their own runtimes; prefer `os.Env` and
`os.Args` in new code.

**Compile-time constants have Persian names** and a Persian file must use
them: `SALAM_OS_LINUX` is `سلام سیستم لینوکس`, `SALAM_OS_WINDOWS` is
`سلام سیستم ویندوز`, `SALAM_OS` is `سلام سیستم`, `SALAM_ARCH` is `سلام معماری`
(the English spelling is E001, and the message names the Persian one;
`salam translate fa` converts them). **Stay English in Persian files:** only
the C names declared in `درون‌داد`.

Two Persian words have two meanings, told apart by position:

- `تا` is `until` at the start of a statement and `to` inside a `تکرار`
  header: `تا ک کوچکتر ۳:` loops while `ک کوچکتر ۳`; `تکرار ۱ تا ۵ در ای:` counts 1..5.
  Persian `تا` reads naturally as "while", so the §2 polarity trap is less
  likely, but the rule is the same: the loop runs **while** the condition
  holds.
- `هر` is `each` at the start of a statement and `by` (the step) inside a
  `تکرار` header: `هر ع در لیست:` vs `تکرار ۰ تا ۲۰ هر ۲ در ای:`.

`و` is a reserved word (`and`), so it can never be a name; `و۱` and `وکتور`
are fine.

## 15. Persian types, built-in methods and std package names

**Types:**

| English          | Persian                      | English          | Persian                  |
| ---------------- | ---------------------------- | ---------------- | ------------------------ |
| `void`           | `تهی`                        | `bool`           | `منطقی`                  |
| `char`           | `نویسه`                      | `uchar`          | `یونیکد`                 |
| `str`            | `رشته`                       | `int` (`i32`)    | `صحیح` (`صحیح۳۲`)        |
| `i8` `i16` `i64` | `صحیح۸` `صحیح۱۶` `صحیح۶۴`    | `uint` (`u32`)   | `طبیعی` (`طبیعی۳۲`)      |
| `u8` `u16` `u64` | `طبیعی۸` `طبیعی۱۶` `طبیعی۶۴` | `usize` / `size` | `اندازه مثبت` / `اندازه` |
| `i128`           | `صحیح۱۲۸`                    | `u128`           | `طبیعی۱۲۸`               |
| `float` (`f32`)  | `اعشار` (`اعشار۳۲`)          | `f64`            | `اعشار۶۴`                |
| `Vector<T>`      | `وکتور<T>`                   | `HashMap<K, V>`  | `نگاشت<K, V>`            |
| `MapIter`        | `پیمایشگرنگاشت`              | `File`           | `پرونده`                 |
| `A or B`         | `A یا B`                     |                  |                          |

Type digits may be Persian or ASCII (`صحیح۶۴` = `صحیح64`). Note that
`اعشار` is **f32**; a float literal such as `۲.۵` is `اعشار۶۴`, so write
`اعشار۶۴` for ordinary floating point.

**Built-in methods** (on `str`, `Vector`, `HashMap`, `File` and iterators):

| English     | Persian       | English       | Persian         |
| ----------- | ------------- | ------------- | --------------- |
| `push`      | `بیفزا`       | `pop`         | `دربیاور`       |
| `get`       | `بگیر`        | `ref`         | `ارجاع`         |
| `set`       | `بنشان`       | `len`         | `طول`           |
| `cap`       | `ظرفیت`       | `free`        | `آزادکن`        |
| `put`       | `درج`         | `has`         | `دارد`          |
| `remove`    | `حذف`         | `size`        | `اندازه`        |
| `iter`      | `پیمایش`      | `has_next`    | `داردبعدی`      |
| `key`       | `کلید`        | `value`       | `مقدار`         |
| `next`      | `بعدی`        | `read`        | `خواندن`        |
| `readline`  | `خواندن خط`   | `write`       | `نوشتن`         |
| `seek`      | `جابجایی`     | `close`       | `ببند`          |
| `concat`    | `پیوست`       | `substr`      | `زیررشته`       |
| `find`      | `بیاب`        | `split`       | `بشکاف`         |
| `trim`      | `پیراست`      | `to_int`      | `به صحیح`       |
| `to_float`  | `به اعشار`    | `char_count`  | `شمارنویسه`     |
| `char_at`   | `نویسه شماره` | `char_substr` | `زیررشته نویسه` |
| `char_find` | `بیاب نویسه`  | `starts_with` | `شروع با`       |
| `ends_with` | `ختم با`      | `includes`    | `دربردارد`      |
| `copy`      | `رونوشت`      | `deep_copy`   | `رونوشت عمیق`   |
| `bytes`     | `بایت ها`     | `lower`       | `کوچک`          |
| `upper`     | `بزرگ`        | `repeat`      | `تکرار`         |

The free built-in `len(x)` (arrays, slices and `str` only) is spelled
`طول(x)` in a Persian file: `len(x)` there is error E001 ("identifier must
be Persian in a Persian file"). The method form is `x.طول()` and works on a
`وکتور` too, which the free form does not.

**Std packages and their functions** have Persian names declared with
`@fa "..."` next to `@en "..."` in `std/`. Import by the Persian name and call
through it; never guess a name, read the `@fa` line in `std/<pkg>/`:

```salam
واردسازی رشته
واردسازی ریاضی
واردسازی سیستم عامل

تابع ریشه:
    سرچاپ رشته.طول("سلام")، ریاضی.جذر(۱۶.۰)
    سرچاپ سیستم عامل.آرگومان‌ها().طول()
پایان
```

Common packages: `str` `رشته`, `math` `ریاضی`, `os` `سیستم عامل`,
`io` `ورودی خروجی`, `fmt` `قالب بندی`, `conv` `تبدیل`, `time` `زمان`,
`rand` `تصادفی`, `sort` `مرتب سازی`, `json` `جیسون`, `regex`
`عبارت باقاعده`, `collections` `مجموعه ها`, `mem` `حافظه`, `path` `مسیر`,
`fs` `سیستم پرونده`, `dir` `پوشه`, `sync` `همگام سازی`,
`thread` `نخ`, `chan` `کانال`, `testing` `آزمایش`, `template` `قالب`,
`log` `گزارش`, `crypto` `رمزنگاری`,
`bigint` `عدد بزرگ`, `net` `شبکه`, `net/http` `اچ تی تی پی`
(imported as `شبکه.اچ تی تی پی`), `web` `وب`, `db` `دیتابیس`,
`db/typesense` `تایپسنس` (imported as `دیتابیس.تایپسنس`),
`db/meilisearch` `میلیسرچ` (imported as `دیتابیس.میلیسرچ`),
`db/opensearch` `اپن سرچ` (imported as `دیتابیس.اپن سرچ`),
`term` `پایانه`, `cli` `خط فرمان`, `audio` `صدا`, `audio/wav` `ویو`
(imported as `صدا.ویو`), `audio/dsp` `پردازش سیگنال` (imported as
`صدا.پردازش سیگنال`), `audio/codec` `کدک` (imported as `صدا.کدک`),
`audio/flac` `فلاک`, `audio/mp3` `ام‌پی‌تری`, `audio/opus` `اوپوس`,
`audio/aiff` `ایف`,
`audio/au` `ای‌یو`, `audio/tag` `برچسب صدا`, `audio/music` `موسیقی`,
`audio/synth` `صداساز`, `audio/midi` `میدی` (each imported under `صدا.`),
`video/vp8` `وی پی هشت` (imported as `ویدیو.وی پی هشت`), `video/webm` `وب ام` (`ویدیو.وب ام`), `video/mp4` `ام‌پی‌فور` (`ویدیو.ام‌پی‌فور`).

A few function names, to show the style: `str.Len` `طول`, `str.Split`
`تفکیک کردن`, `str.Join` `بپیوند`, `str.Trim` `پیرایش`, `str.Replace`
`جایگزینی`, `str.Contains` `شامل است`, `str.ToInt` `تبدیل به عدد`,
`str.FromInt` `از عدد`, `math.Sqrt` `جذر`, `math.Abs` `قدرمطلق`,
`math.Pow` `توان`, `math.Min` / `Max` `کمینه` / `بیشینه`, `os.Args`
`آرگومان ها`. **English std names are rejected in a Persian file**
(`رشته.Len(...)` is E001 "identifier must be Persian in a Persian file"), so
look the Persian name up instead of guessing it.

Give your own `pub` API both spellings the same way:

```salam
@en "Twice"
@fa "دوبار"
همگانی تابع دوبار(ع: صحیح): صحیح:
    برگشت ع * ۲
پایان
```

## 16. Persian syntax crib

```salam
پایا بیشینه := ۱۰                        // const (one word)
ناپایا شمار := ۰                         // mut global

ساختار نقطه:
    همگانی ایکس: صحیح = ۰
    همگانی ایگرگ: صحیح = ۰
    همگانی تابع جمع(): صحیح:
        برگشت این.ایکس + این.ایگرگ
    پایان
پایان

جداشمار رنگ: قرمز، سبز، آبی پایان

تابع دوبرابر(ن: صحیح): صحیح:
    برگشت ن * ۲
پایان

تابع ریشه:
    نام := "سارا"                        // immutable
    ناپایا ک := ۰                        // mutable
    ع := ۲.۵ برگردان اعشار۶۴             // cast with برگردان
    اگر ک بزرگتر ۱۰ و ک کوچکتر ۲۰:
        سرچاپ "بین"
    وگرنه ک برابر ۰:                        // else-if
        سرچاپ "صفر"
    وگرنه:
        سرچاپ "دیگر"
    پایان
    تا ک کوچکتر ۳:                            // while
        ک++
    پایان
    تکرار ۳:                             // three times
        چاپ "*"
    پایان
    تکرار ۱ تا ۵ در ای:                  // 1..5 inclusive
        چاپ ای، ""
    پایان
    تکرار ۰ تا ۲۰ هر ۵ در ای:            // with a step
        چاپ ای، ""
    پایان
    آ := [۱۰، ۲۰]
    هر ش، م در آ:                      // index and value
        سرچاپ ش، م
    پایان
    ن := نقطه { ایکس = ۳، ایگرگ = ۴ }
    سرچاپ ن.جمع()، دوبرابر(ن.ایکس)
    متن := همخوان رنگ.سبز:               // match: bare member names
        قرمز، آبی: "گرم یا سرد" پایان
        سبز: "سبز" پایان
    پایان
    ترابرد ک:                            // switch: each label has its own پایان
        ۳:
            سرچاپ "سه"
            بشکن
        پایان
        وگرنه:
            سرچاپ "?"
        پایان
    پایان
    سرچاپ نام، ع، متن
پایان
```

More forms, each checked with the current compiler:

```salam
// collections
ناپایا و۱ := وکتور {} برگردان وکتور<صحیح>
دیرکن و۱.آزادکن()
و۱.بیفزا(۵)
سرچاپ و۱.بگیر(۰)، و۱.طول()
ناپایا نگ := نگاشت {} برگردان نگاشت<رشته، صحیح>
دیرکن نگ.آزادکن()
نگ.درج("الف"، ۱)
هر کلید، مقدار در نگ:
    سرچاپ کلید، مقدار
پایان

// lambdas: no return type, captured by value
دوبرابر := (ع: صحیح): برگشت ع * ۲ پایان
رده := (نمره: صحیح):
    برگشت نمره بزرگتربرابر ۱۰ ? "قبول" : "مردود"
پایان
تابع به‌کاربردن(ر: تابع (صحیح) صحیح، مقدار: صحیح): صحیح:
    برگشت ر(مقدار)
پایان

// guards use اگر
جداشمار شکل:
    دایره(شعاع: اعشار۶۴)
    مستطیل(پهنا: اعشار۶۴، بلندی: اعشار۶۴)
پایان
تابع مساحت(ش: شکل): اعشار۶۴:
    برگشت همخوان ش:
        دایره(ر): ۳.۱۴ * ر * ر پایان
        مستطیل(پ، ب) اگر پ برابر ب: پ * پ پایان
        مستطیل(پ، ب): پ * ب پایان
    پایان
پایان

// switch on true replaces an if chain
ترابرد درست:
    ک کوچکتر ۰:
        سرچاپ "منفی"
        بشکن
    پایان
    ک برابر ۳ یا ک برابر ۴:
        سرچاپ "سه یا چهار"
        بشکن
    پایان
پایان

// interfaces, impl on a built-in type, generics, پویا (dyn)
میانجی رتبه‌دار:
    تابع رتبه(): صحیح
پایان
کاربست رتبه‌دار بر رشته:
    تابع رتبه(): صحیح: برگشت طول(این) پایان
پایان
تابع بالاتر<ت: رتبه‌دار>(الف: ت، ب: ت): صحیح:
    اگر الف.رتبه() بزرگتر ب.رتبه():
        برگشت الف.رتبه()
    پایان
    برگشت ب.رتبه()
پایان
تابع توصیف(ش: پویا شکل‌دار):             // پویا is dyn
    سرچاپ ش.نام()
پایان

// static members, mut methods, embedding
ساختار شمارنده:
    ن: صحیح = ۰
    همگانی پایا سقف := ۱۰۰
    همگانی ایستا تابع تازه(آغاز: صحیح): شمارنده:
        برگشت شمارنده { ن = آغاز }
    پایان
    همگانی ناپایا تابع بیفزای():
        این.ن += ۱
    پایان
پایان
ساختار سگ:
    همگانی شامل جانور                     // embeds جانور's fields and methods
    همگانی نژاد: رشته = ""
پایان

// or type
تابع شرح(م: صحیح یا رشته): رشته:
    برگشت همخوان م:
        صحیح ع: "عدد " + ع پایان
        رشته ر: "متن " + ر پایان
    پایان
پایان

// reference parameter, defer, pointers
تابع واریز(ح &: حساب، مبلغ: صحیح):
    ح.موجودی += مبلغ
پایان
دیرکن سرچاپ "پاکسازی"
پ := پوچ برگردان صحیح*

// packages: بسته in the library file, فراخوانی in the user
بسته ابزار
همگانی تابع چهاربرابر(ع: صحیح): صحیح:
    برگشت ع * ۴
پایان
// ...and in the program:
فراخوانی ابزار "ابزار.salam"
سرچاپ ابزار.چهاربرابر(۵)

// C functions and compile-time branches
درون‌داد:
    تابع sqrt(x: اعشار۶۴): اعشار۶۴
پایان
پیوند پویا "sqlite3"
اگر SALAM_OS_WINDOWS:
    پایا جداکننده := "\\"
وگرنه:
    پایا جداکننده := "/"
پایان

// threads: spawn and join are نخ‌ساز and نخ‌پیوند (the English names are E001)
ر := نخ‌ساز(کارگر)
نخ‌پیوند(ر)
```

**چند مقدار برگشتی (چندتایی).** گونه‌ی برگشتی `(الف، ب)`، ساختن با `برگشت الف، ب`
و باز کردن با `الف، ب := تابع()`؛ `_` یک عنصر را دور می‌اندازد و `ناپایا` برای هر نام
جداگانه نوشته می‌شود. دسترسی به عنصر: `ت.۰`، `ت.۱`؛ جابه‌جایی: `الف، ب = ب، الف`.

```salam
تابع تقسیم(الف: صحیح، ب: صحیح): (صحیح، صحیح):
    برگشت الف / ب، الف % ب
پایان

تابع ریشه:
    خارج، باقی := تقسیم(۱۷، ۵)
    ت := تقسیم(۹، ۴)
    سرچاپ خارج، باقی، ت.۰، ت.۱
پایان
```

**صفحه (the layout DSL in Persian).** The same one page language as §9, with
Persian names: `صفحه:` ... `پایان`, elements `جعبه`, `پاراگراف`, `دکمه`, `کارت`,
attributes `محتوا`, `گونه`, `اندازه`, `چیدمان`, `شکاف`, `فضا`. Build and run with
the same commands (`salam build --platform=web`, `--ui=native`, `salam build --platform=android`,
`salam build --platform=ios`). Values that are words (`"ردیف"`, `"ثانویه"`, `"شد سی ان"`) are
written in quotes. Never guess a name: `salam_layout` (MCP) or
`std/layout/{elements,attributes,values}` give the Persian spelling of each.

```salam
صفحه:
    طراحی = "شد سی ان"
    عنوان = "قیمت"
    پوسته = "تاریک"
    کارت:
        سربرگ کارت:
            عنوان کارت: محتوا = "طرح تیمی" پایان
        پایان
        پاورقی کارت:
            دکمه: گونه = "ثانویه" اندازه = "کوچک" محتوا = "انتخاب" پایان
        پایان
    پایان
پایان
```

## 17. Rules and traps specific to Persian

All of §6 applies. In addition:

1. **Entry is `ریشه`:** `تابع ریشه:` ... `پایان`. A Persian file with `تابع main`, `تابع اصلی` or a `بسته اصلی` line has no entry point, and the build fails with "نقطه‌ی ورود وجود ندارد" (no entry point).
2. **`«…»` is a string literal, in Persian files only.** It behaves exactly
   like `"…"`, including `\n` escapes and `+`, so pick whichever reads better:
   `سرچاپ «سلام دنیا»`. It does not nest, for the same reason `"` does not. In
   an English file `«` is not a delimiter at all. Leaving one open reports its
   own error rather than the double-quote one, since the fix is different:
   `رشته‌ی '«' بسته نشده است؛ آن را با '»' ببندید، نه با دابل‌کوتیشن`. A `»`
   with no `«` before it is its own error too, rather than being swallowed
   into the identifier that follows it.
   Text blocks (` ``` `, §6) work the same in a Persian file, and the code
   inside `${{ }}` uses Persian names: `${{ نام }}`, `${{ عدد + 1 }}`,
   `${{ «}}» }}`.
3. **The language's own constants are Persian here** (`سلام سیستم ویندوز`,
   `سلام نگارش`, `تعریف‌شده(…)`); the `SALAM_*` spellings do not work in a
   Persian file. See §8.
4. **Enum patterns in `همخوان` are bare member names** (`سبز:`), not
   `رنگ.سبز:`; the qualified form is a parse error in a pattern.
5. **`ترابرد` labels are blocks**: each label ends with its own `پایان`, and
   execution continues into the next label only with `عبور`; otherwise end
   the label with `بشکن` or `برگردان` (error E339).
6. **`و` is reserved** and cannot be a name; pick `و۱`, `واحد`, ...
7. **No `٫` decimal separator**; write `۱۲.۵`.
8. **Output digits are ASCII** and booleans print as `true`/`false`.
9. **`اعشار` is f32.** Use `اعشار۶۴` unless you want single precision
   (`۰.۱ برگردان اعشار` prints `0.10000000149011612`). A float literal is
   already `اعشار۶۴`: casting a literal is allowed, but casting a variable
   to the type it already has is a useless cast (E093).
10. **No typed declarations**, as in English: `ک: صحیح = ۰` is a parse error;
    write `ک := ۰` or `ک := ۰ برگردان صحیح۶۴`.
11. **Top-level order** is the same (§6 rule 8): `بسته`, `واردسازی`,
    `فراخوانی`, `پایا`/`ناپایا` globals, then `ساختار`/`جداشمار`/`گونه`/
    `میانجی`/`کاربست`, then `تابع`s, private before `همگانی`.
12. **`پایا` names are one word**: `پایا حد بالا := ۳` is a parse error; use
    `حدبالا` or `حد_بالا`.
13. **Unknown Persian std name?** Read the `@fa` line in `std/<pkg>/*.salam`.
    The English name is not a fallback in a Persian file, and an invented
    translation will not resolve.
14. **Diagnostics are Persian.** The error codes (`E001`, `E087`, ...) are the
    same as in English, so search `tests/en/errors/` by code.

## 18. Complete Persian programs

A command-line program with a struct, a vector, a map and a match:

```salam
واردسازی رشته

جداشمار سطح: کم، متوسط، زیاد پایان

ساختار دانشجو:
    همگانی نام: رشته = ""
    همگانی نمره: صحیح = ۰
پایان

تابع سطح از(نمره: صحیح): سطح:
    اگر نمره بزرگتربرابر ۱۷:
        برگشت سطح.زیاد
    وگرنه نمره بزرگتربرابر ۱۲:
        برگشت سطح.متوسط
    پایان
    برگشت سطح.کم
پایان

تابع برچسب(س: سطح): رشته:
    برگشت همخوان س:
        کم: "ضعیف" پایان
        متوسط: "خوب" پایان
        زیاد: "عالی" پایان
    پایان
پایان

تابع ریشه:
    ناپایا کلاس := وکتور {} برگردان وکتور<دانشجو>
    دیرکن کلاس.آزادکن()
    کلاس.بیفزا(دانشجو { نام = "سارا"، نمره = ۱۹ })
    کلاس.بیفزا(دانشجو { نام = "علی"، نمره = ۱۳ })
    کلاس.بیفزا(دانشجو { نام = "رضا"، نمره = ۹ })

    ناپایا شمار := نگاشت {} برگردان نگاشت<رشته، صحیح>
    دیرکن شمار.آزادکن()
    ناپایا جمع := ۰
    هر د در کلاس:
        ب := برچسب(سطح از(د.نمره))
        سرچاپ د.نام، د.نمره، ب
        جمع += د.نمره
        قبلی := شمار.دارد(ب) ? شمار.بگیر(ب) : ۰
        شمار.درج(ب، قبلی + ۱)
    پایان
    سرچاپ "میانگین:"، جمع / کلاس.طول()
    سرچاپ "عالی‌ها:"، شمار.بگیر("عالی")
    سرچاپ رشته.طول("پایان")
پایان
```

The same program in English is a direct keyword-for-keyword translation;
`salam translate en` produces it.

## 19. The Persian tutorial on salamlang.ir

The course at <https://www.salamlang.ir/learn/> teaches the whole language in
Persian, one lesson per page, and every example on it is compiled and run
when the site is built. Point Persian-speaking users to the matching lesson:

| Topic                                            | Lesson                                         |
| ------------------------------------------------ | ---------------------------------------------- |
| First program, `چاپ`/`سرچاپ`, comments, `ورودی`  | <https://www.salamlang.ir/learn/start/>        |
| Variables, `ناپایا`, `پایا`, globals             | <https://www.salamlang.ir/learn/variables/>    |
| Types, integer sizes, casts with `برگردان`       | <https://www.salamlang.ir/learn/types/>        |
| Operators, bitwise, ternary, `و`/`یا`/`وارونه`   | <https://www.salamlang.ir/learn/operators/>    |
| Strings and their methods                        | <https://www.salamlang.ir/learn/strings/>      |
| `اگر`/`وگرنه`                                    | <https://www.salamlang.ir/learn/conditions/>   |
| `تا`, `تکرار`, `هر`, `بشکن`, `گذر`               | <https://www.salamlang.ir/learn/loops/>        |
| `همخوان` and `ترابرد`                            | <https://www.salamlang.ir/learn/match/>        |
| Functions, defaults, overloads, multi-word names | <https://www.salamlang.ir/learn/functions/>    |
| Lambdas and function types                       | <https://www.salamlang.ir/learn/lambdas/>      |
| `دیرکن`, `ناب`, `درخط` and other modifiers       | <https://www.salamlang.ir/learn/defer/>        |
| Arrays and slices                                | <https://www.salamlang.ir/learn/arrays/>       |
| `وکتور` and `نگاشت`                              | <https://www.salamlang.ir/learn/collections/>  |
| Structs, methods, `ایستا`, `شامل`                | <https://www.salamlang.ir/learn/structs/>      |
| Enums, enums with data                           | <https://www.salamlang.ir/learn/enums/>        |
| `گونه`, new types, operator overloading          | <https://www.salamlang.ir/learn/custom-types/> |
| Generics, `میانجی`, `کاربست`, `پویا`             | <https://www.salamlang.ir/learn/generics/>     |
| `بسته`, `واردسازی`, `فراخوانی`                   | <https://www.salamlang.ir/learn/packages/>     |
| Package manager: `salam add`, `salam.toml`, tags | <https://www.salamlang.ir/packages/>           |
| Compiler rules and error codes                   | <https://www.salamlang.ir/learn/rules/>        |
| Values, references, memory                       | <https://www.salamlang.ir/learn/memory/>       |
| Compile-time `اگر`                               | <https://www.salamlang.ir/learn/compile-time/> |
| C interop, `درون‌داد`, `پیوند`                   | <https://www.salamlang.ir/learn/c-interop/>    |
| `spawn`/`join`                                   | <https://www.salamlang.ir/learn/threads/>      |
| Layout DSL `صفحه`                                | <https://www.salamlang.ir/learn/layout/>       |
| Full Persian/English glossary                    | <https://www.salamlang.ir/learn/keywords/>     |

The page lessons that follow the layout lesson (all under `https://www.salamlang.ir/learn/`, and in English under
`https://en.salamlang.ir/learn/`) teach every element, attribute and event of the page language with a
checked example for each: `page-text`, `page-structure`, `page-media`, `page-tables`, `page-forms`, `page-head` for elements;
`css-basics`, `css-text`, `css-backgrounds`, `css-borders`, `css-layout`, `css-responsive`, `css-motion`, `css-more` for the
style standard (the URLs keep the old `css` prefix), `layout/native` for native apps and `style-reference` for every property;
`events-mouse`, `events-keys-forms`, `events-drag-touch`, `events-media-more`, `events-dom` for JavaScript behaviour, and
`web-projects` for whole pages.
