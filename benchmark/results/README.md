# Salam Benchmark Suite Results

53 CPU- and IO-bound programs implemented identically in C, C++, Rust, Go,
Python, PHP, and Salam. Salam is measured four ways: the LLVM backend at
`-O3`, the native x86-64 backend (`--backend=native`), the C backend compiled
by `gcc -O3`, and a plain `salam build --release` (the default, which is
the native backend on x86-64). C and C++ run at `-O3` too.

- Date: 2026-12-22T20:59:23Z (took 65 min)
- Commit: `2ace9c00`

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
is how many of the 53 went into that mean: a language that fails to build
one is averaged over the rest, so two rows with different counts are not
measuring the same workload, and a row with 0 has no result at all. Lower is
faster; `vs C` and `vs Salam` express the same geomean as a multiple of C's
and of the fastest Salam backend's (Salam-n). Salam's four variants are
suffixed **-g** (C backend, `gcc -O3`), **-l** (LLVM backend, `-O3`), **-n**
(native x86-64 backend, `--release`), and **-t** (`--release` with no
backend flag; normally the same binary as **-n** on x86-64).

| Rank | Language | Geomean | vs C | vs Salam | Programs | Fastest / tied-fastest on |
|---|---|---|---|---|---|---|
| 1 | **Salam-n** | 24.91 ms | 0.82x | 1.00x | 53 / 53 | 23 / 53 |
| 2 | **Salam-t** | 24.93 ms | 0.82x | 1.00x | 53 / 53 | 27 / 53 |
| 3 | **Salam-l** | 26.54 ms | 0.87x | 1.07x | 53 / 53 | 17 / 53 |
| 4 | **Salam-g** | 28.65 ms | 0.94x | 1.15x | 53 / 53 | 16 / 53 |
| 5 | C | 30.35 ms | 1.00x | 1.22x | 53 / 53 | 17 / 53 |
| 6 | Rust | 31.31 ms | 1.03x | 1.26x | 53 / 53 | 11 / 53 |
| 7 | C++ | 32.97 ms | 1.09x | 1.32x | 53 / 53 | 3 / 53 |
| 8 | Go | 39.56 ms | 1.30x | 1.59x | 53 / 53 | 2 / 53 |
| 9 | PHP | 240.49 ms | 7.92x | 9.65x | 53 / 53 | 3 / 53 |
| 10 | Python | 1119.18 ms | 36.88x | 44.93x | 53 / 53 | 0 / 53 |

```
Salam-n      ████████████████████████████                    24.91 ms  0.82x C
Salam-t      ████████████████████████████                    24.93 ms  0.82x C
Salam-l      ██████████████████████████████                  26.54 ms  0.87x C
Salam-g      █████████████████████████████████               28.65 ms  0.94x C
C            ███████████████████████████████████             30.35 ms  1.00x C  <- baseline
Rust         ████████████████████████████████████            31.31 ms  1.03x C
C++          ██████████████████████████████████████          32.97 ms  1.09x C
Go           █████████████████████████████████████████████   39.56 ms  1.30x C
PHP          (off scale)                                    240.49 ms  7.92x C
Python       (off scale)                                   1119.18 ms  36.88x C
```

Takeaways:

- **Fastest Salam backend:** Salam-n, geomean 24.91 ms
  (0.82x C's geomean, 0.80x Rust's).
- **Salam-t is fastest or tied-fastest on the most programs** (
  27/53); see the per-program table below.
- **`salam build --release` with no backend flag** (Salam-t) is 1.00x times the
  time of the fastest Salam backend. When the native backend builds both it and
  Salam-n, a gap between them on the same program is run-to-run noise.
- **Python and PHP are 8-37x slower** than the compiled languages on
  this suite and are included for scale only.
- "Fastest / tied-fastest on" counts ties on every side (e.g. a 4-way tie
  adds 1 to all 4 languages), so the column does not sum to 53.

## Per-program results (minimum ms)

