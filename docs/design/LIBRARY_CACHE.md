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

### Server rebuild under `salam serve --render`

Measured on `tests/en/ssr/site` with callgrind (21.9 billion instructions), the
server build (`build --ssr-server`, development, unit cache warm: 41 of 42
modules cached) of a rebuild after a page edit. Wall time was 4.8, 6.1 and 4.8 s
and user CPU 3.9, 4.6 and 4.2 s on a machine with a load average of 10. The
compiler's own time report puts 2.3 s in semantic analysis, 1.0 s in code
generation and 0.7 s elsewhere.

| Part                                                  | Share of instructions |
| ----------------------------------------------------- | --------------------- |
| lexing and parsing about 60 std packages              | 18%                   |
| semantic analysis of function bodies                  | 18%                   |
| ownership summaries, rewrites and automatic frees     | 10%                   |
| LLVM IR text for every reached function (12.8 MB)     | 14%                   |
| SHA-256 of that IR to name the package objects        | 4.5%                  |
| native code generation of the one module that changed | 5.5%                  |
| layout expansion and server page preparation          | 11%                   |
| the rest, spread over string and hash lookups         | about 20%             |

What this says about the cheap caches:

- Skipping the ownership and range diagnostics for std is already done:
  `s.lints` is false for std sources (`IsStdSource`), so those passes only run
  on the program. The remaining range and ownership checks measured here are
  the program's own code.
- Package objects are already reused (stages 2 and 3). A page edit changes the
  program's module (the page text is compiled into the server), so one module is
  rebuilt and the other 41 are not; what is left is the work that produces the
  text those objects are keyed on.
- A parse cache could save at most the 18% for lexing and parsing, minus the
  cost of rebuilding the tree. The syntax tree is one arena shared by all
  packages with global node IDs, so a stored package needs its IDs relocated
  and its side tables (aliases, rules, extensions) stored too. That is a large
  format for a gain below 0.5 s of a 4 s build.
- No function is expensive on its own: the largest single one is `strcmp` at
  4.5% (about 43 million string compares). Every remaining step feeds code
  generation, so a sound skip needs stage 4 or stage 5, not a cache in front
  of them.

Saving more than about 10% needs the analysis and IR text of an unchanged
package to be reused, which is the key and interface work of stages 4 and 5.

### What a first slice of stage 4 would have to key on

Looked at after the measurements above, to see whether a small sound slice
exists (skip the IR text of a library package that has not changed, keep the
analysis). Programs `a` (prints and calls `fs.Exists`) and `b` (the same plus
`pool.Go`, so output locking and threads are on) were built with the native
backend and `--keep-temp`, and the 800 functions both emit were compared:

- the text of a package module is the same in both programs when the same
  functions are reached (the `fs` module is byte identical), because each module
  is cut out with its own literals;
- only 3 of the 800 shared functions differ: `main`, `salam_out_lock` and
  `salam_out_unlock`, the whole-program choices of stage 4 step 2;
- program `b` reaches 34 more functions (834 against 800), so the reached set is
  part of the key.

So the text of a package is a function of its sources, its reached functions,
its generic instances and the build settings, as the design says. A key built
from those cannot be computed before the analysis: the reached set comes from
analysing the program, the ownership and string release summaries that decide
which frees the IR contains come from analysing the bodies of every package a
function calls, and a callee's signature and layout are part of a caller's text.
Skipping the IR text alone is also circular today, because the key of a package
object is the hash of that text. What a slice could save is the IR text of the
unchanged packages (14%) and its hash (4.5%), and only behind a key that covers
all of the above; nothing before the IR text gets cheaper without stage 5. The
experiment that skips analysis (`wip/lazy-std-analysis`) adds only the part of
`semantic` that stage 5 has to replace: code generation asks for functions the
analysis never resolved.

Current profile, same server build as above on a compiler built from main
(18.52 billion instructions): analysis `Run` 64%, of which ownership and string
release 22% (`ow_solve` 7%, automatic frees 6.8%, summaries 3.7%) and body
checking 22%; layout and server page preparation 13.6%; lexing and parsing
about 18%; unit text and hashing 13.8% of which SHA-256 4.6%. Each remaining
function is below 6%. The ownership passes rebuild a parent map per function
(`su_par_build`, about 2% of a hello world build); sharing one map between them
was not done because the string release pass (`sf_run`, `sf_hoist`,
`sf_obj_hoist`) rewrites function bodies between them, and a stale map gives a
wrong free; it was not proven that no rewrite comes between two users of one map.

### Skipping unused std bodies

`check`, the JavaScript backend and page sources analyse a std function body
only when something asks for it (`skip_std`). Page server builds
(`--ssr-server`) now do the same (`SetSkipUnreachedStd`). Three things make that
sound for code generation:

