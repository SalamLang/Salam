# IR builder: where the work stands

This page records the state of the move from "llvmgen prints LLVM text and
nativegen parses it" to "llvmgen calls a builder and nativegen reads what the
builder recorded". The design is in [SALAM_IR.md](SALAM_IR.md). Read that first.

## Done and merged

| Step | PR | What |
| ---- | -- | ---- |
| Builder package | #4676, #4707, #4708 | `compiler/irb/irb.salam`: `Ib`, the `Ty` and `Val` handles, every instruction written through an irb writer |
| Module level API | #4718 | Header, named types, globals, declarations, unit marks, metadata nodes, debug unit, function end go through named irb functions |
| Hot spots | #4724 | `val_mask` is a table, `is_str` skips the package scan for primitive names (compile instructions 13.595G to 12.608G) |
| Call arguments | #4726 | `irb.Call` and `irb.CallX` take an `irb.Args` list of (type, attributes, value); all 166 call sites build it |

Every step was checked the same way: the `.ll` of 217 programs (benchmarks,
tests/en/general, llvm, types, match, plus `compiler/main.salam`, and with `-g`
for benchmarks, llvm tests and the compiler) is byte identical before and after,
apart from the build date string in the compiler. #4724 also passed
`tools/bash/native-selfhost-check.sh` and 168 identical native executables.

## Measured ceiling

callgrind on `build tests/en/general/swagger_serve.salam --backend=native --release`
with `SALAM_PKG_CACHE=0`: about 13.6G instructions. `ParseModule` is half of it,
but `CompileFunction` is 6.1G of that. Reading the text, the prescans and
`compile_order` cost about 0.7G, `parse_instr` alone 0.15G. Removing the text
round trip is worth at most about 5 percent of compile time; the reason to do it
is the clean split between llvmgen and nativegen, not speed.

## Not done

1. The other writers still take string types and operands: `Bin` 58 sites,
   `Cast` 52, `Icmp` 44, `Load` 33, `Store` 31, then `Select`, `Gep`, `GepIn`,
   `Alloca`, `ExtractValue`, `InsertValue`, the atomics. Convert them to the `Ty`
   and `Val` handle versions in batches, one oracle run per batch.
2. `ty_of`, `Llv.ref` and `LvAddr.ptr` are text. They have to return handles
   before records can be typed.
3. About 100 runtime helper bodies (`out_hg` in `llvm_core.salam`,
   `llvm_extabi.salam`) and a few `out_g` blobs (dyn thunks, vtable constant,
   protect init, the Windows write shim) are raw text. They can stay text
   fragments that nativegen parses with the existing reader (mixed mode).
4. The recording sink. Plan:
   - every irb writer also appends a record (kind plus fields) to the current
     function; `BeginFn` and `EndFn` are needed at the nested emission points
     (function bodies, lambdas, `salam_lib_init`, the protect init function);
   - nativegen replays records with the existing `b_*` constructors from a new
     file (`ng_parse_rec.salam`), pointing `parse_type` and `parse_val` at each
     field and `line_tbaa` and `dbg_loc` at the stored tail text;
   - phase 1 keeps printing the text and adds a self-check that compares the
     instruction arrays from replay with those from text parsing, per function;
   - phase 2 stops printing bodies on the native path and rewrites
     `scan_readonly`, `konst_ro`, `ip_prescan`, `compile_order` and
     `define_reads_only` over records, keeping the text reader's quirks (any `@"`
     operand clears the read-only facts, `= load` lines are skipped, every
     `@name` in a body is a call graph edge, locals and blocks numbered in the
     order first met). `SALAM_NG_TEXT=1` forces print and parse.
   - the oracle is objects identical on the 168 native executables (88 programs,
     release and `-g`, `SALAM_PKG_CACHE=0`) and `native-selfhost-check.sh`.
5. Small hot spots from the profile: `llvmgen.BigAggrRewrite` takes `strlen` of
   the whole module text for every type line (about 118M instructions; walk by
   offset instead); `HashMap<str,int>.find` and `ow_key` spend about 160M in
   `strcmp`.

## How to run the checks

- Fast compiler build for experiments (about 5 minutes, any recent compiler as
  the builder): `salam build compiler/main.salam --backend=native --release
  --output=<dir>/salam` with `SALAM_STD` set to the tree's `std`.
- Build the baseline from a clean worktree of main, never from the tree being
  edited.
- Text oracle: for each program run `salam llvm <file> --backend=llvm
  --emit-llvm --output=<out>.ll` with both compilers and diff, ignoring the line
  that holds the build date.
- Run builds detached and poll; one build directory at a time.
