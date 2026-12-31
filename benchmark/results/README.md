# Salam Benchmark Suite Results

57 CPU- and IO-bound programs implemented identically in C, C++, Rust, Go,
Python, PHP, and Salam. Salam is measured four ways: the LLVM backend at
`-O3`, the native x86-64 backend (`--backend=native`), the C backend compiled
by `gcc -O3`, and a plain `salam build --release` (the default, which is
the native backend on x86-64). C and C++ run at `-O3` too.

- Date: 2026-12-31T01:33:54Z (took 36 min)
- Commit: `d3f0fa74`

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

- **CPU**: AMD EPYC 9V45 96-Core Processor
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
| 1 | **Salam-t** | 14.46 ms | 0.66x | 1.00x | 57 / 57 | 41 / 57 |
| 2 | **Salam-n** | 14.51 ms | 0.66x | 1.00x | 57 / 57 | 32 / 57 |
| 3 | **Salam-l** | 17.01 ms | 0.77x | 1.18x | 57 / 57 | 20 / 57 |
| 4 | **Salam-g** | 19.72 ms | 0.90x | 1.36x | 57 / 57 | 13 / 57 |
| 5 | Rust | 21.20 ms | 0.96x | 1.47x | 57 / 57 | 13 / 57 |
| 6 | C | 21.98 ms | 1.00x | 1.52x | 57 / 57 | 12 / 57 |
| 7 | C++ | 23.29 ms | 1.06x | 1.61x | 57 / 57 | 3 / 57 |
| 8 | Go | 25.15 ms | 1.14x | 1.74x | 57 / 57 | 0 / 57 |
| 9 | PHP | 133.09 ms | 6.06x | 9.20x | 57 / 57 | 2 / 57 |
| 10 | Python | 545.60 ms | 24.82x | 37.72x | 57 / 57 | 0 / 57 |

```
Salam-t      ██████████████████████████                      14.46 ms  0.66x C
Salam-n      ██████████████████████████                      14.51 ms  0.66x C
Salam-l      ██████████████████████████████                  17.01 ms  0.77x C
Salam-g      ███████████████████████████████████             19.72 ms  0.90x C
Rust         ██████████████████████████████████████          21.20 ms  0.96x C
C            ███████████████████████████████████████         21.98 ms  1.00x C  <- baseline
C++          ██████████████████████████████████████████      23.29 ms  1.06x C
Go           █████████████████████████████████████████████   25.15 ms  1.14x C
PHP          (off scale)                                    133.09 ms  6.06x C
Python       (off scale)                                    545.60 ms  24.82x C
```

Takeaways:

- **Fastest Salam backend:** Salam-t, geomean 14.46 ms
  (0.66x C's geomean, 0.68x Rust's).
- **Salam-t is fastest or tied-fastest on the most programs** (
  41/57); see the per-program table below.
- **Python and PHP are 6-25x slower** than the compiled languages on
  this suite and are included for scale only.
- "Fastest / tied-fastest on" counts ties on every side (e.g. a 4-way tie
  adds 1 to all 4 languages), so the column does not sum to 57.

## Per-program results (minimum ms)