- a function used as a value (stored, passed, given to `spawn`) asks for the
  body of every overload (`lazy_demand_value`), because no call resolves it;
- functions with an external name are always analysed;
- code generation records the first function it reaches whose body was not
  analysed (`BodySkipped`). The driver then runs the same build again with
  `SALAM_CHECK_STD=1`, which analyses every body, and logs the name.

`SALAM_CHECK_STD=1` turns the skipping off. Other C, LLVM and native builds
still analyse every body.

The lexer jumps over a skipped body in these builds, and the body is read when
something asks for it. The generators of design system elements (`layoutgen`)
run in the interpreter in the same mode. The interpreter stops at a function
whose body was not analysed, and the generators then run again with all of std.

### Keeping std loaded between saves

`salam serve` starts a second process of the compiler, `salam __warm`, and gives
it each build (`driver_warm.salam`). The helper loads the std packages of the
last build and the generator package once, and forks for every build, so a save
pays only for the page itself.

- A request is one line with the folder, the log file, a note file and the
  command line. The answer is the exit code. The build writes the std packages it
  began with into the note, and the helper loads those when they changed.
- After an answer the helper prepares itself and then says `ready`. A save that
  comes before that is built the usual way.
- `salam serve --render` also compiles a server for each save. The helper starts a
  second one for that, with std loaded for the native target. Its requests carry
  a tag and its answers start with it, because a build whose page failed does not
  wait for its server.
- The note also lists the std functions the build reached, each after a `+`. The
  helper checks their bodies in advance, so a save checks only the code of the
  project.
  Other bodies and number tables stay unread in both helpers. A page
  that reaches a new one reads it itself, and the helper adds it afterwards.
- The packages in the note have the names the build looks them up by. A name
  that is only spelled another way would load the package again on every save.
- The page schema, its value names and the minified built-in scripts are loaded
  once too (`warm_keep_page`).
- The generated std text is a few megabytes. The helper keeps it with 2 MB of
  room at its end, so a save adds its own code in place and the rest of the text
  stays shared memory. Stored objects are linked from the cache folder after
  their digest was checked, without a copy.
- Before each build the helper compares the size and time of every std file with
  what it loaded. If one differs, or was written in the last two seconds, it
  answers `again` and ends, and the server starts a new one.
- A build that crashes the helper, or a helper that is gone, ends its use: the
  server builds the usual way from then on. `SALAM_NO_WARM=1` does the same from
  the start. Windows has no `fork` and always builds the usual way.

The output has to be the same as that of a build of its own, byte for byte, for
pages and for servers. The test is `tools/bash/test-dev-warm.sh`.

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
object has one code section. For a build from cached units the linker cuts the
sections of native objects into functions and leaves out the ones nothing
reaches: on ELF when the program uses Salam's own libc, on Windows and macOS
always (`nl_gcimage.salam`), together with their unwind entries.

## Stages

| Stage | What is skipped for an unchanged library        | State                              |
| ----- | ----------------------------------------------- | ---------------------------------- |
| 1     | the C compiler                                  | done, Linux                        |
| 2     | native code generation                          | done, not on Windows for ARM64     |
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

The page server of `salam build --platform=web --ssr` and `salam serve
--render` uses the package objects too. With `--release` it is built whole.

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
module's path, and of the name table the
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

### One analysis for all std scripts

A cold script bundle compiles about 40 std modules. Each one used to start its
own analysis, which loaded and collected the same packages again. Now the std
modules of a build share one semantic state (`js_shares`), as `check` already
did. The program's own modules never share it, so nothing of a program reaches a
stored script. A module records whether it needs `core` itself
(`prelude_err_asked`) and not whether the shared state has loaded it: the
modules it imports are queued as well and record their own need. Because of that
an entry does not depend on the order in which the modules were compiled.

### The ready cache of a release

`tools/bash/make-ready-cache.sh <salam> <std folder>` builds one small page in
English and one in Persian with `SALAM_READY_CACHE_OUT` set, and stores the page
cache and script cache entries they make in `std/.ready`. The release workflow
runs it for the packages whose compiler runs on the build machine (Linux
x86-64, musl and arm64, macOS, Windows x86-64); in the others the folder is
missing and the first build is slower. A compiler looks in the user's cache
first and then in `std/.ready`.

The seed of a ready entry has the platform where the seed of a local entry has
the path, size and time of the compiler, so that an installed package can use
it. Version, commit and the digest of the std sources still have to match, and
paths below the std folder are stored relative to it. An edited std or another
compiler therefore never uses a ready entry. The test is
`tools/bash/test-ready-cache.sh`.

