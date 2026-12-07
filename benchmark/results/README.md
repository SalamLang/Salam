# Salam Benchmark Suite Results

46 CPU- and IO-bound programs implemented identically in C, C++, Rust, Go,
Python, PHP, and Salam. Salam is measured four ways: the LLVM backend at
`-O3`, the native x86-64 backend (`--backend=native`), the C backend compiled
by `gcc -O3`, and the default `tcc` toolchain (no optimizer) as the
out-of-the-box reference. C and C++ run at `-O3` too.

- Date: 2026-12-07T05:18:09Z (took 29 min)
- Commit: `24becf6d`

## Methodology

Times below are the **minimum wall-clock over 10 timed runs** (plus one
untimed warm-up run per variant). The minimum is the most robust
single-number estimator on a shared machine: it rejects scheduler and
background-load noise, which inflates averages on short-lived processes.
Each program prints a deterministic result that is identical across every
language; all variants are verified against the C output before timing.

For the full per-run distribution (min/avg/max/median/stdev, raw epoch-ns
samples), see [`results.json`](results.json) and [`results.csv`](results.csv).

## Environment

- **CPU**: Intel(R) Xeon(R) 6975P-C
- **gcc**: gcc (Alpine 15.2.0) 15.2.0
- **g++**: g++ (Alpine 15.2.0) 15.2.0
- **rustc**: rustc 1.96.1 (31fca3adb 2026-06-26) (Alpine Linux Rust 1.96.1-r0)
- **go**: go version go1.26.11 linux/amd64
- **tcc**: tcc version 0.9.28rc (x86_64 Linux)
- **clang**: Alpine clang version 22.1.3
- **python**: Python 3.14.10
- **numpy**: 2.4.6
- **php**: PHP 8.5.13 (cli) (built: Nov 20 2026 02:07:43) (NTS)
- **salam**: 0.7.5

## Overall ranking (fastest to slowest)

One number per language: the **geometric mean of minimum times across the
programs it completed** (geometric mean is used because it is not skewed by the few
slow/high-variance programs the way an arithmetic mean would be). `Programs`
is how many of the 46 went into that mean: a language that fails to build
one is averaged over the rest, so two rows with different counts are not
measuring the same workload, and a row with 0 has no result at all. Lower is
faster; `vs C` and `vs Salam` express the same geomean as a multiple of C's
and of the fastest Salam backend's (Salam-n). Salam's four variants are
suffixed **-g** (C backend, `gcc -O3`), **-l** (LLVM backend, `-O3`), **-n**
(native x86-64 backend, `--release`), and **-t** (C backend, `tcc`, no
optimizer, the out-of-the-box default).

| Rank | Language | Geomean | vs C | vs Salam | Programs | Fastest / tied-fastest on |
|---|---|---|---|---|---|---|
| 1 | **Salam-n** | 10.52 ms | 0.86x | 1.00x | 42 / 46 | 28 / 46 |
| 2 | **Salam-t** | 10.58 ms | 0.87x | 1.01x | 42 / 46 | 27 / 46 |
| 3 | **Salam-l** | 11.14 ms | 0.91x | 1.06x | 42 / 46 | 21 / 46 |
| 4 | **Salam-g** | 12.03 ms | 0.98x | 1.14x | 42 / 46 | 14 / 46 |
| 5 | C | 12.22 ms | 1.00x | 1.16x | 42 / 46 | 18 / 46 |
| 6 | Rust | 12.25 ms | 1.00x | 1.16x | 42 / 46 | 17 / 46 |
| 7 | C++ | 13.47 ms | 1.10x | 1.28x | 42 / 46 | 6 / 46 |
| 8 | Go | 16.27 ms | 1.33x | 1.55x | 42 / 46 | 2 / 46 |
| 9 | PHP | 123.93 ms | 10.14x | 11.78x | 42 / 46 | 0 / 46 |
| 10 | Python | 571.72 ms | 46.79x | 54.35x | 42 / 46 | 0 / 46 |