| Program | C | C++ | Rust | Go | Salam-l | Salam-n | Salam-g | Salam-t | PHP | Python | Fastest |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 01_fib_recursive | 2 | 3 | 3 | 5 | 3 | 2 | 2 | 2 | 37 | 61 | **C / Salam (2)** |
| 02_fib_iterative | 16 | 17 | 16 | 16 | 16 | 15 | 15 | 15 | 38 | 415 | **Salam (15)** |
| 03_primes_count | 4 | 5 | 4 | 5 | 4 | 3 | 4 | 3 | 14 | 104 | **Salam (3)** |
| 04_collatz | 4 | 5 | 4 | 6 | 4 | 4 | 4 | 3 | 41 | 226 | **Salam-t (3)** |
| 05_sum_mod | 10 | 10 | 10 | 10 | 10 | 8 | 10 | 8 | 21 | 255 | **Salam (8)** |
| 06_gcd_sum | 14 | 16 | 13 | 15 | 13 | 13 | 14 | 13 | 33 | 95 | **Rust / Salam (13)** |
| 07_pow_mod | 2 | 3 | 2 | 3 | 2 | 2 | 2 | 2 | 15 | 44 | **C / Rust / Salam (2)** |
| 08_digit_sum | 3 | 4 | 3 | 4 | 3 | 3 | 3 | 3 | 37 | 237 | **C / Rust / Salam (3)** |
| 09_perfect_numbers | 8 | 8 | 7 | 9 | 7 | 7 | 8 | 7 | 25 | 256 | **Rust / Salam (7)** |
| 10_pi_leibniz | 4 | 5 | 5 | 5 | 4 | 4 | 4 | 4 | 35 | 338 | **C / Salam (4)** |
| 11_loop_count | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 4 | 10 | 74 | **Salam-t (4)** |
| 12_hello_print | 14 | 13 | 2 | 5 | 2 | 2 | 2 | 2 | 324 | 69 | **Rust / Salam (2)** |
| 13_array_rw | 19 | 21 | 20 | 21 | 21 | 20 | 18 | 19 | 54 | 614 | **Salam-g (18)** |
| 14_lcg_random | 15 | 16 | 17 | 19 | 16 | 12 | 15 | 12 | 50 | 892 | **Salam (12)** |
| 15_matrix_mult | 6 | 6 | 4 | 7 | 4 | 4 | 6 | 4 | 115 | 754 | **Rust / Salam (4)** |
| 16_quicksort | 24 | 24 | 22 | 23 | 23 | 23 | 25 | 22 | 137 | 348 | **Rust / Salam-t (22)** |
| 17_n_queens | 36 | 37 | 38 | 39 | 38 | 34 | 41 | 35 | 320 | 506 | **Salam-n (34)** |
| 18_sieve_eratosthenes | 5 | 6 | 6 | 7 | 5 | 5 | 5 | 5 | 114 | 622 | **C / Salam (5)** |
| 19_mandelbrot | 8 | 9 | 8 | 9 | 8 | 8 | 8 | 9 | 74 | 855 | **C / Rust / Salam (8)** |
| 20_monte_carlo_pi | 23 | 23 | 12 | 28 | 12 | 11 | 23 | 11 | 216 | 2568 | **Salam (11)** |
| 21_coin_change_dp | 3 | 3 | 3 | 4 | 3 | 3 | 3 | 3 | 13 | 74 | **C / C++ / Rust / Salam (3)** |
| 22_knapsack_01 | 3 | 4 | 4 | 6 | 4 | 3 | 4 | 3 | 75 | 876 | **C / Salam (3)** |
| 23_caesar_cipher | 11 | 11 | 10 | 13 | 10 | 8 | 11 | 8 | 60 | 799 | **Salam (8)** |
| 24_merge_sort | 27 | 26 | 27 | 30 | 19 | 18 | 30 | 17 | 201 | 537 | **Salam-t (17)** |
| 25_palindrome_count | 10 | 10 | 10 | 13 | 9 | 10 | 10 | 10 | 176 | 1172 | **Salam-l (9)** |
| 26_ackermann | 2 | 2 | 2 | 3 | 2 | 2 | 2 | 2 | 9 | 20 | **C / C++ / Rust / Salam (2)** |
| 27_edit_distance | 8 | 9 | 9 | 10 | 5 | 6 | 6 | 6 | 171 | 1674 | **Salam-l (5)** |
| 28_prime_factorization | 861 | 862 | 718 | 810 | 712 | 697 | 825 | 704 | 3023 | 35396 | **Salam-n (697)** |
| 29_dot_product | 31 | 31 | 31 | 32 | 30 | 23 | 31 | 23 | 152 | 1911 | **Salam (23)** |
| 30_heap_sort | 30 | 30 | 31 | 39 | 29 | 28 | 30 | 27 | 322 | 658 | **Salam-t (27)** |
| 31_binary_search_stress | 724 | 726 | 580 | 701 | 660 | 681 | 706 | 663 | 2722 | 16862 | Rust (580) |
| 32_longest_increasing_subsequence | 9 | 10 | 10 | 10 | 9 | 7 | 9 | 7 | 169 | 1596 | **Salam (7)** |
| 33_subset_sum_reachability | 9 | 10 | 16 | 12 | 16 | 10 | 10 | 11 | 197 | 1534 | C (9) |
| 34_counting_sort | 28 | 29 | 21 | 30 | 20 | 21 | 27 | 20 | 156 | 1603 | **Salam (20)** |
| 35_run_length_stats | 6 | 6 | 5 | 6 | 5 | 4 | 5 | 4 | 73 | 561 | **Salam (4)** |
| 36_array_rotation_reversal | 27 | 28 | 26 | 27 | 26 | 26 | 26 | 25 | 151 | 626 | **Salam-t (25)** |
| 37_sqrt_decomposition | 16 | 15 | 13 | 27 | 13 | 13 | 16 | 13 | 207 | 730 | **Rust / Salam (13)** |
| 38_game_of_life | 8 | 8 | 20 | 29 | 6 | 5 | 6 | 5 | 763 | 5642 | **Salam (5)** |
| 39_trapezoidal_integration | 10 | 12 | 9 | 11 | 9 | 10 | 10 | 10 | 251 | 1885 | **Rust / Salam-l (9)** |
| 40_matrix_stdlib_matmul | 35 | 36 | 53 | 42 | 12 | 11 | 11 | 11 | 843 | 92 | **Salam (11)** |
| 41_matrix_stdlib_smallops | 4 | 4 | 5 | 13 | 25 | 8 | 36 | 8 | 310 | 983 | C / C++ (4) |
| 42_tensor_stdlib_matmul | 35 | 36 | 55 | 43 | 6 | 6 | 6 | 6 | 839 | 93 | **Salam (6)** |
| 43_vector_collections | 111 | 106 | 100 | 39 | 106 | 31 | 107 | 30 | 346 | 483 | **Salam-t (30)** |
| 44_hashmap_collections | 506 | 356 | 527 | 630 | 214 | 208 | 222 | 209 | 165 | 900 | PHP (165) |
| 45_hashmap_string_keys | 118 | 105 | 143 | 87 | 101 | 43 | 127 | 44 | 64 | 198 | **Salam-n (43)** |
| 46_hashmap_string_keys_prealloc | 92 | 105 | 113 | 97 | 73 | 41 | 94 | 40 | 71 | 182 | **Salam-t (40)** |
| 47_array_huge_iteration | 74 | 74 | 63 | 78 | 62 | 63 | 66 | 60 | 911 | 6089 | **Salam-t (60)** |
| 48_vector_int_huge | 76 | 129 | 73 | 146 | 68 | 49 | 77 | 47 | 1116 | 3848 | **Salam-t (47)** |
| 49_vector_string | 188 | 129 | 145 | 131 | 144 | 108 | 200 | 106 | 319 | 699 | **Salam-t (106)** |
| 50_hashmap_int_huge | 267 | 310 | 453 | 510 | 167 | 176 | 206 | 172 | 352 | 1642 | **Salam-l (167)** |
| 51_hashmap_churn | 281 | 232 | 167 | 263 | 108 | 105 | 126 | 112 | 303 | 1413 | **Salam-n (105)** |
| 52_hashmap_string_huge | 778 | 963 | 681 | 546 | 525 | 393 | 750 | 412 | 389 | 1027 | PHP (389) |
| 53_word_frequency | 152 | 198 | 164 | 124 | 136 | 113 | 184 | 112 | 276 | 1139 | **Salam-t (112)** |
| 54_print_lines | 57 | 62 | 25 | 26 | 5 | 5 | 29 | 5 | 60 | 153 | **Salam (5)** |
| 55_print_no_newline | 46 | 41 | 14 | 26 | 4 | 4 | 9 | 4 | 47 | 226 | **Salam (4)** |
| 56_number_convert | 271 | 60 | 168 | 98 | 40 | 40 | 156 | 39 | 295 | 451 | **Salam-t (39)** |
| 57_tensor_stdlib_conv | 12 | 20 | 25 | 42 | 33 | 18 | 34 | 18 | 995 | 197 | C (12) |

