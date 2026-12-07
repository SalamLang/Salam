# Salam Benchmark Suite Results

46 CPU- and IO-bound programs implemented identically in C, C++, Rust, Go,
Python, PHP, and Salam. Salam is measured four ways: the LLVM backend at
`-O3`, the native x86-64 backend (`--backend=native`), the C backend compiled
by `gcc -O3`, and the default `tcc` toolchain (no optimizer) as the
out-of-the-box reference. C and C++ run at `-O3` too.

- Date: 2026-12-07T06:28:12Z (took 47 min)
- Commit: `abfa27b7`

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

- **CPU**: AMD EPYC 7763 64-Core Processor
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
| 1 | **Salam-n** | 14.42 ms | 0.88x | 1.00x | 42 / 46 | 24 / 46 |
| 2 | **Salam-t** | 14.44 ms | 0.88x | 1.00x | 42 / 46 | 26 / 46 |
| 3 | **Salam-l** | 14.82 ms | 0.90x | 1.03x | 42 / 46 | 22 / 46 |
| 4 | **Salam-g** | 15.73 ms | 0.96x | 1.09x | 42 / 46 | 17 / 46 |
| 5 | C | 16.43 ms | 1.00x | 1.14x | 42 / 46 | 18 / 46 |
| 6 | Rust | 16.46 ms | 1.00x | 1.14x | 42 / 46 | 15 / 46 |
| 7 | C++ | 18.03 ms | 1.10x | 1.25x | 42 / 46 | 2 / 46 |
| 8 | Go | 21.37 ms | 1.30x | 1.48x | 42 / 46 | 1 / 46 |
| 9 | PHP | 193.36 ms | 11.77x | 13.41x | 42 / 46 | 0 / 46 |
| 10 | Python | 970.73 ms | 59.07x | 67.31x | 42 / 46 | 0 / 46 |

```
Salam-n      ██████████████████████████████                  14.42 ms  0.88x C
Salam-t      ██████████████████████████████                  14.44 ms  0.88x C
Salam-l      ███████████████████████████████                 14.82 ms  0.90x C
Salam-g      █████████████████████████████████               15.73 ms  0.96x C
C            ███████████████████████████████████             16.43 ms  1.00x C  <- baseline
Rust         ███████████████████████████████████             16.46 ms  1.00x C
C++          ██████████████████████████████████████          18.03 ms  1.10x C
Go           █████████████████████████████████████████████   21.37 ms  1.30x C
PHP          (off scale)                                    193.36 ms  11.77x C
Python       (off scale)                                    970.73 ms  59.07x C
```

Takeaways:

- **Fastest Salam backend:** Salam-n, geomean 14.42 ms
  (0.88x C's geomean, 0.88x Rust's).
- **Salam-t is fastest or tied-fastest on the most programs** (
  26/46); see the per-program table below.
- **`salam build` with no flags** (Salam-t, tcc, no optimizer) is 1.00x slower than the
  fastest Salam backend, so it is the out-of-the-box baseline, not the number
  to compare against other optimized languages -- pass `-O3` / use the LLVM
  backend for like-for-like comparisons.
