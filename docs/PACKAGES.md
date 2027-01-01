# Packages: salam.toml, salam.lock and the package commands

A Salam project is a directory with a `main.salam` entry file and a
`salam.toml` manifest. `salam new <name>` and `salam init` create both.

```text
myapp/
  main.salam      the entry file; nothing else is ever picked as the entry
  salam.toml      what the project is and what it needs
  salam.lock      written by the package commands; commit it
  util/util.salam your own packages, one folder each
```

## salam.toml

```toml
[package]
name = "myapp"            # the program or library name (defaults to the folder)
version = "0.1.0"
salam = ">=0.5.9"         # oldest compiler this project builds with
kind = "bin"              # "bin" (default) or "lib"

[dependencies]
"github.com/owner/repo" = "v1.2.0"           # a GitHub package, pinned to a tag
"example.com/me/lib" = { path = "../lib" }    # a local folder standing in for a package
"github.com/owner/pay" = { version = "v1.0.0", optional = true }   # only with a feature, see below

[native.sqlite3]          # only in packages that wrap a C library
link = "sqlite3"
pkg-config = "sqlite3"
source-url = "https://www.sqlite.org/2026/sqlite-amalgamation-3530400.zip"
source-sha256 = "77823cb1..."
sources = ["sqlite-amalgamation-3530400/sqlite3.c"]
cflags = ["-O2"]
libs = ["m"]
apt = "libsqlite3-dev"
dnf = "sqlite-devel"
pacman = "sqlite"
brew = "sqlite"
winget = "SQLite.SQLite"
```

- **`[package].salam`** is checked by `salam add`, `update`, `deps` and
  `install`, for the project and for every dependency. A package that needs
  a newer compiler stops the command with "needs Salam X or newer; run:
  salam upgrade".
- **`[package].kind = "lib"`** makes a bare `salam build` produce a shared
  library, as if `--lib` was given. `--lib=static` still overrides it.
- **`[package].name`** names the executable or library that `salam build`
  writes for the project.
- **Dependency versions** are exact tags (`v1.2.0`), pseudo versions
  (`v0.0.0-<12 hex>`) for repositories without a release tag, or ranges:
  `^1.2` (any 1.x from 1.2.0; for 0.x, the same minor), `~1.2` (1.2.x) and
  `>=1.2`. `salam add pkg@^1.2` writes the range and locks the newest
  release inside it; `salam update` moves within it. A range a dependency
  sets is checked against the version the build ends up with.
- **`[lib] export_pub = true`** exports every `pub` function of the entry
  file as `<name>_<Function>` in a `--lib` build, so a library needs no
  `export:` block.
- **`[windows]`** sets what a Windows build of the project embeds:
  `subsystem` (`"console"` or `"windows"` for a GUI program with no
  console), `icon` (an `.ico` file), `manifest`, and the version resource's
  `version` (default `[package].version`), `company`, `description`,
  `product` and `copyright`. The command-line options `--subsystem`,
  `--icon`, `--manifest` and `--version-info` override them. `subsystem`
  applies to every Windows build; without it a `page:` program built for the
  native UI is `"windows"` and everything else is `"console"`. The other keys
  apply to builds with `--backend=native` or `--linker=builtin`.
- **`[native.<lib>.prebuilt.<platform>]`** lists a ready-built static library
  for one platform: `urls` (tried in order) or `url`, `sha256`, and `lib`, the
  path of the `.a` inside the archive (the `url` itself when it is the
  library). The platform is `<os>-<arch>[-<abi>]`: `linux-x86_64-gnu`,
  `linux-aarch64-musl`, `android-aarch64`, `windows-x86_64-gnu`,
  `macos-aarch64`, and so on; an entry under the older key without the ABI
  (`linux-x86_64`) is still used when there is no exact one.
  `tools/ci/native-prebuilt.py` and the "Native libraries" workflow build
  these archives for every target from the entry's sources and print the
  entries to paste.
- **The order a build tries**: the library bundled with the compiler for that
  target, the prebuilt archive, the C sources (compiled with
  `clang --target=<triple>` and the bundled sysroot for a `--target` build),
  then the system library. `prefer = "system"` in the entry, or
  `SALAM_NATIVE=system`, puts the system library first; so does
  `system-on = ["macos"]` on the systems it lists, for a library the
  operating system already ships. The result is
  static, so the program needs nothing installed where it runs.

## salam.lock

