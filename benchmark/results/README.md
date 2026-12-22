# Salam Benchmark Suite Results

46 CPU- and IO-bound programs implemented identically in C, C++, Rust, Go,
Python, PHP, and Salam. Salam is measured four ways: the LLVM backend at
`-O3`, the native x86-64 backend (`--backend=native`), the C backend compiled
by `gcc -O3`, and the default `tcc` toolchain (no optimizer) as the
out-of-the-box reference. C and C++ run at `-O3` too.

- Date: 2026-12-22T17:05:16Z (took 38 min)
- Commit: `cf766b2c`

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

- **CPU**: AMD EPYC 9V74 80-Core Processor
- **gcc**: gcc (Alpine 15.2.0) 15.2.0
- **g++**: g++ (Alpine 15.2.0) 15.2.0
- **rustc**: rustc 1.96.1 (31fca3adb 2026-06-26) (Alpine Linux Rust 1.96.1-r0)
- **go**: go version go1.26.12 linux/amd64
- **tcc**: tcc version 0.9.28rc (x86_64 Linux)
- **clang**: Alpine clang version 22.1.3
- **python**: Python 3.14.11
- **numpy**: 2.4.6
- **php**: PHP 8.5.13 (cli) (built: Nov 20 2026 02:07:43) (NTS)
- **salam**: 0.7.7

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
| 1 | **Salam-n** | 12.13 ms | 0.85x | 1.00x | 42 / 46 | 27 / 46 |
| 2 | **Salam-t** | 12.14 ms | 0.85x | 1.00x | 42 / 46 | 25 / 46 |
| 3 | **Salam-l** | 12.86 ms | 0.90x | 1.06x | 42 / 46 | 20 / 46 |
| 4 | **Salam-g** | 13.69 ms | 0.96x | 1.13x | 42 / 46 | 14 / 46 |
| 5 | C | 14.25 ms | 1.00x | 1.17x | 42 / 46 | 17 / 46 |
| 6 | Rust | 14.28 ms | 1.00x | 1.18x | 42 / 46 | 14 / 46 |
| 7 | C++ | 15.84 ms | 1.11x | 1.31x | 42 / 46 | 2 / 46 |
| 8 | Go | 18.59 ms | 1.30x | 1.53x | 42 / 46 | 0 / 46 |
| 9 | PHP | 162.00 ms | 11.37x | 13.35x | 42 / 46 | 0 / 46 |
| 10 | Python | 752.50 ms | 52.82x | 62.03x | 42 / 46 | 0 / 46 |

```
Salam-n      █████████████████████████████                   12.13 ms  0.85x C
Salam-t      █████████████████████████████                   12.14 ms  0.85x C
Salam-l      ███████████████████████████████                 12.86 ms  0.90x C
Salam-g      █████████████████████████████████               13.69 ms  0.96x C
C            ██████████████████████████████████              14.25 ms  1.00x C  <- baseline
Rust         ███████████████████████████████████             14.28 ms  1.00x C
C++          ██████████████████████████████████████          15.84 ms  1.11x C
Go           █████████████████████████████████████████████   18.59 ms  1.30x C
PHP          (off scale)                                    162.00 ms  11.37x C
Python       (off scale)                                    752.50 ms  52.82x C
```

Takeaways:

- **Fastest Salam backend:** Salam-n, geomean 12.13 ms
  (0.85x C's geomean, 0.85x Rust's).
- **Salam-n is fastest or tied-fastest on the most programs** (
  27/46); see the per-program table below.
- **`salam build` with no flags** (Salam-t, tcc, no optimizer) is 1.00x slower than the
  fastest Salam backend, so it is the out-of-the-box baseline, not the number
  to compare against other optimized languages -- pass `-O3` / use the LLVM
  backend for like-for-like comparisons.
