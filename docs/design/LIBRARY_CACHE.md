# Compiled libraries

The goal: a standard library or downloaded package that has not changed is
not compiled again. The end state is one cached unit per module that holds
both its interface, so it is not read, lexed, parsed or analysed, and its
generated output for each backend. Release builds stay whole-program.

This document says why the compiler does not already work that way, what is
cached today, and what each remaining stage needs.

## Why a library is compiled with the program

The compiler analyses and generates the whole program as one unit.

- One semantic pass owns every package. Types, symbols and scopes are integers
  into shared tables, and analysis rewrites the AST in place.
- Generic functions and structs are instantiated while the program is
  analysed, from the template's AST, into the program.
- Several analyses read function bodies across packages: ownership and string
  release summaries, reference parameter marking, reachability.
- Conditional compilation depends on the target and on `-d` defines.
- Backends emit what the program reaches. Some code in a library function also
  depends on the whole program, for example whether output takes a lock.
- Whole-program output is what lets a release build inline across packages
  and drop everything unused.

None of this needs C. The C backend writes one file per module because its
output is a program for a C compiler, and the other backends write one module
because that was the simplest correct shape.

### Where the time goes

Measured with callgrind on `authapi`, a JWT login service written with the raw
router (about a thousand functions, nearly all from `std`), native backend,
development build. `tests/en/api/authapi/` is the same service as an API
project.

| Build                    | Instructions | User CPU, 4 runs on a loaded machine |
| ------------------------ | ------------ | ------------------------------------ |
| before #4460             | 18.2 billion | 6.30 to 6.50 s                       |
| after #4460              | 11.0 billion | 3.88 to 4.14 s                       |

Reading, lexing and parsing the packages that analysis loads was under 1% of
the instructions, so caching tokens or syntax trees alone would save almost
nothing. #4460 removed two other costs: the LLVM and native backends read and
parsed every library file a second time to find `link` lines (15.6%), and name
lookup in a scope was a linear search (24%). What remains is mostly analysis of
function bodies, the ownership summaries and LLVM IR text generation. A cache
has to skip those to matter. A hello world build is about 1.1 billion
instructions of almost nothing but library code, and #4460 did not change it.

### Skipping unused std bodies

`check`, the JavaScript backend and page sources already analyse a std function
body only when something asks for it (`skip_std`). C, LLVM and native builds
analyse every body. Turning the same switch on for the LLVM path does not work
yet: code generation emits functions that analysis never asked for, because
calls the generator inserts itself (in `core`, `str`, `mem` and elsewhere) do
not go through overload resolution. With `core`, `str` and `mem` still analysed
in full, hello world gave identical IR and 6% fewer instructions, and
`authapi` failed in code generation. The experiment is on the branch
`wip/lazy-std-analysis`. To finish it, code generation has to be able to demand
a body (with its ownership pass) or semantic analysis has to record every
function the generator can call.

## Unused code today

| Backend | Development build                                                | `--release`                                               |
| ------- | ---------------------------------------------------------------- | --------------------------------------------------------- |
| C       | reachability pruning before codegen; with the cache, library     | reachability pruning, whole program, `-O2` or `-O3`       |
|         | packages are compiled whole and the linker drops unused sections |                                                           |
| LLVM    | only reached functions are emitted; LLVM removes unused internal | the same, whole program, `-O3`                            |
|         | functions                                                        |                                                           |
| native  | only reached functions are emitted; `ng_gdce` removes the local  | the same, whole program                                   |
|         | functions and data nothing in the object references              |                                                           |

The built-in linker keeps the sections reachable from the entry point, merges
constant data, and folds identical functions with `--icf`. A native or LLVM
object has one code section, so the linker cannot drop a single function from
it.

## Stages

| Stage | What is skipped for an unchanged library        | State                              |
| ----- | ----------------------------------------------- | ---------------------------------- |
| 1     | the C compiler                                  | done, Linux                        |
| 2     | native code generation                          | done, x86-64 Linux                 |
| 3     | LLVM optimization and code generation           | done, x86-64 Linux                 |
| 4     | LLVM IR and C generation                        | not done                           |
| 5     | reading, lexing, parsing and analysis           | not done                           |
| 6     | JavaScript generation                           | only the Wasm editor's std scripts |

Stages 1 to 3 apply to development builds. They key an object on the exact
text it is compiled from, so a stale object cannot be linked, and they still
run the whole frontend and generator to produce that text.

### Stage 1: C objects

