# Salam Benchmark Suite Results

46 CPU- and IO-bound programs implemented identically in C, C++, Rust, Go,
Python, PHP, and Salam. Salam is measured four ways: the LLVM backend at
`-O3`, the native x86-64 backend (`--backend=native`), the C backend compiled
by `gcc -O3`, and the default `tcc` toolchain (no optimizer) as the
out-of-the-box reference. C and C++ run at `-O3` too.

- Date: 2026-12-14T08:39:52Z (took 31 min)
- Commit: `440f2a80`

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

- **CPU**: Intel(R) Xeon(R) 6973P-C
- **gcc**: gcc (Alpine 15.2.0) 15.2.0
- **g++**: g++ (Alpine 15.2.0) 15.2.0
- **rustc**: rustc 1.96.1 (31fca3adb 2026-06-26) (Alpine Linux Rust 1.96.1-r0)
- **go**: go version go1.26.12 linux/amd64
- **tcc**: tcc version 0.9.28rc (x86_64 Linux)
- **clang**: Alpine clang version 22.1.3
- **python**: Python 3.14.11
- **numpy**: 2.4.6
- **php**: PHP 8.5.13 (cli) (built: Nov 20 2026 02:07:43) (NTS)
- **salam**: 0.7.6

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
| 1 | **Salam-n** | 10.42 ms | 0.83x | 1.00x | 42 / 46 | 29 / 46 |
| 2 | **Salam-t** | 10.44 ms | 0.83x | 1.00x | 42 / 46 | 24 / 46 |
| 3 | **Salam-l** | 11.36 ms | 0.91x | 1.09x | 42 / 46 | 18 / 46 |
| 4 | **Salam-g** | 12.27 ms | 0.98x | 1.18x | 42 / 46 | 13 / 46 |
| 5 | C | 12.52 ms | 1.00x | 1.20x | 42 / 46 | 16 / 46 |
| 6 | Rust | 12.54 ms | 1.00x | 1.20x | 42 / 46 | 16 / 46 |
| 7 | C++ | 13.76 ms | 1.10x | 1.32x | 42 / 46 | 3 / 46 |
| 8 | Go | 16.84 ms | 1.34x | 1.62x | 42 / 46 | 2 / 46 |
| 9 | PHP | 123.80 ms | 9.89x | 11.88x | 42 / 46 | 0 / 46 |
| 10 | Python | 571.30 ms | 45.63x | 54.82x | 42 / 46 | 0 / 46 |

```
Salam-n      ████████████████████████████                    10.42 ms  0.83x C
Salam-t      ████████████████████████████                    10.44 ms  0.83x C
Salam-l      ██████████████████████████████                  11.36 ms  0.91x C
Salam-g      █████████████████████████████████               12.27 ms  0.98x C
C            █████████████████████████████████               12.52 ms  1.00x C  <- baseline
Rust         ██████████████████████████████████              12.54 ms  1.00x C
C++          █████████████████████████████████████           13.76 ms  1.10x C
Go           █████████████████████████████████████████████   16.84 ms  1.34x C
PHP          (off scale)                                    123.80 ms  9.89x C
Python       (off scale)                                    571.30 ms  45.63x C
```

Takeaways:

- **Fastest Salam backend:** Salam-n, geomean 10.42 ms
  (0.83x C's geomean, 0.83x Rust's).
- **Salam-n is fastest or tied-fastest on the most programs** (
  29/46); see the per-program table below.
- **`salam build` with no flags** (Salam-t, tcc, no optimizer) is 1.00x slower than the
  fastest Salam backend, so it is the out-of-the-box baseline, not the number
  to compare against other optimized languages -- pass `-O3` / use the LLVM
  backend for like-for-like comparisons.