- **Python and PHP are 11-53x slower** than the compiled languages on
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
| 01_fib_recursive | 3 | 4 | 4 | 7 | 4 | 3 | 3 | 3 | 55 | 84 | **C / Salam (3)** |
| 02_fib_iterative | 18 | 19 | 19 | 19 | 19 | 20 | 18 | 20 | 57 | 628 | **C / Salam-g (18)** |
| 03_primes_count | 5 | 5 | 4 | 5 | 4 | 4 | 5 | 4 | 21 | 154 | **Rust / Salam (4)** |
| 04_collatz | 5 | 6 | 4 | 7 | 4 | 4 | 5 | 4 | 58 | 340 | **Rust / Salam (4)** |
| 05_sum_mod | 12 | 13 | 13 | 13 | 12 | 10 | 12 | 10 | 33 | 401 | **Salam (10)** |
| 06_gcd_sum | 15 | 16 | 14 | 16 | 14 | 14 | 15 | 14 | 48 | 140 | **Rust / Salam (14)** |
| 07_pow_mod | 3 | 4 | 3 | 4 | 3 | 3 | 3 | 3 | 21 | 62 | **C / Rust / Salam (3)** |
| 08_digit_sum | 4 | 5 | 4 | 5 | 4 | 4 | 4 | 4 | 62 | 349 | **C / Rust / Salam (4)** |
| 09_perfect_numbers | 9 | 10 | 8 | 10 | 8 | 8 | 9 | 8 | 39 | 379 | **Rust / Salam (8)** |
| 10_pi_leibniz | 6 | 6 | 6 | 6 | 6 | 5 | 6 | 5 | 48 | 555 | **Salam (5)** |
| 11_loop_count | 5 | 6 | 6 | 6 | 6 | 6 | 5 | 6 | 15 | 116 | **C / Salam-g (5)** |
| 12_hello_print | 18 | 18 | 3 | 8 | 3 | 3 | 3 | 3 | 624 | 93 | **Rust / Salam (3)** |
| 13_array_rw | 23 | 26 | 25 | 26 | 25 | 25 | 23 | 25 | 84 | 944 | **C / Salam-g (23)** |
| 14_lcg_random | 18 | 19 | 20 | 24 | 20 | 14 | 18 | 14 | 71 | 1311 | **Salam (14)** |
| 15_matrix_mult | 7 | 7 | 6 | 11 | 6 | 7 | 7 | 7 | 175 | 1098 | **Rust / Salam-l (6)** |
| 16_quicksort | 24 | 25 | 23 | 27 | 25 | 24 | 25 | 24 | 164 | 550 | Rust (23) |
| 17_n_queens | 36 | 37 | 39 | 42 | 39 | 40 | 42 | 40 | 439 | 595 | C (36) |
| 18_sieve_eratosthenes | 6 | 7 | 7 | 10 | 7 | 6 | 6 | 6 | 125 | 938 | **C / Salam (6)** |
| 19_mandelbrot | 11 | 11 | 10 | 11 | 10 | 10 | 10 | 10 | 142 | 1307 | **Rust / Salam (10)** |
| 20_monte_carlo_pi | 27 | 28 | 14 | 32 | 14 | 13 | 27 | 13 | 344 | 3552 | **Salam (13)** |
| 21_coin_change_dp | 3 | 4 | 3 | 4 | 3 | 3 | 3 | 3 | 18 | 114 | **C / Rust / Salam (3)** |
| 22_knapsack_01 | 5 | 6 | 5 | 7 | 6 | 6 | 6 | 6 | 113 | 1337 | C / Rust (5) |
| 23_caesar_cipher | 17 | 18 | 12 | 22 | 12 | 10 | 17 | 10 | 101 | 1110 | **Salam (10)** |
| 24_merge_sort | 28 | 28 | 30 | 33 | 28 | 31 | 32 | 30 | 272 | 807 | **C / C++ / Salam-l (28)** |
| 25_palindrome_count | 12 | 14 | 13 | 16 | 13 | 13 | 13 | 13 | 277 | 1676 | C (12) |
| 26_ackermann | 2 | 3 | 2 | 3 | 2 | 2 | 2 | 2 | 11 | 24 | **C / Rust / Salam (2)** |
| 27_edit_distance | 7 | 8 | 8 | 11 | 7 | 7 | 7 | 7 | 250 | 2490 | **C / Salam (7)** |
| 28_prime_factorization | 980 | 980 | 850 | 971 | 849 | 837 | 980 | 837 | 4988 | 53310 | **Salam (837)** |
| 29_dot_product | 36 | 38 | 38 | 38 | 38 | 29 | 37 | 29 | 247 | 2990 | **Salam (29)** |
| 30_heap_sort | 32 | 32 | 34 | 42 | 35 | 33 | 32 | 33 | 500 | 1131 | **C / C++ / Salam-g (32)** |
| 31_binary_search_stress | 917 | 898 | 937 | 877 | 856 | 885 | 902 | 872 | 5950 | 28403 | **Salam-l (856)** |
| 32_longest_increasing_subsequence | 14 | 15 | 11 | 12 | 10 | 12 | 14 | 12 | 261 | 2378 | **Salam-l (10)** |
| 33_subset_sum_reachability | 17 | 19 | 19 | 18 | 17 | 19 | 18 | 19 | 323 | 2437 | **C / Salam-l (17)** |
| 34_counting_sort | 36 | 39 | 28 | 40 | 27 | 27 | 37 | 27 | 231 | 2468 | **Salam (27)** |
| 35_run_length_stats | 8 | 9 | 7 | 9 | 7 | 6 | 9 | 6 | 111 | 826 | **Salam (6)** |
| 36_array_rotation_reversal | 32 | 36 | 33 | 35 | 31 | 30 | 30 | 31 | 223 | 949 | **Salam (30)** |
| 37_sqrt_decomposition | 17 | 19 | 18 | 32 | 15 | 15 | 18 | 16 | 311 | 1218 | **Salam (15)** |
| 38_game_of_life | 10 | 12 | 30 | 45 | 9 | 8 | 10 | 8 | 1124 | 7998 | **Salam (8)** |
| 39_trapezoidal_integration | 14 | 15 | 13 | 15 | 13 | 13 | 14 | 13 | 443 | 2862 | **Rust / Salam (13)** |
| 40_matrix_stdlib_matmul | 46 | 47 | 81 | 77 | 14 | 13 | 14 | 13 | 1353 | 123 | **Salam (13)** |
| 41_matrix_stdlib_smallops | 5 | 6 | 7 | 20 | 40 | 19 | 57 | 19 | 475 | 1314 | C (5) |
| 42_tensor_stdlib_matmul | 46 | 47 | 81 | 76 | 6 | 7 | 7 | 7 | 1354 | 123 | **Salam-l (6)** |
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
| 1 | 42_tensor_stdlib_matmul | 6 | C (46) | 0.13x |
| 2 | 40_matrix_stdlib_matmul | 14 | C (46) | 0.30x |
| 3 | 37_sqrt_decomposition | 15 | C (17) | 0.88x |
| 4 | 38_game_of_life | 9 | C (10) | 0.90x |
| 5 | 32_longest_increasing_subsequence | 10 | Rust (11) | 0.91x |
| 6 | 34_counting_sort | 27 | Rust (28) | 0.96x |
| 7 | 36_array_rotation_reversal | 31 | C (32) | 0.97x |
| 8 | 31_binary_search_stress | 856 | Go (877) | 0.98x |
| 9 | 28_prime_factorization | 849 | Rust (850) | 1.00x |
| 10 | 26_ackermann | 2 | C (2) | 1.00x |