- **Python and PHP are 12-59x slower** than the compiled languages on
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
| 01_fib_recursive | 4 | 5 | 4 | 7 | 5 | 3 | 3 | 3 | 69 | 111 | **Salam (3)** |
| 02_fib_iterative | 21 | 22 | 21 | 22 | 21 | 22 | 21 | 22 | 64 | 832 | **C / Rust / Salam (21)** |
| 03_primes_count | 5 | 6 | 5 | 6 | 5 | 5 | 5 | 5 | 24 | 197 | **C / Rust / Salam (5)** |
| 04_collatz | 5 | 7 | 5 | 8 | 5 | 5 | 5 | 5 | 72 | 439 | **C / Rust / Salam (5)** |
| 05_sum_mod | 13 | 14 | 14 | 14 | 14 | 11 | 13 | 11 | 37 | 527 | **Salam (11)** |
| 06_gcd_sum | 17 | 18 | 16 | 18 | 17 | 17 | 17 | 17 | 58 | 173 | Rust (16) |
| 07_pow_mod | 3 | 4 | 4 | 5 | 3 | 3 | 3 | 3 | 27 | 78 | **C / Salam (3)** |
| 08_digit_sum | 4 | 5 | 5 | 6 | 4 | 4 | 4 | 4 | 79 | 448 | **C / Salam (4)** |
| 09_perfect_numbers | 10 | 11 | 9 | 11 | 9 | 9 | 10 | 9 | 45 | 495 | **Rust / Salam (9)** |
| 10_pi_leibniz | 6 | 7 | 6 | 7 | 6 | 6 | 6 | 6 | 57 | 735 | **C / Rust / Salam (6)** |
| 11_loop_count | 6 | 7 | 7 | 7 | 7 | 7 | 6 | 6 | 16 | 152 | **C / Salam (6)** |
| 12_hello_print | 22 | 22 | 4 | 9 | 3 | 3 | 3 | 3 | 474 | 121 | **Salam (3)** |
| 13_array_rw | 27 | 28 | 28 | 29 | 28 | 29 | 25 | 29 | 95 | 1250 | **Salam-g (25)** |
| 14_lcg_random | 21 | 22 | 23 | 27 | 23 | 16 | 21 | 16 | 83 | 1672 | **Salam (16)** |
| 15_matrix_mult | 8 | 9 | 7 | 13 | 7 | 8 | 8 | 8 | 210 | 1416 | **Rust / Salam-l (7)** |
| 16_quicksort | 27 | 28 | 26 | 30 | 27 | 28 | 28 | 28 | 188 | 660 | Rust (26) |
| 17_n_queens | 42 | 43 | 42 | 46 | 44 | 45 | 47 | 45 | 580 | 795 | C / Rust (42) |
| 18_sieve_eratosthenes | 8 | 9 | 8 | 11 | 8 | 7 | 8 | 7 | 162 | 1136 | **Salam (7)** |
| 19_mandelbrot | 12 | 13 | 12 | 14 | 12 | 12 | 12 | 12 | 161 | 1650 | **C / Rust / Salam (12)** |
| 20_monte_carlo_pi | 31 | 32 | 17 | 38 | 16 | 15 | 31 | 15 | 398 | 4607 | **Salam (15)** |
| 21_coin_change_dp | 3 | 4 | 4 | 5 | 4 | 4 | 4 | 4 | 20 | 151 | C (3) |
| 22_knapsack_01 | 6 | 7 | 5 | 8 | 7 | 7 | 7 | 8 | 135 | 1747 | Rust (5) |
| 23_caesar_cipher | 17 | 18 | 14 | 25 | 14 | 11 | 20 | 11 | 105 | 1428 | **Salam (11)** |
| 24_merge_sort | 33 | 33 | 34 | 39 | 33 | 35 | 37 | 35 | 328 | 1079 | **C / C++ / Salam-l (33)** |
| 25_palindrome_count | 15 | 16 | 15 | 19 | 14 | 15 | 15 | 15 | 373 | 2187 | **Salam-l (14)** |
| 26_ackermann | 2 | 3 | 2 | 4 | 2 | 2 | 2 | 2 | 13 | 29 | **C / Rust / Salam (2)** |
| 27_edit_distance | 8 | 9 | 10 | 13 | 8 | 8 | 8 | 8 | 331 | 3105 | **C / Salam (8)** |
| 28_prime_factorization | 1117 | 1119 | 970 | 1106 | 968 | 955 | 1117 | 954 | 6228 | 69443 | **Salam-t (954)** |
| 29_dot_product | 40 | 41 | 43 | 43 | 41 | 34 | 40 | 34 | 275 | 3663 | **Salam (34)** |
| 30_heap_sort | 37 | 37 | 40 | 48 | 40 | 40 | 37 | 40 | 639 | 1392 | **C / C++ / Salam-g (37)** |
| 31_binary_search_stress | 1017 | 1008 | 886 | 992 | 976 | 1009 | 1018 | 1014 | 5944 | 31542 | Rust (886) |
| 32_longest_increasing_subsequence | 16 | 16 | 12 | 13 | 12 | 12 | 16 | 12 | 314 | 3129 | **Rust / Salam (12)** |
| 33_subset_sum_reachability | 19 | 20 | 21 | 19 | 19 | 21 | 21 | 21 | 424 | 3460 | **C / Go / Salam-l (19)** |
| 34_counting_sort | 42 | 42 | 32 | 45 | 33 | 31 | 44 | 31 | 327 | 3177 | **Salam (31)** |
| 35_run_length_stats | 9 | 10 | 8 | 10 | 8 | 8 | 10 | 8 | 153 | 1056 | **Rust / Salam (8)** |
| 36_array_rotation_reversal | 37 | 41 | 39 | 40 | 37 | 37 | 37 | 37 | 265 | 1236 | **C / Salam (37)** |
| 37_sqrt_decomposition | 19 | 19 | 19 | 39 | 18 | 18 | 21 | 18 | 377 | 1753 | **Salam (18)** |
| 38_game_of_life | 12 | 13 | 39 | 59 | 10 | 10 | 11 | 10 | 1423 | 10510 | **Salam (10)** |
| 39_trapezoidal_integration | 15 | 16 | 16 | 18 | 16 | 15 | 15 | 15 | 541 | 3827 | **C / Salam (15)** |
| 40_matrix_stdlib_matmul | 54 | 55 | 93 | 91 | 15 | 16 | 15 | 16 | 1617 | 154 | **Salam (15)** |
| 41_matrix_stdlib_smallops | 6 | 7 | 8 | 23 | 51 | 56 | 71 | 56 | 608 | 1887 | C (6) |
| 42_tensor_stdlib_matmul | 53 | 55 | 93 | 90 | 7 | 8 | 8 | 8 | 1615 | 154 | **Salam-l (7)** |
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
| 1 | 42_tensor_stdlib_matmul | 7 | C (53) | 0.13x |
| 2 | 40_matrix_stdlib_matmul | 15 | C (54) | 0.28x |
| 3 | 12_hello_print | 3 | Rust (4) | 0.75x |
| 4 | 38_game_of_life | 10 | C (12) | 0.83x |
| 5 | 25_palindrome_count | 14 | C (15) | 0.93x |
| 6 | 20_monte_carlo_pi | 16 | Rust (17) | 0.94x |
| 7 | 37_sqrt_decomposition | 18 | C (19) | 0.95x |
| 8 | 28_prime_factorization | 968 | Rust (970) | 1.00x |
| 9 | 26_ackermann | 2 | C (2) | 1.00x |
| 10 | 07_pow_mod | 3 | C (3) | 1.00x |