- **Python and PHP are 10-46x slower** than the compiled languages on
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
| 01_fib_recursive | 2 | 3 | 3 | 5 | 3 | 2 | 2 | 2 | 39 | 67 | **C / Salam (2)** |
| 02_fib_iterative | 16 | 17 | 17 | 17 | 17 | 17 | 16 | 17 | 48 | 476 | **C / Salam-g (16)** |
| 03_primes_count | 5 | 6 | 4 | 6 | 4 | 3 | 5 | 4 | 15 | 117 | **Salam-n (3)** |
| 04_collatz | 5 | 6 | 4 | 7 | 4 | 4 | 5 | 5 | 47 | 257 | **Rust / Salam (4)** |
| 05_sum_mod | 10 | 11 | 10 | 11 | 10 | 9 | 10 | 8 | 25 | 290 | **Salam-t (8)** |
| 06_gcd_sum | 21 | 21 | 16 | 19 | 16 | 14 | 19 | 14 | 38 | 108 | **Salam (14)** |
| 07_pow_mod | 2 | 3 | 2 | 3 | 2 | 2 | 2 | 2 | 16 | 47 | **C / Rust / Salam (2)** |
| 08_digit_sum | 3 | 4 | 3 | 4 | 3 | 3 | 3 | 3 | 44 | 259 | **C / Rust / Salam (3)** |
| 09_perfect_numbers | 11 | 11 | 7 | 11 | 7 | 7 | 11 | 7 | 27 | 286 | **Rust / Salam (7)** |
| 10_pi_leibniz | 5 | 5 | 4 | 5 | 4 | 4 | 4 | 4 | 38 | 357 | **Rust / Salam (4)** |
| 11_loop_count | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 11 | 82 | **C / C++ / Rust / Go / Salam (5)** |
| 12_hello_print | 12 | 14 | 2 | 5 | 2 | 2 | 3 | 2 | 159 | 63 | **Rust / Salam (2)** |
| 13_array_rw | 20 | 21 | 21 | 21 | 21 | 21 | 19 | 21 | 62 | 687 | **Salam-g (19)** |
| 14_lcg_random | 16 | 17 | 17 | 21 | 17 | 12 | 16 | 12 | 67 | 1028 | **Salam (12)** |
| 15_matrix_mult | 4 | 5 | 4 | 8 | 4 | 3 | 4 | 3 | 145 | 788 | **Salam (3)** |
| 16_quicksort | 24 | 24 | 23 | 24 | 23 | 23 | 25 | 23 | 132 | 406 | **Rust / Salam (23)** |
| 17_n_queens | 39 | 38 | 39 | 40 | 40 | 43 | 43 | 43 | 369 | 490 | C++ (38) |
| 18_sieve_eratosthenes | 8 | 9 | 8 | 9 | 8 | 8 | 9 | 8 | 104 | 681 | **C / Rust / Salam (8)** |
| 19_mandelbrot | 8 | 9 | 8 | 9 | 8 | 9 | 8 | 9 | 92 | 888 | **C / Rust / Salam (8)** |
| 20_monte_carlo_pi | 26 | 26 | 14 | 30 | 14 | 12 | 26 | 12 | 264 | 2735 | **Salam (12)** |
| 21_coin_change_dp | 2 | 3 | 2 | 4 | 2 | 2 | 2 | 2 | 12 | 78 | **C / Rust / Salam (2)** |
| 22_knapsack_01 | 3 | 4 | 4 | 5 | 5 | 4 | 5 | 4 | 82 | 981 | C (3) |
| 23_caesar_cipher | 11 | 11 | 10 | 14 | 10 | 8 | 11 | 8 | 71 | 845 | **Salam (8)** |
| 24_merge_sort | 27 | 27 | 32 | 31 | 27 | 27 | 29 | 27 | 217 | 575 | **C / C++ / Salam (27)** |
| 25_palindrome_count | 10 | 11 | 10 | 12 | 10 | 11 | 10 | 11 | 195 | 1230 | **C / Rust / Salam (10)** |
| 26_ackermann | 1 | 2 | 1 | 2 | 1 | 1 | 1 | 1 | 7 | 16 | **C / Rust / Salam (1)** |
| 27_edit_distance | 6 | 6 | 6 | 12 | 5 | 4 | 5 | 4 | 174 | 1861 | **Salam (4)** |
| 28_prime_factorization | 1247 | 1244 | 766 | 1239 | 763 | 744 | 1236 | 745 | 3226 | 40431 | **Salam-n (744)** |
| 29_dot_product | 35 | 36 | 36 | 36 | 35 | 26 | 35 | 26 | 199 | 2226 | **Salam (26)** |
| 30_heap_sort | 33 | 34 | 37 | 41 | 36 | 34 | 35 | 34 | 390 | 851 | C (33) |
| 31_binary_search_stress | 1101 | 1115 | 784 | 1146 | 1165 | 1192 | 1170 | 1190 | 4912 | 25206 | Rust (784) |
| 32_longest_increasing_subsequence | 10 | 11 | 24 | 11 | 10 | 8 | 11 | 9 | 228 | 2006 | **Salam-n (8)** |
| 33_subset_sum_reachability | 10 | 11 | 21 | 17 | 20 | 16 | 18 | 16 | 280 | 2007 | C (10) |
| 34_counting_sort | 34 | 36 | 27 | 39 | 27 | 26 | 34 | 27 | 202 | 2045 | **Salam-n (26)** |
| 35_run_length_stats | 8 | 9 | 6 | 9 | 6 | 7 | 8 | 7 | 100 | 701 | **Rust / Salam-l (6)** |
| 36_array_rotation_reversal | 35 | 38 | 34 | 35 | 33 | 34 | 32 | 35 | 214 | 795 | **Salam-g (32)** |
| 37_sqrt_decomposition | 15 | 15 | 14 | 31 | 13 | 13 | 15 | 14 | 284 | 959 | **Salam (13)** |
| 38_game_of_life | 9 | 10 | 29 | 42 | 7 | 6 | 8 | 6 | 929 | 6976 | **Salam (6)** |
| 39_trapezoidal_integration | 12 | 13 | 12 | 12 | 13 | 12 | 13 | 12 | 289 | 2131 | **C / Rust / Go / Salam (12)** |
| 40_matrix_stdlib_matmul | 33 | 31 | 56 | 83 | 10 | 10 | 11 | 10 | 1337 | 97 | **Salam (10)** |
| 41_matrix_stdlib_smallops | 4 | 5 | 5 | 18 | 36 | 15 | 50 | 15 | 388 | 1026 | C (4) |
| 42_tensor_stdlib_matmul | 31 | 28 | 51 | 80 | 5 | 5 | 5 | 5 | 1299 | 98 | **Salam (5)** |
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
| 1 | 42_tensor_stdlib_matmul | 5 | C++ (28) | 0.18x |
| 2 | 40_matrix_stdlib_matmul | 10 | C++ (31) | 0.32x |
| 3 | 38_game_of_life | 7 | C (9) | 0.78x |
| 4 | 27_edit_distance | 5 | C (6) | 0.83x |
| 5 | 37_sqrt_decomposition | 13 | Rust (14) | 0.93x |
| 6 | 36_array_rotation_reversal | 33 | Rust (34) | 0.97x |
| 7 | 28_prime_factorization | 763 | Rust (766) | 1.00x |
| 8 | 26_ackermann | 1 | C (1) | 1.00x |
| 9 | 12_hello_print | 2 | Rust (2) | 1.00x |
| 10 | 21_coin_change_dp | 2 | C (2) | 1.00x |