| Program | C | C++ | Rust | Go | Salam-l | Salam-n | Salam-g | Salam-t | PHP | Python | Fastest |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 01_fib_recursive | 4 | 5 | 4 | 8 | 5 | 4 | 3 | 4 | 71 | 113 | **Salam-g (3)** |
| 02_fib_iterative | 21 | 23 | 22 | 23 | 22 | 23 | 21 | 23 | 65 | 834 | **C / Salam-g (21)** |
| 03_primes_count | 5 | 6 | 5 | 6 | 5 | 5 | 5 | 5 | 25 | 200 | **C / Rust / Salam (5)** |
| 04_collatz | 5 | 7 | 5 | 8 | 5 | 5 | 5 | 5 | 75 | 443 | **C / Rust / Salam (5)** |
| 05_sum_mod | 13 | 14 | 15 | 15 | 14 | 11 | 13 | 11 | 38 | 531 | **Salam (11)** |
| 06_gcd_sum | 17 | 18 | 16 | 18 | 17 | 16 | 17 | 16 | 60 | 175 | **Rust / Salam (16)** |
| 07_pow_mod | 3 | 4 | 4 | 5 | 3 | 3 | 3 | 3 | 28 | 80 | **C / Salam (3)** |
| 08_digit_sum | 4 | 5 | 5 | 6 | 5 | 4 | 4 | 4 | 80 | 458 | **C / Salam (4)** |
| 09_perfect_numbers | 11 | 12 | 9 | 12 | 10 | 9 | 10 | 9 | 46 | 497 | **Rust / Salam (9)** |
| 10_pi_leibniz | 7 | 8 | 7 | 8 | 7 | 6 | 7 | 6 | 57 | 736 | **Salam (6)** |
| 11_loop_count | 6 | 8 | 7 | 8 | 7 | 7 | 6 | 7 | 17 | 155 | **C / Salam-g (6)** |
| 12_hello_print | 22 | 23 | 4 | 9 | 4 | 4 | 3 | 4 | 475 | 123 | **Salam-g (3)** |
| 13_array_rw | 28 | 30 | 29 | 31 | 29 | 29 | 26 | 29 | 97 | 1253 | **Salam-g (26)** |
| 14_lcg_random | 21 | 22 | 23 | 28 | 23 | 16 | 21 | 16 | 84 | 1693 | **Salam (16)** |
| 15_matrix_mult | 8 | 9 | 7 | 14 | 7 | 8 | 8 | 8 | 212 | 1439 | **Rust / Salam-l (7)** |
| 16_quicksort | 28 | 29 | 27 | 30 | 28 | 28 | 29 | 28 | 190 | 722 | Rust (27) |
| 17_n_queens | 43 | 44 | 43 | 46 | 45 | 46 | 49 | 46 | 575 | 804 | C / Rust (43) |
| 18_sieve_eratosthenes | 8 | 9 | 9 | 12 | 8 | 7 | 7 | 7 | 144 | 1127 | **Salam (7)** |
| 19_mandelbrot | 13 | 14 | 13 | 14 | 12 | 12 | 13 | 12 | 166 | 1678 | **Salam (12)** |
| 20_monte_carlo_pi | 32 | 33 | 17 | 38 | 17 | 15 | 32 | 15 | 394 | 4765 | **Salam (15)** |
| 21_coin_change_dp | 3 | 5 | 4 | 5 | 4 | 4 | 4 | 4 | 21 | 152 | C (3) |
| 22_knapsack_01 | 6 | 7 | 6 | 8 | 7 | 8 | 7 | 8 | 136 | 1750 | C / Rust (6) |
| 23_caesar_cipher | 17 | 18 | 14 | 24 | 14 | 11 | 20 | 11 | 106 | 1449 | **Salam (11)** |
| 24_merge_sort | 33 | 33 | 35 | 38 | 33 | 35 | 37 | 35 | 328 | 1072 | **C / C++ / Salam-l (33)** |
| 25_palindrome_count | 15 | 16 | 15 | 18 | 14 | 15 | 14 | 15 | 371 | 2205 | **Salam (14)** |
| 26_ackermann | 2 | 3 | 2 | 4 | 2 | 2 | 2 | 2 | 13 | 29 | **C / Rust / Salam (2)** |
| 27_edit_distance | 8 | 9 | 10 | 12 | 8 | 7 | 8 | 7 | 330 | 3203 | **Salam (7)** |
| 28_prime_factorization | 1117 | 1118 | 970 | 1106 | 969 | 954 | 1117 | 954 | 6197 | 69560 | **Salam (954)** |
| 29_dot_product | 40 | 42 | 43 | 44 | 41 | 34 | 40 | 33 | 276 | 3709 | **Salam-t (33)** |
| 30_heap_sort | 37 | 37 | 41 | 49 | 40 | 38 | 37 | 38 | 679 | 1497 | **C / C++ / Salam-g (37)** |
| 31_binary_search_stress | 1030 | 1057 | 1076 | 1051 | 1045 | 1072 | 1147 | 1095 | 7127 | 34753 | C (1030) |
| 32_longest_increasing_subsequence | 16 | 17 | 12 | 14 | 12 | 13 | 16 | 13 | 314 | 3139 | **Rust / Salam-l (12)** |
| 33_subset_sum_reachability | 20 | 21 | 22 | 20 | 20 | 22 | 22 | 22 | 384 | 3157 | **C / Go / Salam-l (20)** |
| 34_counting_sort | 42 | 43 | 33 | 46 | 33 | 32 | 44 | 32 | 329 | 3224 | **Salam (32)** |
| 35_run_length_stats | 10 | 10 | 9 | 10 | 9 | 9 | 10 | 9 | 158 | 1062 | **Rust / Salam (9)** |
| 36_array_rotation_reversal | 36 | 39 | 39 | 40 | 37 | 37 | 37 | 37 | 266 | 1301 | C (36) |
| 37_sqrt_decomposition | 20 | 20 | 20 | 39 | 19 | 19 | 22 | 19 | 381 | 1596 | **Salam (19)** |
| 38_game_of_life | 12 | 13 | 39 | 59 | 11 | 9 | 11 | 9 | 1407 | 10596 | **Salam (9)** |
| 39_trapezoidal_integration | 15 | 16 | 16 | 18 | 16 | 15 | 15 | 15 | 599 | 3835 | **C / Salam (15)** |
| 40_matrix_stdlib_matmul | 54 | 56 | 93 | 91 | 16 | 16 | 16 | 16 | 1623 | 161 | **Salam (16)** |
| 41_matrix_stdlib_smallops | 6 | 7 | 8 | 24 | 51 | 24 | 72 | 24 | 606 | 1898 | C (6) |
| 42_tensor_stdlib_matmul | 55 | 56 | 94 | 91 | 8 | 8 | 8 | 8 | 1622 | 163 | **Salam (8)** |
| 43_vector_collections | 156 | 146 | 139 | 120 | 153 | 53 | 161 | 52 | 570 | 958 | **Salam-t (52)** |
| 44_hashmap_collections | 1028 | 520 | 1098 | 1678 | 344 | 329 | 347 | 345 | 288 | 1754 | PHP (288) |
| 45_hashmap_string_keys | 245 | 251 | 306 | 185 | 145 | 126 | 212 | 135 | 108 | 444 | PHP (108) |
| 46_hashmap_string_keys_prealloc | 167 | 213 | 241 | 228 | 111 | 105 | 145 | 99 | 110 | 339 | **Salam-t (99)** |
| 47_array_huge_iteration | 165 | 180 | 151 | 210 | 145 | 158 | 182 | 171 | 1352 | 8845 | **Salam-l (145)** |
| 48_vector_int_huge | 106 | 177 | 104 | 270 | 103 | 125 | 117 | 125 | 1916 | 7337 | **Salam-l (103)** |
| 49_vector_string | 320 | 214 | 240 | 229 | 251 | 220 | 358 | 220 | 568 | 1461 | C++ (214) |
| 50_hashmap_int_huge | 387 | 375 | 794 | 930 | 269 | 245 | 271 | 231 | 669 | 3132 | **Salam-t (231)** |
| 51_hashmap_churn | 388 | 343 | 451 | 841 | 203 | 218 | 205 | 207 | 594 | 2730 | **Salam-l (203)** |
| 52_hashmap_string_huge | 1065 | 1304 | 1031 | 992 | 1092 | 1161 | 1406 | 1258 | 868 | 1731 | PHP (868) |
| 53_word_frequency | 292 | 463 | 375 | 288 | 378 | 422 | 435 | 413 | 869 | 2165 | Go (288) |

