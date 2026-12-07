# The IR between llvmgen and the native backend

The native backend does not use the LLVM library. `compiler/nativegen/` imports
only `str` and `mem`, and a compiler built without `-DSALAM_HAVE_LLVM` (what
`tools/bash/build-selfhost.sh` makes when `LLVM_DIR` is empty) builds programs
with `--backend=native` and links them with the built-in linker. The `linux` job
of `.github/workflows/native-backend-gate.yml` builds such a compiler and runs the
native sweep and the native self-host check with it (on a manual dispatch and on
`release:` commits to main).

What the two backends share is a text format. `compiler/llvmgen/` lowers the
checked AST to text in LLVM IR syntax. With `--backend=llvm` that text goes to
LLVM. With `--backend=native` the driver passes the same string to `ng.Run`
(`compiler/driver/driver_native.salam`), and nativegen reads it with its own
lexer and parser (`ng_lex`, `ng_type`, `ng_parse`, `ng_func`).

nativegen does not accept all of LLVM IR. It accepts the part llvmgen writes.
This page lists that part, so a change to llvmgen that leaves it is caught in
review and not by a failing native build. It also records how the reader uses
the text, which matters for replacing the text with direct calls (last section).

## Module level

Read in this order: `prescan_dbg`, `prescan_types` and `prescan_tbaa` walk the
whole text first; then the main loop of `ParseModule` (`ng_parse.salam`):

| Line starts with                     | Handling                                                                  |
| ------------------------------------ | ------------------------------------------------------------------------- |
| `;` comment, `!` metadata            | Skipped by the main loop (metadata was read by the prescans)              |
| `%name = type { ... }`               | Named struct type (prescan)                                               |
| `@name = ...`                        | Global variable or constant (`parse_global`)                              |
| `define`                             | Function: the symbol is recorded and the body skipped; compiled later     |
| `declare`                            | External function (`parse_declare`)                                       |
| `target`, `source_filename`, `attributes` | Ignored                                                              |

Function bodies are compiled after the whole module has been read, in an order
chosen by `compile_order` (callees first, so the inliner can use their
optimized bodies). Before that, `scan_readonly`, `konst_ro` and `ip_prescan`
look at every body. The text is therefore read more than once and used as
random-access storage of function bodies.

### Globals

Linkage words read: `global`, `constant`, `internal`, `private`, `appending`,
`external`, `weak`. Initializers: integers, floats (decimal and `0x` hex),
`zeroinitializer`, `null`, `undef`, `poison`, `true`, `false`, `c"..."`
strings, struct and array aggregates, constant `getelementptr` expressions
and constant casts (`ptrtoint (ptr @x to i64)` and the like) of a symbol
address. `@llvm.global_ctors` and
`@llvm.global_dtors` become constructor and destructor tables.

## Types

| Written                    | Read as                                                     |
| -------------------------- | ----------------------------------------------------------- |
| `i1`, `i8` ... `i128`      | Integers (any width `iN`)                                   |
| `float`, `double`          | f32, f64                                                    |
| `ptr` (and any `T*`)       | Pointer                                                     |
| `void`, `label`            | As named                                                    |
| `{ T, ... }`               | Struct with natural alignment                               |
| `%name`                    | Named struct from a `type` line                             |
| `[N x T]`                  | Array                                                       |

Not in the subset: `<{ ... }>` packed structs (the reader lays them out like
`{ ... }`, so llvmgen must not write them), `<N x T>` vectors (nativegen makes
its own vector types in its vectorizers), `x86_fp80`, `half`, opaque struct
types used by value.

## Instructions

Read by `parse_instr` (`ng_func.salam`). Anything else fails with
"native backend: unsupported instruction".

| Group        | Instructions                                                                                           |
| ------------ | ------------------------------------------------------------------------------------------------------ |
| Memory       | `alloca T[, iN count]`, `load [atomic] [volatile]`, `store [atomic] [volatile]`, `getelementptr [inbounds]` |
| Integer      | `add` `sub` `mul` `sdiv` `udiv` `srem` `urem` `and` `or` `xor` `shl` `lshr` `ashr` (`nsw` is kept, other flags skipped) |
| Float        | `fadd` `fsub` `fmul` `fdiv` `frem` `fneg` (fast-math flags skipped)                                    |
| Compare      | `icmp` with `eq ne slt sle sgt sge ult ule ugt uge`; `fcmp` with `oeq ogt oge olt ole one ord ueq une uno` |
| Cast         | `sext` `zext` `trunc` `ptrtoint` `inttoptr` `bitcast` `sitofp` `uitofp` `fptosi` `fptoui` `fpext` `fptrunc` |
| Other values | `select`, `phi`, `extractvalue`, `insertvalue`                                                         |
| Calls        | `call`, `tail call`, `musttail call`, `notail call`                                                    |
| Control      | `br label`, `br i1 ..., label, label`, `ret`, `unreachable`                                           |
| Atomics      | `atomicrmw [volatile]` with `xchg add sub and or xor`; `cmpxchg`; `fence`                              |

Not in the subset: `switch`, `indirectbr`, `invoke`, `landingpad`, `resume`,
`va_arg`, `freeze`, `callbr`, vector instructions (`extractelement`,
`insertelement`, `shufflevector`), `atomicrmw` with `nand`, `max`, `min` or float
operations. llvmgen lowers Salam `switch` and `match` to compare and branch chains.

GEP addresses become `base + index * scale + displacement` nodes while
reading; struct and array indices must be constants where they select a field.

## Calls, attributes and calling conventions

