# Compiler diagnostics

Errors and warnings carry a code (`E001`, `W147`), a message, the source line
and an underline of the exact span. Three things decide how they look: the
style, the format and the character set.

| Axis          | Flag               | Values                                        |
| ------------- | ------------------ | --------------------------------------------- |
| style         | `--error-style=`   | `rust` (default), `gcc`, `clang`              |
| format        | `--error-format=`  | `human` (default), `json`, `xml`              |
| character set | `--error-charset=` | `auto` (default), `unicode`, `ascii`, `plain` |

The character set only changes the `rust` style. `gcc`, `clang`, `json` and
`xml` print the same bytes everywhere, which is what editors and tools read.

## Character sets

`unicode` draws a box around the snippet:

```
error[E001]: unknown identifier 'oops_name'
   ╭─[ plain.salam:2:19 ]
   │
 2 │     println "a" + oops_name
   │                   ─────────
   │
   │ help: 'oops_name' is not defined in function 'main' and not defined globally.
───╯
```

`ascii` is the same report in plain characters, and is what pipes, files and
CI logs get:

```
error[E001]: unknown identifier 'oops_name'
 --> plain.salam:2:19
  |
2 |     println "a" + oops_name
  |                   ^^^^^^^^^
  |
  = help: 'oops_name' is not defined in function 'main' and not defined globally.
```

`plain` is one line per diagnostic, `file:line:col: error[E001]: message`,
followed by indented `help:` and `fix:` lines. It has no snippet and no
drawing characters.

## Labels

A label is a short note attached to a piece of the source. The main one sits
under the underline and says what is wrong right there; secondary labels point
at related code, even on other lines, such as the function a call does not
match.

```
error[E012]: 'add' expects 2 arguments, got 1
   ╭─[ calls.salam:6:10 ]
   │
 1 │ func add(a: int, b: int): int:
   │ ────┬───
   │     ╰─── defined here
   ⋮
 6 │     x := add(1)
   │          ─┬─
   │           ╰─── wrong number of arguments
───╯
```

The ASCII form puts the label of the last mark on a line right after it and
uses `|` and `+--` for the others:

```
error[E012]: 'add' expects 2 arguments, got 1
 --> calls.salam:6:10
  |
1 | func add(a: int, b: int): int:
  | -------- defined here
...
6 |     x := add(1)
  |          ^^^ wrong number of arguments
  |
```

A span that covers several lines (an incomplete `match`, a block that is
never closed) is drawn as its first line and its last line with the lines in
between left out, marked `⋮` (or `...`).

Diagnostics that have a label today: unknown identifier, unknown function,
a package that is not imported, a type mismatch in an assignment or
declaration, a wrong argument count, a reassigned constant, an unused or
never mutated variable, a non-exhaustive `match`, a block with no `end`, and
an owned struct field overwritten without freeing or left unfreed at a return
(E250 and W343), and a value used after a move (the use and the move).
The `plain` set and the `json` and `xml` formats do not carry labels.

## Picking one

`--error-charset` wins, then the `SALAM_DIAG_STYLE` variable (`unicode`,
`ascii`, `plain` or `auto`), then detection. Detection chooses `unicode` only
when all of these hold:

- stderr is a terminal (not a pipe or a file)
- `TERM` is not `dumb`
- on Linux, macOS and the BSDs, the locale is UTF-8: the first non-empty of
  `LC_ALL`, `LC_CTYPE` and `LANG` contains `utf-8` or `utf8`
- on Windows, the console accepted both the UTF-8 code page and virtual
  terminal processing (Windows 10 and newer, Windows Server 2016 and newer)

Everything else gets `ascii`, including Windows XP, 7 and 8, legacy consoles,
non-UTF-8 locales and redirected output. The Windows calls used
(`SetConsoleOutputCP`, `GetConsoleMode`, `SetConsoleMode`,
`GetConsoleScreenBufferInfo`) all exist on Windows XP; a console that rejects
the virtual terminal flag simply stays `ascii` and uncolored.