`driver_pkgcache.salam`. Each library module's C file is preprocessed, and the
hash of that text with the compiler and flags names the object.

### Stages 2 and 3: native and LLVM objects

`driver_unitsplit.salam` cuts the program's LLVM IR into one self-contained
module per library package plus one for the program, generic instances,
runtime helpers and global variables. `driver_unitcache.salam` names each
package object by the hash of its module with the compiler, code generator,
target and settings. See [the native backend](../NATIVE_BACKEND.md#package-objects).

A development build with package objects is larger than a whole build: for
the program above 806 KB against 598 KB with the native backend and 563 KB
against 439 KB with LLVM. A whole build inlines across packages and then
removes what that leaves unreferenced; across objects neither happens.
Splitting the functions into their own sections with `--icf` did not make the
native program smaller, so the linker's section removal alone does not recover
the difference.

Limits: a package module holds the functions the program reaches, so two
programs share it only when they use the same part of the package; calls
between modules are not inlined; macOS, Windows, other architectures,
shared and static libraries, cross builds and debug builds build whole.

The page server of `salam build --platform=web --ssr` is built whole. The
server builds of `salam serve --render` use the package objects: the dev loop
sets `SALAM_SSR_DEV=1` for its builds, because it rebuilds on every save and
does not ship the result.

### Stage 4: output that does not depend on the program

To name an object from the library's sources, and skip generating it, the
generated code must be a function of those sources and the build settings
only.

1. Emit every non-generic function of a package, not only reached ones.
2. Move whole-program decisions out of library code. Output locking
   (`out_locked`, `single_threaded`) must become a runtime or link-time
   choice.
3. Generate generic instances and derived functions with the code that asked
   for them, or key them by their type arguments.
4. Order global initialization from per-package records.
5. Emit one section per function and have nothing but real references keep
   it, or unused library code stays in every program.
6. Key on the digests of the package's sources and of every interface it
   uses, the defines, target, language pack and compiler.

### Stage 5: module interfaces

1. Give each package its own type and symbol tables, with references to other
   packages by stable name.
2. Keep generic templates, default argument expressions and constant values in
   the interface.
3. Record what the cross-package analyses need as per-function summaries:
   ownership and release effects, reference parameters, reachability edges,
   whether a function can start a thread.
4. Make analysis finish a package before its users start, with no later
   rewrite of its AST.
5. Serialize the result with a format version, and load it only when the key
   of stage 4 matches. Diagnostics that point into a library load its source
   on demand.

Stage 5 is the largest change: it restructures semantic analysis. It should
land behind a mode that builds both ways and compares the output. Stage 4
step 1 and step 5 are independent of it and can come first.

### Stage 6: JavaScript

`driver_js_cache.salam` already stores the emitted functions and globals of a
standard library module and splices them into a later build. Only the Wasm
build of the compiler fills and ships it (`std/js.cache`), and nothing there
checks that an entry matches the sources, because both come from one build.
A user wide cache needs the key of stage 4, and release builds must keep tree
shaking over the assembled functions.

A native web build (`--platform=web`, `--ssr`) now has a user wide
cache of its own for this: after a std module is compiled to JavaScript, its
functions, globals, imports and the minified names it created are written to
`<cache>/salam/pkgcache/js` (so `salam deps clean-build` and
`SALAM_PKG_CACHE_MAX_MB` cover it), and a later build splices them in. The key
of a module is the digest of the compiler build (version, commit, executable
path, size and time), of every `.salam`, `.toml` and `.json` file under the std
folder (so any std edit drops every entry), of the language, the ui target, the
name and whitespace minify switches, the safe switch and the defines, of the
module's path and whether it is the analysis entry, and of the name table the
minifier holds when the module starts. The last part keeps minified names
identical to a build without the cache: the generated names depend on the order
in which names were first used, so a module is reused only from the same
starting table, and it puts the names it created back. A page build does not
minify names, so its table is always empty and std modules are reused whatever
the program is; a script bundle with minified names reuses a module only while
the program before it creates the same names. Each module and setting has four
slots, picked by the digest of the starting table, so a program that changes
every run replaces entries instead of piling them up. An entry is a file with
its own key and a digest of its body; one that does not read back whole is
ignored and rebuilt. `SALAM_NO_JS_CACHE=1` turns it off. The editor build keeps
its shipped `std/js.cache`. Release builds still shake the assembled functions,
because only per module output is cached. Hashing the std folder costs about
0.1 s of CPU per script bundle. The test is `tools/bash/test-js-cache.sh`.
