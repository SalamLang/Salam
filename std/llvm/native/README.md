# std/llvm/native

The only C and C++ in the Salam toolchain that is not going away.

Everything else the compiler is made of has a self-hosted counterpart under
`compiler/`. These eleven files do not, and cannot, because of how LLVM and LLD
publish their interfaces:

- **`orc_call.c` / `orc_call.h`** - `LLVMInitializeAllTargets`,
  `...AllTargetInfos`, `...AllTargetMCs`, `...AllAsmPrinters`,
  `...AllAsmParsers` are **preprocessor macros** in LLVM's C API, not
  functions, so nothing outside C can call them. This wraps each one in a real
  function. It also carries `salam_orc_call_main`, which calls a JIT'd address
  through a function pointer, and `salam_orc_define_symbol`, which fills in
  LLVM's symbol map structure with the layout the C compiler gives it.
- **`orc_static.cc` / `orc_static.h`** - the JIT of a statically linked salam.
  LLJIT looks the C library up with `dlopen`, which a static binary does not
  have, so `build.sh` writes a table of symbol addresses from the libraries in
  `SALAM_JIT_STATIC_LIBS` and this C++ hands it to the LLJIT builder, which
  LLVM's C API cannot configure that far. Without that variable the table is
  empty and the JIT behaves as usual.
- **`lld_link.cc` / `lld_link.h`** - LLD has **no C API at all**; its entry
  points are C++ (`lld::coff::link` and friends). This is the C++ wrapper that
  gives them C linkage.
- **`lld_stub.c`** - the same two symbols as `lld_link.cc`, for builds without
  in-process LLD, so `std/llvm` still resolves.
- **`parallel_opt.cc` / `parallel_opt.h`** - optimizes and code-generates one
  module on several threads. LLVM's C API cannot clone a module, give each part
  its own `LLVMContext` or build a target machine from another one, so this is
  C++. The module is cut into parts of similar size; each part keeps its own
  functions plus `available_externally` copies of the small functions it calls,
  so inlining still crosses part borders, and each part becomes an object file
  on its own thread.
- **`mallopt_stub.c`** - an empty `mallopt` for the JIT symbol table of a
  static build whose C library has none (musl). `build.sh` adds it only then.
- **`win_lld_demangle_shim.S`** - a Windows link-time shim; see the comment in
  the file.
- **`xml_stub.c`** - the sixteen libxml2 symbols LLVM's Windows manifest
  merger references, so nothing links libxml2. Salam never asks lld to merge
  manifests; if something did, the merge fails with a parse error.
  See the comment in the file.

Not counting the libxml2 stand-ins, that is twelve exported symbols in total:

    salam_orc_call_main                 salam_llvm_init_all_targets
    salam_llvm_init_all_target_infos    salam_llvm_init_all_target_mcs
    salam_llvm_init_all_asm_printers    salam_llvm_init_all_asm_parsers
    salam_lld_available                 salam_lld_link
    salam_parallel_partitions           salam_parallel_opt_emit
    salam_orc_static_builder            salam_orc_define_symbol

Every other native symbol `std/llvm` binds is an `LLVM*` entry point that comes
from libLLVM itself, so it needs no wrapper of ours.

They live here, next to the `std/llvm` bindings that declare them, rather than
in `c/`, because `c/` is the old C implementation of the compiler and is being
removed. These files outlive it.

They are compiled into `libsalam_llvm.a` together with the LLVM and LLD static
archives; `std/llvm/llvm.salam` then links it with `link static "salam_llvm"`.
