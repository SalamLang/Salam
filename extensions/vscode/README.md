# Salam for Visual Studio Code

Language support for [Salam](https://github.com/SalamLang/Salam), in English and Persian: diagnostics as you type, completion, hover, navigation, rename and formatting through the Salam language server, plus syntax highlighting, snippets, and commands for building and running `.salam` files.

## Features

- **Language server** (`salam lsp`, started automatically):
  - errors and warnings as you type, with the compiler's own codes and help text, in English or Persian
  - completion for locals, globals, struct members, package members, keywords of the file's language, and block snippets that already end in `end`
  - hover with the declaration, its type and its doc comment, including the standard library
  - go to definition (into `std/` as well), go to type definition, find references, highlight, rename
  - outline, workspace symbols, folding, semantic highlighting that understands multi-word Persian names
  - signature help, quick fixes (did-you-mean, remove `mut`), and formatting through the compiler's formatter
- **Where am I**: the status bar shows the blocks around the cursor (for example `page › box › button`, or `func main › if true`), the lines that open and close the innermost block are highlighted, and `Salam: Show Blocks Around the Cursor` lists them to jump to one
- **Projects made by `salam init`**: a rocket in the status bar shows the platform that Run and Build use (web, `android`, `ios`, `linux`, `macos`, windows). Click it to switch. In such a project Run is `salam run --platform=...` and Build is `salam build --platform=...` from the project folder; other folders keep running the current file. `Salam: New Project` runs the `salam init` questions in the terminal
- **Tests**: Run test and Run benchmark above each `test_` and `bench_` function, and the tests in VS Code's Testing view
- **Debugging** with `salam dap`: press F5 in a Salam file to build it with debug information and debug it with gdb or lldb, with breakpoints, stepping and locals in the Salam source
- **Rich syntax highlighting** for `.salam` (English & Persian): keywords, types, built-ins, annotations, strings (including guillemets/text blocks), layout elements, operators, and TODO/FIXME markers
- **Comprehensive snippets** for declarations, control flow, loops, imports/exports, collections, I/O and docs with English and Persian triggers
- **Smart editing**: bracket/quote auto-closing (including `« »`), block-comment continuation, indentation/on-enter rules, and Salam file defaults
- **Run, build, debug and task integration** via `salam` commands, LSP, DAP, problem matcher and task definitions

## Requirements

The extension calls the `salam` compiler for its run and build commands, and needs Salam 0.7.4 or newer for the interpreter and the generator setting. Install it from [the releases page](https://github.com/SalamLang/Salam/releases), or with:

```sh
# Linux / macOS
curl -fsSL https://raw.githubusercontent.com/SalamLang/Salam/main/install.sh | sh

# Windows (Command Prompt or PowerShell)
powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/SalamLang/Salam/main/install.ps1 | iex"
```

If `salam` is not on your `PATH`, set `salam.compilerPath` to its absolute location.

Getting `Could not create SSL/TLS secure channel` from the PowerShell command (common on older Windows Server builds)? See the [installer troubleshooting note](https://github.com/SalamLang/Salam#quick-installing) in the main readme.

## Running a program

`Salam: Run File` is `salam run`: the program is compiled to machine code and started. Since Salam 0.7.4 the default generator is the native one, and the compiler falls back to LLVM or C for what native cannot build. `Salam: Run with Interpreter` runs the file with `salam run --backend=vm` instead, and `salam.run.backend` can make that, or a particular backend, the default for Run File. The old `salam.run.command` value `exec` still selects the interpreter.

## Running tests

Functions named `test_...` and `bench_...` (Persian: `آزمون...` and `محک...`) with no parameters and no result are tests and benchmarks, in a `*_test.salam` file or in the program file itself. The language server puts **Run test** or **Run benchmark** above each one; it runs `salam test <file> --run=^<name>$` (with `--bench` for a benchmark) in the terminal. `Salam: Run Tests in File` and `Salam: Run Benchmarks in File` run all of them.

The Testing view lists the tests of open Salam files and of the `*_test.salam` files in the workspace. Running them from there uses `salam test --format=teamcity` and shows each result, with the failure message on the test's line.

## Format on save

Turn on VS Code's own setting for Salam files only; the formatter is the language server (or `salam format` with an older compiler):

```json
"[salam]": {
  "editor.defaultFormatter": "salamlanguage.salam-programming-language",
  "editor.formatOnSave": true
}
```

Formatting is idempotent (a second pass changes nothing) and keeps every comment, so format on save never produces a diff on the next save.

## Settings

| Setting                  | Default | Description                                                                      |
| ------------------------ | ------- | -------------------------------------------------------------------------------- |
| `salam.compilerPath`     | `salam` | Path to the `salam` executable                                                   |
| `salam.languagePack`     | `auto`  | Keyword pack passed as `--lang` (`en`, `fa`); `auto` lets the compiler detect it |
| `salam.run.backend`      | `auto`  | `auto`, `native`, `llvm`, `c`, or the interpreters `vm` and `tree`               |
| `salam.blocks.highlight` | `true`  | Highlight the opening and closing line of the block at the cursor                |
| `salam.lsp.enable`       | `true`  | Run the language server                                                          |
| `salam.lsp.messages`     | `auto`  | Language of server messages: `auto`, `en`, `fa`                                  |
| `salam.trace.server`     | `off`   | Log the protocol traffic to the output panel                                     |

The language server needs a Salam release that has `salam lsp`. With an older compiler the extension falls back to formatting through `salam format` and says so in the Salam output panel. `Salam: Restart Language Server` restarts it after you update the compiler.

## The grammar is generated

`syntaxes/salam.tmLanguage.json` is not edited by hand. It is produced from the compiler's own keyword and type tables, so it cannot drift from the language:

```sh
salam run --backend=vm extensions/tools/gen_syntaxes.salam --timeout=180000
```

That one generator also produces the Sublime Text, Vim, Emacs, Kate, GtkSourceView, Notepad++, JetBrains, nano and micro definitions, so every editor stays in step. Change the generator and rerun it; a direct edit to the JSON will be overwritten.

## Licence

**This directory is MIT licensed.** See [LICENSE](LICENSE).

The rest of the repository is copyleft; see the licence file at the repository root. This directory is deliberately the exception: editor tooling, and the TextMate grammar above all, is only useful if other people can vendor it. [GitHub Linguist](https://github.com/github-linguist/linguist) and similar projects accept grammar dependencies only under permissive licences, and nothing that merely embeds a grammar should take on a copyleft obligation to do so.

Everything the extension ships is MIT and carries no copyleft dependency:

| Shipped file                                           | Notes                            |
| ------------------------------------------------------ | -------------------------------- |
| `syntaxes/salam.tmLanguage.json`                       | the grammar; plain data, no code |
| `language-configuration.json`, `snippets/`, `icons/`   | editor data                      |
| `README.md`, `CHANGELOG.md`, `LICENSE`, `package.json` | metadata                         |

One thing worth stating plainly rather than leaving implied: `src/` is written in Salam and imports the standard library, which is copyleft. It is excluded from the published extension by [`.vscodeignore`](.vscodeignore), so nothing derived from it is distributed in the `.vsix`. If you build it yourself, the result combines this MIT code with that library and the combination is governed accordingly. The grammar generator has the same property and now lives outside this directory entirely, at `extensions/tools/gen_syntaxes.salam`.

So a project that wants the grammar, the snippets or the language configuration can take them under MIT with nothing further to consider. That is the case Linguist and other consumers care about.

## Notes for grammar consumers

Salam identifiers may contain Arabic and Persian letters, so the patterns use `\x{HHHH}` escapes over the Arabic, Arabic Supplement, Arabic Extended-A and Arabic Presentation Forms ranges, plus ZWNJ and ZWJ. That is Oniguruma syntax, which is what `vscode-textmate` and GitHub use. Engines that spell codepoints `\u{HHHH}` instead, such as Ruby's Onigmo, need the escapes translated before the patterns will compile.

The scope name is `source.salam` and the only file extension is `.salam`.