```toml
# Written by salam add, remove and update. Do not edit by hand.

[[package]]
path = "github.com/owner/repo"
version = "v1.2.0"
commit = "4f1c..."
sum = "sha256:9a0e..."
```

Every package the build can reach is listed, including dependencies of
dependencies. When two packages ask for different versions of the same
module, the newer one is used (minimal version selection, as in Go). `sum`
covers every file of the package except `.git` and `.salam-commit`, so a
download by Git and a download of GitHub's tar.gz give the same sum.
`salam deps` re-checks it.

Sums are also checked against `registry/sums.txt` in the Salam repository,
a reviewed list of `module@version sum` lines (fetched once a day;
`SALAM_SUMDB` points at another file or URL, `SALAM_SUMDB=off` skips it). A
download that differs from a published line is refused. `salam deps sums`
prints the lines for the packages a project uses, ready for a pull request
to that file.

Every sum is also kept in `~/.salam/pkg/sums.txt` the first time this
machine downloads a version. If a later download of the same version comes
out different (a tag that was moved after release), the command stops; if
the new copy is the right one, delete its line from that file. `salam deps
clean` keeps this file.

## Importing

```salam fragment
import net.http                          // standard library
import db.redis                          // standard library too, nothing to add
import "github.com/owner/repo"           // binds repo
import tools "github.com/owner/repo/sub" // the package in the repo's sub/ folder
```

Every package in the standard library comes with Salam, the database clients,
machine learning, audio and network services included. They need no entry in
`salam.toml` and no `salam add`; the commands below are for packages that
somebody publishes in their own repository. A `salam.toml` from an older
release that still lists a library package (`"db.redis" = "v0.5.9"`) keeps
working: the line is ignored, and `salam remove db.redis` takes it out.

A path import resolves to `<repo>/<last segment>.salam` (or
`<repo>/<sub>/<sub>.salam`). It only works inside a project whose
`salam.toml` lists the module.

**Major versions.** `import "github.com/owner/repo"` may use any release.
`import "github.com/owner/repo/v2"` is its own module that only takes v2.x
tags, so v1 and v2 can be in one program. A repository can keep v2 in a `v2/`
folder or at its root. To be usable beside v1, the v2 entry is named
`<repo>2.salam` and declares its own package name (`package repo2`); import
it with an alias:

```salam fragment
import "github.com/owner/greet"
import g2 "github.com/owner/greet/v2"
```

**GitLab subgroups.** `salam add gitlab.com/group/subgroup/project` finds
the real project path by asking GitLab (or Git) for the longest path that
exists, so a subgroup is not mistaken for a folder.

## npm packages

A program can use any npm package directly. There is no binding file and no
declaration to write:

```salam fragment
import js
import "npm:lodash"
import dayjs "npm:dayjs@^1"

func main:
    println lodash.chunk([1, 2, 3, 4], 2)
    println dayjs("2026-01-02").format("DD/MM/YYYY")
end
```

`salam add npm:dayjs` installs a package into the project's `node_modules`
with npm, `salam remove npm:dayjs` takes it out, and `package.json` records
it as in any npm project. Set `SALAM_NPM` to use another installer.
CommonJS and ES module packages both work.

`import "npm:name"` binds the package to its own name (`lodash`, or `core`
for `@babel/core`); write `import other "npm:name"` to choose one. A name is
`js.Value`, and every member, call, index and assignment on it is passed to
JavaScript:

| You write                  | What happens                       |
| -------------------------- | ---------------------------------- |
| `pkg.member`, `pkg[0]`     | read a property                    |
| `pkg.member = v`           | write a property                   |
| `pkg.call(a, b)`, `pkg(a)` | call a method or a function        |
| `pkg.Class.New(a)`         | `new pkg.Class(a)`                 |
| `each x in value:`         | walk an array                      |
| `(x: js.Value): ... end`   | pass a Salam closure as a callback |

Turn a result into a Salam value with `.Int()`, `.Float()`, `.Bool()`,
`.Str()` or `.Json()`, and build JavaScript values with `js.Of`, `js.Array`,
`js.Object` and `js.Parse`.

A JavaScript exception stops the program. Use `try pkg.TryCall("name", args)`
to catch one, and `.Await()` or `try value.TryAwait()` for promises.
`.Then(body)` waits for the promise and then runs `body`. `js.Run()` keeps a
server or timer program alive until `js.Stop()` or until nothing is left to
run. In `--platform=js` builds Node's own event loop does this and
`js.Stop()` has no effect.

