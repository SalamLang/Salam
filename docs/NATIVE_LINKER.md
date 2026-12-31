# Built-in linker

`--backend=native` writes its own object files, but turning them into an
executable still needs an outside linker: `cc` on Linux, mingw `gcc` for the
Windows target, or the lld embedded in LLVM builds of the compiler. This
document designs a linker written in Salam and shipped inside the compiler,
so that a native build needs no tool beyond `salam` itself.

## Goals

- `salam build --backend=native --target=x86_64-linux-musl` produces a static
  executable with no external program, using the musl sysroot the compiler
  already downloads (`crt1.o`, `crti.o`, `crtn.o`, `libc.a`,
  `libclang_rt.builtins-x86_64.a`).
- The result runs identically to the same objects linked by `cc -static`, on
  every test in the suite.
- Links fast: a hello world in a few milliseconds and the whole compiler in
  well under a second. Linking should never be the slow step of a native
  build.
- Errors read like compiler errors: an undefined symbol names the symbol and
  every object that wants it; a duplicate names both definitions.
- Deterministic output: the same inputs give byte-identical executables.

## Non-goals for the first phase

- Shared libraries. A program that links a system `.so` (sqlite, a database
  client, a GUI toolkit) keeps using the system linker. The driver decides per
  build (see "Driver integration"). Both are supported now: see phase 2 for
  programs that use a `.so` and "Shared libraries" for building one.
- General linker scripts, versioned symbols, symbol interposition, `--wrap`.
  A small subset of linker scripts is supported for freestanding programs: see
  "Freestanding programs".
- Debug information was left out of the first phase. It is supported now:
  see "Debug sections" under Writing.

## What the inputs contain

A census of the bundled musl `libc.a` (1342 members) and the CRT objects
shows a small, well-behaved surface:

| Feature | Seen |
|---|---|
| Relocations | `R_X86_64_PC32`, `PLT32`, `64`, `32`, `REX_GOTPCRELX` (about 10,000 in all) |
| Sections | `.text`, `.text.*`, `.rodata`, `.rodata.*` including `.rodata.cst*`, `.data*`, `.bss*`, `.init`/`.fini` (only in `crti.o`/`crtn.o`), notes |
| Symbols | global, local and weak (about 290 weak), no COMMON, no IFUNC, no TLS (musl keeps errno in the thread descriptor) |
| Absent | `.init_array`, `.fini_array`, `.eh_frame`, COMDAT groups |

Our own objects add `.init_array` (global initialisers and the flush hooks),
`.fini_array`, `.eh_frame`, and `R_X86_64_GOTPCRELX` for data that lives in
libc. Static user libraries (`link "foo" static`) are ordinary archives of the
same kind.

The linker supports exactly this set and rejects anything else with a clear
message naming the object, section and relocation, so a new input shape is
found by a test failure, never by a silent wrong binary.

## Pipeline

```
objects + archives
   -> read (ELF64 relocatable, ar with GNU symbol index)
   -> resolve symbols (archive members pulled in on demand)
   -> collect live sections (garbage collection from the roots)
   -> lay out output sections and segments
   -> assign symbol addresses, synthesise linker-defined symbols
   -> apply relocations (relaxing GOT loads where possible)
   -> write the executable
```

### Reading

- **ar**: the global header, then members. The `/` member is the GNU symbol
  index (big-endian count, offsets, names) and `//` holds long member names.
  Members are parsed lazily: the index says which member defines a symbol, and
  only those members are read.
- **ELF64 relocatable**: section headers, `.symtab`, `.strtab`, and the
  `.rela.*` sections. Only `ET_REL`, `EM_X86_64` and little-endian inputs are
  accepted.
- Inputs are memory-mapped or read whole; section data is referenced by
  offset, never copied until the output is written.

Our own object can skip the disk entirely: the driver can hand the linker the
in-memory sections, symbols and relocations that `nativegen` already holds.
The file path stays as the general interface for user `.o` and `.a` inputs.

### Symbol resolution

The standard Unix model, with archives scanned to a fixed point (as if every
archive were inside `--start-group`, which avoids order-dependent link
failures):

1. Add every symbol of every explicit object. A global definition clashing
   with another global definition is an error. A global replaces a weak one;
   between two weaks the first one wins.
2. While some global undefined symbol has a definition in an archive index,
   load that member and add its symbols.
3. Any undefined symbol left that is only weakly referenced resolves to 0.
   Anything else is an "undefined symbol" error listing its referencing
   objects.

Entry symbol: `_start` from `crt1.o`.

### Garbage collection

musl is built with one function per section, so collecting unreachable
sections keeps a hello world small. The roots are the entry symbol, every
`.init_array`, `.fini_array`, `.init` and `.fini` section, and `.eh_frame`
(kept whole in the first phase). A section is live if a live section has a
relocation against a symbol defined in it.

### Layout

A static, non-PIE executable based at `0x400000`, with three `PT_LOAD`
segments so that no page is both writable and executable:

| Segment | Flags | Contents |
|---|---|---|
| 1 | R | ELF and program headers, `.rodata*`, `.eh_frame`, `.eh_frame_hdr` |
| 2 | R X | `.init`, `.text*`, `.fini` |
| 3 | R W | `.init_array`, `.fini_array`, `.data*`, `.got`, `.bss*` |

Plus `PT_GNU_STACK` (non-executable stack) and `PT_GNU_EH_FRAME` for
`.eh_frame_hdr`. Segments are aligned to the page size and file
offsets are congruent to addresses modulo the page size. Input sections keep
their alignment and are placed in input order. Sections flagged
`SHF_MERGE` are split into their strings or constants and identical ones
kept once; see "Section merging and identical code folding".

`.init` and `.fini` are concatenated in link order: `crti.o`'s prologue, any
middle pieces, then `crtn.o`'s epilogue. That is the order `cc` uses.

### Linker-defined symbols

Listing every symbol that musl and the CRT objects reference but no archive
member defines gives exactly what the linker must provide:

- `__init_array_start`, `__init_array_end`, `__fini_array_start`,
  `__fini_array_end` (weak references, read by `__libc_start_init` and
  `exit`)
- `_DYNAMIC` (weak, resolves to 0 in a static link)
- `_GLOBAL_OFFSET_TABLE_` (a strong reference; it names the start of `.got`,
  which exists even when empty)

`main` comes from our object, `_init`/`_fini` from `crti.o`, and the complex
multiplication helpers (`__muldc3`, `__mulsc3`, `__mulxc3`) from
`libclang_rt.builtins-x86_64.a`, which is always passed as the last archive.
`__bss_start`, `_end` and `__ehdr_start` are defined as well, for tools and
for a future runtime that wants its own extent, but nothing in libc needs
them.

### Relocations

With `S` the symbol address, `A` the addend and `P` the address being
patched:

| Type | Value | Check |
|---|---|---|
| `R_X86_64_64` | `S + A` | none |
| `R_X86_64_32` | `S + A` | must fit in 32 unsigned bits |
| `R_X86_64_PC32`, `R_X86_64_PLT32` | `S + A - P` | must fit in 32 signed bits |
| `R_X86_64_GOTPCRELX`, `R_X86_64_REX_GOTPCRELX` | see below | |

In a static executable every symbol has a final address, so a GOT load is
relaxed in place when the instruction allows it: `mov reg, [rip + GOT(sym)]`
(opcode `8b`) becomes `lea reg, [rip + sym]` (opcode `8d`), and the
displacement becomes `S + A - P`. Forms that cannot be rewritten (`call` or
`jmp` through the GOT, or non-`mov` users) get a real 8-byte `.got` entry
holding `S`, and the relocation becomes PC-relative to that entry. This is
the same relaxation lld and GNU ld perform.

Every overflow is an error naming the symbol, the referencing section and
the offset.

### Writing

The ELF header (`ET_EXEC`, entry at `_start`), the program headers, then the
segment contents with file padding. A minimal section header table
(`.text`, `.rodata`, `.data`, `.bss`, `.symtab`, `.strtab`, `.shstrtab`) is
written so that `objdump`, `gdb` and `perf` can name functions. It can be
stripped with `--strip`. A shared library keeps its section headers even
then, without `.symtab` and `.strtab`: Android's loader refuses a library
that has none.

### Debug sections

Non-allocated `.debug_*` sections are kept from every object given on the
command line that contributes at least one live section; archive members'
debug sections are dropped (library debug info is not needed to debug the
program, and toolchain libraries ship DWARF 5 forms the linker does not
rewrite). Input sections with the same name are
concatenated in input order into one output section, written after the
loaded image and before `.symtab`, with no address. A symbol in a debug
section resolves to its offset inside that output section, which is what the
`R_X86_64_32` references from `.debug_info` to `.debug_abbrev` and
`.debug_line` need (the `ABS32`/`ABS64` types of i386, ARM, AArch64 and
RISC-V are applied the same way). A relocation against code that garbage collection
removed is written as 0, the usual tombstone. `--strip` drops them along
with the section headers (a shared library keeps those of its loaded
sections). The DWARF 5 that `-g` writes adds `.debug_addr`,
`.debug_rnglists` and `.debug_loclists`; `DW_AT_addr_base` and the list
offsets are relocations like the rest, and the list entries are offsets
from the unit's base address, so each object's sections are concatenated
without being rewritten.

PE output places each merged `.debug_*` section after `.reloc` as a
discardable section, names it through a COFF string table that
`PointerToSymbolTable` points at, resolves `IMAGE_REL_AMD64_SECREL` to the
offset inside the merged section and `ADDR64` to the virtual address
without a base relocation.

When objects carry CodeView (`.debug$S`, and `.debug$T` holding only the
pointer, struct, field list, array, enum, procedure, argument list and
function ID records the native backend writes, which is what `-g` gives on Windows targets), the PE linker also writes `<name>.pdb`
next to the executable (`nl_pdb.salam`) and points a debug directory entry
with an `RSDS` record at it, so WinDbg, Visual Studio and
`llvm-symbolizer` find functions and lines without the DWARF. The PDB is an
MSF file with 4 KiB blocks holding:

- the info stream (GUID, age and a `/names` entry);
- the TPI stream, with every object's `.debug$T` records appended and their
  type indices shifted (in the records and in the module's symbols), plus
  its hash stream (names for structs and enums, JamCRC for the rest), which
  debuggers use to resolve forward references; the IPI stream, with the
  `LF_FUNC_ID` records split out of the same `.debug$T` sections (each
  object gets a map from its own indices to the TPI or IPI ones, applied to
  the records, to the module's symbols, including `S_INLINESITE`, and to its
  inlinee line entries);
- DBI, with module info, section contributions, a section map, file info
  and a section header stream;
- `/names`;
- one stream per object, with its symbols, their parent and end offsets
  filled in, and its C13 line and checksum subsections;
- the globals (`S_PROCREF`), publics (`S_PUB32` with an address map) and
  symbol record streams;
- for i686, the frame data (NewFPO) stream named in DBI's optional debug
  header: every `DEBUG_S_FRAMEDATA` record of every object, moved to an RVA
  by the subsection's relocation, its program moved into `/names`, sorted by
  RVA. These subsections are left out of the module streams, as `lld` does,
  and `llvm-pdbutil dump -fpo` reads them in the form it shows for a clang
  build linked by `lld-link`.

Relative source names are made absolute with the link directory, as `lld`
does. The GUID is a hash of the image, taken before the `RSDS` record is
filled in.

## Driver integration

A new option `--linker=auto|builtin|system`:

- `builtin` always uses the built-in linker and fails clearly on inputs it
  does not support (for example a shared library).
- `system` keeps today's behaviour (`cc`, mingw `gcc`, or embedded lld).
- `auto` (the eventual default) picks `builtin` when the target is
  `x86_64-linux-musl`, every `link` directive names a static archive or
  object, and no framework is requested; otherwise it picks `system`.

`auto` now picks `builtin` whenever every input is found: static for
x86-64 musl, a PIE for x86-64 glibc, and a PE for x86-64 Windows. It falls
back to `system` otherwise. `SALAM_LINKER` sets the default mode, which
is how the test runner forces one or the other.

`--icf` turns on identical code folding in the built-in linker for ELF, PE
and Mach-O output (see "Section merging and identical code folding"). It is
off by default and `--release` does not turn it on.

## Code layout

A new package `compiler/nativelink/`, independent of `nativegen` except for
the in-memory object hand-off:

| File | Role |
|---|---|
| `nl_ar.salam` | ar archives, GNU symbol index, long names |
| `nl_elfin.salam` | ELF64 relocatable reader |
| `nl_resolve.salam` | symbol table, archive fixed point, weak rules |
| `nl_gc.salam` | section liveness |
| `nl_layout.salam` | output sections, segments, addresses, synthetic symbols |
| `nl_reloc.salam` | relocation application and GOT relaxation |
| `nl_elfout.salam` | executable writer |
| `nl_split.salam` | splitting `SHF_MERGE` sections and, with `--icf`, our code (and COFF `.pdata`) into pieces |
| `nl_icf.salam` | identical code folding |
| `nl_api.salam` | `Link(inputs, options) -> result` with diagnostics |

A large file is split into a main file, which keeps its constants, types and
entry point, plus part files named after it:

| Main file         | Parts (`<main>_<part>.salam`)                                                                                                                                                                                            |
| ----------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `nl_dynout.salam` | `_needs` what a symbol needs, `_tables` table helpers, `_scan` relocation scan, `_place` section placement, `_apply` relocations and PLT, `_write` table writers                                                         |
| `nl_pe.salam`     | `_items` section items, `_layout` classification and placement, `_reloc` relocations, `_write` image writer                                                                                                              |
| `nl_pdb.salam`    | `_util` streams and strings, `_module` module streams, `_msf` symbol index and MSF container, `_types` type streams, `_dbi` info, publics and DBI                                                                        |
| `nl_macho.salam`  | `_input` object reader, `_scan` section classes and relocation scan, `_dylib` dylibs and `.tbd`, `_objc` sections kept by name, `-sectcreate` and Objective-C selector stubs, `_reloc` stubs, GOT and relocations, `_dyld` rebase and bind opcodes, `_cmds` load commands, `_write` executable writer |

## Testing

- **Differential**: build every test of the suite with `--backend=native`
  twice, once linked by `cc -static` against the same musl files and once by
  the built-in linker. Outputs must match. Executables should also match
  section for section when GC is off, which pins layout bugs down to a
  section.
- **Structural**: `readelf -lSW` checks on segments, alignment and flags in a
  small test of its own, and `ld.so`-free execution (a static binary that
  runs at all has a correct entry, stack and relocations).
- **Negative**: undefined symbol, duplicate definition, unsupported
  relocation and overflow cases, each with an expected message.
- **Speed**: link time reported by `--log-level=info`, tracked for hello world
  and for the self-hosted compiler.

## Phase 2: dynamic executables against glibc

Status: implemented in `nl_dyn.salam` (shared libraries, linker scripts,
versions) and `nl_dynout.salam` (PLT, GOT, dynamic relocations, `.dynamic`,
`.gnu.hash`, version tables). With `--backend=native` the whole suite passes
when every program is linked this way (1309 of 1309, including the sqlite
tests that load a system `.so`), so `--linker=auto` uses it on x86-64 Linux.
`.eh_frame_hdr` is written for both static and dynamic output (see
"`.eh_frame_hdr`" below).

This is the phase that removes `cc` from ordinary Linux builds, including
programs that link system shared libraries (sqlite, database clients).

### What `cc` does today

For one of our objects, `cc -v` shows the link it delegates to `collect2`:

- output: a position-independent executable (`-pie`), with `-z now`,
  `-z relro`, `--hash-style=gnu`, `--eh-frame-hdr`, `--build-id`, and the
  interpreter `/lib64/ld-linux-x86-64.so.2`
- objects: `Scrt1.o`, `crti.o`, `crtbeginS.o`, our object, `crtendS.o`,
  `crtn.o`
- libraries: `-lm -lgcc --as-needed -lgcc_s -lc -lgcc`, where `libc.so` and
  `libm.so` are linker scripts:
  `GROUP ( libc.so.6 libc_nonshared.a AS_NEEDED ( ld-linux-x86-64.so.2 ) )`
  and `GROUP ( libm.so.6 AS_NEEDED ( libmvec.so.1 ) )`

### Output shape

A PIE (`ET_DYN`, linked at address 0), matching what the system produces, so
security tooling and ASLR see nothing unusual:

| Segment | Contents |
|---|---|
| `PT_PHDR`, `PT_INTERP` | program headers, interpreter path |
| R | headers, `.interp`, `.gnu.hash`, `.dynsym`, `.dynstr`, `.gnu.version`, `.gnu.version_r`, `.rela.dyn`, `.rela.plt`, `.rodata*`, `.eh_frame_hdr`, `.eh_frame` |
| R X | `.init`, `.plt`, `.text*`, `.fini` |
| R W (RELRO) | `.init_array`, `.fini_array`, `.dynamic`, `.got` |
| R W | `.got.plt`, `.data*`, `.bss*` |
| `PT_DYNAMIC`, `PT_GNU_RELRO`, `PT_GNU_EH_FRAME`, `PT_GNU_STACK` | |

### New pieces

- **Linker scripts**: a small parser for `GROUP(...)`, `INPUT(...)` and
  `AS_NEEDED(...)`, enough for glibc's `libc.so`/`libm.so`. Anything else is
  an error naming the script. An absolute path in a script that does not
  exist on its own is looked up under the sysroot, the way GNU ld's `--sysroot`
  does, so a cross glibc unpacked anywhere links.
- **Shared library reader**: from each `.so`, the `DT_SONAME`, the dynamic
  symbol table (`.dynsym`, `.dynstr`) and the version tables
  (`.gnu.version`, `.gnu.version_d`). A symbol defined there resolves an
  undefined reference and records which library and version it came from.
  `AS_NEEDED` libraries get a `DT_NEEDED` only if a symbol was taken from
  them.
- **Symbol versions**: glibc exports several versions of some symbols
  (`memcpy@GLIBC_2.2.5` and `memcpy@@GLIBC_2.14`). An unversioned reference
  binds to the default (`@@`) version, which is recorded in
  `.gnu.version_r` as a requirement of `libc.so.6`, exactly as `ld` does.
- **PLT**: each function called through `R_X86_64_PLT32` and defined in a
  shared library gets a 16-byte stub `jmp *[rip + GOT(sym)]`. Because the
  output is linked with `-z now` semantics (`DF_BIND_NOW`), the stubs do
  not need lazy-binding trampolines and `.got.plt` is filled by
  `R_X86_64_JUMP_SLOT` at load time.
- **GOT**: `GOTPCRELX` loads of symbols defined in the executable are
  relaxed to `lea` as in phase 1; loads of shared-library data get a GOT slot
  with `R_X86_64_GLOB_DAT`. Our code never takes the address of library data
  directly, so copy relocations are never needed; an input that would need
  one is reported as unsupported.
- **Position independence**: every absolute 64-bit address in the output
  (`R_X86_64_64` in `.init_array`, `.fini_array`, `.eh_frame` and data)
  becomes an `R_X86_64_RELATIVE` dynamic relocation. `R_X86_64_32` against a
  local address cannot be made position independent and is an error, which
  matches `ld -pie`.
- **`.dynamic`**: `DT_NEEDED` (in command-line order), `DT_GNU_HASH`,
  `DT_SYMTAB`, `DT_STRTAB`, `DT_STRSZ`, `DT_SYMENT`, `DT_RELA`, `DT_RELASZ`,
  `DT_RELAENT`, `DT_JMPREL`, `DT_PLTRELSZ`, `DT_PLTREL`, `DT_PLTGOT`,
  `DT_INIT_ARRAY(SZ)`, `DT_FINI_ARRAY(SZ)`, `DT_VERSYM`, `DT_VERNEED(NUM)`,
  `DT_FLAGS` (`DF_BIND_NOW`), `DT_FLAGS_1` (`DF_1_NOW | DF_1_PIE`), and
  `DT_DEBUG` for debuggers.
- **`.gnu.hash`**: built over the exported symbols. A PIE exports nothing by
  default, so the table is minimal unless a program asks to export symbols
  for `dlopen` plugins.
- **`.eh_frame_hdr`**: a sorted table of FDE start addresses, needed by the
  unwinder in a dynamic process; the same code serves phase 1.
- **Startup files**: `Scrt1.o`, `crti.o`, `crtn.o` from the C library
  directory. `crtbeginS.o`/`crtendS.o` only register transactional memory
  clones and the `.ctors` list, which our objects never use; the first
  version leaves them out and the differential test proves it.
  `libgcc.a`/`libgcc_s` supply compiler helpers (`__udivti3` and similar)
  that our code generator never calls; they are searched only when a symbol
  is still undefined.

### Testing the dynamic linker

The same differential method as phase 1: every test linked by `cc` and by
the built-in linker, outputs compared, plus `readelf --dyn-syms -V -d` and
`LD_DEBUG=bindings` checks on a few binaries to confirm each symbol binds to
the same library and version as with `cc`.

## Phase 3: PE executables for Windows

Status: implemented in `nl_coff.salam` (COFF objects, COMDAT, weak
externals, commons) and `nl_pe.salam` (grouped section layout, linker
symbols, base relocations, PE32+ writer). With the built-in linker,
`tools/bash/native-windows-check.sh` passes all 111 programs under wine and
the 42 benchmarks built with `--release` produce the same output as on
Linux, so `--linker=auto` uses it for `x86_64-w64-windows-gnu`. The mingw
files come from the user's library paths, the compiler's sysroot (embedded
in release builds, or the download cache), then `/usr/x86_64-w64-mingw32`.

The goal is the same as on Linux: `--target=x86_64-w64-windows-gnu` builds
need no mingw `gcc`, only the mingw-w64 runtime libraries.

### What mingw `gcc` links

For one of our objects the link is `crt2.o crtbegin.o <object> -lmingw32
-lgcc -lgcc_eh -lmoldname -lmingwex -lmsvcrt -lkernel32 -ladvapi32 -lshell32
-luser32 ... crtend.o`, laid out by the default script `i386pep.x`.

### PE inputs

- **COFF objects** (`machine 0x8664`, and `0x14c` and `0xAA64` since phase
  4): section table with long names in the
  string table (`/123`), 18-byte symbols with auxiliary records, 10-byte
  relocations whose addend is stored in the section bytes.
- **Archives** use the same GNU `ar` format as on Linux.
- **Import libraries** in the mingw-w64 tree are long-form `dlltool`
  objects: a head object with the `.idata$2` descriptor, one object per
  symbol (`.idata$4` lookup entry, `.idata$5` IAT slot, `.idata$6`
  hint/name, `.idata$7` name pointer, and a `jmp` thunk in `.text`), and a
  tail with the DLL name. Sorting the grouped `.idata$N` sections produces a
  valid import table. Short import members (as written by LLVM tools, and
  used by llvm-mingw) are turned into objects of the same shape; see "ARM64
  PE and short import members" below.
- **COMDAT** sections (`IMAGE_SCN_LNK_COMDAT`) keep the first definition
  of their leader symbol; associative COMDATs follow their leader.
- **Weak externals** (storage class 105) fall back to their default symbol.
- **Common symbols** are allocated in `.bss` with the largest size seen,
  unless the linker defines the name itself (`__CTOR_LIST__`).
- `.drectve`, `.debug$*` and other `IMAGE_SCN_LNK_REMOVE` sections are
  dropped.

### PE layout

Following `i386pep.x`, image base `0x140000000`, section alignment `0x1000`,
file alignment `0x200`:

| Section | Contents |
|---|---|
| `.text` | `.text`, sorted `.text$*`, `.text.*` |
| `.data` | `.data`, sorted `.data$*` |
| `.rdata` | `.rdata`, sorted `.rdata$*`, the pseudo-relocation list, the `-1`/`0` framed `.ctors` and `.dtors` lists, then `.CRT$XC*`, `$XI*`, `$XL*`, `$XP*`, `$XT*`, `$XD*` with their `___crt_x*_start__`/`_end__` symbols |
| `.pdata`, `.xdata` | unwind data, data directory 3 |
| `.bss` | `.bss` and commons |
| `.idata` | `$2`, five zero words, `$4`, `$5` (the IAT, data directory 12), `$6`, `$7` |
| `.tls` | `.tls$AAA`, `.tls` (mingw's `_tls_start`), `.tls$` (clang's thread-locals), other `.tls$*`, `.tls$ZZZ`; `_tls_used` becomes data directory 9 |
| `.reloc` | base relocations for every `ADDR64` (dynamic base) |

Data directory 1 covers the `.idata$2` descriptors and data directory 12
runs from the first `.idata$5` slot to the end of the last, for executables
and DLLs on every PE machine, so it matches the `ImportAddressTableRVA` of
each DLL that `llvm-readobj --coff-imports` lists.

Relocations: `ADDR64`, `ADDR32`, `ADDR32NB` (image-relative), `REL32` and
`REL32_1` to `REL32_5`, `SECTION`, `SECREL` (for TLS). Entry point
`mainCRTStartup`; console subsystem; `DYNAMIC_BASE`, `NX_COMPAT`,
`HIGH_ENTROPY_VA`; stack reserve as the backend requests (Windows reserves
only 1 MB by default, see `NATIVE_BACKEND.md`).

### Resources and GUI programs

`--icon`, `--manifest` and `--version-info` (or a `[windows]` table in
`salam.toml`) make the driver write a small COFF object with one `.rsrc`
section (`nl_rsrc.salam`), the way `windres` would, and link it with the
program. The section holds the resource directory: three levels (type, ID,
language `0x409`), entries sorted by ID, then 16-byte data entries whose
`OffsetToData` is an `ADDR32NB` relocation against the section, then the
data, 8-byte aligned:

| Type | ID | Data |
|---|---|---|
| `RT_ICON` (3) | 1..n | each image of the `.ico` file (BMP or PNG) |
| `RT_GROUP_ICON` (14) | 1 | the `.ico` directory with each 14-byte entry pointing at its `RT_ICON` ID |
| `RT_VERSION` (16) | 1 | `VS_VERSIONINFO`: `VS_FIXEDFILEINFO` (file and product version from `version`, `VFT_APP` or `VFT_DLL`), a `StringFileInfo` table `040904B0` in UTF-16 and a `VarFileInfo` translation |
| `RT_MANIFEST` (24) | 1 (2 in a DLL) | the manifest file, byte for byte |

The PE writer puts input `.rsrc` sections in their own output section
before `.reloc` and points data directory 2 at it, so an object from
`windres -O coff`, named with `link static`, links too; two resource objects
in one link are an error, since the linker does not merge trees. Because the resources travel as an object,
the system linker path passes the same object to mingw `gcc`, whose `ld`
handles `.rsrc` itself.

`--subsystem=windows` sets `IMAGE_SUBSYSTEM_WINDOWS_GUI` and makes
`WinMainCRTStartup` (`_WinMainCRTStartup` on i386) the entry point. mingw's
`crt2.o` defines it next to `mainCRTStartup`; it marks the program as a GUI
one for the runtime's error reporting and then calls `main` as usual. The
in-process LLD gets `--subsystem windows`, a mingw `gcc` or `clang`
`-mwindows`, and `tcc` `-Wl,-subsystem=windows`.

### Which programs are GUI programs

`--subsystem` and `[windows].subsystem` apply to every MinGW (`*-gnu`) link
path and always win. They have no effect when `clang` links an `*-msvc` triple,
since `-mwindows` is a MinGW option. Without them, a Windows executable gets the
GUI subsystem when it is built for the native UI (`--ui=native`, or
`--platform=windows` in a UI project) and has a `page:` block. Everything else
stays a console program,
including one that imports `gui.window` or the tray directly and has no
`page:` block. `salam run` also builds a console program unless the option or
the project setting says otherwise, so the output stays in the terminal.

`tools/bash/native-windows-gui-check.sh` builds a program with all four
options and as a project with a `[windows]` table, checks the header and
resource directory with `llvm-readobj`, and under wine loads the result as a
data file to find the icon (and create an `HICON` from it), the manifest and
the version strings through `GetFileVersionInfo`.

### Testing the PE linker

`tools/bash/native-windows-check.sh` already cross-builds 111 programs and
runs them under wine. It runs once with each linker; outputs must match, and
`x86_64-w64-mingw32-objdump -p` must show the same imports.

### DLLs

`salam build --lib --backend=native --target=<windows triple>` writes a DLL
with the built-in linker (`nl_pedll.salam`), so a Windows library needs no
mingw `gcc` either. The link is the executable's with these differences:

- `dllcrt2.o` replaces `crt2.o` and the entry point is `DllMainCRTStartup`
  (`_DllMainCRTStartup@12` on i386). It runs the pseudo relocator, the
  `.ctors` list (where the library's initializer sits, so package globals
  are set up when the DLL loads) and `DllMain`, for which mingw's default
  returns `TRUE`.
- The header has `IMAGE_FILE_DLL`, the image base is `0x180000000` (x64 and
  ARM64) or `0x10000000` (i386), as `lld-link` picks, and every absolute
  address already gets a base relocation, so a DLL that cannot load at its
  preferred base is rebased.
- Exports follow `ld`'s auto-export: every external symbol the program
  object defines, which is what the C and LLVM backends' DLLs export (the
  `export:` block's functions plus a few runtime entry points). i386 names
  lose their leading underscore. The export directory (data directory 0)
  sits at the end of `.rdata`, as `lld-link` places it: the 40-byte header,
  the address table, the name pointers sorted by name, the ordinal table,
  then the DLL name and the export names.
- Next to `NAME.dll` the driver writes `libNAME.dll.a`, an import library in
  GNU `dlltool`'s long form: a head object with the `.idata$2` descriptor,
  one object per export (the `jmp` or `adrp`/`ldr`/`br` thunk, `.idata$4`,
  `.idata$5`, `.idata$6`, and an `.idata$7` reference that pulls the head
  in), and a tail with the null entries and the DLL name, named `_h`, `_sNNNNN`
  and `_t` so the usual sort keeps each DLL's tables together. GNU `ld`,
  `lld` and the built-in linker all link against it. `NAME.h` and `NAME.def`
  (plus `NAME.lib` when `llvm-dlltool` is installed) are written as for the
  other backends.

With `--linker=system` (or when `dllcrt2.o` is not found) the driver links
the object with `<mingw gcc> -shared -Wl,--out-implib,libNAME.dll.a`
instead. `tools/bash/native-windows-dll-check.sh` builds
`tests/en/lib/mathlib` as a DLL and runs it under wine from a C program
linked by mingw `gcc`, from a Salam program linked by the built-in linker,
and as a second, rebased copy loaded with `LoadLibrary`. ARM64 DLLs are
checked with `llvm-readobj`.

## Freestanding programs

`salam build kernel.salam --backend=native --target=i686-unknown-none
--entry=_start --linker-script=linker.ld --link-object=boot.o` links a
program that owns the machine: a static `ET_EXEC` with no libc, no CRT
files, no dynamic sections and no interpreter. It works for the `x86_64`,
`i686`, `aarch64` and `riscv64` `*-none` targets. Without `--backend=native`
the driver keeps choosing LLVM for these targets, and `--backend=native` with
any other freestanding triple (`*-uefi`, `*-salamos*`) is an error.

The inputs are the program object, the objects given with `--link-object`, and
the bare-metal runtime (`std/baremetal/runtime.c`, compiled with clang exactly
as for the LLVM path unless `--no-freestanding-runtime` is given). The
built-in linker does not link `libc`, `-lm` or `libgcc`.

Options:

| Option | Effect |
| --- | --- |
| `--entry=SYMBOL` | Entry symbol. It beats `ENTRY()` in the script. Default `_start` |
| `--linker-script=FILE` | The linker script subset below |
| `--image-base=ADDRESS` | Initial location counter, used when the script does not set one. Default `0x100000` on x86, `0x40000000` on aarch64, `0x80000000` on riscv64 |
| `--link-object=FILE` | Extra object, repeatable |

Without `--linker-script` the linker uses a built-in script: `.text`
(`.text.boot` first), `.rodata` (with `.srodata`), `.data` (with `.sdata`),
`.bss` (with `.sbss` and common symbols), and `/DISCARD/` for `.comment`,
`.note*`, `.eh_frame*` and the architecture attribute sections. It provides
`__bss_start`, `__bss_end`, `_end` and, for riscv, `__global_pointer$`.

### The linker script subset

Supported:

- `ENTRY(symbol)`. `OUTPUT_FORMAT` and `OUTPUT_ARCH` are read and ignored.
- `MEMORY { name (attrs) : ORIGIN = expression, LENGTH = expression ... }`.
  An output section followed by `> name` is placed at the next free address
  of that region, and it is an error when it runs past the end. `ORIGIN(name)`
  and `LENGTH(name)` work in expressions.
- `ASSERT(expression, "message")` at the top level or in `SECTIONS`, checked
  where it appears; a zero result stops the link with the message.
- `SECTIONS { ... }` with these statements:
  - `. = expression;` anywhere (the location counter can only move forward);
  - `symbol = expression;` and `PROVIDE(symbol = expression);` (also
    `PROVIDE_HIDDEN`). `PROVIDE` defines the symbol only when something
    refers to it. A plain assignment to a symbol an object already defines is
    an error;
  - output sections `name [(NOLOAD)] : [ALIGN(expression)] { ... }` and
    `/DISCARD/ : { ... }`;
  - inside an output section: `*(pattern ...)`, `KEEP(*(pattern ...))`,
    `*(COMMON)`, `. = expression;`, `symbol = expression;` and `PROVIDE`.
- Patterns use `*` and `?`. The file part must be `*`.
- Expressions: numbers (decimal, `0x` hex, `K` and `M` suffixes), `.`,
  symbols assigned earlier in the script, `ALIGN(x)` (aligns `.`),
  `ALIGN(x, y)`, parentheses, unary minus, `+ - * / % & |` and the
  comparisons `< <= > >= == !=` (true is 1).
- `/* */` comments.

An input section goes to the first statement whose pattern matches it, in
script order, `/DISCARD/` included. Inputs in one statement keep the order of
the object files on the link line: the program object, then `--link-object`
files in order, then the runtime.

Everything else is an error that names the construct, with the script file and
line: `PHDRS`, `INCLUDE`, `AT(...)`, section
address expressions, `SORT*`, `EXCLUDE_FILE`, `BYTE`/`SHORT`/`LONG`/`QUAD`,
`FILL`, `SIZEOF`, `ADDR`, filename patterns other than `*`, `[` in a pattern,
and symbols from objects inside an expression. A live section that no pattern
matches is an error that names the section and its object.

### Freestanding layout

Like `ld.lld`, the linker keeps an output section's address at the
location counter, rounded up to the largest input alignment. It writes one
`PT_LOAD` for each run of output sections with the same permissions, with
`p_offset` congruent to `p_vaddr` modulo the page size (4 KiB, 64 KiB on
aarch64), so a script that starts at 1 MiB puts the first section at file
offset `0x1000`, inside the first 8 KiB that Multiboot needs. A
`NOLOAD` section, or one that holds only `.bss`-style input, is `SHT_NOBITS`;
it is an error to put initialized data in a `NOLOAD` section. No
`PT_GNU_STACK` or `PT_GNU_RELRO` is written. The output has section headers
for the output sections, a `.symtab` and a `.strtab`. Symbols assigned by the
script are written as absolute symbols.

### Differences from `ld.lld`

- Sections are collected from the entry symbol and from `KEEP`: an input
  section that nothing reaches is dropped, as with `--gc-sections`. `lld`
  without `--gc-sections` keeps everything. List a section in `KEEP` (or
  refer to it) to keep it.
- Thread-local sections, global offset tables (so position-independent
  code), range-extension thunks and `.eh_frame_hdr` are not supported in this
  mode. TLS and GOT references are errors.
- The built-in linker does not relax riscv64 code, so `.text` is larger than
  `lld`'s unless `lld` runs with `--no-relax`.
- String-merge sections (`SHF_MERGE`) are deduplicated, so `.rodata` can be
  smaller than the `lld` output.
- Debug sections are not copied.

### Testing freestanding links

`tools/bash/native-freestanding-check.sh <salam>` builds the i686 kernel in
`tests/kernel` with `--backend=native` and with `--backend=llvm`, boots both
in `qemu-system-x86_64` and compares the output, then compares section
layout against the `ld.lld` link of the same objects. For x86_64,
aarch64 and riscv64 there is no emulator in the check: it builds with a small
boot stub, compares the layout with `ld.lld` (riscv64 against `--no-relax`),
and compares every branch and call target (as function plus offset) with the
`lld` result. Data references (`auipc`/`addi`, `adrp`/`add`, RIP-relative) are
not compared, and no x86_64, aarch64 or riscv64 image is executed.

## Later phases

1. **Dynamic ELF against glibc**: see phase 2 above.
2. **PE/COFF for Windows**: done, including short import members and ARM64
   (see "ARM64 PE and short import members" below).
3. **Mach-O** for macOS: done, see phase 4 below.
4. **`.eh_frame_hdr`** is done: before layout the linker counts the FDEs in
   the live `.eh_frame` inputs and reserves the header and one program
   header; after relocation it walks the output `.eh_frame`, reads each
   FDE's start through its CIE's `R` augmentation, and writes the sorted
   search table (`pcrel|sdata4` frame pointer, `udata4` count,
   `datarel|sdata4` pairs). An encoding it cannot read makes it write the
   header with an omitted table, which unwinders search linearly. glibc's
   `backtrace()` walks native frames through it.

## Phase 4: every target the compiler builds for

The linker is no longer tied to the native backend's x86-64 objects. It
reads whatever the LLVM backend produces, so `--linker=builtin` works with
`--backend=llvm` for these targets:

| Target | Output | C runtime |
|---|---|---|
| `x86_64-linux-musl` | static ELF64 | bundled musl |
| `x86_64-linux-gnu` | dynamic ELF64 PIE | system glibc |
| `aarch64-linux-gnu` | dynamic ELF64 PIE | glibc (host, `/usr/aarch64-linux-gnu`, or `SALAM_GLIBC_SYSROOT`) |
| `i686-linux-gnu`, `arm-linux-gnueabihf` | dynamic ELF32 at a fixed address | glibc, as above, plus `libgcc.a` |
| `riscv64-linux-gnu` | dynamic ELF64 at a fixed address | glibc, as above |
| `i686-linux-musl` | static ELF32 | bundled musl |
| `aarch64-linux-musl` | static ELF64 | bundled musl |
| `arm-linux-musleabihf` | static ELF32 | bundled musl |
| `aarch64-linux-android<api>`, `x86_64-linux-android<api>` | dynamic ELF64 PIE, `/system/bin/linker64` | Android NDK stubs (see below) |
| `armv7-linux-androideabi<api>`, `i686-linux-android<api>` | dynamic ELF32 PIE, `/system/bin/linker` | Android NDK stubs (see below) |
| `x86_64-w64-windows-gnu` | PE32+ | mingw-w64 |
| `i686-w64-windows-gnu` | PE32 | mingw-w64 |
| `aarch64-w64-windows-gnu` | PE32+ (ARM64) | llvm-mingw (UCRT) |
| `x86_64-apple-macos`, `arm64-apple-macos` | Mach-O PIE, ad-hoc signed | `libSystem` |
| `arm64-apple-ios<ver>`, `arm64-apple-ios<ver>-simulator`, `x86_64-apple-ios-simulator` | Mach-O with the iOS or iOS simulator platform in `LC_BUILD_VERSION` (minimum 12.0, 14.0 for the arm64 simulator, 15.0 by default; below 13.4 the classic `LC_DYLD_INFO_ONLY` binds and rebases instead of chained fixups) | `libSystem`, SDK `.tbd` files |
| `x86_64-unknown-freebsd`, `aarch64-unknown-freebsd` | dynamic ELF64 PIE, `EI_OSABI` FreeBSD | FreeBSD base `libc.so.7` (sysroot) |
| `x86_64-unknown-openbsd`, `aarch64-unknown-openbsd` | dynamic ELF64 PIE, `EI_OSABI` OpenBSD | OpenBSD base `libc.so.<major>.<minor>` (sysroot) |
| `x86_64-unknown-netbsd` | dynamic ELF64 PIE, `EI_OSABI` NetBSD | NetBSD base `libc.so.12` (sysroot) |

Dynamic links work for every Linux target. x86-64 and AArch64 code is
position-independent, so those are PIEs; the native backend's i686, ARM and
RISC-V code uses absolute addresses, so those executables load at a fixed
address (`0x08048000` on i686, `0x10000` elsewhere, `ET_EXEC`) and need no
`RELATIVE` relocations. Each relocation is sorted into a call, a GOT load, a
pointer-sized data word or an address formed in code:

- A call to a shared function goes through a 16-byte PLT stub that jumps
  through the function's GOT slot: `jmp *slot` on x86, `adrp`/`ldr`/`add`/`br`
  on AArch64, `auipc`/`ld`/`jalr` on RISC-V, and on ARM `ldr ip`/`ldr pc`
  behind a `bx pc` so Thumb code (glibc's start files are Thumb) can branch
  to it too.
- A data word pointing at a shared symbol gets a symbolic dynamic
  relocation when it sits in writable data; in a PIE, sections holding
  pointers are moved to the RELRO area so they can be relocated at load time.
- An address formed in code, or a pointer in read-only data, cannot be
  relocated at runtime, so a shared variable gets a copy relocation (space
  in `.bss`, sized from the library's symbol table, defined in `.dynsym` so
  the library binds to the copy) and a shared function gets a canonical PLT
  address (the undefined `.dynsym` entry carries the stub's address, and its
  GOT slot uses `JUMP_SLOT` so it still resolves to the real function).
  Symbols defined this way are the only ones in `.gnu.hash`.
- GOT slots are bound eagerly (`DF_BIND_NOW`) with `GLOB_DAT` (`R_RISCV_64` on
  RISC-V, which has no `GLOB_DAT`).
- Thread-locals of the executable keep their static offsets (it is module
  1, laid out exactly as in a static link); thread-locals from a shared
  library get `TPOFF`/`DTPMOD`/`DTPOFF` relocations on their GOT slots, and
  AArch64 TLS descriptors for them are relaxed to initial-exec.
- i686 and ARM write `.rel.dyn` (`DT_REL`, addends in place) with 32-bit
  symbol and dynamic entries; the others write `.rela.dyn`. `.preinit_array`
  (which RISC-V glibc's start file has) gets `DT_PREINIT_ARRAY`.

The driver looks for `Scrt1.o` and `libc.so` in a bundled sysroot or
`SALAM_GLIBC_SYSROOT` first, then in the target's own directories (the host's
multiarch directory, or `/usr/<tuple>/lib` where Debian's cross packages put
them), and on i686 and ARM adds the newest `libgcc.a` it finds for 64-bit
helpers like `__ashldi3`. Shared libraries are read in both ELF classes.
`tools/bash/native-glibc-check.sh` runs test programs, a Salam call into a C
library, and a C program that exercises copy relocations, canonical PLT
addresses and TLS from a library, on every target.

musl targets link statically unless a library named with `link dynamic` has
no static archive but a `.so` exists and the musl sysroot has `libc.so` and
`Scrt1.o` (the fetch script keeps both). The link is then dynamic in the same
way, against musl's `libc.so` with `/lib/ld-musl-<arch>.so.1` as the
interpreter (`i386` and `armhf` for i686 and ARM).
`tools/bash/native-musl-dyn-check.sh` checks it.

FreeBSD targets (`x86_64-unknown-freebsd` and `aarch64-unknown-freebsd`) link dynamically against the
base system's own libraries, so they need a FreeBSD sysroot: an unpacked
`base.txz`, given with `--sysroot`, `SALAM_FREEBSD_SYSROOT`, or a
`<arch>-freebsd_<id>` directory under the sysroot cache. The driver links
`usr/lib/Scrt1.o` (the PIE start file; `crt1.o` holds an absolute
relocation inside `_start`), `crti.o`, `crtbeginS.o`, the program,
`lib/libthr.so.3`, `lib/libm.so.5`, `lib/libc.so.7`, `libc_nonshared.a`,
`libgcc.a`, `crtendS.o` and `crtn.o`. `usr/lib/libc.so` is a linker script
(`GROUP ( /lib/libc.so.7 ... )`), which the linker does not read, so the
driver names the real library. The ELF header carries `EI_OSABI` 9
(`ELFOSABI_FREEBSD`), `PT_INTERP` is `/libexec/ld-elf.so.1`, and the
symbols `environ` and `__progname`, which `libc.so.7` imports from the
executable, are exported in `.dynsym` (`AddExport`). FreeBSD's symbol
versions (`FBSD_1.0` and so on) go through the same `DT_VERNEED` path as
glibc's. There is no static FreeBSD link. A missing sysroot is an error;
the build does not fall back to the host's linker.

The OpenBSD targets (`x86_64-unknown-openbsd` and `aarch64-unknown-openbsd`) are dynamic only, because OpenBSD
accepts system calls only from `libc.so`. It needs an OpenBSD sysroot: the
`usr/lib` and `usr/libexec` files of `base<NN>.tgz`, given with `--sysroot`,
`SALAM_OPENBSD_SYSROOT`, or an `<arch>-openbsd_<id>` directory under the
sysroot cache. The driver links `crt0.o`, `crtbegin.o`, the program, the
versioned `libpthread`, `libm` and `libc` (OpenBSD names them
`libc.so.104.0` and so on, with no unversioned symlink, so the driver
globs `usr/lib/<name>.so.*`), `libcompiler_rt.a` and `crtend.o`. The ELF header
carries `EI_OSABI` 12, `PT_INTERP` is `/usr/libexec/ld.so`, and the file gets
the `.note.openbsd.ident` note in a `PT_NOTE` (OpenBSD identifies its native
binaries by it) plus an empty `PT_OPENBSD_NOBTCFI` header, which opts the
program out of indirect-branch tracking because the native backend does not
emit `endbr64` landing pads. OpenBSD's `crtbegin.o` walks `__CTOR_LIST__`
(`-1`, entries, `0`), so the linker keeps `.ctors` and `.dtors` input
sections in their own contiguous output sections (`KeepCtors`), and it pads
`RELRO` to a page boundary (`SetRelroPad`) because `ld.so` makes the whole
relocation-read-only page read-only. `PT_OPENBSD_RANDOMIZE` is not written, so
the retguard cookies in the start files stay zero, which still passes their
check.

The NetBSD target (`x86_64-unknown-netbsd`) is dynamic only and needs a NetBSD
sysroot: `lib`, `usr/lib` and `libexec/ld.elf_so` from `base.tar.xz`, plus the start
files and `libgcc.a` that NetBSD ships in `comp.tar.xz` (`crt0.o`, `crti.o`,
`crtbeginS.o`, `crtendS.o`, `crtn.o`). It is given with `--sysroot`,
`SALAM_NETBSD_SYSROOT`, or an `<arch>-netbsd_<id>` directory under the sysroot
cache. The link order is `crt0.o`, `crti.o`, `crtbeginS.o`, the program,
`libpthread.so.1`, `libm.so.0`, `libc.so.12`, `libgcc.a`, `crtendS.o`, `crtn.o`;
the driver picks the `lib<name>.so.<major>` entry in `usr/lib`, which is a
symlink into `lib/`. The ELF header carries `EI_OSABI` 2, `PT_INTERP` is
`/libexec/ld.elf_so`, and two notes are written into a `PT_NOTE`:
`.note.netbsd.ident` (`NetBSD`, type 1, version 1100000000) and
`.note.netbsd.pax` (`PaX`, type 3, flags 0, meaning the system defaults for
PaX). `environ`, `__progname` and `__ps_strings`, which `crt0.o` defines and
`libc.so.12` uses, are exported in `.dynsym`. `.ctors`/`.dtors` ordering and
the padded `RELRO` are the same as for OpenBSD.

With the LLVM backend the driver asks LLVM for an object instead of an
executable and hands it to the same dispatcher the native backend uses.
`--linker=auto` keeps the LLVM backend's own linking for now.

### ELF32 and other machines

Objects carry their class and machine (`EM_X86_64`, `EM_386`,
`EM_AARCH64`, `EM_ARM`, `EM_RISCV`); the first object decides the link and a mismatch
is an error. The reader handles both section header and symbol layouts and
both `RELA` and `REL`; for `REL` the addend is read out of the section,
decoding ARM's branch, `MOVW`/`MOVT` and Thumb encodings. Relocation
application is one function per machine:

- **i386**: absolute, PC-relative, PLT, `GOTOFF`, `GOTPC`, `GOT32`/`GOT32X`
  (always through a GOT entry) and the 16- and 8-bit forms.
- **AArch64**: data, `ADRP` pages, `ADD` and load/store low 12 bits scaled
  by access size, branches, conditional and test branches, `MOVW` groups,
  GOT page and offset pairs.
- **ARM**: `ABS32`, `REL32`, `TARGET1`/`TARGET2`, `BL`/`B` (a `BL` to a
  Thumb function becomes `BLX`; a `B` to one goes through a thunk, see
  "Branch thunks"), `MOVW`/`MOVT` in ARM and Thumb, Thumb branches, `PREL31`
  and the GOT forms.
- **RISC-V (RV64)**: data words, `HI20`/`LO12` absolute pairs, PC-relative
  `PCREL_HI20` with its `PCREL_LO12_I`/`_S` partner (found by the address of
  the `auipc` the low half names), `CALL`/`CALL_PLT` pairs, `JAL`, branches,
  the compressed `RVC_BRANCH`/`RVC_JUMP` forms, `GOT_HI20`, and the
  `ADD`/`SUB`/`SET` and ULEB128 arithmetic of `.eh_frame`. The linker does
  not relax, so `RELAX` and `ALIGN` are left as they are, and
  `__global_pointer$` is defined so musl's start code can load `gp`.
  Relocations inside `.debug_*` sections go through the same code.

`SHF_TLS` sections form `.tdata` (in the data segment) and `.tbss` (no file
or memory space of its own: it is only the template's zeroed tail), and a
`PT_TLS` program header describes them, aligned to the largest member's
alignment, so musl's `__init_tls` sets up every thread's block from it.
`nl_tls.salam` resolves each access model in a static link:

- Local-exec relocations get the variable's offset from the thread pointer:
  below it on x86 (`offset - align(size)`), above the 16-byte TCB on
  AArch64, the 8-byte TCB on ARM, and at the pointer itself on RISC-V.
- Initial-exec relocations (`GOTTPOFF`, `TLS_IE`/`TLS_GOTIE`,
  `TLSIE_*_GOTTPREL_*`, `TLS_IE32`, `TLS_GOT_HI20`) get a GOT slot that holds
  that offset, so no instruction is rewritten.
- General- and local-dynamic relocations (`TLSGD`/`TLSLD`, `TLS_GD`/`LDM`,
  `TLSGD_*`, `TLS_GD32`/`LDM32`, `TLS_GD_HI20`) get a GOT pair of module 1
  and the offset in the block (0 for local-dynamic), which musl's static
  `__tls_get_addr` turns into an address; `DTPOFF`/`LDO` give the offset in
  the block (minus `0x800` on RISC-V).
- AArch64 TLS descriptors are relaxed to local-exec the way lld does it:
  `adrp` and `ldr` become `movz`/`movk` of the offset into `x0`, and the
  `add` and `blr` become `nop`.

Dynamic (glibc) links that contain thread-local sections fail with a message
that names `--linker=system`. `tools/bash/native-tls-check.sh` runs both
models on every Linux target. The ELF writer emits 32- or 64-bit headers, program
headers, section headers and symbols, keeps the first object's `e_flags`
(the ARM EABI and float ABI), uses 64 KiB pages on AArch64 and the classic
`0x08048000` base on i386. ELF common symbols are allocated in `.bss`.

### PE32

i386 COFF uses its own relocation numbers (`DIR32`, `DIR32NB`, `REL32`,
`SECREL`, `SECTION`), which are mapped onto the x64 handling. Linker
symbols get the extra leading underscore of the i386 C ABI, the entry
point is `_mainCRTStartup`, the image base is `0x400000`, absolute
addresses get `HIGHLOW` base relocations, constructor lists use 4-byte
entries, and the optional header is the 224-byte PE32 form with a
`BaseOfData` field and a 24-byte TLS directory.

### ARM64 PE and short import members

ARM64 COFF objects (machine `0xAA64`) use their own relocations. `ADDR64`,
`ADDR32`, `ADDR32NB`, `REL32`, `SECREL` and `SECTION` map onto the x64
handling; `BRANCH26`, `BRANCH19`, `BRANCH14`, `PAGEBASE_REL21`, `REL21`,
`PAGEOFFSET_12A` and `PAGEOFFSET_12L` patch the instruction fields, reading
the addend from the same fields first, as `lld-link` does. A `BRANCH26`
that does not reach gets a thunk (see "Branch thunks"); a conditional or
test branch that does not reach is an error. The optional
header says Windows 6.0 for ARM64, the oldest version `lld-link` writes.

llvm-mingw's import libraries hold short import members (the 20-byte
`0x0000 0xFFFF` header, then the symbol and DLL names) instead of the
complete `.idata` objects GNU `dlltool` writes. Their archives are also
ARM64X hybrids: the regular symbol index lists the native ARM64 members and
the ARM64EC ones sit behind `/<ECSYMBOLS>/`, so reading only the regular
index picks the right ones. For every short import that resolves a symbol
the reader builds a small COFF object in memory and reads it like any other:

- `.idata$5` and `.idata$4` hold the IAT and lookup-table entries, an
  `ADDR32NB` to the hint/name entry or the ordinal with the top bit set,
- `.idata$6` holds the hint and the import name, derived from the name type
  (as is, without the `?`/`@`/`_` prefix, undecorated, or the explicit
  export name),
- `__imp_<symbol>` names the IAT entry and, for code, `<symbol>` names a
  thunk: `adrp x16`/`ldr x16`/`br x16` on ARM64 and `jmp [__imp_<symbol>]`
  on x64 and i386.

The first import from each DLL also adds a head object (the `.idata$2`
descriptor, empty `.idata$4`/`.idata$5` sections that mark where its tables
start, and the DLL name in `.idata$7`) and a tail of null entries. Their
labels end in `#0`, `#1<symbol>` and `#2`, so the same label sort that orders
GNU `dlltool` members keeps each DLL's tables contiguous. Linking x64 and
i686 programs against llvm-mingw's UCRT libraries this way and running them
under wine passes the whole `llvm` test group.

### Branch thunks

A direct branch reaches ±128 MB on AArch64, ±32 MB in ARM mode and ±16 MB
in Thumb mode, and an ARM `B` cannot switch to Thumb (or a Thumb `B.W` to
ARM). After layout the linker checks every `CALL26`/`JUMP26` (AArch64 ELF),
`BRANCH26` (ARM64 PE and arm64 Mach-O), `CALL`/`JUMP24`/`PC24`/`PLT32` (ARM) and
Thumb `CALL`/`JUMP24` relocation. One that misses its target gets
a 16-byte thunk at the end of the input section that holds the branch, and
the branch goes to the thunk instead. The section grows, so layout runs
again until no new thunk is needed; a link that needs none is laid out
once, as before. Thunks are shared by every branch in a section to the same
target.

- AArch64 ELF: `ldr x16, #8; br x16` and the absolute target.
- ARM64 PE and arm64 Mach-O: `adrp x16; add x16; br x16`, PC-relative, so
  the image stays relocatable without a base relocation or a rebase entry.
  On Mach-O a call to an imported function goes to its `__stubs` entry, so
  a thunk for one targets the stub.
- ARM: `ldr pc, [pc, #-4]` and the target, Thumb bit included, so the load
  switches mode when it has to.
- Thumb: `ldr.w pc, [pc]` and the target.
- ARM in a position-independent image: `ldr ip, [pc, #4]; add ip, pc, ip;
  bx ip` and the distance to the target, so it needs no text relocation.
- Thumb in a position-independent image: `bx pc; nop`, then in ARM mode
  `ldr ip, [pc]; add pc, pc, ip` and the distance.

A dynamic AArch64 link gets no thunks: a branch out of reach is an error.
`x16` is the AAPCS64 register reserved for this. An ARM thunk clobbers
nothing in a fixed image and `ip`, which the AAPCS reserves for it, in a
position-independent one. A conditional or test branch on AArch64 that does not reach is
reported as an error rather than patched with a wrong offset.

### ARM unwind tables

`.ARM.exidx` input sections (`SHT_ARM_EXIDX`) form their own output section
in the read-only segment. One is kept exactly when the code section its
`sh_link` names is live, together with what it references (`.ARM.extab`).
After relocation the 8-byte entries are sorted by function address and
their 31-bit offsets rebased, which is what `SHF_LINK_ORDER` asks for. Each
thunk area (see "Branch thunks") gets an entry of its own, `0x80B0B0B0`
("finish"): a thunk changes neither `sp` nor `lr`, so an unwind that starts
in one returns through `lr` instead of using the previous function's
entry. The linker defines `__exidx_start`/`__exidx_end` and adds a `PT_ARM_EXIDX`
program header, which libgcc finds through `dl_iterate_phdr`. musl links
add `libgcc_eh.a` when the sysroot has it, so programs that call the
unwinder link too.

### Mach-O

The reader takes `MH_OBJECT` files for x86_64 and arm64: sections become
input sections (with their object addresses kept, since Mach-O symbols and
section-relative relocations are absolute in the object), `nlist_64`
symbols become section-relative, and section-relative relocations get a
synthetic symbol per section. It pairs `SUBTRACTOR` with the following
`UNSIGNED`, applies arm64 `ADDEND` to the next relocation, and reads
x86_64's embedded addends including the `SIGNED_1/2/4` bias.
Thread-locals keep their three sections (`__thread_vars`,
`__thread_data`, `__thread_bss`, in that order ahead of `__bss`, with their
section types, and `MH_HAS_TLV_DESCRIPTORS` in the header). A descriptor's
pointer to its `$tlv$init` symbol becomes that symbol's offset in the
template, its `__tlv_bootstrap` word is bound like any import, and the code
that loads a descriptor is relaxed to address it directly (`movq` to `leaq`
on x86-64, `ldr` to `add` on arm64), as ld64 does for local variables. A
thread-local from a dylib is an error.
`__eh_frame` is kept and relocated. The
`__DWARF` sections of every object that has `__debug_info`, archive members
included, are concatenated into a `__DWARF` segment between `__DATA` and
`__LINKEDIT`, with their address relocations applied. Mach-O objects carry
no relocations for the offsets between their debug sections, so
`nl_dwmo.salam` walks each object's units (DWARF 2 to 5, decoding every
DIE through its abbreviations) and adds that object's place in each output
section to every offset into another debug section: the abbreviation offset,
`DW_FORM_strp`, `line_strp`, `ref_addr` and `sec_offset` (by attribute:
line table, ranges or range lists, location or location lists,
`str_offsets_base`, `addr_base`), the `.debug_str_offsets` entries, the
string forms in DWARF 5 line table headers, and `.debug_aranges`. An object
whose units cannot be walked (64-bit DWARF, an unknown form) is left out
rather than linked with wrong offsets, and `__debug_names` is dropped when
more than one object contributes, since its tables cannot be concatenated
(lldb builds its own index of the units). The executable gets an
`__unwind_info` section (`nl_unwind.salam`) in which every function with an
FDE uses the DWARF encoding (`UNWIND_X86_64_MODE_DWARF` or
`UNWIND_ARM64_MODE_DWARF` plus the FDE's offset in `__eh_frame`), every
`__compact_unwind` entry clang wrote keeps its compact encoding (those that
say DWARF are left to their FDE), with its personality (at most three, each
read through a `__got` slot) and its LSDA in the LSDA index, and the code
between functions gets encoding 0, so the system unwinder finds each frame
without guessing. Entries sit in regular second-level pages of up to 511,
behind an index whose last entry marks the end of the code.

Sections the linker has no fixed place for keep their segment, name and
type as output sections of their own: Objective-C metadata
(`__objc_classlist`, `__objc_catlist`, `__objc_protolist`, `__objc_selrefs`,
`__objc_classrefs`, `__objc_superrefs`, `__objc_const`, `__objc_data`,
`__objc_ivar`, `__cfstring`, and in `__TEXT` the `__objc_methname`,
`__objc_classname` and `__objc_methtype` strings), which the runtime finds by
name, and anything else in `__TEXT`, `__DATA` or `__DATA_CONST`. The
`__objc_imageinfo` of the first object that has one is kept and the rest are
dropped, so the image has exactly one. A call to an undefined
`_objc_msgSend$<selector>` (the selector stubs clang emits for recent
deployment targets) gets a stub in `__TEXT,__objc_stubs`, as ld64 writes
them: it loads a selector reference the linker adds to `__objc_selrefs`
(pointing at the selector name it adds to `__objc_methname`) and jumps to
`_objc_msgSend` through its `__got` slot.

The output is a PIE `MH_EXECUTE`:

- `__PAGEZERO`, `__TEXT` (`__text`, `__stubs`, the sections kept by name,
  `__cstring`, `__const`, `__eh_frame`, `__unwind_info`), `__DATA_CONST`
  (`__got`, `__mod_init_func`, `__const`, the sections kept by name),
  `__DATA` (`__data`, the sections kept by name, `__bss`) and `__LINKEDIT`.
- Calls to imported functions go through a stub that jumps through a
  non-lazy `__got` slot; there is no lazy binding. GOT loads of local
  symbols point at a rebased slot.
- The dyld fixups take one of two forms, chosen by the deployment target
  (see "Mach-O fixups and universal binaries" below): chained fixups in
  `LC_DYLD_CHAINED_FIXUPS` with the exports in `LC_DYLD_EXPORTS_TRIE` for
  macOS 12 and later, or the rebase and bind opcodes of
  `LC_DYLD_INFO_ONLY` for older systems. `libSystem` is
  always ordinal 1; every other library the program links becomes its own
  `LC_LOAD_DYLIB` with the library's current and compatibility versions,
  read from a text stub (`.tbd` version 3 and 4 YAML or version 5 JSON,
  including multi-document stubs) or a real dylib (its install name and
  versions from `LC_ID_DYLIB` and its exports from the exports trie). A
  stub's `objc-classes` stand for the `_OBJC_CLASS_$_` and
  `_OBJC_METACLASS_$_` symbols, `objc-eh-types` for `_OBJC_EHTYPE_$_` and
  `objc-ivars` for `_OBJC_IVAR_$_`. With a sysroot (the SDK), the stubs of
  reexported libraries are read too: a public one (directly in `/usr/lib`, or
  a framework in `/System/Library/Frameworks`) becomes its own
  `LC_LOAD_DYLIB` after the others when the program uses it, as ld64 links
  `CoreFoundation` and `libobjc` for `Foundation`, and the symbols of a
  private one bind to the library that reexports it. Each import binds to the
  library that exports it; an undefined reference that is weak in every
  object (`N_WEAK_REF`, as for a class newer than the deployment target)
  becomes a weak bind. Once the link has `libSystem`'s own stub, an import
  that no library exports is an error, as with ld64; otherwise it binds to
  `libSystem`. The driver finds `lib<name>.tbd` or `.dylib` on the library
  paths and in the SDK (`SDKROOT`, or the Xcode command-line tools and Xcode
  locations), and frameworks as `<name>.framework/<name>.tbd` there.
  Without an SDK, as when building for macOS on Linux, a requested framework
  or library still gets its `LC_LOAD_DYLIB` at the system path
  (`/System/Library/Frameworks/<name>.framework/Versions/A/<name>`, or
  `/usr/lib/lib<name>.dylib`), and every import no input lists binds with
  flat lookup (ordinal -2), so dyld finds it in whichever loaded image
  exports it, `libSystem` included.
- Static archives may use the BSD format macOS tools write (`#1/N` member
  names stored after the header and a `__.SYMDEF`, `__.SYMDEF SORTED` or
  `__.SYMDEF_64` index) as well as the GNU one; only the members that
  resolve a symbol are loaded.
- `LC_SYMTAB`, `LC_DYSYMTAB` with the indirect symbol table for the stubs
  and GOT, `LC_LOAD_DYLINKER`, `LC_UUID`, `LC_BUILD_VERSION` (the
  deployment target as the minimum OS; the SDK version is the `Version` in
  the sysroot's `SDKSettings.json`, or the deployment target without one),
  `LC_MAIN` (`_main`, or the symbol `--entry` names, like ld's `-e`),
  `LC_LOAD_DYLIB`, `LC_DATA_IN_CODE` (jump tables inside `__text`) and
  `LC_CODE_SIGNATURE`.
- `--sectcreate=SEG,SECT,FILE` puts a file into a section of its own, like
  ld's `-sectcreate` (the simulator's `__TEXT,__entitlements`, for one).
- A universal (fat) input, such as clang's `libclang_rt.iossim.a`, gives the
  slice for the link's architecture.
- An ad-hoc, linker-signed code signature: a SuperBlob with one
  CodeDirectory (version `0x20400`, SHA-256 of every 4 KiB page up to the
  signature, the executable segment marked as the main binary), which
  arm64 macOS requires before it runs anything.

### Mach-O fixups and universal binaries

The deployment target comes from the triple, as with clang
(`arm64-apple-macos13`, `x86_64-apple-macos10.15`, `x86_64-apple-darwin21`),
then from `MACOSX_DEPLOYMENT_TARGET`, and is macOS 12.0 when neither gives
one. It is raised to 11.0 on arm64 and 10.14 on x86_64, the oldest systems
`LC_BUILD_VERSION` describes for each.

From macOS 12 on, the output uses chained fixups, the format Apple's linker
writes for those systems (`nl_mochain.salam`). Every slot dyld must fix up
(the GOT, pointers in `__DATA_CONST` and `__DATA`, the `__tlv_bootstrap`
word of a thread-local descriptor) holds a `DYLD_CHAINED_PTR_64` entry
instead of its value: a rebase keeps the target's address in its low 36 bits
and its top byte in the next 8, a bind holds an index into the imports table
and an addend of up to 255, and each entry gives the distance to the next
fixup on its page in 4-byte strides, ending the chain with 0. The
`LC_DYLD_CHAINED_FIXUPS` blob in `__LINKEDIT` has the header, the starts of
the image (one entry per segment, `__PAGEZERO` and `__LINKEDIT` included),
for each segment that has fixups its page size, pointer format, offset from
the Mach header and the offset of the first fixup on each page
(`0xFFFF` for a page without one), then the imports and their names. An
import is a `DYLD_CHAINED_IMPORT` (library ordinal, weak flag, name offset),
with the flat-lookup ordinal -2 stored as `0xFE`; when some addend does not
fit the 8 bits of a bind, each (symbol, addend) pair gets its own
`DYLD_CHAINED_IMPORT_ADDEND` instead. A pointer that is not 4-byte aligned
cannot be chained and is an error that names it. The exports trie moves to
`LC_DYLD_EXPORTS_TRIE`; an executable's trie holds `__mh_execute_header`.
The rest of the file is laid out as before, and the code signature is still
computed last, over the chained image. Targets before macOS 12 get the
classic `LC_DYLD_INFO_ONLY` opcodes, in which a symbol referenced only weakly
binds with the weak-import flag.

`--target=universal-apple-macos` (with an optional version, such as
`universal-apple-macos13`) builds a universal binary. The driver compiles and
links the program once for `x86_64-apple-macos` and once for
`arm64-apple-macos`, each a complete signed executable, then
`nl_fat.salam` writes the fat header (`FAT_MAGIC`, big-endian `fat_arch`
entries) with the x86_64 slice first at a 4 KiB boundary and the arm64 slice
at a 16 KiB one, as `lipo` lays them out. Objects and libraries are built
once per architecture; a universal target for them is an error. With
`--backend=auto` a universal build uses the native backend.

`tools/linker/machorun.salam` and `machodylib.salam` (both on `machoload.salam`) apply chained fixups as well
as opcodes and take the x86_64 slice of a universal binary, so the x86_64
programs still run on Linux. Checks done here: `llvm-objdump --macho
--dyld-info` decodes every chain, and for each test the classic and chained
links of one object list the same rebases and binds; the import tables and
starts match what `ld64.lld -fixup_chains` writes; `llvm-lipo` reads the
universal binaries. The native backend gate runs the test programs built
both ways, and universal, on arm64 and Intel Macs.

### Testing phase 4

There is no macOS, AArch64 or ARM hardware here, so each target is checked
differently:

- i686 Linux runs natively and AArch64 and ARM run under `qemu-user`; each
  test is built once as an object and linked by both the built-in linker
  and `ld.lld`, and both outputs must agree.
- i686 Windows runs under wine against a mingw `ld` reference.
- Mach-O is compared structurally: the disassembly of every test linked by
  the built-in linker and by `ld64.lld` must match once addresses, page
  numbers, local label names and lld's GOT relaxations are taken out, and
  every page hash of the signature must verify.

On the test sections, 2429 programs for i686 Linux, AArch64, ARM and i686
Windows behaved the same with the built-in linker as with the reference
linker. The few that differed (network servers and thread timing) changed
from run to run with either linker. All 1238 Mach-O links matched
`ld64.lld`. `tools/linker/cross-check.sh` runs the same comparison for one
target at a time, and `tools/linker/macho_check.salam` holds the Mach-O
signature and disassembly checks.

## Android (bionic)

`salam build --backend=native --target=aarch64-linux-android26` (or
`x86_64-linux-android26`, `armv7-linux-androideabi21`, `i686-linux-android21`)
links a dynamic PIE against the NDK. The NDK is
found from `--sysroot`, `SALAM_ANDROID_NDK`, `ANDROID_NDK_HOME`,
`ANDROID_NDK_ROOT`, or the newest `ndk/` folder under `ANDROID_HOME`,
`ANDROID_SDK_ROOT` or `~/Android/Sdk`. The API level comes from the triple
(21 when there is none) and picks the stub libraries from
`usr/lib/<arch>-linux-android/<api>` (`arm-linux-androideabi` for ARM), so a
program that uses a libc function
newer than that level fails to link with an undefined symbol. The link inputs
are `crtbegin_dynamic.o`, the program, `libm.so`, `libdl.so` and `libc.so`
(the NDK stubs), `libclang_rt.builtins-<arch>-android.a` and
`crtend_android.o`. The interpreter is `/system/bin/linker64` for the 64-bit
targets and `/system/bin/linker` for the 32-bit ones; `DT_NEEDED`
lists only the libraries the program uses, and symbol versions (`LIBC`,
`LIBC_O`) are carried over as `DT_VERNEED`. `--backend=auto` never picks the
native backend for Android; ask for it with `--backend=native`.

The data segment starts on a page of its own after the `PT_GNU_RELRO` range:
bionic's linker rounds the end of that range up to a page and would otherwise
make the first writable globals read-only (the program died with `SEGV_ACCERR`
in the linker's relocation loop).

32-bit targets:

- armv7 (`arm-linux-androideabi`) uses the ARM backend with its soft-float
  mode: Android's ABI passes floating-point values in core registers, so
  `float` and `double` are handled as integers and arithmetic goes through the
  compiler-rt routines in `libclang_rt.builtins-arm-android.a`. The code is
  position independent (the `pic` mode of nativegen), so there are no text
  relocations.
- Every Android link aligns loadable segments to 16 KiB or more.
- `--lib --backend=native` with an Android target builds a shared object
  (`crtbegin_so.o`, `crtend_so.o`, `libunwind.a`, and `libandroid.so` and
  `liblog.so` when the program uses them) on aarch64, x86_64, armv7 and
  i686, at any API level.
  `tools/bash/build-android-app.sh --native` uses it for the app library. Such
  an app ran on the x86_64 Android 7.0 (API 24) emulator, for x86_64 and for
  x86 (32-bit, `--target-sdk 35`); aarch64 and armv7 were checked by
  structure only.
- i686 code is position independent on Android too (see "Position
  independence" below), so neither the executable nor the library has text
  relocations: the text segment is `R E` and there is no `DT_TEXTREL`. Before,
  i686 output had text relocations, which Android refuses in the libraries of
  an app with a `targetSdkVersion` of 23 or more.
- `--lib --backend=llvm` with an Android target links the same way, from an
  object written by the in-process LLVM or by `clang -c` (which needs no
  NDK). This is the default for Android libraries; `--linker=system` keeps
  the `clang -shared` link. Compiler runtime calls (`__udivti3`, `__aeabi_*`
  and the like) come from `libclang_rt.builtins-<arch>-android.a`, or from
  `libc.so` where the stubs of an old level export them. Below API 24 Android
  keeps the x86 stack only 4-byte aligned, so the IR for those i686 targets
  carries the `override-stack-alignment` module flag (4), which makes LLVM
  realign frames that hold 16-byte SSE values, as the NDK's `-mstackrealign`
  does. The in-process LLVM puts a library's initializer in `.ctors` (the C
  API cannot ask for `.init_array`); Android links turn `.ctors` and `.dtors`
  input sections into `.init_array` and `.fini_array`, since bionic runs only
  the arrays. `tools/bash/build-android-app.sh --llvm` uses it for the app
  library.

Status, stated plainly:

- Verified, all four targets: they link, and the ELF structure matches what
  the NDK clang links from the same IR (`ET_DYN`, interpreter, `DT_NEEDED
  libc.so`, `DF_1_PIE`, `PT_GNU_STACK`, the same symbol version needs). About
  40 programs from `tests/en` link for the 64-bit targets at API 21, 24 and 26.
  `tools/bash/native-android-check.sh` repeats the structural checks.
- Verified by running, i686 only: executables ran on the Android 6.0 (API 23)
  x86 system image under the SDK emulator without KVM (`-accel off`). 576 of
  607 programs from `tests/en` (`basics`, `features`, `data`, `general`)
  printed their expected output. The other 31: 20 need compiler flags or a
  different build mode and fail the same way on x86-64 Linux; 4 also fail
  when built for `i686-linux-musl` (32-bit `usize` assumptions); 3
  (`os_dirs`, `os_real_path`, `os_remove_all_links`) print exactly what the
  NDK clang build of the same IR prints on that emulator, so they depend on
  the sandbox directory; 2 (`float_int_cast_saturate`, `fmt_spec`) go through
  compiler-rt's SSE float to integer routines, which rely on `cvttsd2si`
  returning `0x80000000` on overflow, and the emulator's CPU returns
  `0x7fffffff`, a difference that also breaks the NDK clang build of the same
  program in a different column (hardware was not available to confirm).
- Not verified: running armv7, aarch64 and x86_64. The armv7 image's
  emulator is refused by the current emulator, the aarch64 and x86_64 images
  are not installed, and bionic's own `libc.so` from the armv7 image cannot
  run under `qemu-arm` here (its mutexes keep thread IDs in 16 bits and the
  host's are larger). Treat those three as unproven at runtime; the
  `PT_GNU_RELRO` padding above also applies to them and is the likely reason
  the 64-bit output would have crashed too.
- Not done: `.note.android.ident` from `crtbegin_dynamic.o` is not copied into
  a `PT_NOTE`, the x86_64 output is aligned to 4 KiB pages (aarch64 uses
  64 KiB, which also suits 16 KiB devices).

## Static PIE

`salam build --backend=native --target=x86_64-linux-musl --static-pie` (or
`aarch64-linux-musl`) links a static position-independent executable: type
`ET_DYN`, `PT_PHDR`, `PT_DYNAMIC`, `PT_GNU_RELRO` and `PT_GNU_STACK`, no
`PT_INTERP` and no `DT_NEEDED`. It reuses the PIE writer of phase 2 (every
absolute address in data and in the GOT becomes an `R_*_RELATIVE` entry in
`.rela.dyn`), starts from musl's `rcrt1.o` instead of `crt1.o`, and the
program relocates itself in `__dls2` before `main`, with `_DYNAMIC` defined by
the linker. The musl sysroot must contain `rcrt1.o`; `fetch-musl-sysroots.sh`
and `stage-sysroots.sh` now copy it.

Other targets are refused with an error instead of being linked as a non-PIE
executable: i686, armhf and riscv64 have no PIE output in the linker, and
`--linker=system` and shared library inputs are refused too.

`tools/bash/native-static-pie-check.sh` checks the structure and, given a
runner, runs the result. Verified: x86_64 builds, runs natively and passes 44
programs of `tests/en/basics` and thread tests with the same output as the
static build. aarch64 was checked only by structure (`llvm-readelf`: `DYN`, no
interpreter, `RELA` and `RELACOUNT` present), because this host has no
aarch64 emulator.

## Shared libraries

`salam build --lib --backend=native` compiles the library with the native
backend and links it with the built-in linker: an ELF shared object for every
Linux target (glibc and musl) and a Mach-O dylib for x86-64 and arm64 macOS.
`--linker=system`, and `--linker=auto` when the built-in linker cannot do the
link (a Windows DLL, a missing `libc.so`), hand the object to `cc -shared`
instead. `--lib=static` archives the native object with `ar`. A project with
`[lib] export_pub = true` still builds with the C backend, as it does with
`--backend=llvm`.

`nl.SetShared(l, soname)` switches the linker to this mode. No start files
are linked: the inputs are the object, the libraries named by `link`, the C
library (`libc.so` and `libm.so`, or musl's `libc.so`) and `libgcc.a` or
`libclang_rt.builtins` for helpers.

### What is exported

Every global symbol defined in an object given on the command line, unless it
is hidden. For a Salam library those are the functions of the `export:` block
plus the runtime's global helpers (`salam_panic`, `salam_idx`, `salam_div0`),
the same set the library built by the LLVM backend exports. Archive members
(`libc_nonshared.a`, `libgcc.a`) export nothing. References inside the
library bind to its own definitions, as with `-Bsymbolic`, so two Salam
libraries in one process never reach into each other's runtime. (The C
backend exports every symbol of every module; two of its libraries loaded
together resolve `salam_mod_main_init` to the first one, and the second
library's globals are never initialised.)

### ELF output

The layout is the PIE layout of phase 2 at address 0, without `PT_PHDR` and
`PT_INTERP`: a read-only segment with the dynamic tables, the text segment,
and a writable segment whose start (`.init_array`, `.fini_array`,
`.data.rel.ro`, `.dynamic`, `.got`) is `PT_GNU_RELRO`, plus `PT_DYNAMIC`,
`PT_GNU_EH_FRAME` and `PT_GNU_STACK`. The type is `ET_DYN` with entry 0.

- `.dynamic` has `DT_SONAME` (the output filename), `DT_NEEDED` for the
  libraries a symbol was taken from, `DT_INIT_ARRAY`/`DT_FINI_ARRAY`,
  `DT_FLAGS` = `BIND_NOW` and `DT_FLAGS_1` = `NOW | NODELETE`, and no
  `DT_DEBUG`. `DT_VERNEED` is left out when nothing is versioned (musl).
- The library's globals are set up by `salam_lib_init`, which the LLVM IR
  puts in `.init_array`, so they are ready when the loader returns from
  `dlopen` or before `main` of a program linked against the library. The
  output buffer is flushed from `.fini_array` and from the `atexit` handler
  the initialiser registers.
- `NODELETE` keeps the library mapped after `dlclose`. glibc does not
  remove a library's `atexit` handlers when it unloads it (`crtbeginS.o` calls
  `__cxa_finalize` for that, and the built-in linker links no start files),
  so an unloaded library would leave the flush handler pointing at unmapped
  code and `exit` would crash. musl never unloads libraries anyway.
- Exported symbols get their section, size and type in `.dynsym` and are
  hashed into a `.gnu.hash` with one bucket per four symbols.
- Absolute words become `RELATIVE` relocations, or symbolic ones against an
  imported symbol; GOT slots of imports get `GLOB_DAT`, calls go through
  PLT stubs. There are no copy relocations and no canonical PLT entries: a
  shared variable used without the GOT is an error, and the address of an
  imported function formed in code is its PLT stub.
- Thread-local variables in a shared library are reported as unsupported;
  Salam code does not use them.

### Position independence

x86-64 and AArch64 code is position independent already. For the other
targets nativegen has a `pic` mode that the driver turns on for shared
libraries; executables keep their absolute addressing.

- ARM forms an address with `movw`/`movt` (`R_ARM_MOVW_PREL_NC`,
  `R_ARM_MOVT_PREL`, addends -16 and -12) and `add ip, pc, ip`. The address of
  an undefined symbol is loaded from its GOT slot: `ldr rd, [pc]`, a branch
  over an `R_ARM_GOT_PREL` literal, then `ldr rd, [pc, rd]`. After the Thumb
  `bx pc` entry, the PLT stub is `ldr ip, [pc]; ldr pc, [pc, ip]` with the
  slot's offset after it.
- RISC-V uses `auipc`/`addi` (`R_RISCV_PCREL_HI20`/`PCREL_LO12_I`) and
  `auipc`/`ld` (`R_RISCV_GOT_HI20`) for undefined symbols. The low half must
  name a symbol at its `auipc`, so the encoder records the `auipc`'s offset
  in its function and the object writer creates a local `.Lsalam.pcrel<N>`
  label for it after dead-code removal, which moves functions but never
  splits them. The RVC pass leaves both instructions 4 bytes long.
- i686 forms an address with `call` to the next instruction, `pop r` and
  `lea r, [r + disp32]`: an `R_386_PC32` from the popped address for a symbol
  of the object, or an `R_386_GOTPC` to the GOT followed by a load of the
  symbol's slot (`R_386_GOT32X`) for any other. Nothing holds the GOT in
  `ebx`, so the PLT stub finds its GOT slot with `call`/`pop ecx`. The
  library has no text relocations, only `R_386_RELATIVE`, `R_386_GLOB_DAT`
  and `R_386_JUMP_SLOT` (and `R_386_32` against a symbol in a writable or
  `RELRO` section), and its text segment is not writable.

### Mach-O dylibs

The Mach-O writer produces `MH_DYLIB` at address 0, without `__PAGEZERO`,
`LC_MAIN` or `LC_LOAD_DYLINKER`, with `LC_ID_DYLIB` set to
`@rpath/lib<name>.dylib` (the install name `cc -dynamiclib` gets from the
driver) and `MH_NO_REEXPORTED_DYLIBS`. The exported symbols (not private
externs, not archive members) go into an export trie, pointed to by
`LC_DYLD_EXPORTS_TRIE` (or `LC_DYLD_INFO_ONLY` before macOS 12), which is built as a radix tree and laid out until the
ULEB128 child offsets stop changing. Rebase and bind opcodes count segments
from `__TEXT`, and the code signature does not carry the main-binary flag.
`__mod_init_func` runs the library's initialiser as on Linux.

No macOS machine is available here, so a dylib is checked by
`llvm-objdump --macho` (load commands and the export trie), by linking a
program against it with `ld64.lld`, which reads its export trie, and, for
x86-64, by `tools/linker/machodylib.salam`, which maps the dylib into
a Linux process the way `machorun.salam` maps an executable, binds its
`libSystem` imports to glibc, runs its initialisers and calls its exports.

### Testing shared libraries

`tools/bash/native-shared-lib-check.sh <salam> <triple|host> <runner>` builds
the `mathlib` test project and a larger library (strings, vectors, hash
maps, libm, initialised globals), checks their shape with `readelf`, and runs
a C program and a Salam program that call both. On the build machine the C
program also runs under valgrind, the library is loaded and closed twice with
`dlopen`/`dlclose`, and the same library built by the C backend must print
the same output.

## Section merging and identical code folding

### `SHF_MERGE` sections

C compilers put string literals in sections such as `.rodata.str1.1`
(`SHF_MERGE | SHF_STRINGS`, entry size 1) and floating point and vector
constants in `.rodata.cst4`, `.cst8`, `.cst16` and `.cst32` (`SHF_MERGE`,
entry size the constant's size). Every ELF link splits such a section into
pieces: with `SHF_STRINGS` each string up to and including its terminator,
read in units of the entry size (a string with no terminator is one piece),
otherwise every entry. Pieces with the same bytes, entry size, alignment and
flags are kept once, across all objects. Each piece keeps its section's
alignment, as lld does. A section stays whole when it is writable or TLS, has
relocations of its own, or its size is not a multiple of the entry size, and
non-allocated ones such as `.debug_str` are concatenated as before.

References move the way lld moves them. A relocation against a section
symbol picks the piece at `value + addend` and points at that piece plus the
rest of the offset, which is the form clang writes for AArch64
(`.rodata.str1.1 + 0xc`). A named symbol (the `.LC0` that gcc writes, which
`R_X86_64_PC32 .LC0 - 4` refers to) is moved to its piece and the addend is
applied after. From then on the pieces are ordinary input sections, so
garbage collection keeps only the strings something refers to, and the kept
ones are laid out where their section stood.

### Identical code folding

`--icf` folds functions of our own objects whose code and relocations are
the same. It works for x86-64 and AArch64 ELF output (static, PIE or shared
library), for PE output on x86-64, i686 and ARM64 Windows (executable or
DLL) and for Mach-O output on x86-64 and arm64 macOS (executable or dylib);
other targets ignore the flag. Our objects are the ones the native backend
wrote, which have a `.rodata.salam` section (`.rdata$s` in COFF, and in
Mach-O a `__TEXT,__salam_cst` section or the `salam_eh_frame` symbol). An
object built with `-g` (DWARF or CodeView) is left alone, since its line
table is one sequence over the whole `.text` and every function folded away
would shift the rows after it.

The native backend puts every function in one `.text` and writes a
relocation for every reference, even a call to the next function, so the
linker can cut `.text` at each `STT_FUNC` symbol into one piece per function.
The padding after a function goes with it, and a piece keeps the largest
alignment its offset had. A reference through the section symbol moves to
the piece the target lies in, which for an x86-64 PC-relative relocation in
code is `value + addend + 4`, since there the addend is the target minus the
4 bytes of the field. C objects are never cut, because the assembler resolves
a call within a section without leaving a relocation.

Two functions fold when they have the same size, alignment, bytes and
relocations (offset, type and addend). A call or tail call
(`R_X86_64_PLT32`, `R_AARCH64_CALL26`, `R_AARCH64_JUMP26`) to another
candidate only needs that candidate to be in the same class, and the
classes are split until they stop changing, as lld does, so equal call trees
fold together. Every other reference needs the very same target.

The rules are lld's `--icf=safe`. A function whose address is taken is never
folded away, because two function pointers that used to differ would then
compare equal. Its address is taken when a relocation other than a call
refers to it from a live allocated section other than `.eh_frame`, when it is
`main` or `_start`, when a shared library we build exports it, or when a
shared library we link against names it. Since our objects relocate every
reference, nothing escapes that list. A function whose address is taken can
still be the one others fold into, but two such functions never fold
together. A folded function's symbols, `.eh_frame` entry and debug
information point at the copy that stays, and `.eh_frame_hdr` lists that
address once.

### ICF on PE and Mach-O

The same pass runs on COFF inputs and Mach-O objects, before the PE or
Mach-O layout, with these differences:

- COFF keeps addends in the section bytes, so comparing the bytes compares
  them. The native backend refers to every function by its own symbol
  (`IMAGE_SYM_DTYPE_FUNCTION` in the symbol's type), never through a section
  symbol, so cutting `.text` at those symbols needs no addend changes. A
  Mach-O object from the native backend uses only external relocations, and
  their addends are already read into the relocation.
- x86-64 COFF has one PC-relative type, `IMAGE_REL_AMD64_REL32`, for calls
  and for `lea rax, [rip + f]` alike, and i686 uses `IMAGE_REL_I386_REL32`
  for `call` and `jmp`. Such a relocation counts as a call only when the
  byte before it is `E8` or `E9`, or `0F 8x` before it for a conditional
  jump. A RIP-relative operand is preceded by its ModRM byte, which is never
  one of those, so taking an address is never mistaken for a call. On ARM64
  COFF the call is `IMAGE_REL_ARM64_BRANCH26`; on Mach-O it is
  `X86_64_RELOC_BRANCH` and `ARM64_RELOC_BRANCH26`.
- A PE link has no section garbage collection: everything a link pulls in
  is laid out, and a folded function is dropped from the layout instead.
  Each piece takes the place of the `.text` it was cut from, so the order
  of the image is the same as without `--icf`.
- `.pdata` of our objects is cut into its `RUNTIME_FUNCTION` entries (12
  bytes on x86-64, 8 on ARM64) and the entry of a folded function is
  dropped, so the exception directory lists each function once and stays
  sorted. Its `.xdata` bytes stay, unreferenced. A reference from `.pdata`
  does not take an address, like one from `.eh_frame`. i686 has no `.pdata`.
- Import thunks and the IAT come from import libraries, never from our
  objects, so they are never cut or folded; a call through one compares its
  target like any other reference.
- On Mach-O a folded function's `__eh_frame` FDE points at the copy that
  stays, and `__unwind_info` lists that address once. Chained fixups, the
  classic rebase and bind opcodes and the code signature are all computed
  from the final layout, so they need nothing more.
- `main` (`_main`, `WinMain` and their i686 spellings) is never folded away,
  nor is a function a DLL exports or a dylib exports (any global that is
  not hidden).

It stays opt-in, also with `--release`: a backtrace, profile or debugger
then names the function that stayed, and the native backend already inlines
most of the small helpers that ICF removes from C++ programs, so the gain on
Salam code is small.

### Measurements

All on x86-64, linking the object the native backend writes for the compiler
itself (`compiler/main.salam --release`, 3,493 functions), once with the
linker before this change and once after it. Sizes in bytes:

| Link | `.rodata` | `.text` | File |
|---|---|---|---|
| glibc PIE, before | 305,808 | 6,778,034 | 8,138,248 |
| glibc PIE, after | 305,808 | 6,778,034 | 8,138,248 |
| glibc PIE, after, `--icf` | 305,808 | 6,774,002 | 8,134,152 |
| static musl, before | 326,868 | 6,874,534 | 8,136,032 |
| static musl, after | 326,260 | 6,874,534 | 8,131,936 |
| static musl, after, `--icf` | 326,260 | 6,870,502 | 8,127,840 |

Merging finds nothing to share in our own object, whose constants sit in one
plain `.rodata`, and glibc's startup files bring only 4 bytes of mergeable
data. Against static musl, the 2,065 bytes of mergeable strings and constants
in the `libc.a` members we pull in come down to 1,432, and `.rodata` shrinks
by 608 bytes. ICF folds 17 functions (4,512 bytes, 4,032 after alignment),
all generic instances or helpers that came out the same, such as
`HashMap<str, bool>.has` and `HashMap<str, i32>.has`, `Vector<i64>.push` and
`Vector<str>.push`, or `Vector<u8>.free` and `Vector<i64>.free`. A small C
program with the same string in two objects (gcc for x86-64, clang for
AArch64, RISC-V, i686 and ARM, static musl) prints the same and has a
`.rodata` 0 to 32 bytes smaller.

Link time, best CPU time (user plus system) of ten runs of a program that
calls `nativelink.Link` on the same inputs:

| Link | Before | After | After, `--icf` |
|---|---|---|---|
| glibc PIE | 34 ms | 42 ms | 71 ms |
| static musl | 37 ms | 40 ms | 70 ms |

Splitting the sections and moving every symbol and relocation is most of what
`--icf` costs; finding the 17 folds takes about a third of it.

On PE and Mach-O, the compiler itself built for each target and linked
without and with `--icf` (sizes in bytes; a file only shrinks by whole file
alignment units, 512 bytes in a PE and a page in Mach-O):

| Target | Folded | Bytes | File | File, `--icf` |
|---|---|---|---|---|
| `x86_64-w64-windows-gnu` | 19 | 5,984 | 6,985,857 | 6,979,713 |
| `i686-w64-windows-gnu` | 16 | 4,576 | 9,887,860 | 9,883,764 |
| `aarch64-w64-windows-gnu` | 35 | 15,632 | 7,701,070 | 7,685,198 |
| `x86_64-apple-macos` | 16 | 3,296 | 8,122,688 | 8,118,560 |
| `arm64-apple-macos` | 38 | 15,520 | 8,712,752 | 8,696,240 |

The x86-64 and i686 Windows compilers print the same AST for a test under
wine with and without `--icf`, and so does the x86_64 macOS one under
`machorun.salam`. The exception directory loses exactly the folded functions'
entries (3,464 to 3,445 on x86-64, 3,415 to 3,380 on ARM64) and stays in
order. On arm64 macOS `__unwind_info` goes from 6,175 to 6,103 entries,
sorted and without repeats, every `bl` lands on the start of a symbol and
every page hash of the signature verifies. Six test programs
(`archive_demo`, `json_errors_demo` and `autograd_demo` from the stdlib
tests, `ll_hashmap`, `generic_struct_pkg_types` and `ll_closure_counter`
from the `llvm` group) print the same with and without `--icf` for x86-64
and i686 Windows under wine and for x86_64 macOS under `machorun.salam`
(`archive_demo` does not run under `machorun.salam` either way). They fold 0 to
6 functions each; ARM64 builds fold the most.