Bold marks rows where a Salam backend is the fastest or tied for fastest.

### Top 10 fastest programs in Salam-l

Where the LLVM backend (`-O3`) does best **relative to the fastest non-Salam
entry on the same program**: sorted by `vs best other` (Salam-l's minimum
divided by that language's), lowest ratio first. Under 1.00x means Salam-l
wins the row outright. Absolute ms are shown but are not the sort key, since
they mostly track how big each program's workload is.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 42_tensor_stdlib_matmul | 6 | C (35) | 0.17x |
| 2 | 54_print_lines | 5 | Rust (25) | 0.20x |
| 3 | 55_print_no_newline | 4 | Rust (14) | 0.29x |
| 4 | 40_matrix_stdlib_matmul | 12 | C (35) | 0.34x |
| 5 | 27_edit_distance | 5 | C (8) | 0.63x |
| 6 | 50_hashmap_int_huge | 167 | C (267) | 0.63x |
| 7 | 51_hashmap_churn | 108 | Rust (167) | 0.65x |
| 8 | 56_number_convert | 40 | C++ (60) | 0.67x |
| 9 | 24_merge_sort | 19 | C++ (26) | 0.73x |
| 10 | 38_game_of_life | 6 | C (8) | 0.75x |

### Top 20 slowest programs in Salam-l

The same ranking inverted: the programs where Salam-l gives up the most
against the best other language, worst ratio first. These are the ones worth
profiling. Ranked over the 57 programs that have both a Salam-l and a
non-Salam timing.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 41_matrix_stdlib_smallops | 25 | C (4) | 6.25x |
| 2 | 57_tensor_stdlib_conv | 33 | C (12) | 2.75x |
| 3 | 43_vector_collections | 106 | Go (39) | 2.72x |
| 4 | 33_subset_sum_reachability | 16 | C (9) | 1.78x |
| 5 | 45_hashmap_string_keys | 101 | PHP (64) | 1.58x |
| 6 | 01_fib_recursive | 3 | C (2) | 1.50x |
| 7 | 52_hashmap_string_huge | 525 | PHP (389) | 1.35x |
| 8 | 22_knapsack_01 | 4 | C (3) | 1.33x |
| 9 | 44_hashmap_collections | 214 | PHP (165) | 1.30x |
| 10 | 31_binary_search_stress | 660 | Rust (580) | 1.14x |
| 11 | 49_vector_string | 144 | C++ (129) | 1.12x |
| 12 | 13_array_rw | 21 | C (19) | 1.11x |
| 13 | 53_word_frequency | 136 | Go (124) | 1.10x |
| 14 | 14_lcg_random | 16 | C (15) | 1.07x |
| 15 | 17_n_queens | 38 | C (36) | 1.06x |
| 16 | 16_quicksort | 23 | Rust (22) | 1.05x |
| 17 | 46_hashmap_string_keys_prealloc | 73 | PHP (71) | 1.03x |
| 18 | 36_array_rotation_reversal | 26 | Rust (26) | 1.00x |
| 19 | 02_fib_iterative | 16 | C (16) | 1.00x |
| 20 | 06_gcd_sum | 13 | Rust (13) | 1.00x |

## Summary

Taking the **best Salam backend per program** against the best of the other
compiled languages (C / C++ / Rust / Go):

- **Fastest outright (35):** 02_fib_iterative, 03_primes_count, 04_collatz, 05_sum_mod, 11_loop_count, 13_array_rw, 14_lcg_random, 17_n_queens, 20_monte_carlo_pi, 23_caesar_cipher, 24_merge_sort, 25_palindrome_count, 27_edit_distance, 28_prime_factorization, 29_dot_product, 30_heap_sort, 32_longest_increasing_subsequence, 34_counting_sort, 35_run_length_stats, 36_array_rotation_reversal, 38_game_of_life, 40_matrix_stdlib_matmul, 42_tensor_stdlib_matmul, 43_vector_collections, 45_hashmap_string_keys, 46_hashmap_string_keys_prealloc, 47_array_huge_iteration, 48_vector_int_huge, 49_vector_string, 50_hashmap_int_huge, 51_hashmap_churn, 53_word_frequency, 54_print_lines, 55_print_no_newline, 56_number_convert.
- **Tied for fastest (16):** 01_fib_recursive, 06_gcd_sum, 07_pow_mod, 08_digit_sum, 09_perfect_numbers, 10_pi_leibniz, 12_hello_print, 15_matrix_mult, 16_quicksort, 18_sieve_eratosthenes, 19_mandelbrot, 21_coin_change_dp, 22_knapsack_01, 26_ackermann, 37_sqrt_decomposition, 39_trapezoidal_integration.
- **Trailing the fastest (6):** 31_binary_search_stress (+80 vs Rust); 33_subset_sum_reachability (+1 vs C); 41_matrix_stdlib_smallops (+4 vs C/C++); 44_hashmap_collections (+43 vs PHP); 52_hashmap_string_huge (+4 vs PHP); 57_tensor_stdlib_conv (+6 vs C).

Salam matches or beats the fastest other compiled language on 51 of 57 programs.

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