Attributes are read only where they are written inline on the `call`,
`define` or `declare` line. Attribute groups (`attributes #0 = { ... }`) are
ignored, as is every attribute not named here.

| Attribute or word                      | Where                 | Effect in nativegen                                         |
| -------------------------------------- | --------------------- | ----------------------------------------------------------- |
| `byval`, `sret`, `align N`             | Parameters, call args | C ABI aggregate passing                                     |
| `signext`, `zeroext`                   | Call args             | Extension at C boundaries                                   |
| `nonnull`                              | Parameters            | Non-null pointer fact                                       |
| `noreturn`                             | `define`, `call`      | No code after the call                                      |
| `noinline`, `alwaysinline`             | `define`              | Inliner decisions                                           |
| `memory(none)`, `memory(read)`, `memory(argmem: read)` | `declare`, `define` (`none` and `read` only) | Read-only call (GVN and LICM may reuse or hoist it) |
| `x86_stdcallcc`                        | `declare`, `call`     | i686 Windows stdcall                                        |
| `ccc`                                  | `call`                | Forces the C convention                                     |
| `"salam-abi"`                          | `declare`             | Function of another package unit, called with the internal convention (`driver_unitsplit.salam`) |
| `...`                                  | Function types        | Variadic call                                               |

`malloc` and `calloc` are treated as read-only calls by name, and `memcpy`,
`memmove`, `memset`, `strlen` and `pow` are known by name.

### Intrinsics

`llvm.memcpy`, `llvm.memmove` and `llvm.memset` (`.p0.p0.i32`/`.i64` and
`.p0.i32`/`.i64`), `llvm.trap`, `llvm.pow.f64`. Other `llvm.*` calls are
ordinary external calls and will fail to link.

## Metadata

| Metadata                          | Use                                                         |
| --------------------------------- | ----------------------------------------------------------- |
| `!tbaa !N` on loads and stores    | Alias classes for GVN and store forwarding (`line_tbaa`)    |
| `!dbg !N`, `DILocation`           | Line tables with `-g`                                       |
| `DICompileUnit`, `DIFile`, `DISubprogram`, `DILexicalBlock`, `DILocalVariable`, `DIGlobalVariable`, `DIGlobalVariableExpression` | DWARF and CodeView with `-g` (`ng_dbg`, `ng_dvar*`) |
| `DIBasicType`, `DIDerivedType`, `DICompositeType`, `DISubrange`, `DIEnumerator` with the `DW_TAG_*` and `DW_ATE_*` values they carry | Debug types |

All other metadata (`!range`, `!nonnull`, `!noalias`, loop metadata, module
flags) is ignored.

## Changing the subset

When llvmgen starts to write something new:

1. Add it to the reader (or lower it in llvmgen to something listed here).
2. Update this page.
3. Add a test under `tests/en/llvm` or `tests/en/general` that writes it, so the
   native gate and `tools/bash/native-encoder-check.sh` see it.

`ngdev in.ll out.o` and `SALAM_NG_DUMP=<function>` (see
[NATIVE_BACKEND.md](../NATIVE_BACKEND.md)) are the quickest ways to check how a
piece of text is read.

## Replacing the text with direct calls

Printing the whole program and reading it back costs time and memory on every
build, and Salam facts that the text does not carry (value ranges, non-null,
ownership, Vector lengths, pure functions) have to be guessed again by
nativegen's passes. The planned direction keeps llvmgen as the only lowering,
so the backends cannot disagree on semantics, but has it call a typed builder
instead of concatenating strings:

1. A builder with one call per instruction kind above, plus debug locations and
   variables. Its text output must print today's text byte for byte, which is the
   check for every llvmgen file moved onto it.
2. A second output that fills nativegen's SSA arrays directly. Because the reader
   uses the text as random-access storage (see "Module level"), this output keeps
   each function's body until the whole module is built, and the prescans and
   `compile_order` run on that form. An environment switch that forces
   print-and-read gives the check: objects from both paths must be identical.
3. Unit splitting and the package cache key on a compact form of each unit
   instead of its text.
4. Typed facts from sema, printed as LLVM attributes and metadata for the LLVM
   backend and read directly by nativegen.

## The builder and its two sinks

`compiler/irb/irb.salam` is the builder llvmgen calls. Its text sink writes
the module as LLVM IR text for `--backend=llvm` and, today, for nativegen.

Step 1 (done): nativegen builds every instruction through the `b_*` functions in
`compiler/nativegen/ng_build.salam` (`b_load`, `b_store`, `b_bin`, `b_call`,
`b_phi`, `b_gep_begin`/`b_gep_index`/`b_gep_end`, `b_param`, and so on). The text
reader (`ng_func.salam`) only lexes the line and calls them, so there is one
construction path and the reader is its first front.

Step 2 (planned): a second sink on the builder calls the same `b_*` functions
without printing. It has to keep each function body until the module is complete,
because `ParseModule` prescans every body (`prescan_dbg`, `prescan_tbaa`,
`scan_readonly`, `konst_ro`, `ip_prescan`) and orders compilation with
`compile_order`; those read the text today and need record based versions that
reproduce its quirks (any `@"` operand clears the read-only facts, `= load`
lines are skipped by `scan_readonly`, every `@name` in a body is a call graph
edge). Locals and blocks must be numbered in the order the reader first meets
them, or register allocation and layout change.

Step 3 (planned): `SALAM_NG_TEXT=1` forces print and read as the oracle. The
direct sink becomes the default only when objects from both are identical.
Unit splitting and the unit cache keep the text path until a binary form
reaches the same hit rate.