```
Salam-n      █████████████████████████████                   10.52 ms  0.86x C
Salam-t      █████████████████████████████                   10.58 ms  0.87x C
Salam-l      ███████████████████████████████                 11.14 ms  0.91x C
Salam-g      █████████████████████████████████               12.03 ms  0.98x C
C            ██████████████████████████████████              12.22 ms  1.00x C  <- baseline
Rust         ██████████████████████████████████              12.25 ms  1.00x C
C++          █████████████████████████████████████           13.47 ms  1.10x C
Go           █████████████████████████████████████████████   16.27 ms  1.33x C
PHP          (off scale)                                    123.93 ms  10.14x C
Python       (off scale)                                    571.72 ms  46.79x C
```

Takeaways:

- **Fastest Salam backend:** Salam-n, geomean 10.52 ms
  (0.86x C's geomean, 0.86x Rust's).
- **Salam-n is fastest or tied-fastest on the most programs** (
  28/46); see the per-program table below.
- **`salam build` with no flags** (Salam-t, tcc, no optimizer) is 1.01x slower than the
  fastest Salam backend, so it is the out-of-the-box baseline, not the number
  to compare against other optimized languages -- pass `-O3` / use the LLVM
  backend for like-for-like comparisons.
- **Python and PHP are 10-47x slower** than the compiled languages on
  this suite and are included for scale only.
- "Fastest / tied-fastest on" counts ties on every side (e.g. a 4-way tie
  adds 1 to all 4 languages), so the column does not sum to 46.

## Failures

40 program/language pairs produced no timing. They are left out of that
language's geomean, which is why the `Programs` column in the ranking is
worth reading before comparing two rows. Full compiler output for each one
is in `results.json`.

| Program | Language | Status |
|---|---|---|
| 43_vector_collections | C | build failed |
| 43_vector_collections | C++ | build failed |
| 43_vector_collections | Rust | build failed |
| 43_vector_collections | Go | build failed |
| 43_vector_collections | Salam-l | output mismatch |
| 43_vector_collections | Salam-n | output mismatch |
| 43_vector_collections | Salam-g | output mismatch |
| 43_vector_collections | Salam-t | output mismatch |
| 43_vector_collections | PHP | output mismatch |
| 43_vector_collections | Python | output mismatch |
| 44_hashmap_collections | C | build failed |
| 44_hashmap_collections | C++ | build failed |
| 44_hashmap_collections | Rust | build failed |
| 44_hashmap_collections | Go | build failed |
| 44_hashmap_collections | Salam-l | output mismatch |
| 44_hashmap_collections | Salam-n | output mismatch |
| 44_hashmap_collections | Salam-g | output mismatch |
| 44_hashmap_collections | Salam-t | output mismatch |
| 44_hashmap_collections | PHP | output mismatch |
| 44_hashmap_collections | Python | output mismatch |
| 45_hashmap_string_keys | C | build failed |
| 45_hashmap_string_keys | C++ | build failed |
| 45_hashmap_string_keys | Rust | build failed |
| 45_hashmap_string_keys | Go | build failed |
| 45_hashmap_string_keys | Salam-l | output mismatch |
| 45_hashmap_string_keys | Salam-n | output mismatch |
| 45_hashmap_string_keys | Salam-g | output mismatch |
| 45_hashmap_string_keys | Salam-t | output mismatch |
| 45_hashmap_string_keys | PHP | output mismatch |
| 45_hashmap_string_keys | Python | output mismatch |

...and 10 more, in `results.json`.

## Per-program results (minimum ms)