### Top 20 slowest programs in Salam-l

The same ranking inverted: the programs where Salam-l gives up the most
against the best other language, worst ratio first. These are the ones worth
profiling. Ranked over the 42 programs that have both a Salam-l and a
non-Salam timing.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 41_matrix_stdlib_smallops | 51 | C (6) | 8.50x |
| 2 | 22_knapsack_01 | 7 | Rust (5) | 1.40x |
| 3 | 21_coin_change_dp | 4 | C (3) | 1.33x |
| 4 | 01_fib_recursive | 5 | C (4) | 1.25x |
| 5 | 11_loop_count | 7 | C (6) | 1.17x |
| 6 | 31_binary_search_stress | 976 | Rust (886) | 1.10x |
| 7 | 14_lcg_random | 23 | C (21) | 1.10x |
| 8 | 30_heap_sort | 40 | C (37) | 1.08x |
| 9 | 05_sum_mod | 14 | C (13) | 1.08x |
| 10 | 39_trapezoidal_integration | 16 | C (15) | 1.07x |
| 11 | 06_gcd_sum | 17 | Rust (16) | 1.06x |
| 12 | 17_n_queens | 44 | C (42) | 1.05x |
| 13 | 16_quicksort | 27 | Rust (26) | 1.04x |
| 14 | 13_array_rw | 28 | C (27) | 1.04x |
| 15 | 34_counting_sort | 33 | Rust (32) | 1.03x |
| 16 | 29_dot_product | 41 | C (40) | 1.02x |
| 17 | 36_array_rotation_reversal | 37 | C (37) | 1.00x |
| 18 | 24_merge_sort | 33 | C (33) | 1.00x |
| 19 | 02_fib_iterative | 21 | C (21) | 1.00x |
| 20 | 33_subset_sum_reachability | 19 | C (19) | 1.00x |

## Summary

Taking the **best Salam backend per program** against the best of the other
compiled languages (C / C++ / Rust / Go):

- **Fastest outright (16):** 01_fib_recursive, 05_sum_mod, 12_hello_print, 13_array_rw, 14_lcg_random, 18_sieve_eratosthenes, 20_monte_carlo_pi, 23_caesar_cipher, 25_palindrome_count, 28_prime_factorization, 29_dot_product, 34_counting_sort, 37_sqrt_decomposition, 38_game_of_life, 40_matrix_stdlib_matmul, 42_tensor_stdlib_matmul.
- **Tied for fastest (19):** 02_fib_iterative, 03_primes_count, 04_collatz, 07_pow_mod, 08_digit_sum, 09_perfect_numbers, 10_pi_leibniz, 11_loop_count, 15_matrix_mult, 19_mandelbrot, 24_merge_sort, 26_ackermann, 27_edit_distance, 30_heap_sort, 32_longest_increasing_subsequence, 33_subset_sum_reachability, 35_run_length_stats, 36_array_rotation_reversal, 39_trapezoidal_integration.
- **Trailing the fastest (7):** 06_gcd_sum (+1 vs Rust); 16_quicksort (+1 vs Rust); 17_n_queens (+2 vs C/Rust); 21_coin_change_dp (+1 vs C); 22_knapsack_01 (+2 vs Rust); 31_binary_search_stress (+90 vs Rust); 41_matrix_stdlib_smallops (+45 vs C).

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
