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

## Blood's own suite

`benchmark/bvr` is a Salam port of BVR-41, the 41 workloads in `bench/bvr` of the Blood repository.
It uses Blood's input sizes, checks every checksum against Blood's `sums.tsv`, and prints the same
`ROW <name> <checksum> <median ns>` start of a line as Blood does:

```sh
export BVR_SUMS=/path/to/blood/bench/bvr/sums.tsv
export BVR_ZSTD_FRAME=/path/to/blood/bench/bvr/fixtures/zstd_frame.bin
./salam build benchmark/bvr/main.salam --release --output=bvr
./bvr                      # every row, each in its own process
./bvr --only vec_push      # one row
```

A row that Blood writes with its standard library uses `std` here. Where `std` has no such function
(popcount, UTF-8 check), or where it would measure the text again on every call (search from an
offset), the port has a short local function instead. In `str_to_u64` Blood's parser returns an error
that the row catches, while the port calls `conv.ParseUintOr`, which takes a fallback value. With
`try conv.ParseUint(text) catch 0` the row takes 1.96 times as long as Blood, with the fallback 1.60
times (22 paired runs, generic x86-64).

Two rows have a second variant. It is not in the full run and does not replace the row:

| Variant | Time against Blood | The row itself | Runs |
| --- | --- | --- | --- |
| `./bvr --only u64_to_str:one_buffer` | 0.90 | 1.50 | 24 |
| `./bvr --only str_to_u64:known_length` | 1.20 | 1.59 | 32 |

- `one_buffer` writes every number into the same buffer with `FormatUintInto`. Blood's source makes a
  new text for each number, so it is not the same program, although Blood keeps such a short text
  inside the value and allocates nothing for it.
- `known_length` passes the length of each text to `conv.ParseUintBytes`. The lengths are measured
  before the clock starts. A Blood text carries its length, a Salam `str` does not.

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