| Program | C | C++ | Rust | Go | Salam-l | Salam-n | Salam-g | Salam-t | PHP | Python | Fastest |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 01_fib_recursive | 2 | 3 | 3 | 5 | 3 | 2 | 2 | 2 | 40 | 70 | **C / Salam (2)** |
| 02_fib_iterative | 17 | 18 | 18 | 18 | 18 | 18 | 17 | 18 | 51 | 494 | **C / Salam-g (17)** |
| 03_primes_count | 5 | 6 | 4 | 6 | 4 | 3 | 5 | 3 | 15 | 122 | **Salam (3)** |
| 04_collatz | 5 | 6 | 4 | 7 | 4 | 4 | 5 | 4 | 49 | 269 | **Rust / Salam (4)** |
| 05_sum_mod | 11 | 11 | 11 | 11 | 11 | 9 | 11 | 9 | 26 | 300 | **Salam (9)** |
| 06_gcd_sum | 20 | 20 | 15 | 20 | 17 | 17 | 20 | 17 | 40 | 113 | Rust (15) |
| 07_pow_mod | 2 | 3 | 2 | 3 | 2 | 2 | 2 | 2 | 15 | 49 | **C / Rust / Salam (2)** |
| 08_digit_sum | 3 | 4 | 3 | 4 | 3 | 3 | 3 | 3 | 44 | 270 | **C / Rust / Salam (3)** |
| 09_perfect_numbers | 11 | 12 | 7 | 12 | 8 | 7 | 11 | 7 | 28 | 304 | **Rust / Salam (7)** |
| 10_pi_leibniz | 4 | 5 | 4 | 5 | 4 | 4 | 4 | 4 | 39 | 381 | **C / Rust / Salam (4)** |
| 11_loop_count | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 11 | 85 | **C / C++ / Rust / Go / Salam (5)** |
| 12_hello_print | 13 | 15 | 2 | 5 | 2 | 2 | 3 | 2 | 162 | 64 | **Rust / Salam (2)** |
| 13_array_rw | 21 | 22 | 22 | 22 | 22 | 22 | 19 | 22 | 63 | 702 | **Salam-g (19)** |
| 14_lcg_random | 17 | 17 | 18 | 21 | 18 | 13 | 17 | 13 | 69 | 1069 | **Salam (13)** |
| 15_matrix_mult | 4 | 5 | 4 | 9 | 4 | 4 | 4 | 5 | 154 | 839 | **C / Rust / Salam (4)** |
| 16_quicksort | 25 | 25 | 24 | 24 | 24 | 23 | 26 | 23 | 138 | 416 | **Salam (23)** |
| 17_n_queens | 39 | 39 | 41 | 42 | 42 | 45 | 45 | 45 | 392 | 520 | C / C++ (39) |
| 18_sieve_eratosthenes | 8 | 9 | 8 | 9 | 8 | 8 | 8 | 8 | 127 | 715 | **C / Rust / Salam (8)** |
| 19_mandelbrot | 9 | 9 | 9 | 9 | 9 | 9 | 9 | 9 | 96 | 892 | **C / C++ / Rust / Go / Salam (9)** |
| 20_monte_carlo_pi | 27 | 27 | 15 | 32 | 15 | 13 | 27 | 13 | 276 | 2755 | **Salam (13)** |
| 21_coin_change_dp | 2 | 3 | 2 | 3 | 2 | 2 | 2 | 2 | 13 | 83 | **C / Rust / Salam (2)** |
| 22_knapsack_01 | 3 | 4 | 4 | 5 | 5 | 4 | 5 | 4 | 86 | 991 | C (3) |
| 23_caesar_cipher | 11 | 12 | 11 | 14 | 11 | 8 | 11 | 8 | 75 | 900 | **Salam (8)** |
| 24_merge_sort | 28 | 28 | 29 | 33 | 28 | 29 | 32 | 29 | 232 | 618 | **C / C++ / Salam-l (28)** |
| 25_palindrome_count | 11 | 11 | 10 | 13 | 10 | 12 | 11 | 12 | 196 | 1309 | **Rust / Salam-l (10)** |
| 26_ackermann | 1 | 2 | 1 | 2 | 1 | 1 | 1 | 1 | 8 | 17 | **C / Rust / Salam (1)** |
| 27_edit_distance | 6 | 7 | 6 | 12 | 5 | 4 | 5 | 4 | 184 | 1900 | **Salam (4)** |
| 28_prime_factorization | 1324 | 1321 | 817 | 1311 | 820 | 800 | 1321 | 800 | 3437 | 41761 | **Salam (800)** |
| 29_dot_product | 33 | 33 | 34 | 33 | 33 | 24 | 33 | 24 | 186 | 2101 | **Salam (24)** |
| 30_heap_sort | 32 | 32 | 36 | 39 | 34 | 33 | 33 | 33 | 396 | 835 | C / C++ (32) |
| 31_binary_search_stress | 1038 | 1038 | 727 | 1034 | 1058 | 1061 | 1035 | 1063 | 3390 | 18306 | Rust (727) |
| 32_longest_increasing_subsequence | 9 | 10 | 22 | 10 | 8 | 8 | 10 | 8 | 211 | 1850 | **Salam (8)** |
| 33_subset_sum_reachability | 9 | 10 | 19 | 15 | 18 | 16 | 16 | 15 | 261 | 1838 | C (9) |
| 34_counting_sort | 31 | 32 | 24 | 35 | 24 | 24 | 31 | 24 | 188 | 1886 | **Rust / Salam (24)** |
| 35_run_length_stats | 7 | 8 | 6 | 8 | 5 | 6 | 7 | 6 | 88 | 644 | **Salam-l (5)** |
| 36_array_rotation_reversal | 24 | 28 | 26 | 26 | 24 | 24 | 24 | 25 | 182 | 717 | **C / Salam (24)** |
| 37_sqrt_decomposition | 12 | 12 | 11 | 18 | 11 | 11 | 13 | 11 | 244 | 871 | **Rust / Salam (11)** |
| 38_game_of_life | 8 | 9 | 27 | 38 | 6 | 6 | 7 | 6 | 864 | 6665 | **Salam (6)** |
| 39_trapezoidal_integration | 12 | 12 | 12 | 12 | 12 | 12 | 12 | 11 | 294 | 1950 | **Salam-t (11)** |
| 40_matrix_stdlib_matmul | 34 | 32 | 54 | 85 | 10 | 11 | 11 | 11 | 1337 | 95 | **Salam-l (10)** |
| 41_matrix_stdlib_smallops | 4 | 4 | 5 | 19 | 37 | 38 | 53 | 38 | 408 | 1074 | C / C++ (4) |
| 42_tensor_stdlib_matmul | 33 | 32 | 53 | 85 | 5 | 5 | 5 | 5 | 1377 | 95 | **Salam (5)** |
| 43_vector_collections | - | - | - | - | - | - | - | - | - | - |  (-1) |
| 44_hashmap_collections | - | - | - | - | - | - | - | - | - | - |  (-1) |
| 45_hashmap_string_keys | - | - | - | - | - | - | - | - | - | - |  (-1) |
| 46_hashmap_string_keys_prealloc | - | - | - | - | - | - | - | - | - | - |  (-1) |

