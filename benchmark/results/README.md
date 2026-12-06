# Salam Benchmark Suite Results

46 CPU- and IO-bound programs implemented identically in C, C++, Rust, Go,
Python, PHP, and Salam. Salam is measured four ways: the LLVM backend at
`-O3`, the native x86-64 backend (`--backend=native`), the C backend compiled
by `gcc -O3`, and the default `tcc` toolchain (no optimizer) as the
out-of-the-box reference. C and C++ run at `-O3` too.

- Date: 2026-12-06T18:16:08Z (took 38 min)
- Commit: `e417c353`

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
and of the fastest Salam backend's (Salam-t). Salam's four variants are
suffixed **-g** (C backend, `gcc -O3`), **-l** (LLVM backend, `-O3`), **-n**
(native x86-64 backend, `--release`), and **-t** (C backend, `tcc`, no
optimizer, the out-of-the-box default).

| Rank | Language | Geomean | vs C | vs Salam | Programs | Fastest / tied-fastest on |
|---|---|---|---|---|---|---|
| 1 | **Salam-t** | 12.30 ms | 0.87x | 1.00x | 42 / 46 | 25 / 46 |
| 2 | **Salam-n** | 12.30 ms | 0.87x | 1.00x | 42 / 46 | 25 / 46 |
| 3 | **Salam-l** | 12.64 ms | 0.90x | 1.03x | 42 / 46 | 22 / 46 |
| 4 | **Salam-g** | 13.52 ms | 0.96x | 1.10x | 42 / 46 | 12 / 46 |
| 5 | C | 14.07 ms | 1.00x | 1.14x | 42 / 46 | 18 / 46 |
| 6 | Rust | 14.07 ms | 1.00x | 1.14x | 42 / 46 | 14 / 46 |
| 7 | C++ | 15.63 ms | 1.11x | 1.27x | 42 / 46 | 2 / 46 |
| 8 | Go | 18.44 ms | 1.31x | 1.50x | 42 / 46 | 0 / 46 |
| 9 | PHP | 161.27 ms | 11.46x | 13.11x | 42 / 46 | 0 / 46 |
| 10 | Python | 742.42 ms | 52.76x | 60.36x | 42 / 46 | 0 / 46 |

```
Salam-t      ██████████████████████████████                  12.30 ms  0.87x C
Salam-n      ██████████████████████████████                  12.30 ms  0.87x C
Salam-l      ███████████████████████████████                 12.64 ms  0.90x C
Salam-g      █████████████████████████████████               13.52 ms  0.96x C
C            ██████████████████████████████████              14.07 ms  1.00x C  <- baseline
Rust         ██████████████████████████████████              14.07 ms  1.00x C
C++          ██████████████████████████████████████          15.63 ms  1.11x C
Go           █████████████████████████████████████████████   18.44 ms  1.31x C
PHP          (off scale)                                    161.27 ms  11.46x C
Python       (off scale)                                    742.42 ms  52.76x C
```

Takeaways:

- **Fastest Salam backend:** Salam-t, geomean 12.30 ms
  (0.87x C's geomean, 0.87x Rust's).
