# Salam Benchmark Suite Results

57 CPU- and IO-bound programs implemented identically in C, C++, Rust, Go,
Python, PHP, and Salam. Salam is measured four ways: the LLVM backend at
`-O3`, the native x86-64 backend (`--backend=native`), the C backend compiled
by `gcc -O3`, and a plain `salam build --release` (the default, which is
the native backend on x86-64). C and C++ run at `-O3` too.

- Date: 2026-12-30T23:59:20Z (took 43 min)
- Commit: `febebf4f`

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
- **go**: go version go1.26.12 linux/amd64
- **tcc**: tcc version 0.9.28rc (x86_64 Linux)
- **clang**: Alpine clang version 22.1.3
- **python**: Python 3.14.11
- **numpy**: 2.4.6
- **php**: PHP 8.5.13 (cli) (built: Nov 20 2026 02:07:43) (NTS)
- **salam**: 0.7.8

## Overall ranking (fastest to slowest)

One number per language: the **geometric mean of minimum times across the
programs it completed** (geometric mean is used because it is not skewed by the few
slow/high-variance programs the way an arithmetic mean would be). `Programs`
is how many of the 57 went into that mean: a language that fails to build
one is averaged over the rest, so two rows with different counts are not
measuring the same workload, and a row with 0 has no result at all. Lower is
faster; `vs C` and `vs Salam` express the same geomean as a multiple of C's
and of the fastest Salam backend's (Salam-t). Salam's four variants are
suffixed **-g** (C backend, `gcc -O3`), **-l** (LLVM backend, `-O3`), **-n**
(native x86-64 backend, `--release`), and **-t** (`--release` with no
backend flag; normally the same binary as **-n** on x86-64).

| Rank | Language | Geomean | vs C | vs Salam | Programs | Fastest / tied-fastest on |
|---|---|---|---|---|---|---|
| 1 | **Salam-t** | 15.67 ms | 0.65x | 1.00x | 57 / 57 | 42 / 57 |
| 2 | **Salam-n** | 15.67 ms | 0.65x | 1.00x | 57 / 57 | 43 / 57 |
| 3 | **Salam-l** | 18.25 ms | 0.75x | 1.16x | 57 / 57 | 24 / 57 |
| 4 | **Salam-g** | 22.19 ms | 0.92x | 1.42x | 57 / 57 | 11 / 57 |
| 5 | Rust | 23.34 ms | 0.96x | 1.49x | 57 / 57 | 18 / 57 |
| 6 | C | 24.24 ms | 1.00x | 1.55x | 57 / 57 | 19 / 57 |
| 7 | C++ | 25.54 ms | 1.05x | 1.63x | 57 / 57 | 3 / 57 |
| 8 | Go | 29.76 ms | 1.23x | 1.90x | 57 / 57 | 3 / 57 |
| 9 | PHP | 158.66 ms | 6.55x | 10.12x | 57 / 57 | 1 / 57 |
| 10 | Python | 632.77 ms | 26.10x | 40.38x | 57 / 57 | 0 / 57 |

```
Salam-t      ████████████████████████                        15.67 ms  0.65x C
Salam-n      ████████████████████████                        15.67 ms  0.65x C
Salam-l      ████████████████████████████                    18.25 ms  0.75x C
Salam-g      ██████████████████████████████████              22.19 ms  0.92x C
Rust         ███████████████████████████████████             23.34 ms  0.96x C
C            █████████████████████████████████████           24.24 ms  1.00x C  <- baseline
C++          ███████████████████████████████████████         25.54 ms  1.05x C
Go           █████████████████████████████████████████████   29.76 ms  1.23x C
PHP          (off scale)                                    158.66 ms  6.55x C
Python       (off scale)                                    632.77 ms  26.10x C
```

Takeaways:

- **Fastest Salam backend:** Salam-t, geomean 15.67 ms
  (0.65x C's geomean, 0.67x Rust's).
- **Salam-n is fastest or tied-fastest on the most programs** (
  43/57); see the per-program table below.
- **Python and PHP are 7-26x slower** than the compiled languages on
  this suite and are included for scale only.
- "Fastest / tied-fastest on" counts ties on every side (e.g. a 4-way tie
  adds 1 to all 4 languages), so the column does not sum to 57.

## Per-program results (minimum ms)

