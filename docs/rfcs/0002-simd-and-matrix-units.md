# RFC 0002: SIMD vector types and CPU matrix units

Status: draft
Author: Seyyed Ali Mohammadiyeh
Date: 2026-12-24
Pull request: the pull request that adds this file

## Summary

Add a small package, `std/simd`, with fixed-size vector types such as `F32x4`
and `F32x16`. The package is ordinary Salam, so it works on every backend. The
LLVM, native and C backends recognise it and emit vector instructions. Add
`cpu.Has("avx2")` and a `@target` marker so one binary can hold several kernels
and pick one at runtime. No new grammar.

For matrix units (Arm SME) the recommendation is to **not** add language
support now. On Apple hardware the platform BLAS (#6721) already reaches the
unit, and a kernel under Salam's control only drew level with it.

## Motivation

`_gg_micro` in `std/ai/tensor/tsr_gemm.salam` is about 200 lines of unrolled
scalars, written that way so LLVM turns it into vector code (#6722). It is hard
to change, a new optimizer version can break it, and it cannot use wider
registers on machines that have them.

### What was measured

A 512 x 1024 x 2304 f32 matrix product (1.2 billion multiply-adds), one thread,
on an Apple A18 Pro with macOS 27.0.1, Salam 0.7.7 and `std/ai` from main.
Seven interleaved runs per row. The machine was busy and moved work between
fast and slow cores, so compare the last column: multiply-adds per cycle on the
performance cores only. Instructions are the lowest run; the other two columns
are medians.

| Kernel                                                 | Instructions, M | CPU ms | Per P-core cycle |
| ------------------------------------------------------ | --------------: | -----: | ---------------: |
| `_gg_micro`, LLVM `-O3`                                |             785 |    101 |              7.2 |
| `_gg_micro`, LLVM `-O3 --fp-contract` (#6723)          |             479 |     60 |             13.1 |
| 4 x 16 kernel in C with explicit `f32x4` and fused add |             425 |     64 |             13.0 |
| `F32x16` kernel in Salam, LLVM `-O3 --fp-contract`     |             537 |     57 |             13.3 |
| `_gg_micro`, native backend                            |             942 |    107 |              6.5 |
| `F32x16` kernel in Salam, native, not lowered (note)   |          17 045 |   2969 |              0.2 |
| SME2 kernel, C intrinsics, called from Salam           |              11 |    5.3 |              193 |
| Accelerate `cblas_sgemm`, called from Salam            |              16 |    5.9 |              202 |

Note: that row used `r + a * b` as the software body. The exact body specified
below does more work, so it is slower still.

Three conclusions:

1. **Explicit vectors are not a speed gain on LLVM for this kernel.** They match
   what the optimizer already does once fused multiply-add is allowed. The gain
   is 18 readable lines instead of 200, and code that does not depend on a
   heuristic.
2. **The native backend has to lower the types before `std/ai` uses them.** It
   is the default, and without lowering the short kernel is at least 28 times
   slower than today's.
3. **The matrix unit is worth about 15 times a vector kernel**, and the platform
   library already delivers that.

## Design

### Types and operations

The first version has `F32x4`, `F32x8`, `F32x16`, `I32x4`, `I32x8`, `I32x16`
and the masks `M32x4`, `M32x8`, `M32x16`. This is a complete 4 x 16 kernel:

```salam
import simd

func micro(pa: f32*, pb: f32*, kn: int, c0: f32*, c1: f32*, c2: f32*, c3: f32*):
    mut r0 := simd.F32x16.Load(c0, 0)
    mut r1 := simd.F32x16.Load(c1, 0)
    mut r2 := simd.F32x16.Load(c2, 0)
    mut r3 := simd.F32x16.Load(c3, 0)
    repeat kn in k:
        b := simd.F32x16.Load(pb, k * 16)
        r0 = r0.AddMul(simd.F32x16.Splat(pa[k * 4]), b)
        r1 = r1.AddMul(simd.F32x16.Splat(pa[k * 4 + 1]), b)
        r2 = r2.AddMul(simd.F32x16.Splat(pa[k * 4 + 2]), b)
        r3 = r3.AddMul(simd.F32x16.Splat(pa[k * 4 + 3]), b)
    end
    r0.Store(c0, 0)
    r1.Store(c1, 0)
    r2.Store(c2, 0)
    r3.Store(c3, 0)
end
```

This form is for CPUs with fused multiply-add. See `FastAddMul` below for the
others.

The same types in Persian:

```salam
// زبان: فارسی
واردسازی برداری

تابع ضرب نقطه‌ای(ایکس: اعشار۳۲*، وای: اعشار۳۲*، ن: صحیح): اعشار۳۲:
    ناپایا س := برداری.چهار‌اعشار۳۲.پخش(0.0 برگردان اعشار۳۲)
    ناپایا ی := 0
    تا ی + 4 کوچکتربرابر ن:
        س = س.بیفزا ضرب(برداری.چهار‌اعشار۳۲.بخوان(ایکس، ی)، برداری.چهار‌اعشار۳۲.بخوان(وای، ی))
        ی += 4
    پایان
    ناپایا ر := س.جمع خانه‌ها()
    تا ی کوچکتر ن:
        ر += ایکس[ی] * وای[ی]
        ی++
    پایان
    برگشت ر
پایان
```

| English                    | Persian         | Meaning                                                              |
| -------------------------- | --------------- | -------------------------------------------------------------------- |
| `F32x4`                    | `چهار‌اعشار۳۲`  | Four f32 lanes. `هشت‌` and `شانزده‌` for 8 and 16, `صحیح۳۲` for i32   |
| `M32x4`                    | `چهار‌نقاب`     | One bool per lane. How it is stored is hidden (bits on AVX-512)      |
| `T.Splat(x)`               | `پخش`           | `x` in every lane                                                    |
| `T.Load(p, i)`             | `بخوان`         | Lanes from `p[i]` on. No alignment needed beyond the element's       |
| `v.Store(p, i)`            | `بنویس`         | Writes the lanes from `p[i]` on                                      |
| `a + b`, `a - b`, `a * b`  | same            | Per lane, each rounded once. Integers wrap                           |
| `a / b`                    | same            | Floats only                                                          |
| `r.AddMul(a, b)`           | `بیفزا ضرب`     | `r + a * b` rounded **once**                                         |
| `a.Min(b)`, `a.Max(b)`     | `کمینه`, `بیشینه` | NaN if either lane is NaN; `-0` is below `+0`                        |
| `a.Lt(b)`, `Le`, `Eq`      | `کمتر`, `کمتربرابر`, `برابری` | A mask. False where a lane is NaN                      |
| `m.Select(a, b)`           | `گزینش`         | Lane of `a` where the mask is true, else lane of `b`                 |
| `m.Any()`, `m.All()`       | `هر`, `همه`     | True if one lane is, or all lanes are. Same names as `std/matrix`    |
| `v.ReduceAdd()`            | `جمع خانه‌ها`    | Adds the upper half to the lower half until one lane is left         |
| `simd.Lowered()`           | `سخت‌افزاری`     | True when this backend emits vector instructions for the package     |
| `simd.FastAddMul()`        | `بیفزا ضرب سریع` | True when `AddMul` is one instruction in the function being compiled |

`Load` takes an index because Salam has no address of an element (`&p[i]`).
Persian type names are joined with a half space because the parser does not
accept a struct name with a space in it.

**Results are the same everywhere.** Tier 1 backends must agree
([BACKENDS.md](../design/BACKENDS.md)), so no operation is "fused or not,
whichever is faster". `AddMul` is always fused. `r + a * b` never is, unless the
user passes `--fp-contract` or `--fast-math`. The order of `ReduceAdd` is fixed,
for four lanes `(v0 + v2) + (v1 + v3)`.

The software body of `AddMul` cannot be `r + a * b`, and doing it in f64 and
narrowing is also wrong in rare cases because it rounds twice. It multiplies in
f64 (exact), adds with round-to-odd, then narrows. That model agreed with
`fmaf` on 300 000 random inputs, where `r + a * b` differed on 22 537, and on a
constructed case where the f64 shortcut fails.

That body is slow, and it is also what a lowering has to fall back to on a CPU
without the instruction, which includes plain x86-64 and Wasm. So a kernel must
branch on `simd.FastAddMul()`, a compile-time constant, and use `r + a * b` in
the other branch. That is what `_gg_micro` computes there today.

**Vectors are values, not memory.** They can be locals, parameters and results
of Salam functions. The first version rejects them in `extern` signatures,
struct fields, arrays and generic containers. That avoids fixing alignment and a
C ABI now. A wider vector is several registers on a narrower CPU: `F32x16` is
four NEON registers, two AVX2 registers or one AVX-512 register.

Shuffles, 8 and 16 bit lanes and dot products are left out until a kernel needs
them.

### One binary, several kernels

```salam
@target "avx2" "fma"
func micro_avx2(p: f32*, n: int): f32:
    ...
end

func pick(): int:
    if cpu.Has("avx2") and cpu.Has("fma"): ret 2 end
    ret 1
end
```

In Persian the marker is `@هدف` and the function is `پردازنده.دارد("avx2")`.

- `cpu.Has(name)` takes a literal. An unknown name is a compile error. It is
  false on another architecture and on backends that do not lower. It must also
  check that the operating system saves the registers: `xgetbv` on x86,
  `AT_HWCAP` and `AT_HWCAP2` on Linux Arm, `hw.optional.arm.*` on Apple.
- `@target` changes code generation for that function only. A marker for another
  architecture turns the body into a call to the panic handler, so shared code
  still compiles.
- **The features must not spread to callers.** The existing AES support does
  spread them: `hw_calls_marked` in `llvm_hw.salam` marks every function that
  calls a marked one. With AVX that would put AVX code into the function that
  performs the check, and it would crash on an old CPU.
- A `@target` function is never inlined into a function with fewer features. The
  compiler rejects `inline` on it. The reverse (a plain `inline` helper inside a
  `@target` function) is allowed.
- A vector wider than 128 bits cannot cross a call between functions with
  different features, in either direction, because the two sides would pass it in
  different registers. Pass pointers, or make the helper `inline`.
- The caller is responsible for the check. The compiler cannot see it when the
  choice is made once and stored, as in `pick`.

### Matrix units

Arm SME adds a second execution mode and a large register, and both leak into
the ABI:

- **Streaming mode.** `smstart sm` and `smstop sm` zero all vector registers,
  and most NEON instructions are illegal in between. A compiler has to emit them
  before register allocation, spill around them, forbid inlining across them and
  disable tail calls. LLVM also turns off auto-vectorization in such functions
  ([LLVM SME](https://llvm.org/docs/AArch64SME.html)).
- **ZA.** The matrix register is shared by the whole thread and saved lazily: a
  function with its own ZA state (`__arm_new("za")`) must first check
  `TPIDR2_EL0` and save the previous owner's data
  ([AAPCS64](https://github.com/ARM-software/abi-aa/blob/main/aapcs64/aapcs64.rst)).
- **Locally streaming functions.** `__arm_locally_streaming` keeps the mode an
  implementation detail: callers see a normal function
  ([ACLE](https://github.com/ARM-software/acle/blob/main/main/acle.md)). This is
  the only form Salam should ever expose.
- **Signals.** Linux enters a handler with streaming mode and ZA off, and
  restores both ([kernel](https://docs.kernel.org/arch/arm64/sme.html)). macOS
  27.0.1 does not; see below.
- **Threads.** On Linux a new thread starts with ZA off. Measurements on Apple
  M4 indicate one matrix unit per core cluster: four threads were no faster than
  one (["Hello SME!"](https://arxiv.org/abs/2409.18779)). A matrix kernel should
  not be split over all cores the way the vector kernel is.

The proof of concept showed how easily this goes wrong. A one-line `min` helper
that was not marked as streaming was not inlined, so clang wrapped every call to
it in `smstop`, a ZA save and `smstart`. Also, every kernel that uses ZA needs a
runtime routine (`__arm_tpidr2_save`) that the macOS system library does not
have. Without it Salam linked the program with no error, and the program failed
to start. LLVM has the routine in a 1.2 KB object that would have to ship too.

#### Signals on macOS break matrix code, Accelerate included

On macOS the handler starts with streaming mode still on (seen in the test).
Returning from it clears everything above the low 128 bits of each vector
register, according to the published
[XNU source](https://github.com/apple-oss-distributions/xnu/blob/main/osfmk/arm64/status.c).
No Apple documentation of this was found.
The test ran 3000 products on two threads with a 1 ms profiling timer, three
times per row:

| Kernel        | No signals | Handler without vector code           | Handler with one NEON instruction |
| ------------- | ---------- | ------------------------------------- | --------------------------------- |
| SME kernel    | all right  | 240 to 349 products **silently wrong** | illegal instruction, program dies |
| Accelerate    | all right  | 131 to 157 products **silently wrong** | illegal instruction, program dies |
| NEON kernel   | all right  | all right                             | all right                         |

A program that never handles a signal is safe, and so is one whose handler never
returns, except that the handler itself may crash. **#6721 should block
signals on the calling thread around each BLAS call** (`pthread_sigmask`). With
that change the same test had no wrong product and no crash in 12 runs of 3000.
It covers signals that arrive during a product; Accelerate's own worker threads
were not tested, since the runs limited it to one thread.

What each backend would need, and what each option costs:

| Option                                          | Work in Salam                                                                                          | Verdict                                                      |
| ----------------------------------------------- | ------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------ |
| Platform BLAS (#6721)                           | An `extern` call                                                                                       | **Do this.** Level with our own kernel, nothing to maintain  |
| Prebuilt kernel object, picked with `cpu.Has`   | Build and ship one small object per platform, plus LLVM's 1.2 KB SME ABI object on macOS               | The fallback plan, for SME machines without a good BLAS      |
| One compiler built-in, `simd.MatMulF32`          | LLVM: emit the kernel as IR with `aarch64_pstate_sm_body` and `aarch64_new_za`. Native: encode by hand. Needs the ABI object too | Same speed as the object with more compiler code             |
| General SME intrinsics                          | Scalable types, ZA state and modes in the type checker, native register allocator and C output         | Not justified                                                |

With a prebuilt object the native, LLVM and C backends need nothing: it is a
normal C call. The interpreters, JavaScript and Wasm never select it.

The kernel in the experiment is about 100 lines of C and enters streaming mode
once per call. It is level with Accelerate within the noise of this machine: less
CPU time (5.3 against 5.9 ms), 95% of the rate per performance core cycle, and
the same rate on 128 x 512 x 512. It matched a naive loop on ten shapes. That
shows Salam could own such a kernel, but drawing level with a library that ships
with the system does not pay for maintaining one.

**Reopen this when** `std/ai` has users on SME hardware that has no fast system
BLAS, such as Linux on Arm. Nothing here was measured on such a machine.

## Effect on existing code

`simd` is a new package and `@target` is a new marker. One case stops compiling:
a program with its own package named `simd` that also imports `std/simd`, directly
or through a package such as `ai.tensor`, gets E008 (two files claim one package
name). It has to rename its package. `salam check --fix` does not do that. No
warning period is planned, as for any new std package.

`std` may use `import simd` at once, because it is ordinary Salam that the 0.7.7
seed builds. It may use `@target` only after a release that knows the marker:
0.7.7 ignores unknown markers, newer compilers reject them.

## Backends

| Backend    | Vector types                                                                                                                       | `@target`, `cpu.Has`                      |
| ---------- | ---------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------- |
| LLVM       | `<N x float>` values and `llvm.fma`, `llvm.minimum`, `llvm.maximum`; recognised by package, like `cpu.HwAesEnc`                     | `"target-features"` on the function       |
| native     | Reads the text llvmgen writes, and its reader rejects vector types today. Needs them there, wide types split into registers, and `fmla` | Per-function CPU level instead of `--cpu` |
| C          | `vector_size` types and `__builtin_fmaf` with gcc and clang, in a guarded block. tcc runs the software body                        | `__attribute__((target(...)))`            |
| VM, tree   | Software body                                                                                                                      | Marker ignored, `Has` is false            |
| JavaScript | Software body. f32 results are already rounded with `Math.fround`                                                                  | Marker ignored, `Has` is false            |
| Wasm       | Through LLVM, which splits vectors into scalars unless `simd128` is on                                                             | Marker ignored, `Has` is false            |
| 32-bit Arm, RISC-V | Software body                                                                                                              | `Has` is false                            |

The software body is much slower than a plain loop, so a library asks
`simd.Lowered()` and keeps its scalar loop for the other case.

## Plan

Each stage is one pull request.

| Stage | Work                                                                       | Gain                                                                                             |
| ----- | -------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| 0     | #6721 and #6723, already in progress                                       | Measured: 17 times less CPU time with Accelerate, 1.7 times with fused multiply-add              |
| 1     | `std/simd` with software bodies and tests on every backend                 | None in speed. Fixes the semantics                                                               |
| 2     | LLVM lowering                                                              | Measured on the stand-in: equal to today's best vector kernel, without `--fp-contract`           |
| 3     | Native lowering for 128-bit registers, `fmla` on Arm                       | Expected up to 2 times on the default backend (6.5 to about 13 per cycle). Not measured          |
| 4     | C lowering                                                                 | Keeps tier 1 together                                                                            |
| 5     | Rewrite `_gg_micro` with `F32x16` and a `FastAddMul` branch; scalar loop for other backends | About 150 lines removed. Must not be slower on LLVM and native, on Arm and x86                                   |
| 6     | `cpu.Has` and `@target` on LLVM and C, then an AVX2 kernel                 | Not measured: no x86 machine was used. AVX2 with fused add doubles the lanes and halves the instructions |
| 7     | `@target` on native, AVX-512, 8-bit dot products for quantized models      | Decide after stage 6 has numbers                                                                 |

Stage 6 needs real x86 hardware. If it shows no gain there, the plan ends with
stage 5. Matrix units are not in the plan.

## Alternatives

- **Do nothing.** With #6721 and #6723 the measured model is fast on Apple
  without this RFC. What remains is the default backend, x86, and a kernel
  nobody wants to edit. This is a reasonable choice if no x86 work is planned.
- **New syntax or built-in types (`f32x4`).** Nicer names, but it touches the
  lexer, parser, checker, formatter, translator and LSP, and std could not use it
  until the next seed. The package can become a built-in later.
- **A generic `Vec<f32, 16>`.** Salam has no value type parameters.
- **Relaxed fused multiply-add.** Faster on old x86, but results would differ
  between tier 1 backends.
- **Better auto-vectorization only.** Helps all code (#6724) and should
  continue, but a kernel still depends on the optimizer recognising it.
- **Inline assembly.** The native and C backends would each need their own form,
  and it cannot fall back.

## Open questions

1. Is a package with fixed type names acceptable, or should the types be built
   in from the start?
2. Is always-fused `AddMul` right, given that it is slow on x86-64 without FMA?
3. Can the compiler help find a `@target` call that no `cpu.Has` protects?
4. Are the Persian names good, in particular `بیفزا ضرب` and `چهار‌نقاب`?
5. The software bodies need tests on every backend. Is a table of input bits and
   expected bits, shared by all of them, enough?
6. Who can run the x86 measurements for stage 6?
