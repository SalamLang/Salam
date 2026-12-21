---
title: Testing reference
part: Testing
summary: Every function, comment, file name, option and exit code of Salam's test tools on one page
seo_title: Salam testing reference: functions, directives and options
description: Reference for testing in Salam: all functions of the testing package with their Persian names, every EXPECT directive, golden file names, all salam test options, environment variables, exit codes and JSON events.
keywords: salam test reference, testing package, EXPECT directives, salam test options, exit codes
lead: The lessons before this one explain how to test. This page is for looking things up, with the English and the Persian name of everything.
---

> [!NOTE]
> Most of this part needs a release newer than 0.7.6. The command `salam version` prints yours.

## Names that salam test looks for {#names}

| What                               | English                              | Persian      |
| ---------------------------------- | ------------------------------------ | ------------ |
| a test file                        | `name_test.salam`, `name.test.salam` | the same     |
| a program with its expected output | `name.salam` beside `name.out`       | the same     |
| a test                             | `test_name`                          | `آزمون نام`  |
| a benchmark                        | `bench_name`                         | `محک نام`    |
| a fuzz test, with one `str`        | `fuzz_name`                          | `فازینگ نام` |
| before the tests of a file         | `setup`                              | `آماده سازی` |
| after the tests of a file          | `teardown`                           | `پاک سازی`   |
| the package                        | `testing`                            | `آزمایش`     |

Tests, benchmarks, `setup` and `teardown` take nothing and return nothing. Only tests and fuzz tests may be declared `throw`.

## Assertions {#assertions}

A failed assertion is recorded, and the test goes on. `msg` is an optional label that is printed before the message.

| Function                             | Persian                | Passes when                                |
| ------------------------------------ | ---------------------- | ------------------------------------------ |
| `AssertEq(got, want, msg)`           | `ادعای برابری`         | equal: numbers, text, characters, booleans |
| `AssertNe(got, other, msg)`          | `ادعای نابرابری`       | different                                  |
| `AssertLt(a, b, msg)`                | `ادعای کمتر بودن`      | `a < b`                                    |
| `AssertLe(a, b, msg)`                | `ادعای بیشتر نبودن`    | `a <= b`                                   |
| `AssertGt(a, b, msg)`                | `ادعای بیشتر بودن`     | `a > b`                                    |
| `AssertGe(a, b, msg)`                | `ادعای کمتر نبودن`     | `a >= b`                                   |
| `AssertNear(got, want, tol, msg)`    | `ادعای نزدیکی`         | floats within `tol`                        |
| `AssertLen(v, n, msg)`               | `ادعای تعداد عضوها`    | the `Vector` has `n` items                 |
| `AssertEqVector(got, want, msg)`     | `ادعای برابری وکتور`   | the same items in the same order           |
| `AssertContains(text, part)`         | `ادعای شامل بودن`      | `part` is in the text                      |
| `AssertNotContains(text, part, msg)` | `ادعای شامل نبودن`     | `part` is not in the text                  |
| `AssertStartsWith(text, start, msg)` | `ادعای شروع شدن با`    | the text starts with `start`               |
| `AssertEndsWith(text, end, msg)`     | `ادعای ختم شدن با`     | the text ends with `end`                   |
| `AssertTrue(cond)`                   | `ادعای درستی`          | true                                       |
| `AssertFalse(cond)`                  | `ادعای نادرستی`        | false                                      |
| `Assert(cond)`                       | `ادعا`                 | true                                       |
| `AssertMsg(cond, text)`              | `ادعا با پیام`         | true; otherwise prints `text`              |
| `AssertNil(p)`                       | `ادعای خالی بودن`      | the pointer is `null`                      |
| `AssertNotNil(p)`                    | `ادعای خالی نبودن`     | the pointer is not `null`                  |
| `AssertThrows(fn, msg)`              | `ادعای بروز خطا`       | `fn` throws                                |
| `AssertThrowsCode(fn, code, msg)`    | `ادعای بروز خطا با کد` | `fn` throws an error with this code        |
| `AssertNoThrow(fn, msg)`             | `ادعای نبود خطا`       | `fn` does not throw                        |
| `AssertGolden(name, got)`            | `ادعای خروجی مرجع`     | `got` equals `testdata/name.golden`        |

The versions for one type:

| Function                        | Persian               |
| ------------------------------- | --------------------- |
| `AssertEqInt(got, want)`        | `ادعای برابری عدد`    |
| `AssertEqInt64(got, want)`      | `ادعای برابری عدد۶۴`  |
| `AssertEqFloat(got, want, eps)` | `ادعای برابری اعشار`  |
| `AssertEqStr(got, want)`        | `ادعای برابری رشته`   |
| `AssertEqBool(got, want)`       | `ادعای برابری منطقی`  |
| `AssertNeInt(a, b)`             | `ادعای نابرابری عدد`  |
| `AssertNeStr(a, b)`             | `ادعای نابرابری رشته` |

## Stopping, skipping and crashes {#control}

| Function                    | Persian              | What it does                             |
| --------------------------- | -------------------- | ---------------------------------------- |
| `Fail(text)`                | `ثبت شکست`           | records a failure and goes on            |
| `FailErr(e)`                | `شکست با خطا`        | records the error `e` as a failure       |
| `try Fatal(text)`           | `شکست قطعی`          | records a failure and stops the test     |
| `try RequireEq(got, want)`  | `الزام برابری`       | stops the test when they differ          |
| `try RequireNe(got, other)` | `الزام نابرابری`     | stops the test when they are equal       |
| `try RequireTrue(cond)`     | `الزام درستی`        | stops the test when false                |
| `try RequireFalse(cond)`    | `الزام نادرستی`      | stops the test when true                 |
| `try Skip(reason)`          | `رد کردن آزمون`      | stops the test and reports it as skipped |
| `ExpectPanic()`             | `انتظار خطای مرگبار` | the rest of the test has to crash        |

## Helpers {#helpers}

| Function              | Persian           | What it does                                                |
| --------------------- | ----------------- | ----------------------------------------------------------- |
| `Run(name, fn)`       | `اجرای زیرآزمون`  | runs `fn` as a subtest; `true` when it passed               |
| `Log(text)`           | `ثبت گزارش`       | a note under the test, shown on failure or with `--verbose` |
| `TempDir()`           | `پوشه موقت آزمون` | a new folder, removed when the test ends                    |
| `Cleanup(fn)`         | `پاک سازی`        | runs `fn` when the test ends; the last added runs first     |
| `@caller_line "line"` | `@خط‌فراخوان`     | fills a parameter with the line of the call                 |
| `@caller_file "file"` | `@پرونده‌فراخوان` | fills a parameter with the file of the call                 |

## Random input {#random}

| Function                                       | Persian             | Gives                                             |
| ---------------------------------------------- | ------------------- | ------------------------------------------------- |
| `Property(name, runs, fn)`                     | `ویژگی`             | checks a rule with input `fn` makes itself        |
| `PropertyInt(name, runs, lo, hi, fn)`          | `ویژگی عدد`         | checks a rule for whole numbers                   |
| `PropertyStr(name, runs, maxlen, fn)`          | `ویژگی رشته`        | checks a rule for text                            |
| `PropertyInts(name, runs, maxlen, lo, hi, fn)` | `ویژگی عددها`       | checks a rule for a `Vector<int>`                 |
| `Seed(n)`                                      | `بذر`               | sets where the random numbers start               |
| `GenInt(lo, hi)`                               | `تولید عدد`         | an `int`                                          |
| `GenInt64(lo, hi)`                             | `تولید عدد۶۴`       | an `i64`                                          |
| `GenF64(lo, hi)`                               | `تولید اعشار`       | an `f64`                                          |
| `GenBool()`                                    | `تولید منطقی`       | a `bool`                                          |
| `GenStr(maxlen)`                               | `تولید رشته`        | ASCII text                                        |
| `GenText(maxlen)`                              | `تولید متن`         | text with Persian, other scripts and emoji        |
| `GenChar()`                                    | `تولید نویسه`       | one ASCII character, as text                      |
| `GenFaChar()`                                  | `تولید نویسه فارسی` | one Persian letter, as text                       |
| `GenInts(maxlen, lo, hi)`                      | `تولید عددها`       | a `Vector<int>`                                   |
| `GenPick(v)`                                   | `انتخاب تصادفی`     | one item of a `Vector`                            |
| `Fuzz(name, fn)`                               | `فازینگ`            | runs `fn` with each file of `testdata/fuzz/name/` |

## Benchmarks {#bench}

| Function       | Persian             | What it does                                            |
| -------------- | ------------------- | ------------------------------------------------------- |
| `Loop()`       | `حلقه محک`          | `until testing.Loop():` times only the body of the loop |
| `BenchReset()` | `بازنشانی زمان محک` | forgets the time so far in this round                   |