| Program | C | C++ | Rust | Go | Salam-l | Salam-n | Salam-g | Salam-t | PHP | Python | Fastest |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 01_fib_recursive | 2 | 3 | 3 | 5 | 3 | 2 | 2 | 2 | 40 | 70 | **C / Salam (2)** |
| 02_fib_iterative | 17 | 18 | 18 | 17 | 18 | 17 | 17 | 17 | 50 | 502 | **C / Go / Salam (17)** |
| 03_primes_count | 5 | 6 | 4 | 6 | 4 | 4 | 5 | 4 | 15 | 123 | **Rust / Salam (4)** |
| 04_collatz | 5 | 6 | 4 | 7 | 4 | 4 | 5 | 4 | 49 | 272 | **Rust / Salam (4)** |
| 05_sum_mod | 11 | 11 | 11 | 11 | 11 | 9 | 11 | 9 | 26 | 304 | **Salam (9)** |
| 06_gcd_sum | 20 | 20 | 15 | 21 | 17 | 15 | 20 | 15 | 41 | 116 | **Rust / Salam (15)** |
| 07_pow_mod | 2 | 3 | 2 | 3 | 2 | 2 | 2 | 2 | 15 | 50 | **C / Rust / Salam (2)** |
| 08_digit_sum | 3 | 4 | 3 | 4 | 3 | 3 | 3 | 3 | 44 | 273 | **C / Rust / Salam (3)** |
| 09_perfect_numbers | 11 | 12 | 7 | 12 | 8 | 7 | 11 | 7 | 28 | 303 | **Rust / Salam (7)** |
| 10_pi_leibniz | 4 | 5 | 4 | 5 | 4 | 4 | 4 | 4 | 40 | 379 | **C / Rust / Salam (4)** |
| 11_loop_count | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 11 | 86 | **C / C++ / Rust / Go / Salam (5)** |
| 12_hello_print | 14 | 15 | 2 | 5 | 2 | 2 | 3 | 2 | 163 | 65 | **Rust / Salam (2)** |
| 13_array_rw | 21 | 22 | 22 | 22 | 22 | 22 | 20 | 22 | 63 | 713 | **Salam-g (20)** |
| 14_lcg_random | 17 | 18 | 18 | 22 | 18 | 13 | 17 | 13 | 70 | 1103 | **Salam (13)** |
| 15_matrix_mult | 4 | 5 | 4 | 9 | 4 | 4 | 5 | 5 | 156 | 849 | **C / Rust / Salam (4)** |
| 16_quicksort | 25 | 25 | 24 | 25 | 22 | 23 | 26 | 23 | 137 | 425 | **Salam-l (22)** |
| 17_n_queens | 39 | 40 | 41 | 42 | 43 | 39 | 48 | 39 | 391 | 525 | **C / Salam (39)** |
| 18_sieve_eratosthenes | 8 | 9 | 8 | 9 | 8 | 8 | 9 | 8 | 106 | 725 | **C / Rust / Salam (8)** |
| 19_mandelbrot | 9 | 9 | 9 | 10 | 9 | 9 | 9 | 9 | 96 | 911 | **C / C++ / Rust / Salam (9)** |
| 20_monte_carlo_pi | 27 | 27 | 15 | 32 | 15 | 13 | 27 | 13 | 277 | 2884 | **Salam (13)** |
| 21_coin_change_dp | 2 | 3 | 2 | 3 | 2 | 2 | 2 | 2 | 13 | 85 | **C / Rust / Salam (2)** |
| 22_knapsack_01 | 3 | 4 | 4 | 5 | 3 | 3 | 5 | 3 | 87 | 1015 | **C / Salam (3)** |
| 23_caesar_cipher | 11 | 12 | 11 | 15 | 11 | 8 | 11 | 8 | 74 | 920 | **Salam (8)** |
| 24_merge_sort | 28 | 28 | 29 | 33 | 21 | 20 | 31 | 20 | 233 | 621 | **Salam (20)** |
| 25_palindrome_count | 11 | 12 | 11 | 13 | 10 | 12 | 11 | 12 | 194 | 1328 | **Salam-l (10)** |
| 26_ackermann | 1 | 2 | 1 | 2 | 1 | 1 | 1 | 1 | 8 | 17 | **C / Rust / Salam (1)** |
| 27_edit_distance | 6 | 7 | 6 | 13 | 5 | 4 | 5 | 4 | 186 | 1954 | **Salam (4)** |
| 28_prime_factorization | 1327 | 1326 | 821 | 1316 | 821 | 802 | 1327 | 804 | 3398 | 41964 | **Salam-n (802)** |
| 29_dot_product | 33 | 34 | 34 | 33 | 34 | 25 | 33 | 25 | 184 | 2118 | **Salam (25)** |
| 30_heap_sort | 32 | 33 | 36 | 40 | 32 | 32 | 34 | 32 | 397 | 849 | **C / Salam (32)** |
| 31_binary_search_stress | 1092 | 1093 | 756 | 1073 | 1076 | 1078 | 1074 | 1083 | 3428 | 20117 | Rust (756) |
| 32_longest_increasing_subsequence | 9 | 10 | 22 | 10 | 9 | 8 | 10 | 8 | 213 | 1862 | **Salam (8)** |
| 33_subset_sum_reachability | 9 | 10 | 19 | 15 | 18 | 13 | 16 | 13 | 262 | 1854 | C (9) |
| 34_counting_sort | 31 | 32 | 24 | 35 | 24 | 24 | 32 | 24 | 190 | 1938 | **Rust / Salam (24)** |
| 35_run_length_stats | 7 | 8 | 6 | 8 | 6 | 4 | 7 | 4 | 86 | 643 | **Salam (4)** |
| 36_array_rotation_reversal | 25 | 28 | 27 | 26 | 25 | 24 | 25 | 24 | 189 | 754 | **Salam (24)** |
| 37_sqrt_decomposition | 12 | 13 | 12 | 19 | 12 | 12 | 13 | 12 | 251 | 892 | **C / Rust / Salam (12)** |
| 38_game_of_life | 8 | 9 | 27 | 39 | 6 | 5 | 7 | 5 | 868 | 6607 | **Salam (5)** |
| 39_trapezoidal_integration | 12 | 12 | 13 | 12 | 13 | 12 | 12 | 12 | 295 | 2009 | **C / C++ / Go / Salam (12)** |
| 40_matrix_stdlib_matmul | 33 | 32 | 54 | 85 | 10 | 10 | 11 | 10 | 1288 | 101 | **Salam (10)** |
| 41_matrix_stdlib_smallops | 4 | 5 | 5 | 19 | 28 | 10 | 47 | 10 | 410 | 1073 | C (4) |
| 42_tensor_stdlib_matmul | 34 | 31 | 54 | 85 | 5 | 5 | 6 | 5 | 1372 | 99 | **Salam (5)** |
| 43_vector_collections | 96 | 92 | 89 | 52 | 93 | 35 | 95 | 35 | 390 | 547 | **Salam (35)** |
| 44_hashmap_collections | 696 | 357 | 563 | 792 | 211 | 204 | 221 | 203 | 189 | 1024 | PHP (189) |
| 45_hashmap_string_keys | 163 | 188 | 168 | 154 | 121 | 48 | 171 | 48 | 69 | 245 | **Salam (48)** |
| 46_hashmap_string_keys_prealloc | 118 | 130 | 116 | 132 | 81 | 41 | 111 | 40 | 70 | 207 | **Salam-t (40)** |
| 47_array_huge_iteration | 131 | 135 | 129 | 142 | 131 | 129 | 133 | 130 | 1544 | 9420 | **Rust / Salam-n (129)** |
| 48_vector_int_huge | 69 | 131 | 69 | 208 | 67 | 51 | 79 | 53 | 1365 | 4214 | **Salam-n (51)** |
| 49_vector_string | 234 | 166 | 187 | 172 | 191 | 137 | 274 | 136 | 366 | 852 | **Salam-t (136)** |
| 50_hashmap_int_huge | 307 | 403 | 498 | 455 | 146 | 148 | 178 | 151 | 643 | 3134 | **Salam-l (146)** |
| 51_hashmap_churn | 370 | 327 | 261 | 447 | 140 | 132 | 156 | 133 | 491 | 2118 | **Salam-n (132)** |
| 52_hashmap_string_huge | 689 | 806 | 715 | 589 | 555 | 422 | 748 | 393 | 424 | 1186 | **Salam-t (393)** |
| 53_word_frequency | 248 | 301 | 301 | 224 | 212 | 178 | 307 | 171 | 555 | 1337 | **Salam-t (171)** |
| 54_print_lines | 74 | 76 | 28 | 28 | 4 | 4 | 32 | 4 | 74 | 174 | **Salam (4)** |
| 55_print_no_newline | 61 | 53 | 16 | 28 | 4 | 4 | 11 | 4 | 61 | 181 | **Salam (4)** |
| 56_number_convert | 321 | 66 | 213 | 118 | 44 | 46 | 182 | 46 | 316 | 552 | **Salam-l (44)** |
| 57_tensor_stdlib_conv | 14 | 17 | 22 | 64 | 24 | 19 | 28 | 19 | 1208 | 189 | C (14) |

