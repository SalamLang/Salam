# Compiler memory by phase: measurements and a proposal

Status: investigation only. Nothing in `compiler/` changed. The numbers come
from the released 0.7.4 compiler building the compiler itself
(`compiler/main.salam`, 95 source files, about 267,000 lines, 284,000 tokens)
on a 6-core Linux box with other builds running at the same time, so times are
noisy and the memory figures are the useful part.

## How it was measured

Peak resident memory (`VmHWM`) comes from `/proc`, and a second sampler walks
the process tree every 0.5 s and sums `Pss` from `/proc/PID/smaps_rollup`, which
counts a page shared by forked workers once. `--time-report=json` gives the
phase times (`peak rss` in that report is always 0 today: `PeakRss()` in
`compiler/sal_core.salam` is not implemented).

```python
import os, subprocess, sys, time
p = subprocess.Popen(sys.argv[1:], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
def kids(root):
    out, kid = [root], {}
    for d in filter(str.isdigit, os.listdir('/proc')):
        try:
            ppid = int(open(f'/proc/{d}/stat').read().rsplit(')', 1)[1].split()[1])
            kid.setdefault(ppid, []).append(int(d))
        except OSError:
            pass
    for pid in out:
        out += kid.get(pid, [])
    return out
t0 = time.time()
while p.poll() is None:
    pss = 0
    for pid in kids(p.pid):
        try:
            pss += sum(int(l.split()[1]) for l in open(f'/proc/{pid}/smaps_rollup') if l.startswith('Pss:'))
        except OSError:
            pass
    print(round(time.time() - t0, 1), pss // 1024)
    time.sleep(0.5)
```

Run it as `python3 sampler.py salam build compiler/main.salam --backend=native -B -o /tmp/out`.

## Results

| Command on `compiler/main.salam` | Wall | Peak (one process) | Peak (whole tree, PSS) |
| --- | --- | --- | --- |
| `salam check` | 36 to 54 s | 552 MB | 552 MB |
| `salam build --emit-c` (C backend, 6 forked codegen workers) | 137 s | 1080 MB (parent) | 1270 MB |
| `salam build --backend=native` | 113 s | 1370 MB | 1370 MB |
| `salam build --backend=llvm` | 570 s | 1800 MB | 1800 MB |

The sum of the resident sizes of the `--emit-c` tree is 7.4 GB while its real
cost is 1.27 GB: the six workers are forked from a parent that holds the whole
AST, and almost all of those pages stay shared. A watchdog or a dashboard that
adds up `RSS` per process reports a 6x larger number than the kernel charges.

### Timeline of one build (`--emit-c`)

| Time | Whole-tree PSS | What is running |
| --- | --- | --- |
| 0 to 16 s | 13 to 517 MB | files are read, lexed and parsed on demand while the first packages are analysed (tokens are freed right after each file is parsed) |
| 16 to 54 s | 517 to 996 MB | semantic analysis of the packages and of the whole program |
| 54 to 100 s | 996 to 1250 MB | six forked workers generate C for the 55 modules; each adds about 45 MB of private pages |
| after 100 s | 1250 down to 520 MB | workers exit, the parent frees the AST and the sema tables |

`salam check` stops after the first two rows: it reaches 520 MB when the last file
is parsed and ends at 552 MB. So parsing leaves the AST as essentially all of the
memory (about 95 percent of the check peak), and the analysis that a build runs
and `check` skips adds another 450 to 480 MB before code generation starts.

For the native backend the same shape continues into code generation, which runs
in one process: memory goes from 513 MB (end of semantic analysis, 37 s) to
1300 MB (106 s) while the finished program is 14 MB. That is about 790 MB that is
never given back across the 55 modules, with the biggest steps late in the run.
The LLVM backend does the same at a larger scale: 514 MB when analysis ends (39 s)
and 1790 MB at the end, 1.28 GB of growth over 524 s of code generation.

## Who holds what

| Phase | Holds | Freed when |
| --- | --- | --- |
| source | the text of each file, kept for diagnostics (`lg.AddDiagSource`, `src` digests) | process end |
| lexer | one token stream per file | right after the file is parsed (`tok.StreamFree`) |
| parser | one AST for the whole program, as pages of `Node` records (`ast.salam`); every node has about 280 bytes, six `Vector` fields among them | `at.FreeAst` after code generation |
| semantic | symbol tables, type tables, per-function analyses (inference, ownership, string-free, generic instances) in `Sema` | `sm.Free(s)` after code generation |
| codegen | per-module output and temporaries; in the native and LLVM backends these accumulate across modules | process end (the C backend's workers exit) |

Facts that limit what can be freed early:

- Code generation reads function bodies of every package, including the ones
  analysed first, and generic instances are expanded from the AST of the package
  that declares them. The AST of a package cannot be dropped after its own
  analysis.
- Node IDs are indices into pages, so a page cannot be compacted or released
  while any node in it is live.
- The C backend forks its workers after analysis. Freeing memory in a worker
  writes allocator metadata and copies the shared pages it touches, so freeing in
  the children costs memory. Anything that can be freed should be freed in the
  parent before the fork, where it reduces every child at once.

## What can be freed, ranked

1. Code generation garbage in the native and LLVM backends (about 790 MB
   native, about 1.28 GB LLVM here). This is the largest and the least risky
   target because it is memory that nothing reads again after a module is done.
   Two ways: find and fix the leaks module by module (massif on a smaller
   multi-module program, as in `project_compiler_memory_profile`), or give each
   module's codegen a block arena (`std/mem` has one) and release it at the end of
   the module. The leak budget file `compiler/tools/selfhost-leak-budget.txt` is
   the regression guard for the first way.
2. Whatever analysis builds and `check` does not (about 450 MB). The owners are
   not known from these runs. Candidates: generic instance clones, the
   ownership and string-free passes, inference tables. A massif run of
   `salam build --emit-c` on a mid-sized program, compared with `check`, names
   them. Tables that code generation does not read can be freed before the fork.
3. A slimmer `Node` (280 bytes to about 150): moving rarely used fields
   (`dims`, `typarams`, `typaram_bounds`, `aliases`, `captures`) into the
   lazily created `NodeExt` that already exists would cut about 250 MB from every
   command, `check` and the language server included, with no change in phase
   structure. It touches many sites, so it needs the usual sweep and selfhost
   parity run.
4. Smaller items: source text after the last diagnostic, the vectors of pruned
   functions, and `PeakRss()` so that `--time-report` can show peak memory per
   phase without an external sampler.

Not recommended: a "per-phase arena" for the AST. The AST outlives every phase
that reads it, IDs already act as indices into pages, and the only memory that is
dead before the end of the run is the codegen and analysis scratch above.

## Suggested order

1. Implement `PeakRss()` (`getrusage` on POSIX, `GetProcessMemoryInfo` on
   Windows) and record it per phase in `--time-report` so each step below shows
   in a number.
2. Attack native and LLVM codegen growth (item 1) on a program with many modules.
3. Run massif on the analysis step (item 2), free what code generation does
   not read before the worker fork.
4. Slim `Node` (item 3) as a separate change.

Each step is measurable with the sampler above; the target to track is the
`salam build compiler/main.salam --backend=native` peak, 1.37 GB today.
