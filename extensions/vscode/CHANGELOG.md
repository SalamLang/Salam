# Changelog

## Unreleased

- **Run test** and **Run benchmark** code lenses above each `test_` and `bench_` function (Persian: `آزمون` and `محک`), and the commands `Salam: Run Tests in File` and `Salam: Run Benchmarks in File`. The lenses need a language server from this release.
- The Testing view lists the tests of open Salam files and of `*_test.salam` files, and runs them with `salam test --format=teamcity`. A failed test shows every failure with its file and line.
- Run, Build, the test commands and New Project start the compiler as a task with its arguments as a list, in the terminal panel and in the same folder as before. File and folder names with spaces, quotes or Persian letters arrive unchanged. A name that contains `${` is refused, because the editor expands it.

## 0.7.5

- `Salam: Run File` compiles and runs the program (`salam run`) by default instead of interpreting it. With Salam 0.7.4 that is the native code generator.
- New setting `salam.run.backend` (`auto`, `native`, `llvm`, `c`, `vm`, `tree`). `salam.run.command` is deprecated and its value `exec` still selects the interpreter.
- `salam exec` was removed from the compiler. `Salam: Run with Interpreter` now runs `salam run --backend=vm` and needs Salam 0.7.4 or newer.
- The status bar shows which blocks the cursor is in, the opening and closing line of the innermost block are highlighted, and `Salam: Show Blocks Around the Cursor` jumps to any of them.
- In a project with `[project] platforms` in `salam.toml` (made by `salam init`), Run and Build use `--platform=` with the platform shown in the status bar; `Salam: Choose Platform for Run and Build` changes it.
- `Salam: New Project` runs `salam init`, so the wizard asks for the type, platforms and design in the terminal.

## 0.7.0

- The extension itself is unchanged in this version.
- This version is built and published without changes to the extension.
- Nothing in the extension changed since the previous entry; the compiler release carries the fixes.
- The extension needs no changes for the compiler fixes in this version.
- The language changes in this version are listed with the compiler release.
- Persian page attributes that take several words, such as `مسدودکننده`, accept the Persian value names without an error.
- The outline no longer lists the compiler's generated try names, and symbol ranges stay nested.
- Fixed "selectionRange must be contained in fullRange" in the outline: bad symbol ranges from an older language server are repaired in the editor before they are shown.
- Fixed "s2.Slice is not a function" from the Run button and the other commands. The 0.6.16 package was built by a compiler that emitted `Slice`, `Trim` and `Len` as JavaScript method names; a build from current sources runs. `bun run test` now loads the built `out/extension.js` under a stub `vscode` module and drives every command.

## 0.6.19

## 0.6.18

## 0.6.17

### Editing and highlighting

- Expanded snippets for control flow, loops, declarations, imports/exports, collections and I/O, with English and Persian triggers.
- Added TODO/FIXME highlighting in comments and improved language configuration (guillemet pairs, block-comment continuation, on-enter rules).
- Added Salam file defaults, a `salam` problem matcher and task definition for build/run integration.
- Added semantic token scopes and improved editor suggestion defaults for richer LSP-driven coloring/completion.
- Highlight `:=` as an assignment operator in the TextMate grammar.

### Language server

- The extension starts the Salam language server (`salam lsp`) and gets diagnostics, completion, hover, go to definition, references, rename, outline, folding, semantic highlighting, signature help, quick fixes and formatting from it.
- A `salam` debugger: F5 builds the current file with debug information and debugs it through `salam dap`.
- Settings `salam.lsp.enable`, `salam.lsp.messages`, `salam.lsp.formatFixOrder` and `salam.trace.server`, and the command `Salam: Restart Language Server`.
- Settings `salam.lsp.switchLint` and `salam.lsp.switchLintMin` turn on the W145 hint for a run of `if x == K` tests that could be a `switch`, with a quick fix that rewrites it.

### Packaging

- `vscode-languageclient` is bundled into `out/extension.js` (`bun run bundle`), so the package still has no `node_modules`.
- With a compiler that has no `salam lsp`, formatting still goes through `salam format` as before.

## 0.3.9

Grammar corrected against the compiler's own keyword and type tables. Each item below was checked by compiling a program that uses the construct, not by reading the source.

### Added

- `match` is highlighted as a control keyword. It is `TK_KW_MATCH` in the langpack and has been a language feature for some time, but nothing in the grammar matched it.
- `while` is highlighted again. The generator had stopped emitting it; the langpack still maps it to `TK_KW_UNTIL`, the same loop under a second spelling.
- The primitive types `int`, `uint`, `size`, `float` and `uchar`, none of which were highlighted before.
- `?` is highlighted as `keyword.operator.ternary.salam`.

### Fixed

- `^^` and `^^=` are highlighted as the power operators again. The generator emitted `**`, which the language does not accept: `2 ** 3` is rejected and `2 ^^ 3` compiles. The lexer treats `^` doubled as power.

### Removed

- `isize` and `usize` are no longer highlighted as primitive types. They are not Salam types, and the compiler rejects both with `E001: unknown type`. They exist only inside the LLVM backend.

### Licensing

- Added an explicit MIT `LICENSE` to this directory. The extension's `package.json` had always declared MIT, but with no licence file next to it the claim was ambiguous inside a GPL-3.0 repository.
