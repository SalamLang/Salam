# The Salam language server

`salam lsp` is a [Language Server Protocol](https://microsoft.github.io/language-server-protocol/)
server built into the compiler. Any editor with an LSP client gets the same
features from it, for English and Persian Salam alike. There is nothing extra
to install: if `salam version` works, `salam lsp` does too (from 0.5.8).

```sh
salam lsp --version
```

## What it does

| Feature | LSP request |
| --- | --- |
| Errors and warnings as you type, with the compiler's codes and help text | `publishDiagnostics` |
| Hover: declaration, type and doc comment, also for the standard library | `hover` |
| Go to definition, declaration and type definition, into `std/` as well | `definition`, `declaration`, `typeDefinition` |
| Find references and highlight them, across the whole workspace | `references`, `documentHighlight` |
| Rename a symbol in every file that uses it | `prepareRename`, `rename` |
| Who calls this function, and what it calls | `callHierarchy` |
| Which structs satisfy an interface, which interfaces a struct satisfies, and the methods that implement an interface method | `implementation`, `typeHierarchy` |
| Reference counts above declarations, and `Run` above `main` in Visual Studio Code | `codeLens` |
| `include` and `import` paths open the file they name | `documentLink` |
| Inferred types after `name := value` | `inlayHint` |
| Completion: names in scope (block by block), struct members, package members, keywords, block snippets | `completion` |
| Parameter hints while typing a call | `signatureHelp` |
| Outline, breadcrumbs and workspace symbols | `documentSymbol`, `workspace/symbol` |
| Semantic highlighting, including multi-word Persian names | `semanticTokens/full` |
| Folding for blocks, comments and imports | `foldingRange` |
| Formatting through the compiler's formatter, and indent after `:` | `formatting`, `rangeFormatting`, `onTypeFormatting` |
| Quick fixes from the compiler itself: did-you-mean for names, fields and methods, add the missing `import`, remove an unused import, remove a `mut` that is never reassigned, prefix an unused name with `_`, turn a run of `if x == K` tests into a `switch` (when `switchLint` is on), add `pub` to a private field or method (in its own file), and rewrite `while`, `return`, `elif`, `for ... in`, `def`, `class`, `let` and `var` into Salam, spelled in the file's language | `codeAction` |
| Extract the selected statements into a function, or an expression into a variable (see [Refactoring](#refactoring)) | `codeAction`, `codeAction/resolve` |
| Smart selection | `selectionRange` |

Messages follow the editor's language: a Persian (`fa`) locale gets Persian
diagnostics and hover text. The error codes (`E012`) stay the same in both.

The same fixes are available outside the editor. `salam check` prints each
one under its error (`= fix: Remove 'mut'`), `--error-format=json` gives them
as edits with byte offsets, and `salam check --fix` applies the safe ones
(imports, a needless `mut`, foreign keywords) and checks again.

The editor checks ownership the way `salam check` does, so memory that is never
freed is reported as an error there too, not as a warning.

## Refactoring

### Rename

Rename (`F2`) changes the declaration and every use, including names inside
string interpolation, enum members in `match` arms and fields taken apart with
`{ ... } :=`. Before the edit is offered, the renamed files are analyzed again.
The rename is refused when that brings a new error, or when a name would then
refer to something else, for example a local renamed to the name of a global it
shares a function with. At most eight of the changed files are checked this way.
Renaming a method of an interface, or a method that implements one, is not
supported yet and is refused.

While the server is still indexing the workspace, rename is refused, because it
could not yet see every use. With `index` set to `false`, or in a workspace with
more than `indexMaxFiles` Salam files, there is no index, so rename reads the
workspace when you ask for it: every closed file that mentions the name is
analyzed before the edit is built. It is refused, with the reason, when more
than 40 closed files mention the name, when the workspace has more than 20000
Salam files, or when one of those files cannot be analyzed. Variables declared
inside a function need no search, and for a declaration without `pub` only its
own folder is read.

### Extract function

Select one or more whole statements in a function and choose
`Extract function` (in Visual Studio Code: `Refactor...`, `Ctrl+Shift+R`). The
server moves them into a new private function and calls it where they were:

- A local the statements only read becomes a parameter.
- A local they assign, grow or hand to a `&:` parameter becomes a `&:`
  parameter, so the caller sees every change, also when an error is thrown
  halfway. An immutable container that needs this gets `mut`.
- A local they declare and the rest of the function uses is returned, several
  of them as a tuple.
- Statements that end the function may `ret`; the call becomes `ret name(...)`.
- Statements that can throw give a `throw` function, called with `try`.
- Statements that use `this` become a private method of the same struct.
- Persian files get Persian keywords and a Persian name (`محاسبه`); English
  files get `extracted`. Rename it with `F2`.

The action is refused, with the reason shown by clients that display disabled
actions, when the result could behave differently: a `break` or `continue` that
leaves the selection, a `ret` that is not at the end of the function, a
`defer` directly in the selection, a change to a by-value parameter or a loop
variable that is read again, `mem.Free` of the caller's memory, or a generic
function. Before the edit is offered, the rewritten file is analyzed again, and
an edit that would bring a new error or warning is refused. A file that already
has errors is not refactored.

On clients that resolve code actions, the list is cheap and the edit is built
when you pick it.

### Extract variable

Select one expression and choose `Extract variable`. A new local (`value`, or
`مقدار` in a Persian file) is declared on the line above the statement, with the
selected expression as its value, and the selection is replaced by its name.
Only that occurrence changes. It is refused when the move could change what the
program does: the expression is only sometimes evaluated or is evaluated again
and again (the right side of `and` and `or`, an `else` condition, an `until`
condition), it is changed where it stands (an assignment target, a `&:`
argument, a container that is grown), or a call would move across another one.

## Options

Send them as `initializationOptions`, or later in
`workspace/didChangeConfiguration` under a `salam` key:

| Option | Default | Meaning |
| --- | --- | --- |
| `stdlibPath` | the compiler's own lookup | same as `--stdlib-path` |
| `messages` | from the client's `locale` | `en` or `fa` |
| `defines` | `[]` | conditional compilation flags, as `-D` takes them |
| `profile` | `""` | the `[profile.NAME]` of `salam.toml` to check the code with, as `--profile` takes it |
| `features` | `[]` | features of `salam.toml` to turn on in addition, as `--features` takes them |
| `formatFixOrder` | `false` | let formatting reorder top-level declarations, like `salam format` |
| `index` | `true` | analyze every Salam file in the workspace in the background, for references, rename, call hierarchy and code lens |
| `indexMaxFiles` | `400` | skip the background index when a workspace has more Salam files than this |
| `switchLint` | `off` | `warn` reports a run of `if x == K` tests that could be one `switch` (W145) and offers the rewrite as a quick fix |
| `switchLintMin` | `4` | the shortest run `switchLint` reports (at least 2) |

A project can also give the editor and `salam check` the values a build script passes, in its `salam.cfg` (found by walking up from the file). A line `const NAME = VALUE` is read like `-dNAME=VALUE` and a line `define NAME = VALUE` like `-DNAME=VALUE`, so names such as `SITE_LANG` in a site are known while editing and checking. A name the `defines` option, or `-d` and `-D` on the command line, already sets is kept. The build ignores these lines.

In a project whose `salam.toml` has `[features]`, the editor turns on the `default` features, or those of `profile` and `features`, the way `salam build` does, so code under a top-level `if NAME:` is checked for that set. A profile or feature that the project does not have leaves it on the default set.

The same can be set on the command line: `salam lsp --stdlib-path=DIR --messages=fa`.

## Editor setup

### Visual Studio Code

Install the Salam extension (`extensions/vscode`). It starts the server by
itself; `Salam: Restart Language Server` restarts it after a compiler update.

### Neovim

The plugin in `extensions/vim` starts the server for `salam` buffers:

```lua
require('salam').setup({ lsp = true })
```

Without the plugin, Neovim 0.11 needs only:

```lua
vim.filetype.Add({ extension = { salam = 'salam' } })
vim.lsp.config('salam', { cmd = { 'salam', 'lsp' }, filetypes = { 'salam' }, root_markers = { 'salam.salam', '.git' } })
vim.lsp.enable('salam')
```

### Emacs

`salam-mode` registers the server with both clients, so `M-x eglot` or
`M-x lsp` in a Salam buffer is enough.

### JetBrains IDEs (IntelliJ IDEA, GoLand, PyCharm, WebStorm, CLion, Rider, Android Studio)

Install the free [LSP4IJ](https://plugins.jetbrains.com/plugin/23257-lsp4ij)
plugin, then the Salam plugin built by `extensions/jetbrains/plugin/build.sh`
(**Settings | Plugins | Install Plugin from Disk**). It starts `salam lsp` for
`.salam` files and adds TextMate highlighting; see
[`extensions/jetbrains/README.md`](../extensions/jetbrains/README.md).

Without the Salam plugin, LSP4IJ alone works too. In **Settings | Languages &
Frameworks | Language Servers** add a server:

- **Name:** `Salam`
- **Command:** `salam lsp`
- **Mappings | Filename patterns:** `*.salam`, language id `salam`

For highlighting before the server answers, also import the TextMate bundle
described in `extensions/jetbrains/README.md`.

### Sublime Text

With the [LSP](https://packagecontrol.io/packages/LSP) package, add to
**Preferences | Package Settings | LSP | Settings**:

```json
{
  "clients": {
    "salam": {
      "enabled": true,
      "command": ["salam", "lsp"],
      "selector": "source.salam"
    }
  }
}
```

### Helix

In `languages.toml`:

```toml
[language-server.salam]
command = "salam"
args = ["lsp"]

[[language]]
name = "salam"
scope = "source.salam"
file-types = ["salam"]
roots = ["salam.salam"]
comment-token = "//"
indent = { tab-width = 4, unit = "    " }
language-servers = ["salam"]
```

### Kate

In **Settings | Configure Kate | LSP Client | User Server Settings**:

```json
{
  "servers": {
    "salam": {
      "command": ["salam", "lsp"],
      "highlightingModeRegex": "^Salam$"
    }
  }
}
```

### Any other client

Run `salam lsp` over stdio. The server speaks LSP 3.17 with UTF-16 positions
and incremental document sync.

## Debugging: `salam dap`

`salam dap` is a [Debug Adapter Protocol](https://microsoft.github.io/debug-adapter-protocol/)
server for editors. On a `launch` request whose `program` is a `.salam` file
(or a project folder), it builds the program with debug information, then
hands the session to gdb 14 or newer (`gdb -i=dap`) or `lldb-dap`. The
debug information points back at the Salam source, so breakpoints, the call
stack, stepping and local variables all work in `.salam` files.

```json
{ "type": "salam", "request": "launch", "name": "Debug Salam file", "program": "${file}" }
```

- **Visual Studio Code:** the extension registers the `salam` debugger; press
  F5 in a Salam file.
- **JetBrains IDEs:** with LSP4IJ, add a **Debug Adapter Protocol** run
  configuration whose server command is `salam dap`, and set `program` in its
  launch parameters.
- **Neovim (nvim-dap), Emacs (dape), Helix, Zed:** register an executable
  adapter `salam dap` with the launch configuration above.

The program is built through the C backend with gcc, clang or `cc`, whichever is found first (`SALAM_DAP_CC` picks one), because that build carries the local variables a debugger shows. `SALAM_DAP_DEBUGGER` picks the debugger explicitly, for example
`SALAM_DAP_DEBUGGER=lldb-dap`. `salam dap` runs on Linux and macOS; on Windows,
point the editor at `lldb-dap` and a program built with `salam build -g`.

## How it works

The server keeps every open document in memory. After an edit settles
(200 ms), it starts `salam lsp --analyze` on the document, a short-lived
worker that runs the compiler frontend: lexer, parser, conditional
compilation, layout, and the full semantic pass, with the other open
documents passed in as unsaved overlays. The worker writes one snapshot:
diagnostics, outline, folding, semantic tokens, every resolved reference with
the declaration it points at, and the scopes that completion needs.

Queries are answered from the latest snapshot without waiting, so hover stays
instant while a large file is being analyzed. A new edit cancels an analysis
that is still running. Requests whose answer depends on exact positions
(outline, folding, semantic tokens) wait for the analysis of the current text.

When nothing else is pending, the server also walks the workspace folders
(skipping hidden directories, `node_modules`, `build`, `out`, `dist`, `target`
and a bundled `std/`) and analyzes each Salam file in the background with a
lighter worker. Those snapshots answer references, rename, call hierarchy,
code lens and workspace symbols for files that are not open. Saving a file
queues the index again.

In a page project, a view is checked for its names and types without being
placed in a page first: the rules that only the generated page knows, such as
which values may be an address, are reported by `salam check`.

A file inside a folder package (`pkg/pkg.salam` plus siblings) is analyzed
together with its whole package, the way the compiler sees it on import.

The design and the roadmap are in [`docs/design/LSP.md`](design/LSP.md).

## Troubleshooting

- **Nothing happens:** run `salam lsp --version`. An older compiler prints
  `unknown command`; update Salam.
- **Imports of `std/` are not found:** set `stdlibPath`, or check that
  `salam check yourfile.salam` works from a terminal.
- **The client shows "analysis failed":** the worker crashed on that file.
  `salam check` on the same file usually shows why; please report it with the
  file attached.