## Color

Color is added only on a terminal. In order of precedence:

1. `--color` and `--no-color`
2. `NO_COLOR` set to any non-empty value: off
3. `CLICOLOR_FORCE` set to anything but `0`: on, even when piped
4. `CLICOLOR=0`: off
5. `TERM=dumb`: off
6. stderr is a terminal: on

A Windows console without virtual terminal support never gets escapes unless
`--color` is given explicitly.

## Layout rules

- Tabs expand to the next multiple of 4 columns, and control and bidirectional
  control characters are shown as `\x1b` or `<U+202E>` instead of being printed.
- Columns count terminal cells: wide characters (CJK, emoji) take two, the
  zero-width joiner and non-joiner and Arabic marks take none, so the underline
  stays under the right text for Persian code.
- The underline covers the whole span when the compiler knows its length.
- On a terminal, a line wider than the window is cut around the span with an
  ellipsis. The width comes from the terminal (or `COLUMNS`). Redirected output is
  never cut, apart from the fixed per-line cap, so logs stay deterministic.
- Persian is written in logical order. A terminal that does not do bidirectional
  layout shows it reversed; the underline cannot fix that.

## What a message may mention

Messages talk about the source. Names the compiler makes up while it lowers
`try` and `throw` never appear: a type that is a throwing result prints as
`int throw`, and a hidden temporary prints as "the error of 'try'" or "the
value of 'try'". The same diagnostic at the same place is printed once, even
when a generic function is checked for several types.

When an unknown name is also declared in another `.salam` file of the same
folder, the help suggests `include` for that file only if the file can be part
of the program: a file with its own `main` and a `_test.salam` or `.test.salam`
file are never suggested.

The help of E148 (integer overflow) suggests the next wider signed type: `i64`
for an `i32` expression and `i128` for an `i64` one.

## Explaining a code

`salam explain E013` prints what a code means, why it happens and how to fix
it, with a short example. `--lang=fa` prints the Persian text, a bare number
such as `salam explain 59` means `E059`, and `salam explain --list` shows the
codes that have an explanation. An unknown code exits with 1.

## Codes for parse and lex errors

Syntax errors carry codes from a reserved range, `E400` to `E429`, so tools
and `salam explain` can name them:

| Code | Meaning                                        |
| ---- | ---------------------------------------------- |
| E400 | an expression was expected                     |
| E401 | a specific token was expected (`)`, `]`, `}`)  |
| E402 | a `:` was expected after a block header        |
| E403 | `end` was expected, or a block is never closed |
| E404 | a declaration was expected                     |
| E410 | any other expected token is missing            |
| E420 | an unterminated string literal                 |
| E421 | a character that cannot start a token          |
| E422 | a `;`, which Salam does not use                |
| E423 | a malformed numeric literal                    |
| E424 | `else if` written instead of `else cond:`      |
| E425 | a floating-point literal out of range for f64  |
| E426 | a name reserved for page code, in strict mode  |

`tools/ci/audit-diag-codes.sh` lists the parser, lexer and semantic error
sites that still have no code (`--count` prints only the number, `--max=N`
limits the list).

## Internal compiler errors

If the compiler itself crashes (a segmentation fault, a bus error, an illegal
instruction, an arithmetic fault or an abort) while it builds, checks, formats
or inspects a program, it prints a short message with the signal, the version and the command line:

```
salam: internal compiler error (SIGSEGV)
this is a bug in the compiler, not in your program; please report it at https://github.com/SalamLang/Salam/issues/new
  version: 0.7.5
  command line: salam check app.salam
  report bundle: /tmp/salam-ice-4242
```

The bundle folder holds `command.txt`, `version.txt` and `files.txt`, enough to
open an issue with. The message is in Persian when the language is Persian.
The handler is installed on Linux and macOS (x86-64 and arm64) and only for
commands that compile or inspect; `salam run` and `salam test` keep the exit
status of the program they run. `SALAM_ICE_TEST=1` raises a crash on purpose,
which is how the tests exercise it.