Bold marks rows where a Salam backend is the fastest or tied for fastest.

### Top 10 fastest programs in Salam-l

Where the LLVM backend (`-O3`) does best **relative to the fastest non-Salam
entry on the same program**: sorted by `vs best other` (Salam-l's minimum
divided by that language's), lowest ratio first. Under 1.00x means Salam-l
wins the row outright. Absolute ms are shown but are not the sort key, since
they mostly track how big each program's workload is.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 42_tensor_stdlib_matmul | 5 | C++ (32) | 0.16x |
| 2 | 40_matrix_stdlib_matmul | 10 | C++ (32) | 0.31x |
| 3 | 38_game_of_life | 6 | C (8) | 0.75x |
| 4 | 27_edit_distance | 5 | C (6) | 0.83x |
| 5 | 35_run_length_stats | 5 | Rust (6) | 0.83x |
| 6 | 32_longest_increasing_subsequence | 8 | C (9) | 0.89x |
| 7 | 26_ackermann | 1 | C (1) | 1.00x |
| 8 | 12_hello_print | 2 | Rust (2) | 1.00x |
| 9 | 21_coin_change_dp | 2 | C (2) | 1.00x |
| 10 | 07_pow_mod | 2 | C (2) | 1.00x |

### Top 20 slowest programs in Salam-l

The same ranking inverted: the programs where Salam-l gives up the most
against the best other language, worst ratio first. These are the ones worth
profiling. Ranked over the 42 programs that have both a Salam-l and a
non-Salam timing.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 41_matrix_stdlib_smallops | 37 | C (4) | 9.25x |
| 2 | 33_subset_sum_reachability | 18 | C (9) | 2.00x |
| 3 | 22_knapsack_01 | 5 | C (3) | 1.67x |
| 4 | 01_fib_recursive | 3 | C (2) | 1.50x |
| 5 | 31_binary_search_stress | 1058 | Rust (727) | 1.46x |
| 6 | 09_perfect_numbers | 8 | Rust (7) | 1.14x |
| 7 | 06_gcd_sum | 17 | Rust (15) | 1.13x |
| 8 | 17_n_queens | 42 | C (39) | 1.08x |
| 9 | 30_heap_sort | 34 | C (32) | 1.06x |
| 10 | 02_fib_iterative | 18 | C (17) | 1.06x |
| 11 | 14_lcg_random | 18 | C (17) | 1.06x |
| 12 | 13_array_rw | 22 | C (21) | 1.05x |
| 13 | 28_prime_factorization | 820 | Rust (817) | 1.00x |
| 14 | 29_dot_product | 33 | C (33) | 1.00x |
| 15 | 24_merge_sort | 28 | C (28) | 1.00x |
| 16 | 16_quicksort | 24 | Rust (24) | 1.00x |
| 17 | 36_array_rotation_reversal | 24 | C (24) | 1.00x |
| 18 | 34_counting_sort | 24 | Rust (24) | 1.00x |
| 19 | 20_monte_carlo_pi | 15 | Rust (15) | 1.00x |
| 20 | 39_trapezoidal_integration | 12 | C (12) | 1.00x |

## Summary

Taking the **best Salam backend per program** against the best of the other
compiled languages (C / C++ / Rust / Go):

- **Fastest outright (16):** 03_primes_count, 05_sum_mod, 13_array_rw, 14_lcg_random, 16_quicksort, 20_monte_carlo_pi, 23_caesar_cipher, 27_edit_distance, 28_prime_factorization, 29_dot_product, 32_longest_increasing_subsequence, 35_run_length_stats, 38_game_of_life, 39_trapezoidal_integration, 40_matrix_stdlib_matmul, 42_tensor_stdlib_matmul.
- **Tied for fastest (19):** 01_fib_recursive, 02_fib_iterative, 04_collatz, 07_pow_mod, 08_digit_sum, 09_perfect_numbers, 10_pi_leibniz, 11_loop_count, 12_hello_print, 15_matrix_mult, 18_sieve_eratosthenes, 19_mandelbrot, 21_coin_change_dp, 24_merge_sort, 25_palindrome_count, 26_ackermann, 34_counting_sort, 36_array_rotation_reversal, 37_sqrt_decomposition.
- **Trailing the fastest (7):** 06_gcd_sum (+2 vs Rust); 17_n_queens (+3 vs C/C++); 22_knapsack_01 (+1 vs C); 30_heap_sort (+1 vs C/C++); 31_binary_search_stress (+308 vs Rust); 33_subset_sum_reachability (+6 vs C); 41_matrix_stdlib_smallops (+33 vs C/C++).

Salam matches or beats the fastest other compiled language on 35 of 46 programs.

Notes:

- `12_hello_print` prints a constant line one million times, so it measures
  how each runtime buffers stdout more than how good its generated code is.
- The `*_stdlib_*` programs use each language's own library where it has one
  (Salam's `matrix`/`tensor`, NumPy in Python); C, C++, Rust, Go and PHP use
  plain loops. Those rows compare libraries, not compilers.
- Python and PHP are included for scale only; they are consistently much
  slower and are never the fastest on this suite.
- Measurements were taken on a single machine under normal background load;
  small gaps between the compiled languages can be within run-to-run noise.
