# Salam Benchmark Suite Results

56 CPU- and IO-bound programs implemented identically in C, C++, Rust, Go,
Python, PHP, and Salam. Salam is measured four ways: the LLVM backend at
`-O3`, the native x86-64 backend (`--backend=native`), the C backend compiled
by `gcc -O3`, and a plain `salam build --release` (the default, which is
the native backend on x86-64). C and C++ run at `-O3` too.

- Date: 2026-12-24T03:52:48Z (took 59 min)
- Commit: `75eb1c27`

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

- **CPU**: Intel(R) Xeon(R) Platinum 8370C CPU @ 2.80GHz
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
is how many of the 56 went into that mean: a language that fails to build
one is averaged over the rest, so two rows with different counts are not
measuring the same workload, and a row with 0 has no result at all. Lower is
faster; `vs C` and `vs Salam` express the same geomean as a multiple of C's
and of the fastest Salam backend's (Salam-n). Salam's four variants are
suffixed **-g** (C backend, `gcc -O3`), **-l** (LLVM backend, `-O3`), **-n**
(native x86-64 backend, `--release`), and **-t** (`--release` with no
backend flag; normally the same binary as **-n** on x86-64).

| Rank | Language | Geomean | vs C | vs Salam | Programs | Fastest / tied-fastest on |
|---|---|---|---|---|---|---|
| 1 | **Salam-n** | 20.64 ms | 0.66x | 1.00x | 56 / 56 | 38 / 56 |
| 2 | **Salam-t** | 20.66 ms | 0.66x | 1.00x | 56 / 56 | 35 / 56 |
| 3 | **Salam-l** | 23.67 ms | 0.75x | 1.15x | 56 / 56 | 16 / 56 |
| 4 | **Salam-g** | 28.45 ms | 0.90x | 1.38x | 56 / 56 | 11 / 56 |
| 5 | Rust | 29.82 ms | 0.95x | 1.44x | 56 / 56 | 9 / 56 |
| 6 | C | 31.50 ms | 1.00x | 1.53x | 56 / 56 | 10 / 56 |
| 7 | C++ | 32.77 ms | 1.04x | 1.59x | 56 / 56 | 2 / 56 |
| 8 | Go | 37.96 ms | 1.21x | 1.84x | 56 / 56 | 1 / 56 |
| 9 | PHP | 222.48 ms | 7.06x | 10.78x | 56 / 56 | 1 / 56 |
| 10 | Python | 945.61 ms | 30.02x | 45.81x | 56 / 56 | 0 / 56 |

```
Salam-n      ████████████████████████                        20.64 ms  0.66x C
Salam-t      ████████████████████████                        20.66 ms  0.66x C
Salam-l      ████████████████████████████                    23.67 ms  0.75x C
Salam-g      ██████████████████████████████████              28.45 ms  0.90x C
Rust         ███████████████████████████████████             29.82 ms  0.95x C
C            █████████████████████████████████████           31.50 ms  1.00x C  <- baseline
C++          ███████████████████████████████████████         32.77 ms  1.04x C
Go           █████████████████████████████████████████████   37.96 ms  1.21x C
PHP          (off scale)                                    222.48 ms  7.06x C
Python       (off scale)                                    945.61 ms  30.02x C
```

Takeaways:

- **Fastest Salam backend:** Salam-n, geomean 20.64 ms
  (0.66x C's geomean, 0.69x Rust's).
- **Salam-n is fastest or tied-fastest on the most programs** (
  38/56); see the per-program table below.
- **`salam build --release` with no backend flag** (Salam-t) is 1.00x times the
  time of the fastest Salam backend. When the native backend builds both it and
  Salam-n, a gap between them on the same program is run-to-run noise.
- **Python and PHP are 7-30x slower** than the compiled languages on
  this suite and are included for scale only.
- "Fastest / tied-fastest on" counts ties on every side (e.g. a 4-way tie
  adds 1 to all 4 languages), so the column does not sum to 56.

## Per-program results (minimum ms)