- **Salam-t is fastest or tied-fastest on the most programs** (
  25/46); see the per-program table below.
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
| 01_fib_recursive | 3 | 4 | 4 | 6 | 4 | 3 | 3 | 3 | 55 | 85 | **C / Salam (3)** |
| 02_fib_iterative | 18 | 20 | 19 | 20 | 19 | 20 | 19 | 20 | 57 | 624 | C (18) |
| 03_primes_count | 5 | 5 | 4 | 6 | 4 | 4 | 5 | 4 | 21 | 154 | **Rust / Salam (4)** |
| 04_collatz | 5 | 6 | 4 | 7 | 4 | 5 | 5 | 4 | 57 | 335 | **Rust / Salam (4)** |
| 05_sum_mod | 12 | 13 | 12 | 13 | 12 | 10 | 12 | 10 | 33 | 400 | **Salam (10)** |
| 06_gcd_sum | 15 | 16 | 14 | 16 | 14 | 15 | 15 | 15 | 49 | 138 | **Rust / Salam-l (14)** |
| 07_pow_mod | 3 | 4 | 3 | 4 | 3 | 3 | 3 | 3 | 21 | 62 | **C / Rust / Salam (3)** |
| 08_digit_sum | 4 | 5 | 4 | 5 | 4 | 4 | 4 | 4 | 62 | 346 | **C / Rust / Salam (4)** |
| 09_perfect_numbers | 9 | 10 | 8 | 10 | 8 | 8 | 9 | 8 | 40 | 383 | **Rust / Salam (8)** |
| 10_pi_leibniz | 6 | 6 | 6 | 6 | 6 | 5 | 6 | 5 | 48 | 546 | **Salam (5)** |
| 11_loop_count | 5 | 6 | 6 | 6 | 6 | 6 | 5 | 6 | 15 | 115 | **C / Salam-g (5)** |
| 12_hello_print | 18 | 18 | 3 | 8 | 2 | 3 | 3 | 3 | 624 | 94 | **Salam-l (2)** |
| 13_array_rw | 24 | 25 | 25 | 26 | 25 | 26 | 23 | 25 | 84 | 941 | **Salam-g (23)** |
| 14_lcg_random | 18 | 19 | 20 | 25 | 20 | 14 | 19 | 14 | 71 | 1305 | **Salam (14)** |
| 15_matrix_mult | 6 | 7 | 6 | 11 | 6 | 7 | 7 | 7 | 175 | 1114 | **C / Rust / Salam-l (6)** |
| 16_quicksort | 24 | 25 | 23 | 26 | 24 | 24 | 24 | 24 | 161 | 529 | Rust (23) |
| 17_n_queens | 36 | 37 | 38 | 42 | 39 | 38 | 41 | 39 | 438 | 605 | C (36) |
| 18_sieve_eratosthenes | 6 | 7 | 7 | 10 | 7 | 6 | 6 | 6 | 123 | 907 | **C / Salam (6)** |
| 19_mandelbrot | 11 | 12 | 11 | 12 | 10 | 10 | 11 | 10 | 138 | 1257 | **Salam (10)** |
| 20_monte_carlo_pi | 27 | 28 | 14 | 32 | 14 | 13 | 27 | 13 | 344 | 3490 | **Salam (13)** |
| 21_coin_change_dp | 3 | 4 | 3 | 4 | 3 | 3 | 3 | 3 | 18 | 114 | **C / Rust / Salam (3)** |
| 22_knapsack_01 | 5 | 6 | 5 | 7 | 6 | 6 | 6 | 6 | 112 | 1339 | C / Rust (5) |
| 23_caesar_cipher | 17 | 18 | 12 | 21 | 12 | 9 | 17 | 9 | 101 | 1100 | **Salam (9)** |
| 24_merge_sort | 28 | 28 | 30 | 33 | 28 | 30 | 32 | 30 | 272 | 773 | **C / C++ / Salam-l (28)** |
| 25_palindrome_count | 12 | 13 | 13 | 16 | 13 | 13 | 13 | 13 | 279 | 1692 | C (12) |
| 26_ackermann | 2 | 3 | 2 | 3 | 2 | 2 | 2 | 2 | 11 | 24 | **C / Rust / Salam (2)** |
| 27_edit_distance | 7 | 8 | 8 | 11 | 7 | 7 | 7 | 7 | 253 | 2427 | **C / Salam (7)** |
| 28_prime_factorization | 980 | 980 | 850 | 972 | 849 | 840 | 980 | 840 | 4985 | 53736 | **Salam (840)** |
| 29_dot_product | 36 | 37 | 38 | 38 | 38 | 29 | 36 | 29 | 247 | 2902 | **Salam (29)** |
| 30_heap_sort | 32 | 32 | 34 | 42 | 34 | 34 | 32 | 34 | 492 | 1018 | **C / C++ / Salam-g (32)** |
| 31_binary_search_stress | 869 | 884 | 845 | 867 | 833 | 868 | 869 | 858 | 5356 | 27024 | **Salam-l (833)** |
| 32_longest_increasing_subsequence | 13 | 14 | 10 | 11 | 10 | 11 | 14 | 11 | 261 | 2400 | **Rust / Salam-l (10)** |
| 33_subset_sum_reachability | 17 | 19 | 18 | 19 | 17 | 18 | 18 | 18 | 323 | 2424 | **C / Salam-l (17)** |
| 34_counting_sort | 36 | 38 | 27 | 40 | 27 | 26 | 37 | 26 | 229 | 2425 | **Salam (26)** |
| 35_run_length_stats | 8 | 9 | 7 | 9 | 7 | 7 | 8 | 7 | 114 | 831 | **Rust / Salam (7)** |
| 36_array_rotation_reversal | 30 | 35 | 31 | 33 | 31 | 30 | 30 | 30 | 225 | 922 | **C / Salam (30)** |
| 37_sqrt_decomposition | 15 | 17 | 15 | 32 | 14 | 14 | 16 | 15 | 308 | 1178 | **Salam (14)** |
| 38_game_of_life | 10 | 11 | 30 | 45 | 9 | 9 | 11 | 9 | 1127 | 8041 | **Salam (9)** |
| 39_trapezoidal_integration | 13 | 14 | 12 | 15 | 12 | 12 | 13 | 12 | 441 | 2773 | **Rust / Salam (12)** |
| 40_matrix_stdlib_matmul | 45 | 46 | 80 | 76 | 13 | 13 | 13 | 13 | 1347 | 121 | **Salam (13)** |
| 41_matrix_stdlib_smallops | 5 | 6 | 6 | 19 | 40 | 43 | 56 | 43 | 477 | 1319 | C (5) |
| 42_tensor_stdlib_matmul | 45 | 47 | 80 | 76 | 6 | 6 | 7 | 6 | 1345 | 119 | **Salam (6)** |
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
| 1 | 42_tensor_stdlib_matmul | 6 | C (45) | 0.13x |
| 2 | 40_matrix_stdlib_matmul | 13 | C (45) | 0.29x |
| 3 | 12_hello_print | 2 | Rust (3) | 0.67x |
| 4 | 38_game_of_life | 9 | C (10) | 0.90x |
| 5 | 19_mandelbrot | 10 | C (11) | 0.91x |
| 6 | 37_sqrt_decomposition | 14 | C (15) | 0.93x |
| 7 | 31_binary_search_stress | 833 | Rust (845) | 0.99x |
| 8 | 28_prime_factorization | 849 | Rust (850) | 1.00x |
| 9 | 26_ackermann | 2 | C (2) | 1.00x |
| 10 | 21_coin_change_dp | 3 | C (3) | 1.00x |