### Top 20 slowest programs in Salam-l

The same ranking inverted: the programs where Salam-l gives up the most
against the best other language, worst ratio first. These are the ones worth
profiling. Ranked over the 42 programs that have both a Salam-l and a
non-Salam timing.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 41_matrix_stdlib_smallops | 40 | C (5) | 8.00x |
| 2 | 01_fib_recursive | 4 | C (3) | 1.33x |
| 3 | 11_loop_count | 6 | C (5) | 1.20x |
| 4 | 22_knapsack_01 | 6 | C (5) | 1.20x |
| 5 | 18_sieve_eratosthenes | 7 | C (6) | 1.17x |
| 6 | 14_lcg_random | 20 | C (18) | 1.11x |
| 7 | 30_heap_sort | 35 | C (32) | 1.09x |
| 8 | 16_quicksort | 25 | Rust (23) | 1.09x |
| 9 | 13_array_rw | 25 | C (23) | 1.09x |
| 10 | 17_n_queens | 39 | C (36) | 1.08x |
| 11 | 25_palindrome_count | 13 | C (12) | 1.08x |
| 12 | 29_dot_product | 38 | C (36) | 1.06x |
| 13 | 02_fib_iterative | 19 | C (18) | 1.06x |
| 14 | 24_merge_sort | 28 | C (28) | 1.00x |
| 15 | 33_subset_sum_reachability | 17 | C (17) | 1.00x |
| 16 | 20_monte_carlo_pi | 14 | Rust (14) | 1.00x |
| 17 | 06_gcd_sum | 14 | Rust (14) | 1.00x |
| 18 | 39_trapezoidal_integration | 13 | Rust (13) | 1.00x |
| 19 | 05_sum_mod | 12 | C (12) | 1.00x |
| 20 | 23_caesar_cipher | 12 | Rust (12) | 1.00x |

## Summary

Taking the **best Salam backend per program** against the best of the other
compiled languages (C / C++ / Rust / Go):

- **Fastest outright (16):** 05_sum_mod, 10_pi_leibniz, 14_lcg_random, 20_monte_carlo_pi, 23_caesar_cipher, 28_prime_factorization, 29_dot_product, 31_binary_search_stress, 32_longest_increasing_subsequence, 34_counting_sort, 35_run_length_stats, 36_array_rotation_reversal, 37_sqrt_decomposition, 38_game_of_life, 40_matrix_stdlib_matmul, 42_tensor_stdlib_matmul.
- **Tied for fastest (21):** 01_fib_recursive, 02_fib_iterative, 03_primes_count, 04_collatz, 06_gcd_sum, 07_pow_mod, 08_digit_sum, 09_perfect_numbers, 11_loop_count, 12_hello_print, 13_array_rw, 15_matrix_mult, 18_sieve_eratosthenes, 19_mandelbrot, 21_coin_change_dp, 24_merge_sort, 26_ackermann, 27_edit_distance, 30_heap_sort, 33_subset_sum_reachability, 39_trapezoidal_integration.
- **Trailing the fastest (5):** 16_quicksort (+1 vs Rust); 17_n_queens (+3 vs C); 22_knapsack_01 (+1 vs C/Rust); 25_palindrome_count (+1 vs C); 41_matrix_stdlib_smallops (+14 vs C).

Salam matches or beats the fastest other compiled language on 37 of 46 programs.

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