`js` only comes with an npm package: a file that imports `js` without an
`import "npm:..."` is an error (E008). The modules of Node.js count, as in
`import "npm:path"`. The std and the programs in the Salam repository are
exempt. A page needs no JavaScript: it changes through its variables and takes
events as `ui.Event`.

In Persian source the package is `واردسازی جاوااسکریپت` and the methods have
Persian names (`منتظر ماندن`, `عدد صحیح`, `به رشته`, `جدید`). Names that
belong to the npm package keep their JavaScript spelling.

### Where it runs

| Build                               | How packages are used                                    |
| ----------------------------------- | -------------------------------------------------------- |
| `salam run`, `salam build` (native) | the program talks to a Node.js process it starts         |
| `--platform=js`                     | the output calls `require` directly                      |
| `--platform=web` (`page:` programs) | esbuild or bun bundles the packages into the page script |

In `--platform=js` and web builds, a Salam function that awaits must be called
by its name or handed to JavaScript as a callback. Calling it through a Salam
function value gives back the promise instead of the result.

A native program needs Node.js installed where it runs (`SALAM_NODE` names
the binary, `SALAM_NODE_ROOT` adds a folder to search for `node_modules`),
and each call crosses a process boundary, so avoid calls in hot loops. In a
native program a callback cannot await a promise, and packages cannot read the
program's standard input. Web builds look for esbuild in `node_modules`, then
`esbuild` and `bun` on `PATH`; `SALAM_BUNDLER` overrides it. A package that
needs Node.js built-ins cannot run in a browser.

## Commands

| Command                                 | What it does                                                                                |
| --------------------------------------- | ------------------------------------------------------------------------------------------- |
| `salam init [dir]` / `salam new <name>` | create `main.salam`, `salam.toml`, `.gitignore`                                             |
| `salam add <pkg>[@vX.Y.Z]`              | add the newest release (or that tag), download it, update both files                        |
| `salam remove <pkg>`                    | take it out of both files; the download stays cached                                        |
| `salam update [pkg...]`                 | move to the newest release **with the same major version**; it says when a new major is out |
| `salam update <pkg>@latest`             | move across a major version                                                                 |
| `salam deps`                            | download everything `salam.lock` lists and verify each sum; run it after a clone            |
| `salam deps --all-features`             | the same, and also the optional dependencies of every feature (see PROJECT_FILE.md)         |
| `salam deps clean`                      | empty the download cache                                                                    |
| `salam deps sums`                       | print `module@version sum` lines for `registry/sums.txt`                                    |
| `salam deps audit`                      | check every locked package without changing anything; exit 1 on a mismatch                  |
| `salam deps keygen <name> [--key=FILE]` | make a signing key for a publisher and print its registry entry                             |
| `salam deps sign <pkg>@<v> --key=FILE`  | sign a release and print the line for `registry/sigs.txt`                                   |
| `salam install <pkg>[/cmd][@v]`         | build that program's `main.salam` into `~/.salam/bin`                                       |
| `salam install`                         | the same for the project you are in                                                         |
| `salam uninstall [name]`                | remove an installed program; with no name, list them                                        |
| `salam search <words>`                  | search the standard library and `registry/index.toml`                                       |
| `salam build --lib[=static]`            | build a library and a C header from the entry file's `export:` block                        |

## Where things live

| Path                               | What                                              |
| ---------------------------------- | ------------------------------------------------- |
| `~/.salam/pkg/<module>@<version>/` | downloaded packages (`$SALAM_PKG` moves the root) |
| `~/.salam/pkg/native/`             | C libraries built from source or downloaded       |
| `~/.salam/pkg/installed.txt`       | what `salam install` put where                    |
| `~/.salam/bin/`                    | installed programs (`$SALAM_BIN` moves it)        |

## Environment