Bold marks rows where a Salam backend is the fastest or tied for fastest.

### Top 10 fastest programs in Salam-l

Where the LLVM backend (`-O3`) does best **relative to the fastest non-Salam
entry on the same program**: sorted by `vs best other` (Salam-l's minimum
divided by that language's), lowest ratio first. Under 1.00x means Salam-l
wins the row outright. Absolute ms are shown but are not the sort key, since
they mostly track how big each program's workload is.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 42_tensor_stdlib_matmul | 8 | C (55) | 0.15x |
| 2 | 40_matrix_stdlib_matmul | 16 | C (54) | 0.30x |
| 3 | 51_hashmap_churn | 203 | C++ (343) | 0.59x |
| 4 | 50_hashmap_int_huge | 269 | C++ (375) | 0.72x |
| 5 | 38_game_of_life | 11 | C (12) | 0.92x |
| 6 | 19_mandelbrot | 12 | C (13) | 0.92x |
| 7 | 25_palindrome_count | 14 | C (15) | 0.93x |
| 8 | 37_sqrt_decomposition | 19 | C (20) | 0.95x |
| 9 | 47_array_huge_iteration | 145 | Rust (151) | 0.96x |
| 10 | 48_vector_int_huge | 103 | Rust (104) | 0.99x |

### Top 20 slowest programs in Salam-l

The same ranking inverted: the programs where Salam-l gives up the most
against the best other language, worst ratio first. These are the ones worth
profiling. Ranked over the 53 programs that have both a Salam-l and a
non-Salam timing.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 41_matrix_stdlib_smallops | 51 | C (6) | 8.50x |
| 2 | 45_hashmap_string_keys | 145 | PHP (108) | 1.34x |
| 3 | 21_coin_change_dp | 4 | C (3) | 1.33x |
| 4 | 53_word_frequency | 378 | Go (288) | 1.31x |
| 5 | 43_vector_collections | 153 | Go (120) | 1.27x |
| 6 | 52_hashmap_string_huge | 1092 | PHP (868) | 1.26x |
| 7 | 08_digit_sum | 5 | C (4) | 1.25x |
| 8 | 01_fib_recursive | 5 | C (4) | 1.25x |
| 9 | 44_hashmap_collections | 344 | PHP (288) | 1.19x |
| 10 | 49_vector_string | 251 | C++ (214) | 1.17x |
| 11 | 22_knapsack_01 | 7 | C (6) | 1.17x |
| 12 | 11_loop_count | 7 | C (6) | 1.17x |
| 13 | 09_perfect_numbers | 10 | Rust (9) | 1.11x |
| 14 | 14_lcg_random | 23 | C (21) | 1.10x |
| 15 | 30_heap_sort | 40 | C (37) | 1.08x |
| 16 | 05_sum_mod | 14 | C (13) | 1.08x |
| 17 | 39_trapezoidal_integration | 16 | C (15) | 1.07x |
| 18 | 06_gcd_sum | 17 | Rust (16) | 1.06x |
| 19 | 02_fib_iterative | 22 | C (21) | 1.05x |
| 20 | 17_n_queens | 45 | C (43) | 1.05x |

## Summary

Taking the **best Salam backend per program** against the best of the other
compiled languages (C / C++ / Rust / Go):

- **Fastest outright (25):** 01_fib_recursive, 05_sum_mod, 10_pi_leibniz, 12_hello_print, 13_array_rw, 14_lcg_random, 18_sieve_eratosthenes, 19_mandelbrot, 20_monte_carlo_pi, 23_caesar_cipher, 25_palindrome_count, 27_edit_distance, 28_prime_factorization, 29_dot_product, 34_counting_sort, 37_sqrt_decomposition, 38_game_of_life, 40_matrix_stdlib_matmul, 42_tensor_stdlib_matmul, 43_vector_collections, 46_hashmap_string_keys_prealloc, 47_array_huge_iteration, 48_vector_int_huge, 50_hashmap_int_huge, 51_hashmap_churn.
- **Tied for fastest (16):** 02_fib_iterative, 03_primes_count, 04_collatz, 06_gcd_sum, 07_pow_mod, 08_digit_sum, 09_perfect_numbers, 11_loop_count, 15_matrix_mult, 24_merge_sort, 26_ackermann, 30_heap_sort, 32_longest_increasing_subsequence, 33_subset_sum_reachability, 35_run_length_stats, 39_trapezoidal_integration.
- **Trailing the fastest (12):** 16_quicksort (+1 vs Rust); 17_n_queens (+2 vs C/Rust); 21_coin_change_dp (+1 vs C); 22_knapsack_01 (+1 vs C/Rust); 31_binary_search_stress (+15 vs C); 36_array_rotation_reversal (+1 vs C); 41_matrix_stdlib_smallops (+18 vs C); 44_hashmap_collections (+41 vs PHP); 45_hashmap_string_keys (+18 vs PHP); 49_vector_string (+6 vs C++); 52_hashmap_string_huge (+224 vs PHP); 53_word_frequency (+90 vs Go).

Salam matches or beats the fastest other compiled language on 41 of 53 programs.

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