Bold marks rows where a Salam backend is the fastest or tied for fastest.

### Top 10 fastest programs in Salam-l

Where the LLVM backend (`-O3`) does best **relative to the fastest non-Salam
entry on the same program**: sorted by `vs best other` (Salam-l's minimum
divided by that language's), lowest ratio first. Under 1.00x means Salam-l
wins the row outright. Absolute ms are shown but are not the sort key, since
they mostly track how big each program's workload is.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 54_print_lines | 4 | Rust (28) | 0.14x |
| 2 | 42_tensor_stdlib_matmul | 5 | C++ (31) | 0.16x |
| 3 | 55_print_no_newline | 4 | Rust (16) | 0.25x |
| 4 | 40_matrix_stdlib_matmul | 10 | C++ (32) | 0.31x |
| 5 | 50_hashmap_int_huge | 146 | C (307) | 0.48x |
| 6 | 51_hashmap_churn | 140 | Rust (261) | 0.54x |
| 7 | 56_number_convert | 44 | C++ (66) | 0.67x |
| 8 | 38_game_of_life | 6 | C (8) | 0.75x |
| 9 | 24_merge_sort | 21 | C (28) | 0.75x |
| 10 | 27_edit_distance | 5 | C (6) | 0.83x |

### Top 20 slowest programs in Salam-l

The same ranking inverted: the programs where Salam-l gives up the most
against the best other language, worst ratio first. These are the ones worth
profiling. Ranked over the 57 programs that have both a Salam-l and a
non-Salam timing.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 41_matrix_stdlib_smallops | 28 | C (4) | 7.00x |
| 2 | 33_subset_sum_reachability | 18 | C (9) | 2.00x |
| 3 | 43_vector_collections | 93 | Go (52) | 1.79x |
| 4 | 45_hashmap_string_keys | 121 | PHP (69) | 1.75x |
| 5 | 57_tensor_stdlib_conv | 24 | C (14) | 1.71x |
| 6 | 01_fib_recursive | 3 | C (2) | 1.50x |
| 7 | 31_binary_search_stress | 1076 | Rust (756) | 1.42x |
| 8 | 52_hashmap_string_huge | 555 | PHP (424) | 1.31x |
| 9 | 46_hashmap_string_keys_prealloc | 81 | PHP (70) | 1.16x |
| 10 | 49_vector_string | 191 | C++ (166) | 1.15x |
| 11 | 09_perfect_numbers | 8 | Rust (7) | 1.14x |
| 12 | 06_gcd_sum | 17 | Rust (15) | 1.13x |
| 13 | 44_hashmap_collections | 211 | PHP (189) | 1.12x |
| 14 | 17_n_queens | 43 | C (39) | 1.10x |
| 15 | 39_trapezoidal_integration | 13 | C (12) | 1.08x |
| 16 | 14_lcg_random | 18 | C (17) | 1.06x |
| 17 | 02_fib_iterative | 18 | C (17) | 1.06x |
| 18 | 13_array_rw | 22 | C (21) | 1.05x |
| 19 | 29_dot_product | 34 | C (33) | 1.03x |
| 20 | 47_array_huge_iteration | 131 | Rust (129) | 1.02x |

## Summary

Taking the **best Salam backend per program** against the best of the other
compiled languages (C / C++ / Rust / Go):

- **Fastest outright (29):** 05_sum_mod, 13_array_rw, 14_lcg_random, 16_quicksort, 20_monte_carlo_pi, 23_caesar_cipher, 24_merge_sort, 25_palindrome_count, 27_edit_distance, 28_prime_factorization, 29_dot_product, 32_longest_increasing_subsequence, 35_run_length_stats, 36_array_rotation_reversal, 38_game_of_life, 40_matrix_stdlib_matmul, 42_tensor_stdlib_matmul, 43_vector_collections, 45_hashmap_string_keys, 46_hashmap_string_keys_prealloc, 48_vector_int_huge, 49_vector_string, 50_hashmap_int_huge, 51_hashmap_churn, 52_hashmap_string_huge, 53_word_frequency, 54_print_lines, 55_print_no_newline, 56_number_convert.
- **Tied for fastest (23):** 01_fib_recursive, 02_fib_iterative, 03_primes_count, 04_collatz, 06_gcd_sum, 07_pow_mod, 08_digit_sum, 09_perfect_numbers, 10_pi_leibniz, 11_loop_count, 12_hello_print, 15_matrix_mult, 17_n_queens, 18_sieve_eratosthenes, 19_mandelbrot, 21_coin_change_dp, 22_knapsack_01, 26_ackermann, 30_heap_sort, 34_counting_sort, 37_sqrt_decomposition, 39_trapezoidal_integration, 47_array_huge_iteration.
- **Trailing the fastest (5):** 31_binary_search_stress (+318 vs Rust); 33_subset_sum_reachability (+4 vs C); 41_matrix_stdlib_smallops (+6 vs C); 44_hashmap_collections (+14 vs PHP); 57_tensor_stdlib_conv (+5 vs C).

Salam matches or beats the fastest other compiled language on 52 of 57 programs.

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
