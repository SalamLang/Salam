# 🚀 Getting Started with Salam

## 🌍 What is Salam?

**Salam** (سلام - _peace_) is a statically typed, compiled, general-purpose systems programming language designed to be efficient, readable, and inclusive.

- ✏️ Write code in **English** or **Persian (فارسی)**.
- ⚡ The general language transpiles to C and compiles to a native executable.
- 🌐 A built-in **layout DSL** compiles `.salam` files directly to HTML, CSS, and JavaScript.
- 🔗 Runs in the browser via the [web playground](https://editor.salamlang.ir/).

## ✅ Prerequisites

| Requirement                 | Notes                                                                                                                                                                                                            |
| --------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| A Salam release             | The installer below. On x86-64 and AArch64 Linux, Windows and macOS the native backend is the default; Linux, macOS and Windows x86-64 releases also have LLVM linked in                                         |
| A C compiler (sometimes)    | Only for the C backend (`--backend=c`, or when no other backend can build): [tcc](https://bellard.org/tcc/) (bundled on Windows), [gcc](https://gcc.gnu.org/) or [clang](https://clang.llvm.org/)                |
| The system C toolchain      | Linux and macOS, to link programs: `apt install gcc libc6-dev` (Debian, Ubuntu), `dnf install gcc glibc-devel` (Fedora), `pacman -S gcc` (Arch), `apk add build-base` (Alpine), `xcode-select --install` (macOS) |
| [Git](https://git-scm.com/) | To clone the repository                                                                                                                                                                                          |

## ⚡ Quick Install

The fastest way to get `salam` on your machine:

**GNU/Linux & macOS:**

```sh
{ curl -fsSL https://raw.githubusercontent.com/SalamLang/Salam/refs/heads/main/install.sh || wget -qO- https://raw.githubusercontent.com/SalamLang/Salam/refs/heads/main/install.sh; } | sh
```

The installer detects your OS and architecture and adds Salam to your PATH; open a new terminal afterwards.

Options go after `sh -s --`, for example `... | sh -s -- --dir ./bin --version 0.5.0`.
The shell installer takes `--dir DIR`, `--version X.Y.Z`, `--os NAME`, `--arch NAME`,
`--platform NAME`, `--no-modify-path` and `--help`. It detects your system and
processor by itself; `--os` (`linux`, `mac`, `freebsd`, `openbsd`, `netbsd`, `dragonfly`) and
`--arch` (`x86_64`, `i686`, `aarch64`, `armhf`, `riscv64`, `ppc64le`, `s390x`)
pick another build, and `--platform` names the exact release file. Run it with `--help` for
the full list.

The installers and `salam upgrade` download the `.tar.xz` release, which is
about 40% smaller than the `.zip`, whenever `tar`, Python or the installed
`salam` can unpack it. Otherwise, and for releases up to 0.7.8, they use the `.zip`.

**Downloads from Iran and other restricted networks.** Where github.com or
release-assets.githubusercontent.com time out, nothing needs to be configured:
the installers, `salam upgrade` and `salam upgrade-std` try the mirror at
`https://cdn.salamlang.ir/releases/` first (about 8 seconds to connect, no long
stall) and fall back to the same file on GitHub on any failure: a timeout, DNS,
TLS, a missing file, or a wrong size or checksum. The mirror copies GitHub's
names, so `https://github.com/SalamLang/Salam/releases/download/<tag>/<asset>`
is `https://cdn.salamlang.ir/releases/<tag>/<asset>`, the newest
release is the one line in `https://cdn.salamlang.ir/releases/latest`, and
`releases/index.json` lists tags, assets, sizes and sha256 values. The mirror is
served by the Salam project, not by GitHub; the trust model is HTTPS plus the
published `.sha256` file beside every asset (the installers reject a mirror
copy that does not match it and fetch from GitHub instead). New releases
reach the mirror within about 15 minutes. `SALAM_NO_CDN=1` turns the mirror off
and `SALAM_CDN=https://other.example` points at another one (only https is accepted, never plain http; an empty `SALAM_CDN`
also turns it off; on Windows use `SALAM_CDN=off`). Not mirrored: Linux
distribution and package-manager channels, `salam add` / `salam install`
packages from other repositories (those come from their own hosts), and the
installer script itself on the first line above, which is fetched from
raw.githubusercontent.com. Where that is blocked too, fetch
`https://cdn.salamlang.ir/install.sh` (or `install.ps1`) instead.

**Windows** (Command Prompt or PowerShell, the same line works in both):

```bat
powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/SalamLang/Salam/refs/heads/main/install.ps1 | iex"
```

Getting `Could not create SSL/TLS secure channel` from that `irm` call? That
happens when PowerShell's default protocol list doesn't include TLS 1.2,
which is common on older Windows Server builds even though the OS itself
supports it. Enable it as part of the command:

```bat
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = 3072; irm https://raw.githubusercontent.com/SalamLang/Salam/refs/heads/main/install.ps1 | iex"
```

If that still fails, use the `cmd.exe` installer below instead - `curl.exe`
and `certutil` negotiate TLS through Windows itself, not .NET, so they are
unaffected by this.

Or from `cmd.exe`:

```bat
curl -fsSLo "%TEMP%\salam-install.bat" https://raw.githubusercontent.com/SalamLang/Salam/refs/heads/main/install.bat && "%TEMP%\salam-install.bat"
```

Both land in `%USERPROFILE%\.salam\bin` and put that directory on your user
PATH; open a new terminal afterwards so the change is visible. `--dir DIR`
installs somewhere else, `--version X.Y.Z` picks an exact release, and
`--no-modify-path` leaves PATH untouched. The installer finds your processor by itself;
`--arch` (`x86_64`, `i686`, `arm64`) picks another build, `--os windows` is accepted
(Linux, macOS and the BSDs use `install.sh`, and the error prints the command), and
`--platform` names the exact release file (`windows-x86_64`, `windows-i686`,
`windows-arm64`). `SALAM_OS`, `SALAM_ARCH` and `SALAM_PLATFORM` do the same for the
command above: set one first, with `$env:SALAM_ARCH = "i686"` in PowerShell or
`set SALAM_ARCH=i686` in Command Prompt. Options go to the PowerShell installer
like this:

```bat
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm https://raw.githubusercontent.com/SalamLang/Salam/refs/heads/main/install.ps1))) --arch i686"
```

On Windows 7 and 8, where `curl.exe` and `irm` do not exist yet, bootstrap
with `certutil` instead:

```bat
certutil -urlcache -split -f https://raw.githubusercontent.com/SalamLang/Salam/refs/heads/main/install.bat "%TEMP%\salam-install.bat" && "%TEMP%\salam-install.bat"
```

Or download a pre-built binary from [GitHub Releases](https://github.com/SalamLang/Salam/releases).

### Updating

Once Salam is installed, it updates itself:

```sh
salam upgrade           # newest release: compiler, std/ and bundled tools together
salam upgrade --check   # only say whether a newer release is out
salam upgrade 0.5.4     # install that exact release, older ones included
```

`salam upgrade` asks the mirror (and then GitHub) for the latest release and runs the same
installer as above against the directory `salam` runs from, so the whole
bundle is replaced at once and an old `std/` never lingers. It leaves PATH
alone. A copy that Homebrew, Scoop, Chocolatey, winget, npm, Nix, snap or a
Linux distribution package installed is left to that package manager, and
`salam upgrade` prints the command to run instead (`--force` overrides that).
A compiler built from a source checkout is updated with `git pull` and a
rebuild.

To take only the standard library from the mirror or GitHub and keep the compiler as it is:

```sh
salam upgrade-std            # std/ from the main branch
salam upgrade-std --check    # only say whether it changed
salam upgrade-std v0.6.19    # a tag, a branch or a commit
```

The new `std/` is unpacked next to the old one and tried against this
compiler first; if it does not pass, nothing is replaced (`--force` installs it
anyway). The previous folder stays as `std.prev`, so going back is a rename.
A library from `main` can be newer than the compiler and use things the
compiler does not know yet, in which case `salam upgrade` is the way forward.

## 🔨 Build the Compiler from Source

The compiler is written in Salam. Its source lives in
[`compiler/`](../compiler/) and the standard library in [`std/`](../std/).
Building it needs an existing `salam` as the seed, such as a release from
the installer above.

```sh
sh tools/bash/build-selfhost.sh                     # seed: the salam on PATH -> ./salam
sh tools/bash/build-selfhost.sh --seed=/path/to/salam --output=/tmp/salam
```

`build-selfhost.sh` writes `salam` into the current directory and uses this
checkout's `std/`. The result has no LLVM linked in, so it compiles with the
C backend by default; pass `--llvm=DIR` with a `libsalam_llvm.a` built by
`std/llvm/native/build.sh` to link LLVM in.

`compiler/tools/bash/bootstrap.sh <seed>` does a three-stage build with a
fixpoint check, and `tools/bash/run-tests.sh` runs the compiler's test
suite (`SALAM=./salam sh tools/bash/run-tests.sh <section>` for one section).

## 👋 Hello, World!

Save the following to `hello.salam`:

```salam
func main:
    println "Hello, World!"
end
```

Compile and run:

```sh
salam build hello.salam --output=hello
./hello
```

Expected output:

```
Hello, World!
```

The exact syntax, with a grammar, the operator precedence table and a list of known quirks, is in [LANGUAGE_SPEC.md](LANGUAGE_SPEC.md).

## 🏗️ Compiling a Program with `salam build`

```sh
# compile to a native executable
salam build app.salam --output=app

# keep the generated temp files (C source, or LLVM IR) for inspection
salam build app.salam --keep-temp

# compile to an object file only
salam obj app.salam

# pass a compile-time flag (for conditional compilation)
salam build app.salam -DDEBUG

# define a compile-time constant the program reads by name
salam build app.salam -dMAX_USERS=500 -dBUILD_TAG=nightly
```

`-D` and `-d` are different tools. `-DNAME` sets a conditional-compilation
flag, which is only legal in an `if` condition. `-dNAME=VALUE` defines a
constant, as if the source had written `const NAME := VALUE` at top level:

```salam fragment
func main:
    println MAX_USERS       // 500, an integer
    println BUILD_TAG       // "nightly", a string
end
```

The name must be upper case (`A-Z`, `0-9` and `_`; `-` is not allowed), so a
build-injected constant reads as one wherever it appears. The value is taken
as an integer, a float, `true`/`false`, or otherwise a string; wrap it in
quotes to force the string reading (`-dVERSION="1.20"`). A bare `-dNAME`
means `true`. A constant declared in the source wins over one defined here.

The compiler's own build info is available under the same mechanism, with no
flag needed: `SALAM_VERSION`, `SALAM_VERSION_CODE`, `SALAM_GIT_COMMIT`,
`SALAM_GIT_DATE`, `SALAM_GIT_DIRTY`, and `SALAM_BUILD_DATE` - the last being
the moment your program was compiled, so a binary can print its own build
stamp.

### Faster float code

Float results are exact and repeatable by default. Two options trade that for speed, with the LLVM
and C backends:

- `--fp-contract` turns a multiplication followed by an addition into one fused multiply-add. It
  rounds once instead of twice, so the last bits can differ. It needs a CPU with that instruction:
  every AArch64 one, or x86-64 with `--native-cpu`. The build uses LLVM or C for it, unless you ask
  for the native backend with `--backend=native`, which has it on AArch64 only.
- `--fast-math` also lets additions be reordered, so a loop that sums floats can use vector
  instructions. The native backend supports it too. The C backend only takes the fused part.

`std/ai/tensor` is always compiled as if with `--fp-contract` by the LLVM and C backends, and by
the native backend on AArch64. Your own code is not affected.

### Finding your way around the commands

`salam --help` prints a short list of the commands. `salam help build` shows
one command with its options, and `salam help all` prints the whole text with
every command and option. `salam explain E013` explains a diagnostic code: what
it means, why it happens and how to fix it (add `--lang=fa` for Persian).

### 🔎 Checking without building: `salam check`

```sh
salam check app.salam                  # exit 0: no errors, exit 1: errors, exit 2: could not start
salam check app.salam --error-format=json
salam check app.salam --error-lang=fa   # English source, Persian diagnostics
salam check app.salam --backend=native # the rules of that backend, as `salam build` applies them
salam check app.salam --target=x86_64-windows-gnu   # the Windows branches of the program
```

`salam check` runs the part of `salam build` that comes before code generation,
with the same flags, and answers for the build you would get from them. It
exits non-zero whenever it prints an error, in plain and in JSON output alike.

`--error-lang=fa` (or `en`) picks the language of diagnostics and tool messages
independently of the source language: an English file keeps its English
keywords and identifiers and is still compiled as English, while its errors
are printed in Persian. Without the flag, messages follow the source language.

It reports:

- lexer, parser and conditional compilation errors in the entry file and in
  every package it imports, standard library packages too
- type, ownership and range errors in all of those files
- the sibling files of a package entry (`demo/demo.salam` with
  `demo/helpers.salam`) on the C backend; the LLVM and native backends read the
  entry file alone, so `salam check --backend=native` does too
- a package name claimed by two files, on the C backend
- a program with no entry function

These stay out, because they only exist once code is generated or a toolchain
runs, and finding them would cost a full build:

- errors from the LLVM and native code generators (`LLVM backend: ...`) and the
  C compiler failures of the C backend
- link errors: a missing library, an undefined `extern` symbol
- fetching and compiling native libraries (`link` and `[native.x]` in
  `salam.toml`), so the `SALAM_LINK_*` flags they set are not defined either
- options only the build reads: `--export`, `--cpu`, `--subsystem`, `--icon`,
  `--manifest`, `--version-info`
- `SALAM_CC_*` is only defined when you pass `--cc`, since no C compiler is
  chosen otherwise

In a page project (a `main.salam` with a page), name the file you are working
on and the check looks at that file and at what it uses:

```sh
salam check components/card.salam      # one component, page, store or server file
salam check main.salam                 # the whole project, as the build sees it
```

The project settings, stores, constants, server funcs, `lib/` code and other
components the file uses are read, so its names and types are judged as in the
build. The routes that show it and the other components are left out. Errors in
those files, and errors that come only from how another file uses this one, show
when you check `main.salam`, so check that before you commit. When the check
cannot be sure without the rest of the project (an error in another file, where
an element may stand, a value that must be constant), it checks the whole
project by itself and takes as long as that takes. `SALAM_CHECK_WHOLE=1` always
checks the whole project.

One difference is deliberate. A library has no entry function, and `salam check`
accepts one: a file whose package is not `main`, a `*_test.salam` file, a page
file, `--lib`, or a project with `kind = "lib"`. `salam build` on such a file
without `--lib` says there is no entry point.

### 📁 Project entry file: `main.salam`

Passing a single file always compiles exactly that file. When you pass a
**directory** instead, or nothing at all, the compiler builds "the project
in that directory", and its entry file is always `main.salam`:

```sh
salam build                 # build the project in the current directory
salam build .               # same
salam build ../myproject/   # build the project in ../myproject/
salam run                   # build + run the project here
salam run --backend=vm    # interpret the project here
```

- `<dir>/main.salam` must exist and define `main` (`ریشه` in Persian).
  No other filename is accepted and no scanning or guessing happens; a
  directory without `main.salam` is an error that names the file to rename.
- The default executable name for a project is its **directory name**
  (`myproject`, or `myproject.exe` on Windows), not `main`.
- `salam new <name>` creates `<name>/` with `main.salam`, `salam.toml` and a
  `.gitignore`. `salam init [dir]` writes a project into `dir` (the current
  folder by default) when it is empty; `.git`, `.gitignore`, `.DS_Store`,
  `README*` and `LICENSE*` (the last two in any letter case) do not count, and an
  existing file is kept. When it holds any
  other file or folder, the project goes into a new subfolder named after the project, and
  `init` stops if that subfolder is already in use. In a terminal `init` asks
  what you are making: the project name, an optional description, the type
  (`cli`, `http` or `dsl`, the Salam page language), the platforms (`web`,
  `android`, `ios`, `linux`, `macos`, `windows`, or all), the design system
  (`shadcn` or `none`, for `dsl`) and the web mode (`static`, `spa` or `ssr`).
  It writes a small starter project for that choice with a readme that explains
  each folder, and records the answers in `salam.toml` under `[project]`. A `dsl`
  project has the same files in every web mode (`main.salam`, `pages/`,
  `components/`, `stores/`), so changing `web` in `salam.toml` switches it;
  `salam new page|component|server|store NAME` adds a file in the right folder.
  The flags `--name=`, `--description=`, `--type=`, `--platforms=a,b|all`,
  `--design=` and `--web=` answer the questions up front and `-y` accepts the
  defaults, so scripts and pipes never wait for input. For `dsl` projects it
  also writes an `[app]` table (`id` made from the name, `name`, `version`) that
  the installers and the phone apps use; see [PROJECT_FILE.md](PROJECT_FILE.md)
  for every key of `salam.toml`.

  A project made this way builds and runs through the two usual commands:
  `salam run` serves a web project with live reload (or starts the first
  platform), `salam build` builds it, and `--platform=web|js|android|ios|linux|macos|windows|all`
  picks another target. `--platform=linux|macos|windows` and `--arch=x86_64|aarch64|i686|arm|riscv64`
  build for another OS or CPU without spelling the whole `--target=` triple (either one alone
  keeps the other from this machine).

Frontend (layout DSL) projects have no `main` function; there `main.salam`
is the project page:

```sh
salam build --platform=web   # build the page project here: main.salam if
                             # present, else EVERY layout page in the
                             # directory (multi-page site)
```

A `main.salam` layout page compiles to `index.html` (the web server entry
name), so `salam serve` picks it up directly.

`salam serve` also runs several sites from one process when you give it a
config file in Salam's block syntax:

```
server:
    site:
        listen = 80
        names = "example.com www.example.com"
        root = "/srv/example"
        location "/assets/": cache = 30d end
    end
    site:
        names = "blog.example.com"
        root = "/srv/blog"
    end
end
```

```sh
salam serve --config=web.salam --test   # check the file, exit 0 when valid
salam serve --config=web.salam          # run it
```

Sites are chosen by the `Host` header, files are sent with `ETag` and byte
range support, and `net/httpd` (see the std page) lists every setting.

### 🧩 Everything ships with Salam

The whole library is installed with the compiler: the database clients
(`db.sqlite`, `db.postgres`, `db.mysql`, `db.redis`, `db.opensearch`, ...),
machine learning (`ai.tensor`, `ai.nn`, `ai.llm`, ...), audio, the network services
(`grpc`, `ftp`, `ssh`, `net.websocket`, `net.http.swagger`, ...), `gui.webview`,
`opencv` and `excel`. [`std/`](../std/) holds them all and `salam search`
finds them. Import them like any other library; there is nothing to add or
download first:

```salam fragment
import db.redis
```

A package that wraps a C library (`db.sqlite`, `gui.webview`, ...) finds or builds
that library the first time a program that imports it is compiled; see
Native libraries below. Older projects may still list a library package in
`salam.toml`, such as `"db.redis" = "v0.5.9"`. Salam ignores those lines, and
`salam remove db.redis` takes one out.

### 📦 Packages from GitHub

A package outside the standard library, one that somebody else publishes, is
named by its repository and imported with a string:

```salam fragment
import "github.com/owner/repo"        // binds repo
import t "github.com/owner/repo/sub"  // the package in the repo's sub/ folder
```

These imports work inside a project only. `salam.toml` lists what the project
needs and `salam.lock` records the exact version, commit and checksum of each
download:

```sh
salam add github.com/owner/repo           # newest release, or @v1.2.0
salam remove github.com/owner/repo
salam update [github.com/owner/repo]      # newest release with the same major (@latest crosses it)
salam deps                                # download what salam.lock lists, verify checksums
salam install github.com/owner/tool       # build a program's main.salam into ~/.salam/bin
salam install                             # the same for the project you are in
salam uninstall [name]                    # remove an installed program, or list them
salam deps clean                          # empty the download cache
salam search websocket                    # standard library and registry/index.toml
```

A local package can stand in for a remote one with
`"example.com/me/lib" = { path = "../lib" }` in `[dependencies]`.
Downloads live in `~/.salam/pkg/<module>@<version>` (`$SALAM_PKG` moves it).
Git is used when it is installed; without it, packages on github.com,
gitlab.com and codeberg.org arrive as a tar.gz that Salam unpacks itself (`SALAM_NO_GIT=1` forces that path).
Dependencies of dependencies come from each package's own `salam.toml`, and
when two ask for different versions the newer one wins (minimal version
selection, as in Go).

The full reference for `salam.toml`, `salam.lock`, the commands and the
environment variables is [docs/PACKAGES.md](PACKAGES.md).

### 🔗 Native libraries

A package that wraps a C library says so with `link dynamic "sqlite3"` and
can describe that library in a `salam.toml` beside its source:

```toml
[native.sqlite3]
pkg-config = "sqlite3"
source-url = "https://www.sqlite.org/2026/sqlite-amalgamation-3530400.zip"
source-sha256 = "1e71ddf9..."
sources = ["sqlite-amalgamation-3530400/sqlite3.c"]
cflags = ["-O2", "-DSQLITE_THREADSAFE=1"]
apt = "libsqlite3-dev"
brew = "sqlite"
```

When a build meets that `link` line it links the library statically, so the
program needs nothing installed where it runs. It takes the first of these that
works: the copy the compiler carries for that target, the prebuilt archive for
the target's platform (downloaded from `cdn.salamlang.ir` or GitHub and checked
against its sha256), or the listed sources compiled once per compiler. Both are
cached under `~/.salam/pkg/native/`. The system library is the last resort.
It is the first choice with `prefer = "system"` in the entry, with
`SALAM_NATIVE=system`, and on the systems listed in `system-on`: SQLite says
`system-on = ["macos"]`, since every Mac has it. With none of these it stops and prints the install
command for this OS. `salam add db.sqlite` prints that library's status up
front (it adds nothing to `salam.toml`, since the package is part of the
standard library). `SALAM_NATIVE=source` skips the prebuilt archives and
`SALAM_NATIVE=offline` never downloads.

### 📚 Building a library

```sh
salam build --lib            # libNAME.so, libNAME.dylib, or NAME.dll + libNAME.dll.a
salam build --lib=static     # libNAME.a
```

Every backend builds libraries. The native backend is the default on the hosts
and targets it covers: it links a shared library with the built-in linker, with
no C compiler, for Linux (glibc and musl) and macOS targets (see "Shared
libraries" in [docs/NATIVE_LINKER.md](NATIVE_LINKER.md)), and archives a
static one with `ar` or `llvm-ar`. A library with `export_pub` in `salam.toml`,
`--export` or `--link-object` is built with the C backend by default.
`--backend=llvm` produces the object with LLVM and links it with `cc -shared`. A Windows DLL
also gets `NAME.def` and, when `llvm-dlltool` is installed, an MSVC import
library `NAME.lib`, next to the mingw `libNAME.dll.a`. With
`--backend=native` and a Windows target the compiler's own linker writes the
DLL and `libNAME.dll.a`, so no mingw `gcc` is needed, only the mingw-w64
runtime files.

The functions in the entry file's `export:` block become the library's C API,
under their own names, and `NAME.h` is written next to the library with their
prototypes. No `main` is needed: the runtime and the package's globals are
set up when the library is loaded. A Windows DLL can be built from Linux with
`--target=x86_64-windows-gnu --cc=x86_64-w64-mingw32-gcc`.

### 🪟 Windows programs: icon, manifest and no console

A `page:` program built for Windows with `--ui=native` is a GUI program: it
opens no console window. `--subsystem=console` or `--subsystem=windows` picks
the other kind for any program, on every backend and linker for MinGW targets.
`salam run` keeps the console so you can read the output.

A program or DLL built for Windows can also carry an icon (`.ico` or `.png`),
an application manifest and version information, with every backend and linker
except the tcc C compiler, which warns instead:

```sh
salam build app.salam --target=x86_64-w64-windows-gnu \
    --subsystem=windows --icon=app.ico --manifest=app.manifest \
    --version-info=version=1.2.0 --version-info=company="Example Ltd"
```

`--version-info` takes `version`, `company`, `description`, `product` and
`copyright`. A project can keep the same settings in `salam.toml`; paths are
relative to the project, and `version` defaults to `[package].version`:

```toml
[windows]
subsystem = "windows"
icon = "assets/app.ico"
manifest = "app.manifest"
description = "Salam demo"
company = "Example Ltd"
```

A project build takes the version, product name, description, company,
copyright and icon from `[app]` when `[windows]` does not set them. `--sign`
signs the result; see [DESKTOP.md](DESKTOP.md#signing) and
[PROJECT_FILE.md](PROJECT_FILE.md).

The compiler writes the resources itself, so no `windres` is needed. A GUI
program still starts in `main`. Started from a terminal it prints nothing
there: its output and error messages only show up when redirected to a file or
a pipe.

More examples live in [`tests/en/`](../tests/en/).

## 🎨 Formatting with `salam format`

`salam format` rewrites source files in place to canonical style.

```sh
# format a single file
salam format app.salam

# format every .salam file under the current directory, recursively
salam format

# check formatting without modifying files (exits 1 if any file needs changes)
salam format --check

# format with 2-space indentation
salam format app.salam --indent=2

# format with tabs
salam format app.salam --tabs

# format a Persian-language source file
salam format app.salam --lang=fa
```

Top-level code is split into sections: `package`, imports, includes, each
`link` kind, `extern`, pub consts, consts, vars, types and funcs (pub and
private apart). The formatter puts exactly one empty line between two
sections. Inside a section your own empty lines are kept, at most one in a row.

### Line width

Lines are kept within 100 columns. A statement that does not fit is broken in
this order, and a statement that fits is never touched:

- `println a, b, c` breaks after each comma, the later items indented one
  level.
- A call, struct literal or array literal that does not fit is broken after
  its opening bracket, its content is indented one level and the closing
  bracket gets its own line. Items stay together on one line when they fit
  there, and go one per line when they do not.
- A struct literal with more than three fields always puts one field per
  line. When it is the only argument of a call the call keeps the opening on
  its own line, as in `window.Inject(window.Event {` ... `})`.
- Array literals are packed: as many items per line as fit.
- When no bracket helps, a long `+`, `and` or `or` chain breaks after the
  operator (Salam continues a line only after an operator), with the rest
  indented one level.
- Strings are never split, comments stay where they are, and a one-line block
  such as `if x: f() end` is left as written.

### Page elements

Inside `page`, `component` and `page Name(params):` blocks every element is
laid out the same way: `name:` on one line, one `name = value` attribute per
line, indented, then the nested children, then `end` on its own line.

```salam
pub component Counter:
    n := 0
    heading:
        size = 1
        content = "Counter"
    end
    button:
        id = "inc"
        click = (): n++ end
        content = "Add"
    end
    box: end
end
```

The rules for the edge cases:

- An element with no attributes and no children stays on one line as
  `name: end`, also when it was written over two lines.
- An element with at least one attribute or child is always expanded, even
  with a single short attribute. The attributes are never wrapped.
- Attributes stay in source order and children keep their place after them.
- `if`, `else` and `each` blocks inside an element are expanded the same way:
  the header line, one attribute or element per line, `else:` and `end` on
  their own lines. This covers style conditions such as `if hover: color = "red" end`.
- A comment inside an element stays on its own line in the same place, and a
  comment after a value or after `end` stays on that line. An element that
  holds a comment is not blank, so its `end` goes on its own line.
- A function value keeps the line structure of the source. A lambda written on
  one line, such as `click = (): n++ end`, stays on the attribute line. A lambda
  whose body spans several lines keeps its body on separate lines, indented one
  level deeper than the attribute, with `end` aligned to the attribute.
- Persian files get the same layout with the Persian keywords.

## 🌐 Layout DSL - compile to HTML/CSS/JS

Salam includes a built-in DSL for describing web layouts.

```sh
# compile a layout file to page.html + page.css + page.js
salam build page.salam --platform=web

# produce a single self-contained HTML file
salam build page.salam --platform=web --inline

# compile every page in a folder (merged style.css)
salam build . --platform=web
```

The build also takes the `--ssr` option for a server rendered site.

A page is a tree of elements with `name = value` attributes:

```salam
page:
    title = "Hello"
    header:
        heading: size = 1 content = "Welcome" end
    end
    list:
        item: content = "Fast" end
        item: content = "Typed" end
    end
    link: url = "https://salamlang.ir" content = "Learn more" end
end
```

Elements and attributes are checked when the page is built: a misspelled name,
a value of the wrong type (a URL, a number, a color), a missing required
attribute or an element in the wrong place (an `item` outside a `list`) is a
compile error, with a suggestion for the closest valid name. See
[LAYOUT_ELEMENTS.md](LAYOUT_ELEMENTS.md) for every element and
[LAYOUT_SCHEMA.md](LAYOUT_SCHEMA.md) for how they are defined.

## 🖥️ Interactive REPLs

```sh
salam cli      # general-language REPL
salam page   # layout DSL REPL
```

## 🐳 Docker

Run a released compiler in Docker without installing anything else:

```sh
docker run --rm -v "$PWD":/work basemax/salam build app.salam --output=app

# or from a checkout, with the repository mounted at /work
docker compose -f docker/docker-compose.yml run --rm salam build app.salam --output=app
```

See the [Docker section in the main README](../README.md#-docker--docker-compose) for full details.

## 🧩 Editor Support

| Editor                 | Extension                                                                                                                                        |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Visual Studio Code** | [salam-programming-language](https://marketplace.visualstudio.com/items?itemName=salamlanguage.salam-programming-language) - syntax highlighting |
| **Web Playground**     | [editor.salamlang.ir](https://editor.salamlang.ir/) - no install needed                                                                          |

## 📚 Where to Go Next

| Resource                                                                                                                     | Description                                                     |
| ---------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------- |
| [Web Playground](https://editor.salamlang.ir/)                                                                               | Try Salam in your browser - no install needed                   |
| [GitHub Releases](https://github.com/SalamLang/Salam/releases)                                                               | Pre-built binaries for Linux, macOS, and Windows                |
| [Examples](../tests/en/)                                                                                                     | Ready-to-run programs covering basics, types, stdlib, and more  |
| [Editor readme](../editor/README.md)                                                                                         | How the WebAssembly playground is built and served              |
| [Platform & word-size support](PLATFORMS.md)                                                                                 | 32-bit vs 64-bit, the three backends, release matrix            |
| [Backend tiers](design/BACKENDS.md)                                                                                          | Which backends are tier 1, and the known differences            |
| [Standard library tiers](STD_TIERS.md)                                                                                       | Which std packages are stable and which are experimental        |
| [Stability policy](STABILITY.md)                                                                                             | What a release may break and how it is announced                |
| [Road to 1.0](ROADMAP_1_0.md)                                                                                                | What has to be true before 1.0, and where each item stands      |
| [Persian and English terms](GLOSSARY_FA_EN.md)                                                                               | One table of every keyword, type and built-in method name       |
| [Contributing Guide](../CONTRIBUTING.md)                                                                                     | How to fork, branch, build, and open a pull request             |
| [Code of Conduct](../CODE_OF_CONDUCT.md)                                                                                     | Community standards                                             |
| [Visual Studio Code extension](https://marketplace.visualstudio.com/items?itemName=salamlanguage.salam-programming-language) | Syntax highlighting and language support for Visual Studio Code |
| [Discord](https://discord.gg/HfY3QHDPdv)                                                                                     | Real-time community chat                                        |
| [Telegram](https://t.me/SalamProgrammingLanguage)                                                                            | Community on Telegram                                           |

## Binding a C library: `salam bind`

`salam bind foo.h` reads a C header and prints Salam declarations for it:
`pub const` for plain `#define NAME <number or string>` lines and enum members,
`pub struct` for structs, `pub type` for typedefs of scalars and pointers, and one
`extern:` block with a `pub func` per function. Use `--link=foo` to add the
`link dynamic "foo"` line and `-o FILE` (or `--output=FILE`) to write a file
instead of standard output. Put the result in a file, `include` it, and call the
functions as `name.Func(...)`, or paste it in front of your code.

```sh
salam bind sqlite3.h --link=sqlite3 -o sqlite3.salam
```

What it maps: `int` to `i32`, `unsigned` to `u32`, `long` to `i64` (as on 64-bit
Linux and macOS; on 64-bit Windows `long` is 32 bits, so edit those), `size_t` and
the `<stdint.h>` types, `float` and `double`, `bool`, `const char *` parameters to
`str`, other `char *` to `u8*`, `T *` to `T*`, `void *` to `void*`, function
pointers to `void*`, and a struct passed by value or pointer to the Salam struct of
the same name. A struct that is only declared (`typedef struct foo foo;`) is opaque
and is used as `void*`.

What it skips, with a line on standard error for each: unions, bit fields,
arrays and nested structs inside structs, `long double`, functions that take a
type the header does not define (for example one from `<stdio.h>`), anything
that is a Salam keyword, function-like macros and macros that are not a single
number or string, and `static` or inline functions with a body. It is a reader of
simple headers, not a C preprocessor: `#if` blocks are not evaluated, so declarations
under every branch are read. Check the output against the header before you rely on
a struct layout.
