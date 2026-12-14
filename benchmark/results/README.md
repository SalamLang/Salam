# Salam Benchmark Suite Results

46 CPU- and IO-bound programs implemented identically in C, C++, Rust, Go,
Python, PHP, and Salam. Salam is measured four ways: the LLVM backend at
`-O3`, the native x86-64 backend (`--backend=native`), the C backend compiled
by `gcc -O3`, and the default `tcc` toolchain (no optimizer) as the
out-of-the-box reference. C and C++ run at `-O3` too.

- Date: 2026-12-14T06:02:18Z (took 39 min)
- Commit: `b7264ffe`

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

- **CPU**: INTEL(R) XEON(R) PLATINUM 8573C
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
and of the fastest Salam backend's (Salam-t). Salam's four variants are
suffixed **-g** (C backend, `gcc -O3`), **-l** (LLVM backend, `-O3`), **-n**
(native x86-64 backend, `--release`), and **-t** (C backend, `tcc`, no
optimizer, the out-of-the-box default).

| Rank | Language | Geomean | vs C | vs Salam | Programs | Fastest / tied-fastest on |
|---|---|---|---|---|---|---|
| 1 | **Salam-t** | 13.31 ms | 0.82x | 1.00x | 42 / 46 | 25 / 46 |
| 2 | **Salam-n** | 13.34 ms | 0.83x | 1.00x | 42 / 46 | 24 / 46 |
| 3 | **Salam-l** | 14.60 ms | 0.90x | 1.10x | 42 / 46 | 13 / 46 |
| 4 | **Salam-g** | 15.77 ms | 0.98x | 1.19x | 42 / 46 | 11 / 46 |
| 5 | Rust | 16.13 ms | 1.00x | 1.21x | 42 / 46 | 14 / 46 |
| 6 | C | 16.14 ms | 1.00x | 1.21x | 42 / 46 | 14 / 46 |
| 7 | C++ | 17.90 ms | 1.11x | 1.34x | 42 / 46 | 2 / 46 |
| 8 | Go | 22.10 ms | 1.37x | 1.66x | 42 / 46 | 0 / 46 |
| 9 | PHP | 162.80 ms | 10.09x | 12.23x | 42 / 46 | 0 / 46 |
| 10 | Python | 751.37 ms | 46.56x | 56.46x | 42 / 46 | 0 / 46 |

```
Salam-t      ███████████████████████████                     13.31 ms  0.82x C
Salam-n      ███████████████████████████                     13.34 ms  0.83x C
Salam-l      ██████████████████████████████                  14.60 ms  0.90x C
Salam-g      ████████████████████████████████                15.77 ms  0.98x C
Rust         █████████████████████████████████               16.13 ms  1.00x C
C            █████████████████████████████████               16.14 ms  1.00x C  <- baseline
C++          ████████████████████████████████████            17.90 ms  1.11x C
Go           █████████████████████████████████████████████   22.10 ms  1.37x C
PHP          (off scale)                                    162.80 ms  10.09x C
Python       (off scale)                                    751.37 ms  46.56x C
```

Takeaways:

- **Fastest Salam backend:** Salam-t, geomean 13.31 ms
  (0.82x C's geomean, 0.83x Rust's).