### Top 20 slowest programs in Salam-l

The same ranking inverted: the programs where Salam-l gives up the most
against the best other language, worst ratio first. These are the ones worth
profiling. Ranked over the 42 programs that have both a Salam-l and a
non-Salam timing.

| Rank | Program | Salam-l (ms) | Best other language | vs best other |
|---|---|---|---|---|
| 1 | 41_matrix_stdlib_smallops | 40 | C (5) | 8.00x |
| 2 | 01_fib_recursive | 4 | C (3) | 1.33x |
| 3 | 22_knapsack_01 | 6 | C (5) | 1.20x |
| 4 | 11_loop_count | 6 | C (5) | 1.20x |
| 5 | 18_sieve_eratosthenes | 7 | C (6) | 1.17x |
| 6 | 14_lcg_random | 20 | C (18) | 1.11x |
| 7 | 17_n_queens | 39 | C (36) | 1.08x |
| 8 | 25_palindrome_count | 13 | C (12) | 1.08x |
| 9 | 30_heap_sort | 34 | C (32) | 1.06x |
| 10 | 29_dot_product | 38 | C (36) | 1.06x |
| 11 | 02_fib_iterative | 19 | C (18) | 1.06x |
| 12 | 16_quicksort | 24 | Rust (23) | 1.04x |
| 13 | 13_array_rw | 25 | C (24) | 1.04x |
| 14 | 36_array_rotation_reversal | 31 | C (30) | 1.03x |
| 15 | 24_merge_sort | 28 | C (28) | 1.00x |
| 16 | 34_counting_sort | 27 | Rust (27) | 1.00x |
| 17 | 33_subset_sum_reachability | 17 | C (17) | 1.00x |
| 18 | 06_gcd_sum | 14 | Rust (14) | 1.00x |
| 19 | 20_monte_carlo_pi | 14 | Rust (14) | 1.00x |
| 20 | 39_trapezoidal_integration | 12 | Rust (12) | 1.00x |

## Summary

Taking the **best Salam backend per program** against the best of the other
compiled languages (C / C++ / Rust / Go):

- **Fastest outright (16):** 05_sum_mod, 10_pi_leibniz, 12_hello_print, 13_array_rw, 14_lcg_random, 19_mandelbrot, 20_monte_carlo_pi, 23_caesar_cipher, 28_prime_factorization, 29_dot_product, 31_binary_search_stress, 34_counting_sort, 37_sqrt_decomposition, 38_game_of_life, 40_matrix_stdlib_matmul, 42_tensor_stdlib_matmul.
- **Tied for fastest (20):** 01_fib_recursive, 03_primes_count, 04_collatz, 06_gcd_sum, 07_pow_mod, 08_digit_sum, 09_perfect_numbers, 11_loop_count, 15_matrix_mult, 18_sieve_eratosthenes, 21_coin_change_dp, 24_merge_sort, 26_ackermann, 27_edit_distance, 30_heap_sort, 32_longest_increasing_subsequence, 33_subset_sum_reachability, 35_run_length_stats, 36_array_rotation_reversal, 39_trapezoidal_integration.
- **Trailing the fastest (6):** 02_fib_iterative (+1 vs C); 16_quicksort (+1 vs Rust); 17_n_queens (+2 vs C); 22_knapsack_01 (+1 vs C/Rust); 25_palindrome_count (+1 vs C); 41_matrix_stdlib_smallops (+35 vs C).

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
