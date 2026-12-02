# Compiler diagnostics

Errors and warnings carry a code (`E001`, `W147`), a message, the source line
and an underline of the exact span. Three things decide how they look: the
style, the format and the character set.

| Axis | Flag | Values |
| --- | --- | --- |
| style | `--error-style=` | `rust` (default), `gcc`, `clang` |
| format | `--error-format=` | `human` (default), `json`, `xml` |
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