| Program | C | C++ | Rust | Go | Salam-l | Salam-n | Salam-g | Salam-t | PHP | Python | Fastest |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 01_fib_recursive | 3 | 4 | 4 | 7 | 4 | 3 | 3 | 3 | 66 | 103 | **C / Salam (3)** |
| 02_fib_iterative | 21 | 22 | 20 | 21 | 20 | 21 | 19 | 20 | 76 | 748 | **Salam-g (19)** |
| 03_primes_count | 6 | 7 | 4 | 7 | 4 | 4 | 6 | 4 | 22 | 180 | **Rust / Salam (4)** |
| 04_collatz | 6 | 7 | 5 | 8 | 5 | 4 | 5 | 4 | 65 | 400 | **Salam (4)** |
| 05_sum_mod | 13 | 14 | 13 | 14 | 13 | 10 | 13 | 11 | 40 | 472 | **Salam-n (10)** |
| 06_gcd_sum | 22 | 23 | 19 | 24 | 20 | 18 | 23 | 18 | 56 | 165 | **Salam (18)** |
| 07_pow_mod | 3 | 4 | 3 | 4 | 3 | 2 | 3 | 2 | 22 | 72 | **Salam (2)** |
| 08_digit_sum | 4 | 5 | 5 | 5 | 5 | 4 | 4 | 4 | 66 | 414 | **C / Salam (4)** |
| 09_perfect_numbers | 13 | 14 | 8 | 14 | 9 | 9 | 13 | 9 | 42 | 448 | Rust (8) |
| 10_pi_leibniz | 6 | 7 | 6 | 7 | 6 | 5 | 5 | 5 | 59 | 597 | **Salam (5)** |
| 11_loop_count | 6 | 7 | 6 | 6 | 6 | 6 | 6 | 6 | 17 | 132 | **C / Rust / Go / Salam (6)** |
| 12_hello_print | 18 | 18 | 3 | 8 | 3 | 3 | 4 | 2 | 211 | 99 | **Salam-t (2)** |
| 13_array_rw | 25 | 26 | 27 | 28 | 27 | 26 | 24 | 26 | 104 | 1086 | **Salam-g (24)** |
| 14_lcg_random | 20 | 21 | 21 | 25 | 21 | 15 | 20 | 15 | 94 | 1582 | **Salam (15)** |
| 15_matrix_mult | 7 | 8 | 5 | 12 | 5 | 5 | 7 | 5 | 228 | 1291 | **Rust / Salam (5)** |
| 16_quicksort | 29 | 30 | 28 | 30 | 27 | 28 | 30 | 28 | 183 | 648 | **Salam-l (27)** |
| 17_n_queens | 46 | 48 | 49 | 50 | 52 | 45 | 55 | 45 | 518 | 711 | **Salam (45)** |
| 18_sieve_eratosthenes | 10 | 11 | 11 | 13 | 10 | 10 | 10 | 10 | 204 | 1190 | **C / Salam (10)** |
| 19_mandelbrot | 15 | 16 | 15 | 16 | 14 | 15 | 15 | 15 | 118 | 1486 | **Salam-l (14)** |
| 20_monte_carlo_pi | 29 | 31 | 17 | 38 | 17 | 16 | 29 | 16 | 337 | 4389 | **Salam (16)** |
| 21_coin_change_dp | 3 | 4 | 3 | 4 | 3 | 3 | 3 | 3 | 20 | 129 | **C / Rust / Salam (3)** |
| 22_knapsack_01 | 5 | 6 | 5 | 8 | 6 | 4 | 6 | 4 | 140 | 1554 | **Salam (4)** |
| 23_caesar_cipher | 15 | 15 | 13 | 19 | 13 | 9 | 14 | 9 | 99 | 1347 | **Salam (9)** |
| 24_merge_sort | 33 | 33 | 34 | 38 | 25 | 25 | 37 | 25 | 329 | 947 | **Salam (25)** |
| 25_palindrome_count | 16 | 17 | 16 | 20 | 15 | 17 | 16 | 17 | 286 | 1969 | **Salam-l (15)** |
| 26_ackermann | 2 | 3 | 2 | 3 | 2 | 2 | 2 | 2 | 11 | 25 | **C / Rust / Salam (2)** |
| 27_edit_distance | 7 | 8 | 8 | 17 | 7 | 7 | 8 | 7 | 295 | 2881 | **C / Salam (7)** |
| 28_prime_factorization | 1473 | 1471 | 912 | 1458 | 911 | 895 | 1472 | 894 | 5368 | 62482 | **Salam-t (894)** |
| 29_dot_product | 38 | 39 | 41 | 40 | 40 | 28 | 38 | 28 | 306 | 3434 | **Salam (28)** |
| 30_heap_sort | 38 | 37 | 41 | 49 | 37 | 37 | 38 | 37 | 553 | 1208 | **C++ / Salam (37)** |
| 31_binary_search_stress | 1063 | 1097 | 867 | 1064 | 994 | 989 | 1094 | 991 | 4674 | 28714 | Rust (867) |
| 32_longest_increasing_subsequence | 14 | 15 | 23 | 13 | 12 | 11 | 14 | 11 | 320 | 2857 | **Salam (11)** |
| 33_subset_sum_reachability | 16 | 17 | 25 | 20 | 22 | 22 | 19 | 22 | 378 | 2957 | C (16) |
| 34_counting_sort | 36 | 38 | 28 | 43 | 29 | 28 | 37 | 28 | 281 | 2885 | **Rust / Salam (28)** |
| 35_run_length_stats | 8 | 9 | 7 | 10 | 7 | 6 | 9 | 6 | 133 | 983 | **Salam (6)** |
| 36_array_rotation_reversal | 34 | 36 | 35 | 36 | 35 | 33 | 33 | 32 | 274 | 1045 | **Salam-t (32)** |
| 37_sqrt_decomposition | 16 | 16 | 17 | 35 | 17 | 16 | 19 | 17 | 407 | 1367 | **C / C++ / Salam-n (16)** |
| 38_game_of_life | 12 | 13 | 35 | 53 | 9 | 8 | 10 | 8 | 1183 | 9776 | **Salam (8)** |
| 39_trapezoidal_integration | 17 | 18 | 15 | 18 | 15 | 17 | 17 | 17 | 417 | 3289 | **Rust / Salam-l (15)** |
| 40_matrix_stdlib_matmul | 42 | 48 | 80 | 97 | 15 | 15 | 15 | 15 | 2178 | 146 | **Salam (15)** |
| 41_matrix_stdlib_smallops | 5 | 6 | 6 | 23 | 46 | 17 | 57 | 17 | 591 | 1726 | C (5) |
| 42_tensor_stdlib_matmul | 42 | 48 | 79 | 97 | 8 | 8 | 7 | 7 | 2262 | 143 | **Salam (7)** |
| 43_vector_collections | 151 | 142 | 136 | 67 | 143 | 46 | 146 | 47 | 501 | 770 | **Salam-n (46)** |
| 44_hashmap_collections | 1025 | 467 | 716 | 1051 | 339 | 326 | 347 | 321 | 256 | 1384 | PHP (256) |
| 45_hashmap_string_keys | 210 | 189 | 260 | 165 | 170 | 82 | 247 | 83 | 97 | 329 | **Salam-n (82)** |
| 46_hashmap_string_keys_prealloc | 150 | 151 | 175 | 165 | 114 | 64 | 152 | 65 | 97 | 272 | **Salam-n (64)** |
| 47_array_huge_iteration | 188 | 190 | 187 | 198 | 186 | 186 | 192 | 182 | 2579 | 10388 | **Salam-t (182)** |
| 48_vector_int_huge | 105 | 159 | 98 | 207 | 101 | 78 | 111 | 79 | 1795 | 6083 | **Salam-n (78)** |
| 49_vector_string | 304 | 201 | 231 | 224 | 240 | 174 | 356 | 174 | 520 | 1208 | **Salam (174)** |
| 50_hashmap_int_huge | 351 | 439 | 566 | 723 | 212 | 211 | 238 | 214 | 1060 | 3970 | **Salam-n (211)** |
| 51_hashmap_churn | 406 | 449 | 293 | 487 | 176 | 168 | 193 | 167 | 805 | 2944 | **Salam-t (167)** |
| 52_hashmap_string_huge | 884 | 923 | 807 | 776 | 650 | 518 | 866 | 536 | 528 | 1373 | **Salam-n (518)** |
| 53_word_frequency | 287 | 353 | 335 | 245 | 243 | 201 | 319 | 204 | 665 | 1875 | **Salam-n (201)** |
| 54_print_lines | 98 | 102 | 39 | 45 | 6 | 6 | 48 | 6 | 96 | 247 | **Salam (6)** |
| 55_print_no_newline | 76 | 64 | 23 | 40 | 6 | 5 | 15 | 5 | 78 | 274 | **Salam (5)** |
| 56_number_convert | 441 | 95 | 309 | 175 | 63 | 68 | 273 | 68 | 478 | 774 | **Salam-l (63)** |