Only page scripts and the page cache are ready made. A native, LLVM or C object
of a package holds the functions one program reaches, so an object made at
install time would rarely fit another program; that needs stage 4.

### The page cache

A page build also did work whose result depends only on the std folder and a
few inputs. `diskcache.salam` keeps those results in
`<cache>/salam/pkgcache/page`:

| Entry    | Content                                                          | Key besides the seed |
| -------- | ---------------------------------------------------------------- | -------------------- |
| `schema` | the element, attribute, value and function tables of std/layout  | none                 |
| `names`  | the English and Persian names of the std packages                | none                 |
| `gen`    | the text a layout generator program printed                      | the program, `SALAM_DESIGN`, and every `design.toml` and `salam.toml` from the page's folder and the current folder up |

The seed is the compiler build (version, commit, executable path, size and
time) and a 128 bit digest of every `.salam`, `.toml` and `.json` file under
the std folder. The digest is not cryptographic: it names files in a local
cache, and it is shared with the script cache and the unit cache keys. An entry
stores its seed, its key and a digest of its body, and one that does not match
is made again. Failed generator runs and a schema with errors are not stored.
`--no-pkg-cache` and `SALAM_PKG_CACHE=0` turn it off.

The generators may read files only through `std/layoutgen/design_config.salam`.
Another file they read must be added to `gen_std_disk_key`. The test
`tools/bash/test-page-cache.sh` checks this and the rest of the rules above.

### Reusing a whole page server

`build --platform=web --ssr` builds the server in a child process. When nothing
the server depends on has changed, the child copies the server of an earlier
build instead (`driver_srvcache.salam`, stored in
`<cache>/salam/pkgcache/server`). The name of an entry is a digest of:

- the seed of the page cache (compiler and std) and the seed of the unit cache;
- the arguments, `--define` and `--const` values, and the environment variables
  that reach a build (the list in `srv_settings`);
- every file below the folder of the entry file, except hidden ones,
  `node_modules` and the output folder. Files under `public/` count by name,
  size and time, the others by content;
- `salam.toml`, `salam.lock`, `salam.cfg` and `design.toml` in the folders
  above.

An entry also lists the sources read from other folders (included files,
packages) with their digests, and the names in those folders. All must match,
and the copied server must have the stored digest.

A server is stored only when it was built with the unit cache and the Salam
libc (so no library of the system is in it), and does not use
`SALAM_BUILD_DATE`, and when the project did not change during the build. Projects with more than 4000 files or
64 MB are built each time. Eight servers are kept for each project and
settings, and the oldest is dropped. A new environment variable that changes a server must be added to
`srv_settings`. The test is `tools/bash/test-server-reuse.sh`.

Page builds and page server builds also skip the report-only range and
ownership checks in std function bodies. The std function bodies themselves are
analysed only for a page that is drawn at build time (one with routes, built with
`--ssr`, `--prerender` or `--inline`): the script of each std package is compiled
and cached on its own, so a page's script does not need them. A page whose tree holds only page blocks, components,
elements, attributes and literals (`page_is_plain`) cannot name anything from
std, so the built-in packages are not loaded for it at all. `SALAM_LEAK_STD=1`, `SALAM_CHECK_STD=1` and a page
inside the std or compiler folder keep them.

### Keeping std code in a page server build

After an edit the server has to be built again, but the std code in it is
usually the same as before. The compiler still analyses the whole program. It
then takes a digest of the analysed std code (`llvm_stdkept.salam`):

- the tree of every std function and generic instance the server reaches, with
  its types, source positions, the functions it calls and whether a call hands
  out new text. A user function that std code calls counts by its signature;
- the types and constants of all packages. User types and constants count too,
  because a generic instance can hold them;
- how often the name of a private std function appears in the program, the
  settings, the compiler and the CPU level.

A record in `<cache>/salam/pkgcache/std-kept` under that digest lists the stored
objects, the functions in them, the globals they need from the program, and the
packages and startup order they lead to. When there is one, each std function is
written as an empty stub, only the object of the program itself is compiled, and
the stored objects are linked. The server has the same bytes as one built
without the record.

A record that does not fit is never used in part. If the program needs a helper
or a std function the record does not list, has another startup order, or an
object is missing or damaged, the build starts again without it and writes a new
record. The records are trimmed with the rest of the cache. They are used only
by the native backend in checked builds of a page server. A build that the helper
forks after it loaded std does not need them. The first build of a helper does:
the record also lists the std functions that were generated, which that build has
to tell the helper.

Anything new that code generation reads from the analysis must go into the
digest (`sk_node`, `sk_key`). The test `tools/bash/test-std-kept.sh` compares
each server with one built without a record.