- **Salam-t is fastest or tied-fastest on the most programs** (
  25/46); see the per-program table below.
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
| 01_fib_recursive | 3 | 4 | 4 | 7 | 4 | 3 | 3 | 3 | 53 | 92 | **C / Salam (3)** |
| 02_fib_iterative | 21 | 23 | 23 | 23 | 23 | 23 | 22 | 23 | 67 | 637 | C (21) |
| 03_primes_count | 6 | 7 | 5 | 7 | 5 | 5 | 6 | 4 | 20 | 156 | **Salam-t (4)** |
| 04_collatz | 6 | 7 | 5 | 9 | 6 | 5 | 6 | 5 | 63 | 344 | **Rust / Salam (5)** |
| 05_sum_mod | 14 | 14 | 14 | 15 | 14 | 11 | 14 | 11 | 33 | 385 | **Salam (11)** |
| 06_gcd_sum | 26 | 26 | 20 | 27 | 22 | 20 | 25 | 20 | 55 | 145 | **Rust / Salam (20)** |
| 07_pow_mod | 2 | 3 | 3 | 4 | 2 | 2 | 2 | 2 | 19 | 64 | **C / Salam (2)** |
| 08_digit_sum | 4 | 5 | 4 | 5 | 4 | 4 | 4 | 4 | 57 | 344 | **C / Rust / Salam (4)** |
| 09_perfect_numbers | 14 | 15 | 9 | 16 | 10 | 10 | 14 | 10 | 36 | 388 | Rust (9) |
| 10_pi_leibniz | 6 | 7 | 6 | 7 | 6 | 5 | 6 | 5 | 52 | 488 | **Salam (5)** |
| 11_loop_count | 6 | 7 | 6 | 7 | 7 | 6 | 6 | 6 | 15 | 109 | **C / Rust / Salam (6)** |
| 12_hello_print | 17 | 20 | 3 | 7 | 3 | 3 | 4 | 2 | 225 | 87 | **Salam-t (2)** |
| 13_array_rw | 27 | 29 | 29 | 29 | 29 | 29 | 25 | 29 | 82 | 911 | **Salam-g (25)** |
| 14_lcg_random | 22 | 23 | 24 | 28 | 23 | 17 | 22 | 17 | 91 | 1378 | **Salam (17)** |
| 15_matrix_mult | 6 | 7 | 5 | 12 | 5 | 5 | 6 | 5 | 196 | 1077 | **Rust / Salam (5)** |
| 16_quicksort | 33 | 34 | 31 | 32 | 31 | 31 | 34 | 31 | 182 | 546 | **Rust / Salam (31)** |
| 17_n_queens | 51 | 52 | 54 | 55 | 56 | 60 | 59 | 60 | 513 | 677 | C (51) |
| 18_sieve_eratosthenes | 10 | 11 | 11 | 12 | 10 | 9 | 10 | 10 | 185 | 957 | **Salam-n (9)** |
| 19_mandelbrot | 12 | 13 | 12 | 13 | 12 | 13 | 12 | 13 | 126 | 1161 | **C / Rust / Salam (12)** |
| 20_monte_carlo_pi | 34 | 35 | 19 | 41 | 19 | 16 | 35 | 16 | 359 | 3640 | **Salam (16)** |
| 21_coin_change_dp | 3 | 4 | 3 | 5 | 3 | 3 | 3 | 3 | 17 | 109 | **C / Rust / Salam (3)** |
| 22_knapsack_01 | 5 | 6 | 5 | 8 | 7 | 6 | 6 | 6 | 110 | 1317 | C / Rust (5) |
| 23_caesar_cipher | 15 | 16 | 15 | 20 | 15 | 11 | 15 | 11 | 101 | 1168 | **Salam (11)** |
| 24_merge_sort | 36 | 36 | 38 | 43 | 36 | 37 | 41 | 37 | 300 | 792 | **C / C++ / Salam-l (36)** |
| 25_palindrome_count | 14 | 15 | 13 | 17 | 13 | 15 | 14 | 15 | 251 | 1701 | **Rust / Salam-l (13)** |
| 26_ackermann | 2 | 3 | 2 | 3 | 2 | 2 | 2 | 2 | 10 | 23 | **C / Rust / Salam (2)** |
| 27_edit_distance | 8 | 9 | 8 | 18 | 6 | 5 | 7 | 5 | 239 | 2521 | **Salam (5)** |
| 28_prime_factorization | 1707 | 1714 | 1065 | 1665 | 1043 | 1020 | 1691 | 1027 | 4317 | 53422 | **Salam-n (1020)** |
| 29_dot_product | 42 | 43 | 44 | 43 | 44 | 32 | 42 | 32 | 243 | 2675 | **Salam (32)** |
| 30_heap_sort | 42 | 41 | 46 | 51 | 44 | 42 | 44 | 42 | 532 | 1175 | C++ (41) |
| 31_binary_search_stress | 1208 | 1202 | 1046 | 1189 | 1225 | 1224 | 1211 | 1216 | 4963 | 27331 | Rust (1046) |
| 32_longest_increasing_subsequence | 16 | 17 | 28 | 14 | 11 | 13 | 16 | 12 | 270 | 2372 | **Salam-l (11)** |
| 33_subset_sum_reachability | 19 | 20 | 25 | 22 | 23 | 19 | 22 | 19 | 332 | 2357 | **C / Salam (19)** |
| 34_counting_sort | 40 | 42 | 32 | 47 | 31 | 32 | 41 | 32 | 248 | 2465 | **Salam-l (31)** |
| 35_run_length_stats | 8 | 9 | 6 | 9 | 6 | 7 | 7 | 7 | 111 | 833 | **Rust / Salam-l (6)** |
| 36_array_rotation_reversal | 36 | 43 | 38 | 38 | 36 | 36 | 35 | 36 | 246 | 929 | **Salam-g (35)** |
| 37_sqrt_decomposition | 16 | 17 | 16 | 35 | 15 | 15 | 17 | 14 | 317 | 1129 | **Salam-t (14)** |
| 38_game_of_life | 11 | 12 | 35 | 55 | 8 | 7 | 9 | 7 | 1110 | 8492 | **Salam (7)** |
| 39_trapezoidal_integration | 15 | 16 | 17 | 16 | 16 | 15 | 15 | 15 | 416 | 2524 | **C / Salam (15)** |
| 40_matrix_stdlib_matmul | 40 | 38 | 72 | 109 | 15 | 14 | 15 | 14 | 1634 | 138 | **Salam (14)** |
| 41_matrix_stdlib_smallops | 5 | 6 | 6 | 25 | 52 | 20 | 72 | 20 | 515 | 1432 | C (5) |
| 42_tensor_stdlib_matmul | 41 | 38 | 72 | 109 | 7 | 7 | 7 | 7 | 1670 | 138 | **Salam (7)** |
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
| 1 | 42_tensor_stdlib_matmul | 7 | C++ (38) | 0.18x |
| 2 | 40_matrix_stdlib_matmul | 15 | C++ (38) | 0.39x |
| 3 | 38_game_of_life | 8 | C (11) | 0.73x |
| 4 | 27_edit_distance | 6 | C (8) | 0.75x |
| 5 | 32_longest_increasing_subsequence | 11 | Go (14) | 0.79x |
| 6 | 37_sqrt_decomposition | 15 | C (16) | 0.94x |
| 7 | 34_counting_sort | 31 | Rust (32) | 0.97x |
| 8 | 28_prime_factorization | 1043 | Rust (1065) | 0.98x |
| 9 | 26_ackermann | 2 | C (2) | 1.00x |
| 10 | 07_pow_mod | 2 | C (2) | 1.00x |