## Without salam test {#manual}

Assertions work in any program. `Passed()` (`موفق`) and `Failed()` (`ناموفق`) give the counts, `Reset()` (`بازنشانی`) sets them to zero, and `Summary()` (`خلاصه`) prints them and returns an exit code, so a `main` can end with `ret testing.Summary()`.

The package has a few more public functions, such as `Begin`, `End` and `SuiteStart`. The `main` that `salam test` writes calls those, and your tests never need them.

## Comments at the top of a file {#directives}

They go before the first line of code, one per line, as `// NAME: value`. Where two Persian names are given, both work.

| English                       | Persian                          | Meaning                                                                  |
| ----------------------------- | -------------------------------- | ------------------------------------------------------------------------ |
| `EXPECT`                      | `انتظار`، `توقع`                 | the output contains this text                                            |
| `EXPECT-NOT`                  | `انتظار نه`، `توقع نه`           | the output does not contain it                                           |
| `EXPECT-LINE`                 | `انتظار خط`، `توقع خط`           | one line of the output is exactly this                                   |
| `EXPECT-FILE`                 | `انتظار پرونده`، `توقع پرونده`   | the output equals this file                                              |
| `EXPECT-STDERR`               | `انتظار خطا`، `توقع خطا`         | the error output contains this text                                      |
| `EXPECT-STDERR-NOT`           | `انتظار خطا نه`، `توقع خطا نه`   | the error output does not contain it                                     |
| `EXPECT-EXIT`                 | `انتظار کد`، `توقع کد`           | the exit code                                                            |
| `EXPECT-CODE`, `EXPECT-ERROR` | `انتظار کد خطا`، `توقع کد خطا`   | compile check: the compiler reports this code                            |
| `EXPECT-MSG`                  | `انتظار پیام`، `توقع پیام`       | compile check: the compiler prints this text                             |
| `EXPECT-WARNINGS`             | `انتظار هشدارها`، `توقع هشدارها` | compile check: the number of warnings                                    |
| `EXPECT-FIXES`                | `انتظار اصلاحها`، `توقع اصلاحها` | compile check: the number of suggested fixes                             |
| `ARGS`                        | `آرگومانها`                      | compile check: more arguments for the compiler                           |
| `FLAGS`                       | `پرچم`                           | compiler options for this file; only the first one counts                |
| `DEFINE`                      | `تعریف`                          | defines a name for compile time conditions                               |
| `CONST`                       | `ثابت`                           | sets a constant, as `LIMIT=42`                                           |
| `TIMEOUT`                     | `مهلت`                           | the longest the file may run, in milliseconds                            |
| `SKIP`                        | `رد شدن`                         | skips the file; the value is the reason                                  |
| `ONLY-OS`, `SKIP-OS`          | `فقط سیستم`، `رد سیستم`          | runs or skips on `linux`, `mac`, `windows`; separate several with commas |
| `ONLY-ARCH`, `SKIP-ARCH`      | `فقط معماری`، `رد معماری`        | runs or skips on `x64`, `arm64` and so on                                |

The words of a Persian name may be joined with a space, a half-space, a hyphen or nothing, and numbers may use Persian digits.

## Files beside a program {#sidecars}

| File                                             | Meaning                                                             |
| ------------------------------------------------ | ------------------------------------------------------------------- |
| `name.out`                                       | the exact output; error output is mixed in unless `name.err` exists |
| `name.err`                                       | the exact error output                                              |
| `name.linux.out`, `name.linux.x64.out`           | used instead of `name.out` on that system, or system and processor  |
| `name.in`                                        | the input of the program                                            |
| `name.exit`                                      | the exit code; 0 without this file                                  |
| `name.timeout`                                   | the longest it may run, in seconds                                  |
| `name.network`, `name.interactive`, `name.redis` | skip the test unless the variable below is set                      |
| `name.ipv6`, `name.x11`, `name.posix`            | skip without IPv6, without a Linux display, or on Windows           |

Newlines at the end and Windows line endings make no difference in the comparison.

Two folders belong to unit tests: `testdata/name.golden` for `AssertGolden`, and `testdata/fuzz/fuzz_name/` for saved fuzz inputs.

## Options of salam test {#options}

