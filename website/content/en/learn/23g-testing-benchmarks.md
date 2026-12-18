---
title: Benchmarks
part: Testing
summary: Measure how long a piece of code takes and how much memory it asks for, without measuring its preparation
seo_title: Benchmarks in Salam: bench_ functions, time and memory
description: Measure Salam code with bench_ functions and salam test --bench: keep the setup out with testing.Loop, choose the time with --benchtime, count memory with --benchmem, and read the numbers the right way.
keywords: Salam benchmark, ns/op, benchmem, performance, testing.Loop
lead: Which of two versions is faster? Guessing is often wrong, so measure. A benchmark sits next to your tests and is run by the same command.
---

> [!NOTE]
> Most of this part needs a release newer than 0.7.6. The command `salam version` prints yours.

## A first benchmark {#first}

A benchmark is a function whose name starts with `bench_` (in Persian, the word `محک`), with no parameters and no result. A plain `salam test` ignores it. `--bench` runs the benchmarks and not the tests:

{{example.test-bench_test}}

`ns/op` is the time of one round in nanoseconds: 1000 of them are a microsecond, and a million are a millisecond. The work is repeated until it has taken at least 100 milliseconds, and the number in brackets says how many rounds that was. Your numbers will differ from these, and from one run to the next.

## Keep the preparation out {#loop}

`bench_join` is repeated as a whole, which is right when there is nothing to prepare.

`bench_sum` first fills a list with ten thousand numbers, and that should not count. Put the work in `until testing.Loop():`. The lines before it run once, and only the loop is timed.

There is a second way: call `testing.BenchReset()` after the preparation, in a benchmark without `Loop`. The time before it does not count, but the preparation runs again in every round, so a slow one makes you wait. Prefer `Loop`.

Use the result of the work, as the example does with an assertion. A result that nobody looks at may be removed by the compiler, and then you measure nothing. An assertion that fails during the timing stops the benchmark, and no time is printed.

## How much memory {#memory}

`--benchmem` adds two numbers: the bytes that one round asked for, and how many times it asked. In the example `sum` needs no memory. `join` builds its text piece by piece and asks a hundred times for fifty numbers, which shows where to improve it.

It counts what Salam code takes: text, lists, maps, `new`. It does not see memory that a C library takes for itself. Compare times from runs without `--benchmem`, because counting takes time too.

## Better numbers {#better}

| Option           | Effect                                                              |
| ---------------- | ------------------------------------------------------------------- |
| `--run=sum`      | only the benchmarks with this in their name                         |
| `--benchtime=2s` | repeats each one for about two seconds, for steadier numbers        |
| `--count=5`      | measures each one five times, so you see how far the numbers spread |
| `--backend=c`    | measures the code of another backend                                |

- Close other programs, and do not measure while a build is running.
- Do not measure on the interpreter: with `--backend=vm` the numbers say nothing about the built program.
- Compare two versions on the same machine, one right after the other.
- If five runs differ by ten percent, an improvement of five percent is not proven.
- Measure before you make code faster. The slow part is often somewhere else; `salam profile app.salam` finds it on Linux.