### Top 20 slowest programs in Salam-l

The same ranking inverted: the programs where Salam-l gives up the most
against the best other language, worst ratio first. These are the ones worth
profiling. Ranked over the 42 programs that have both a Salam-l and a
non-Salam timing.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 41_matrix_stdlib_smallops | 36 | C (4) | 9.00x |
| 2 | 33_subset_sum_reachability | 20 | C (10) | 2.00x |
| 3 | 22_knapsack_01 | 5 | C (3) | 1.67x |
| 4 | 01_fib_recursive | 3 | C (2) | 1.50x |
| 5 | 31_binary_search_stress | 1165 | Rust (784) | 1.49x |
| 6 | 30_heap_sort | 36 | C (33) | 1.09x |
| 7 | 39_trapezoidal_integration | 13 | C (12) | 1.08x |
| 8 | 02_fib_iterative | 17 | C (16) | 1.06x |
| 9 | 14_lcg_random | 17 | C (16) | 1.06x |
| 10 | 17_n_queens | 40 | C++ (38) | 1.05x |
| 11 | 13_array_rw | 21 | C (20) | 1.05x |
| 12 | 29_dot_product | 35 | C (35) | 1.00x |
| 13 | 34_counting_sort | 27 | Rust (27) | 1.00x |
| 14 | 24_merge_sort | 27 | C (27) | 1.00x |
| 15 | 16_quicksort | 23 | Rust (23) | 1.00x |
| 16 | 06_gcd_sum | 16 | Rust (16) | 1.00x |
| 17 | 20_monte_carlo_pi | 14 | Rust (14) | 1.00x |
| 18 | 05_sum_mod | 10 | C (10) | 1.00x |
| 19 | 32_longest_increasing_subsequence | 10 | C (10) | 1.00x |
| 20 | 25_palindrome_count | 10 | C (10) | 1.00x |

## Summary

Taking the **best Salam backend per program** against the best of the other
compiled languages (C / C++ / Rust / Go):

- **Fastest outright (18):** 03_primes_count, 05_sum_mod, 06_gcd_sum, 13_array_rw, 14_lcg_random, 15_matrix_mult, 20_monte_carlo_pi, 23_caesar_cipher, 27_edit_distance, 28_prime_factorization, 29_dot_product, 32_longest_increasing_subsequence, 34_counting_sort, 36_array_rotation_reversal, 37_sqrt_decomposition, 38_game_of_life, 40_matrix_stdlib_matmul, 42_tensor_stdlib_matmul.
- **Tied for fastest (18):** 01_fib_recursive, 02_fib_iterative, 04_collatz, 07_pow_mod, 08_digit_sum, 09_perfect_numbers, 10_pi_leibniz, 11_loop_count, 12_hello_print, 16_quicksort, 18_sieve_eratosthenes, 19_mandelbrot, 21_coin_change_dp, 24_merge_sort, 25_palindrome_count, 26_ackermann, 35_run_length_stats, 39_trapezoidal_integration.
- **Trailing the fastest (6):** 17_n_queens (+2 vs C++); 22_knapsack_01 (+1 vs C); 30_heap_sort (+1 vs C); 31_binary_search_stress (+381 vs Rust); 33_subset_sum_reachability (+6 vs C); 41_matrix_stdlib_smallops (+11 vs C).

Salam matches or beats the fastest other compiled language on 36 of 46 programs.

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