| Option                        | Effect                                                                                                           |
| ----------------------------- | ---------------------------------------------------------------------------------------------------------------- |
| `--run=NAME`                  | only tests with this in their name; `^` and `$` for start and end, `a\|b` for either, `parent/sub` for a subtest |
| `--skip=NAME`                 | leaves those tests out                                                                                           |
| `FILE:LINE`                   | the test that holds this line                                                                                    |
| `--rerun-failed`              | only what failed last time in this folder                                                                        |
| `--list`                      | prints the files and runs nothing                                                                                |
| `--verbose`                   | shows passing tests and their output                                                                             |
| `--watch`                     | runs again after every change                                                                                    |
| `--shuffle`, `--shuffle=SEED` | a random order, or a given one                                                                                   |
| `--count=N`                   | runs every test N times                                                                                          |
| `--fail-fast`                 | starts no more files after the first failure                                                                     |
| `--jobs=N`                    | at most N files at once                                                                                          |
| `--no-parallel`               | one file at a time                                                                                               |
| `--timeout=MS`                | the longest a file may run, in milliseconds                                                                      |
| `--update`                    | writes golden files and `EXPECT` lines from the real output                                                      |
| `--cover`                     | line coverage of the included files                                                                              |
| `--cover-out=FILE`            | also writes an lcov file                                                                                         |
| `--cover-min=PERCENT`         | fails the run when line coverage is lower                                                                        |
| `--leaks`                     | fails a test that leaks memory (Linux, with gcc or clang)                                                        |
| `--bench`                     | runs the benchmarks instead of the tests                                                                         |
| `--benchmem`                  | also counts the memory of each round                                                                             |
| `--benchtime=2s`              | how long each benchmark runs; 100 ms if not given                                                                |
| `--fuzz=NAME`                 | searches for an input that breaks this fuzz test                                                                 |
| `--fuzztime=30s`              | how long to search; 10 seconds if not given                                                                      |
| `--format=NAME`               | `pretty`, `json`, `junit` or `teamcity`                                                                          |
| `--report=FILE`               | also writes a short table, one line per file                                                                     |
| `--backend=NAME`              | `native`, `c` or `llvm` build the tests, `vm` or `tree` interpret them                                           |

The `[test]` table of `salam.toml` has the keys `dirs`, `exclude`, `backend` and `flags`.

## Environment variables {#environment}

| Variable                   | Effect                                                  |
| -------------------------- | ------------------------------------------------------- |
| `SALAM_TEST_SEED=N`        | where the random input of properties and fuzzing starts |
| `SALAM_TEST_UPDATE=1`      | lets `AssertGolden` write its files, like `--update`    |
| `SALAM_TEST_NETWORK=1`     | runs programs with a `.network` file                    |
| `SALAM_TEST_INTERACTIVE=1` | runs programs with an `.interactive` file               |
| `SALAM_TEST_REDIS=1`       | runs programs with a `.redis` file                      |

## Exit codes {#exit-codes}

| Code  | Meaning                                                                   |
| ----- | ------------------------------------------------------------------------- |
| `0`   | every selected test passed, or was skipped                                |
| `1`   | a test failed, a report could not be written, or there was nothing to run |
| `2`   | the command is wrong                                                      |
| `130` | stopped with Ctrl+C                                                       |

`salam test` with no arguments in a folder without tests says so and ends with 0.

## JSON events {#json}

With `--format=json` each line is one object, and `event` is one of these:

| `event`      | Other fields                                                                          |
| ------------ | ------------------------------------------------------------------------------------- |
| `file_start` | `file`                                                                                |
| `start`      | `file`, `test`, `line`                                                                |
| `output`     | `file`, `test` or `stream`, `text`                                                    |
| `pass`       | `file`, `test`, `ms`                                                                  |
| `fail`       | `file`, `test`, `line`, `message`, `details`, `ms`                                    |
| `skip`       | `file`, `test`, `reason`                                                              |
| `file_end`   | `file`, `status`, `tests`, `passed`, `failed`, `skipped`, `ms`, `reason`              |
| `error`      | `message`: why the run failed although no test did                                    |
| `summary`    | `files`, `failed_files`, `tests`, `failed`, `skipped`, `errors`; always the last line |

## Limits {#limits}

- `--leaks` works on Linux only, with gcc or clang, and can miss a leak in the last test of a file.
- `--cover`, `--benchmem` and `--leaks` need a compiled backend, so not `vm` or `tree`.
- Tests cannot run on the `js` backend.
- Coverage does not count the standard library or downloaded packages.
- `setup` and `teardown` run once for a file. There is no version for every test; call a helper and `Cleanup` instead.
- `AssertEq` does not take structs, enums or lists.