Bold marks rows where a Salam backend is the fastest or tied for fastest.

### Top 10 fastest programs in Salam-l

Where the LLVM backend (`-O3`) does best **relative to the fastest non-Salam
entry on the same program**: sorted by `vs best other` (Salam-l's minimum
divided by that language's), lowest ratio first. Under 1.00x means Salam-l
wins the row outright. Absolute ms are shown but are not the sort key, since
they mostly track how big each program's workload is.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 54_print_lines | 6 | Rust (39) | 0.15x |
| 2 | 42_tensor_stdlib_matmul | 8 | C (42) | 0.19x |
| 3 | 55_print_no_newline | 6 | Rust (23) | 0.26x |
| 4 | 40_matrix_stdlib_matmul | 15 | C (42) | 0.36x |
| 5 | 51_hashmap_churn | 176 | Rust (293) | 0.60x |
| 6 | 50_hashmap_int_huge | 212 | C (351) | 0.60x |
| 7 | 56_number_convert | 63 | C++ (95) | 0.66x |
| 8 | 38_game_of_life | 9 | C (12) | 0.75x |
| 9 | 24_merge_sort | 25 | C (33) | 0.76x |
| 10 | 32_longest_increasing_subsequence | 12 | Go (13) | 0.92x |

### Top 20 slowest programs in Salam-l

The same ranking inverted: the programs where Salam-l gives up the most
against the best other language, worst ratio first. These are the ones worth
profiling. Ranked over the 56 programs that have both a Salam-l and a
non-Salam timing.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 41_matrix_stdlib_smallops | 46 | C (5) | 9.20x |
| 2 | 43_vector_collections | 143 | Go (67) | 2.13x |
| 3 | 45_hashmap_string_keys | 170 | PHP (97) | 1.75x |
| 4 | 33_subset_sum_reachability | 22 | C (16) | 1.38x |
| 5 | 01_fib_recursive | 4 | C (3) | 1.33x |
| 6 | 44_hashmap_collections | 339 | PHP (256) | 1.32x |
| 7 | 08_digit_sum | 5 | C (4) | 1.25x |
| 8 | 52_hashmap_string_huge | 650 | PHP (528) | 1.23x |
| 9 | 22_knapsack_01 | 6 | C (5) | 1.20x |
| 10 | 49_vector_string | 240 | C++ (201) | 1.19x |
| 11 | 46_hashmap_string_keys_prealloc | 114 | PHP (97) | 1.18x |
| 12 | 31_binary_search_stress | 994 | Rust (867) | 1.15x |
| 13 | 17_n_queens | 52 | C (46) | 1.13x |
| 14 | 09_perfect_numbers | 9 | Rust (8) | 1.13x |
| 15 | 13_array_rw | 27 | C (25) | 1.08x |
| 16 | 37_sqrt_decomposition | 17 | C (16) | 1.06x |
| 17 | 29_dot_product | 40 | C (38) | 1.05x |
| 18 | 06_gcd_sum | 20 | Rust (19) | 1.05x |
| 19 | 14_lcg_random | 21 | C (20) | 1.05x |
| 20 | 34_counting_sort | 29 | Rust (28) | 1.04x |

## Summary

Taking the **best Salam backend per program** against the best of the other
compiled languages (C / C++ / Rust / Go):

- **Fastest outright (38):** 02_fib_iterative, 04_collatz, 05_sum_mod, 06_gcd_sum, 07_pow_mod, 10_pi_leibniz, 12_hello_print, 13_array_rw, 14_lcg_random, 16_quicksort, 17_n_queens, 19_mandelbrot, 20_monte_carlo_pi, 22_knapsack_01, 23_caesar_cipher, 24_merge_sort, 25_palindrome_count, 28_prime_factorization, 29_dot_product, 32_longest_increasing_subsequence, 35_run_length_stats, 36_array_rotation_reversal, 38_game_of_life, 40_matrix_stdlib_matmul, 42_tensor_stdlib_matmul, 43_vector_collections, 45_hashmap_string_keys, 46_hashmap_string_keys_prealloc, 47_array_huge_iteration, 48_vector_int_huge, 49_vector_string, 50_hashmap_int_huge, 51_hashmap_churn, 52_hashmap_string_huge, 53_word_frequency, 54_print_lines, 55_print_no_newline, 56_number_convert.
- **Tied for fastest (13):** 01_fib_recursive, 03_primes_count, 08_digit_sum, 11_loop_count, 15_matrix_mult, 18_sieve_eratosthenes, 21_coin_change_dp, 26_ackermann, 27_edit_distance, 30_heap_sort, 34_counting_sort, 37_sqrt_decomposition, 39_trapezoidal_integration.
- **Trailing the fastest (5):** 09_perfect_numbers (+1 vs Rust); 31_binary_search_stress (+122 vs Rust); 33_subset_sum_reachability (+3 vs C); 41_matrix_stdlib_smallops (+12 vs C); 44_hashmap_collections (+65 vs PHP).

Salam matches or beats the fastest other compiled language on 51 of 56 programs.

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