| Variable                      | Effect                                                                           |
| ----------------------------- | -------------------------------------------------------------------------------- |
| `SALAM_PKG`                   | the package cache root                                                           |
| `SALAM_BIN`                   | where `salam install` puts programs                                              |
| `SALAM_NO_GIT=1`              | download GitHub packages as tar.gz even when Git is installed                    |
| `SALAM_SUMDB`                 | the published checksum list (a file or URL; `off` to skip)                       |
| `SALAM_REGISTRY`              | a registry file or URL for `salam search` and the publisher keys                 |
| `SALAM_SIGDB`                 | the published signature list (a file or URL; `off` to skip)                      |
| `SALAM_NATIVE=source\|system` | build C libraries from source, or always use the system copy                     |
| `SALAM_NATIVE=system-first`   | use the system copy of a C library when there is one (the test runner's default) |
| `SALAM_NATIVE=offline`        | never download C libraries or their sources; use only the cache                  |
| `SALAM_NATIVE_MIRROR`         | a mirror tried first for `https://cdn.salamlang.ir/releases/` URLs               |
| `GITHUB_TOKEN` / `GH_TOKEN`   | raises GitHub's API rate limit for tag listing                                   |
| `GITLAB_TOKEN`                | sent to gitlab.com without Git, for private projects and the rate limit          |

## Fetching

With Git on PATH, versions come from `git ls-remote --tags` and a package is a
shallow fetch of the tag. Without Git, packages on github.com, gitlab.com
and codeberg.org come from each host's API as a tar.gz that Salam unpacks
itself; other hosts need Git. Git's own configuration applies, so private repositories work
with the credentials Git already has, and `url.<base>.insteadOf` can point a
module at a mirror. `tools/bash/test-packages.sh` uses that to test the
whole flow offline, with `salam serve` for the download and
`tools/salam/freeport.salam` (prints a free local port) to pick its port.

## Auditing the lock

`salam deps audit` re-checks what `salam.lock` promises, for every locked
package, and changes nothing:

- the downloaded tree in `~/.salam/pkg` still has the `sum` the lock records
  (a changed file is a problem);
- the sum is the same as the copy this machine downloaded first
  (`sums.txt` in the package cache);
- the commit the tree was fetched from is the commit the lock names;
- the registry list `registry/sums.txt` publishes a checksum for this
  version and it equals the lock (a different one is a problem; a version that
  is not listed is only a warning);
- the lock has a `sum` and a `commit` (a missing one is a warning).

The exit code is 1 when there is at least one problem, so it can run in CI
after `salam deps`. It also reports who signed each package and whether that
signer is trusted (see below).

## Signatures and publishers

A package is a plain Git tag, so by itself nothing says who published it. A
publisher can sign a release with an Ed25519 key:

1. `salam deps keygen alice --key=alice.key` writes the private key (mode 0600,
   never printed, never overwritten) and prints a `[[publisher]]` block with the
   public key and the module prefixes the publisher may sign. It goes into
   `registry/index.toml` by pull request.
2. After tagging, `salam deps sign github.com/alice/tool@v1.2.0 --key=alice.key`
   downloads that tag, signs `module`, `version`, `commit` and the tree `sum`
   (the same sum `salam.lock` records) and prints a line
   `module@version publisher commit ed25519:signature` for `registry/sigs.txt`.
   Signing needs Git, so that the commit is known.

When `salam add`, `salam update` or `salam deps` has a package, it looks the
signature up in `registry/sigs.txt` (fetched once a day like `sums.txt`;
`SALAM_SIGDB`), finds the publisher in `registry/index.toml`, checks that the
publisher may sign that module, and verifies the signature against the files it
downloaded. The result is written to `salam.lock` as `signer`, `signer_key`,
`signature` and `signed_commit`, so later checks work offline from the lock
and the cached tree.

- A signature that does not verify (changed files, another key, a publisher
  who is not listed or not allowed for that module, another commit) is an
  error. So is a registry key that differs from the one the lock recorded;
  after checking why, `salam update` accepts the new one.
- A package with no signature is a warning: `warning: <pkg> <version> is not
signed`. With `--require-signatures` (on `add`, `update`, `deps`, `install`)
  or `require-signatures = true` under `[build]` in `salam.toml`, it is an
  error, and `salam deps audit` counts it as a problem.
- `salam deps audit` prints the signer and whether the registry lists the key
  (`trusted`) or only `salam.lock` pins it (a warning).

What this does not cover: there is no key revocation (a leaked key stays valid
until its `[[publisher]]` entry is removed by a pull request, and old
signatures made with it keep verifying), no transparency log (nothing proves
the registry showed everyone the same keys and signatures), and no expiry or
rotation history. A signature proves that the holder of a registry-listed key
approved those exact files; it does not say the code is safe. A package whose
signature was never published, or a registry that is unreachable with an empty
lock, falls back to the unsigned case.
