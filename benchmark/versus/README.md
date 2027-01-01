# Salam and Blood, side by side

`versus.salam` builds the same programs with Salam and with
[Blood](https://github.com/anomalyco/blood), checks that both print the same output, and compares
runtime, peak memory and binary size.

## Run it

On Linux x86-64 with glibc, with `clang` installed and a `blood` release unpacked:

```sh
git clone https://github.com/anomalyco/blood-benchmarks /path/to/blood-benchmarks
export BLOOD_BIN=/path/to/blood
export BLOOD_BENCHES=/path/to/blood-benchmarks/benches/clbg-kernels
./salam build benchmark/versus/versus.salam --release --output=versus
./versus                      # every program
./versus 01_fib_recursive     # only the named ones
```

Or in Docker, where the Blood version and the benchmark commit are pinned:

```sh
docker build -f benchmark/docker/Dockerfile --target bench-blood -t salam-blood .
docker run --rm salam-blood
```

| Variable | Meaning | Default |
|---|---|---|
| `BLOOD_BIN` | the Blood compiler | required |
| `BLOOD_BENCHES` | Blood's own kernels; without it the `clbg` set is skipped | |
| `SALAM_BIN`, `SALAM_STD` | the Salam compiler and its `std` | `salam` and `std` in the repository |
| `BENCH_CPU` | the core the programs are pinned to | `0` |
| `BENCH_RUNS` | timed runs of each binary | `21` |
| `BENCH_V3` | set it to compare `x86-64-v3` builds instead of plain x86-64 | |
| `BENCH_WORK` | where binaries are built | `/tmp/salam_versus_work` |

## Rules

- Salam is a plain `salam build --release`. Blood is the faster of `--lto off` and `--lto thin` for
  each program, so it is never judged by its slower build.
- Both target the same processor level.
- All binaries run on one core in turns, and the order is reversed every round, so a busy moment
  affects both sides. One warm-up round is not counted.
- Times are the minimum and the median. A difference of 3% or less is a tie.
- Peak memory is the largest resident set. Binary size is the stripped file. Salam links its own C
  library into the program, while Blood's binary loads the system one.

## What the numbers do not say

Blood keeps its overflow and bounds checks in release builds and Salam does not. A program full of
integer arithmetic or indexing therefore does a little more work in Blood.
Where the C program it was ported from wraps on overflow, the Blood port uses `@overflow(wrap)`.

Use a quiet machine. On a busy one, rows that depend on cache misses can move by more than 10%.