### Top 20 slowest programs in Salam-l

The same ranking inverted: the programs where Salam-l gives up the most
against the best other language, worst ratio first. These are the ones worth
profiling. Ranked over the 42 programs that have both a Salam-l and a
non-Salam timing.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 41_matrix_stdlib_smallops | 52 | C (5) | 10.40x |
| 2 | 22_knapsack_01 | 7 | C (5) | 1.40x |
| 3 | 01_fib_recursive | 4 | C (3) | 1.33x |
| 4 | 33_subset_sum_reachability | 23 | C (19) | 1.21x |
| 5 | 04_collatz | 6 | Rust (5) | 1.20x |
| 6 | 31_binary_search_stress | 1225 | Rust (1046) | 1.17x |
| 7 | 11_loop_count | 7 | C (6) | 1.17x |
| 8 | 09_perfect_numbers | 10 | Rust (9) | 1.11x |
| 9 | 06_gcd_sum | 22 | Rust (20) | 1.10x |
| 10 | 17_n_queens | 56 | C (51) | 1.10x |
| 11 | 02_fib_iterative | 23 | C (21) | 1.10x |
| 12 | 13_array_rw | 29 | C (27) | 1.07x |
| 13 | 30_heap_sort | 44 | C++ (41) | 1.07x |
| 14 | 39_trapezoidal_integration | 16 | C (15) | 1.07x |
| 15 | 29_dot_product | 44 | C (42) | 1.05x |
| 16 | 14_lcg_random | 23 | C (22) | 1.05x |
| 17 | 36_array_rotation_reversal | 36 | C (36) | 1.00x |
| 18 | 24_merge_sort | 36 | C (36) | 1.00x |
| 19 | 16_quicksort | 31 | Rust (31) | 1.00x |
| 20 | 20_monte_carlo_pi | 19 | Rust (19) | 1.00x |

## Summary

Taking the **best Salam backend per program** against the best of the other
compiled languages (C / C++ / Rust / Go):

- **Fastest outright (19):** 03_primes_count, 05_sum_mod, 10_pi_leibniz, 12_hello_print, 13_array_rw, 14_lcg_random, 18_sieve_eratosthenes, 20_monte_carlo_pi, 23_caesar_cipher, 27_edit_distance, 28_prime_factorization, 29_dot_product, 32_longest_increasing_subsequence, 34_counting_sort, 36_array_rotation_reversal, 37_sqrt_decomposition, 38_game_of_life, 40_matrix_stdlib_matmul, 42_tensor_stdlib_matmul.
- **Tied for fastest (16):** 01_fib_recursive, 04_collatz, 06_gcd_sum, 07_pow_mod, 08_digit_sum, 11_loop_count, 15_matrix_mult, 16_quicksort, 19_mandelbrot, 21_coin_change_dp, 24_merge_sort, 25_palindrome_count, 26_ackermann, 33_subset_sum_reachability, 35_run_length_stats, 39_trapezoidal_integration.
- **Trailing the fastest (7):** 02_fib_iterative (+1 vs C); 09_perfect_numbers (+1 vs Rust); 17_n_queens (+5 vs C); 22_knapsack_01 (+1 vs C/Rust); 30_heap_sort (+1 vs C++); 31_binary_search_stress (+165 vs Rust); 41_matrix_stdlib_smallops (+15 vs C).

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
