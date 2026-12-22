# Testing Salam programs

Most of this page needs a release newer than 0.7.6 (`salam version` prints yours).

For a step by step course, with every command run for real, see the
[testing lessons](https://www.salamlang.ir/learn/testing/) on the Salam site.

`salam test` discovers and runs test files. It needs no configuration: point it
at a directory (the default is the current one) and it walks it recursively.

```sh
salam test                     # every test file under the current directory
salam test src tests           # only these directories
salam test math_test.salam     # one file
```

## Which files are tests

Two names are recognised, in English and Persian projects alike:

- `*_test.salam` (for example `math_test.salam`)
- `*.test.salam` (for example `parser.test.salam`)

The translated copy that `salam translate` writes beside a test file, such as
`math_test.fa.salam` or `math_test.en.salam`, is a test file too.

A program `name.salam` that has a golden output file beside it (`name.out`, see
[Golden files](#golden-files)) is a test too, unless its name starts with `_`.
This is how the example programs under `tests/` are found. Such a file is run
as a program even when it also has `test_` functions.

Directories named `.git`, `node_modules`, `build`, `out`, `target`, `dist`,
`vendor`, `bin` and `obj` are skipped. Files are sorted, and a file that is
named twice (`a` and `./a`, or a directory and one inside it) runs once, so
the output is stable. `salam test --list` prints the discovered files without
running anything.

## Project settings: `[test]` in salam.toml

A project can pin where its tests live. When `salam test` is started with no
path in a folder whose `salam.toml` has a `[test]` table, it scans what the
table names instead of the whole folder:

```toml
[test]
dirs = ["tests", "src"]
exclude = ["tests/slow", "*_wip_test.salam"]
backend = "vm"
flags = ["--ownership=error"]
```

| Key | Meaning |
| --- | --- |
| `dirs` | Directories or files to scan, relative to the project folder (default: the whole folder) |
| `exclude` | Paths or glob patterns to leave out. A pattern with a `/` is matched against the path from the project folder, and also leaves out everything under it; a pattern without one is matched against every directory name and filename. `*` and `?` stay within one name, `**` crosses directories |
| `backend` | The backend to use when the command line gives no `--backend` |
| `flags` | Compiler options for every test file, as on the command line |

`dirs` and `exclude` apply when no path is given: `salam test tests/unit`,
`salam test app_test.salam:12` and `--rerun-failed` test what they name.
`backend` and `flags` apply to every run started in the project folder, and a
`--backend` on the command line wins. Without a `[test]` table nothing changes.
`--list` shows which files the table selects. Key names are English, as in the
rest of the project file.

## Three kinds of test file

### 1. Unit tests: `test_` functions

A file of `test_` functions (Persian: the word `آزمون`, alone or followed by a
space or `_`, as in `آزمون جمع`) is compiled together with a generated `main`
that runs every test through the `testing` package.

```salam fragment
import testing

func test_add():
    testing.AssertEqInt(2 + 2, 4)
end
```

- A test function takes no parameters and returns nothing. A `test_`, `bench_` or
  `fuzz_` function of another shape that nothing in the file calls is not run,
  and `salam test` prints a warning with its name, file, line and the reason.
- A test inside a top-level platform `if` (`if SALAM_OS_LINUX:`) runs when that
  branch is the one being compiled.
- Only the tests written in the test file itself run. A `test_` or `fuzz_` function
  in a file that it pulls in with `include` (or, under `--bench`, a `bench_`
  function) is not run. `salam test` prints a warning with its name, file and line
  and the command that runs it: `salam test helper.salam`. There is no warning when
  that file is part of the same run, when the tests call the function themselves, or
  when the file belongs to the standard library or an installed package. The warning
  goes to standard error and does not change the exit code.
- A package folder (`calc/calc.salam` and the files beside it) can hold its own
  tests. `calc/calc_test.salam` starts with `include calc "calc.salam"` and tests
  the public functions. It is not part of the package, so a program that includes
  the package is built without it. A file named like a test joins the package only
  when its first line is the package's own `package calc`.
- A unit test file may define `main` (see [Tests in the same file](#tests-in-the-same-file));
  the runner renames it in the copy it compiles and calls the tests from its own.
- A test may be declared `throw`; an error it throws fails it (see Failures).
- Functions named `setup` and `teardown` (Persian: `آماده سازی`, `پاک سازی`), with no
  parameters and no result, run once before the first test of the file and once
  after the last. A failed assertion in `setup` fails the file and none of its
  tests run (`teardown` still does). A failed assertion in `teardown` fails the
  file and keeps the results of its tests. Both are reported as a failed test
  named `setup` or `teardown`, with the file and line. An assertion that fails on
  a thread after its test has ended fails the file in the same way.
- `salam test --run=part` keeps the tests whose name contains `part`;
  `--run=^name$` matches exactly. See [Selecting tests](#selecting-tests).

### 2. Whole-program tests: `func main`

A file with `main` and no test functions is run as a program. Its exit code is
the test result (0 = pass), and `// EXPECT` directives check its output. A failed
`testing` assertion fails the file even when the program ends with 0, unless the
file has an expected output file (`.out`), expects an exit code other than 0, or
the program called `testing.Reset()` after the failure. Only the program itself
counts: an assertion that fails in another program it starts does not fail it.
`salam run` ends with the program's own exit code.

```salam
// EXPECT: hello
// EXPECT-NOT: goodbye
// EXPECT-EXIT: 0
func main:
    println "hello"
end
```

### 3. Compile-check tests: `// EXPECT-CODE`

A file with a compile-check directive is type-checked instead of run. This is
how compiler diagnostics are tested.

```salam fragment
// EXPECT-CODE: E059
func main:
    unused := 1
end
```

`// EXPECT: E059` (a bare diagnostic code) also selects check mode.

## Tests in the same file

A one-file program can keep its tests next to its code. Write `test_` and
`bench_` functions (Persian: names whose first word is `آزمون` or `محک`) in the
file that has `main`:

```salam
import testing

func double(x: int): int:
    ret x * 2
end

func test_double():
    testing.AssertEqInt(double(4), 8)
end

func main:
    println double(5)
end
```

```output
10
```

- A function with the test shape (a `test_` or `bench_` name, no parameters
  and no result; `throw` is allowed, or a `fuzz_` name with one `str`
  parameter, see [Fuzz tests](#fuzz-tests-fuzz_-functions)) is not reported
  as unused (E066) by
  `salam build`, `salam run`, `salam check` or the editor. Helpers that only
  tests call are not reported either. The same goes for `setup` and
  `teardown` (Persian `آماده سازی`, `پاک سازی`) with no parameters and no
  result, when the program has at least one test or benchmark.
- `main` never calls the tests, so the native and C backends leave them, and
  code that only they reach, out of the executable.
- `salam test app.salam` runs them: it compiles a copy of the file in which
  `main` is renamed, so the program's own `main` does not run. A file that also
  has a golden `app.out` beside it is run as a program instead.
- A `test_` function that takes parameters or returns a value is an ordinary
  function: when nothing calls it, it is still E066.

## Directives

Directives are comments at the top of the file, one per line, before any code
(license block comments are skipped). English and Persian spellings are
equivalent. Values are separated from the name by `:`. A directive-shaped
comment inside a function body is not a directive.

| Directive (English / Persian) | Meaning |
| --- | --- |
| `EXPECT` / `انتظار` / `توقع` | Standard output must contain this text |
| `EXPECT-NOT` / `انتظار نه` / `توقع نه` | Standard output must not contain this text |
| `EXPECT-LINE` / `انتظار خط` / `توقع خط` | Some line of standard output must equal this text |
| `EXPECT-STDERR` / `انتظار خطا` / `توقع خطا` | Standard error must contain this text |
| `EXPECT-STDERR-NOT` / `انتظار خطا نه` / `توقع خطا نه` | Standard error must not contain this text |
| `EXPECT-EXIT` / `انتظار کد` / `توقع کد` | Exit code must be this number |
| `EXPECT-CODE` / `انتظار کد خطا` / `توقع کد خطا` | The compiler must report this diagnostic code (check mode) |
| `EXPECT-ERROR` / `انتظار خطا کد` / `توقع خطا کد` | Alias of `EXPECT-CODE` |
| `EXPECT-MSG` / `انتظار پیام` / `توقع پیام` | The compiler output must contain this text (check mode) |
| `EXPECT-WARNINGS` / `انتظار هشدارها` / `توقع هشدارها` | Exact number of compiler warnings (check mode) |
| `EXPECT-FIXES` / `انتظار اصلاحها` / `توقع اصلاحها` | Exact number of suggested fixes (check mode) |
| `EXPECT-FILE` / `انتظار پرونده` / `توقع پرونده` | Standard output must equal the contents of this file (path relative to the test file) |
| `SKIP` / `رد شدن` | Skip this file; the value is the reason |
| `ONLY-OS` / `فقط سیستم` | Run only on this OS (`linux`, `mac`, `windows`, ...) |
| `SKIP-OS` / `رد سیستم` | Skip on this OS |
| `ONLY-ARCH` / `فقط معماری` | Run only on this architecture (`x64`, `arm64`, ...) |
| `SKIP-ARCH` / `رد معماری` | Skip on this architecture |
| `TIMEOUT` / `مهلت` | Deadline for running the file, in milliseconds (compilation gets up to five extra minutes) |
| `ARGS` / `آرگومانها` | Extra arguments for the compiler in check mode |
| `FLAGS` / `پرچم` | Compiler options for this file, as on the command line (`--ownership=error`, `--backend=vm`); only the first one counts |
| `DEFINE` / `تعریف` | Define a name for conditional compilation, like `-DNAME` |
| `CONST` / `ثابت` | Define a constant, like `-dNAME=VALUE`; an English name is written in capitals, digits and `_` (`LIMIT=42`), a Persian name as it is in the program (`حد=۴۲`) |
| `EXPECT-BASE` / `انتظار پایه` | Same as `EXPECT` for a program (`run-tests.sh` uses it to check the whole page of a web test) |

The words of a Persian directive may be separated by a space, a hyphen, a
zero-width non-joiner or nothing, so `انتظار نه`, `انتظار-نه` and `انتظارنه`
are the same directive, and Arabic `ي` and `ك` match Persian `ی` and `ک`.

Persian digits are accepted in numeric values, so `// انتظار-کد: ۰` and
`// EXPECT-EXIT: 0` are the same.

An unknown name that looks like a directive (`// EXPECT-EXT:`) and an unknown
system in `ONLY-OS` or `SKIP-OS` (`lunix`) get a warning with the line.

## Golden files

A whole-program test can keep its expected output in files next to it, named
after the program:

| File | Meaning |
| --- | --- |
| `name.out` | The exact output. Standard error is merged into it in the order the program wrote it, unless `name.err` exists |
| `name.linux.out`, `name.linux.x64.out` | Used instead of `name.out` on that OS (`linux`, `mac`, `windows`) or OS and architecture (`x64`, `arm64`, `x86`, `arm`) |
| `name.err` | The exact standard error; with it, `name.out` holds standard output only |
| `name.in` | Fed to the program as standard input |
| `name.exit` | The exit code the program must end with; 0 without this file, and 128 plus the number for a signal (134 for an abort) |
| `name.timeout` | Deadline in seconds, when there is no `TIMEOUT` directive |
| `name.network`, `name.interactive` | Skip the test unless `SALAM_TEST_NETWORK=1` or `SALAM_TEST_INTERACTIVE=1` |
| `name.posix` | Skip the test on Windows |
| `name.linux` | `run-tests.sh` skips the test on systems other than Linux; for `salam test` use the `ONLY-OS` directive |
| `name.redis` | Skip the test unless `SALAM_TEST_REDIS=1` (or `REDIS_OK=1`, which `run-tests.sh` sets when a Redis server answers on port 6379) |
| `name.ipv6` | Skip the test when the host has no IPv6 loopback (`::1`) |
| `name.x11` | Skip the test unless it runs on Linux with `DISPLAY` set |

Before the comparison, carriage returns and trailing newlines are dropped from
both sides and the version in a `<meta name="generator" content="Salam/...">`
tag is replaced by `VERSION`. With a `.out` file and no `.exit` or
`EXPECT-EXIT`, the program has to end with exit code 0 (`tools/bash/run-tests.sh`
does not check that). A program that crashes fails even when its output matches,
unless the golden file itself records the crash (a `salam panic:` line).
A mismatch prints the first line that differs:

```
FAIL drift/lines.salam: 1 check(s) failed (40.2ms)
  output does not match drift/lines.out
  line 2: want two
  line 2: got  three
```

`salam test --update` rewrites what the program produced into the golden files
instead of failing: every `.out` and `.err` file that differs, and the
`// EXPECT:` lines of a program that has them, one line of output per comment,
in the place of the old ones. A program that times out or ends with the wrong
exit code, or that crashes, is not updated, because its output may be cut short. Each file that
changes is listed with `updated`. Unit test processes run with
`SALAM_TEST_UPDATE=1` in their environment, so a test can rewrite its own golden
files. Read the diff before you commit it.

## Options

| Option | Effect |
| --- | --- |
| `--run=NAME` | Run only tests whose name contains `NAME`; `^name$` matches exactly, `a\|b` either, `parent/sub` a subtest |
| `--skip=NAME` | Leave out the tests that `--run=NAME` would pick |
| `FILE:LINE` | Run the test whose function holds that line |
| `--rerun-failed` | Run only the tests that failed in the last run started from this directory |
| `--watch` | Run the tests, then run the affected test files again whenever a `.salam` file changes (see Watch mode) |
| `--leaks` | Build unit test files with AddressSanitizer and fail every test whose allocations leak (see Leak checks) |
| `--shuffle[=SEED]` | Run files and tests in a random order; the seed is printed |
| `--count=N` | Run every test N times |
| `--format=pretty\|teamcity\|json\|junit` | Human output (default), TeamCity service messages, JSON events or JUnit XML (see Reporting) |
| `--jobs=N` | Run at most N files at once (default: one per CPU core, at most 256) |
| `--no-parallel` | Run one file at a time |
| `--fail-fast` | Stop starting new files after the first failure |
| `--list` | Print the discovered files and exit |
| `--update` | Rewrite `.out`, `.err` and `// EXPECT:` lines from the actual output (see Golden files) |
| `--verbose` | Also print the `=== RUN` and `--- PASS` lines and the output of passing tests and programs |
| `--bench` | Run the `bench_` functions instead of the tests and print `ns/op` for each (see Benchmarks) |
| `--benchmem` | Run the benchmarks and also print bytes and allocations per op (see Benchmarks) |
| `--benchtime=DURATION` | With `--bench`, run each benchmark for about this long (`2s`, `500ms`, `1.5s`; default `100ms`) |
| `--fuzz=NAME` | Fuzz the one `fuzz_` function whose name matches `NAME` (same patterns as `--run`) with generated inputs (see Fuzz tests) |
| `--fuzztime=DURATION` | With `--fuzz`, stop after about this long (default `10s`) |
| `--cover` | Count how often each statement line of the included source files runs and print the lines that never did (see Coverage) |
| `--cover-out=FILE` | With `--cover`, also write an lcov file |
| `--timeout=MS` | Deadline for each test file: starting the compiler and running the file, in milliseconds (default: no limit) |
| `--report=FILE` | Write a machine-readable summary to FILE (one tab-separated line per file) |
| `--backend=NAME` | `native`, `llvm` or `c` compile the tests (the default is the same as `salam build`: native where it supports the target); `vm` or `tree` interpret them; `js` does not run unit tests |

## What a run prints

Passing tests are quiet. A unit test file that passes prints one line with its
test count and its time; a failing test prints its whole block: the
`=== RUN` line, everything the test printed, and the verdict with its time.

```
=== RUN   test_broken
    math_test.salam:12: ints differ: got 4 want 5
--- FAIL: test_broken (0.1ms)
FAIL math_test.salam: 1 of 3 tests failed (2.3ms)
ok   lib/strings_test.salam: 1 tests passed (1.9ms)
ok   lib/whole_test.salam (210.4ms)
FAIL: 1 of 5 tests failed in 1 of 3 files
```

A test that calls `testing.Skip` prints one `--- SKIP: name (reason)` line,
the file line counts it (`2 tests passed, 1 skipped`), and the summary adds
`SKIP: 1 tests`. In `--format=teamcity` a skipped test is a `testIgnored`
message. A whole-program or compile-check file counts as one test. Its output is shown
only when it fails, under `--- output ---`. `--verbose` prints everything, the
`--- PASS` lines included, and `--bench` always prints the benchmark lines.
Times under a second are shown in milliseconds, longer ones in seconds; a whole
program's time includes building it.

When a test file does not build, the compiler errors are printed once, with the
test file's own name and line numbers, followed by `FAIL file: build failed`.

Parallel runs are deterministic: each file's output is printed in sorted file
order after it finishes, so two runs produce the same text. Each test file is
compiled into its own temporary directory, so parallel builds never share state.

A test that crashes the program (a panic, an out of range index, a fatal
signal) is reported as `--- FAIL: name` with the panic text, and the tests
after it in the same file still run. This holds for every backend, the
interpreters (`--backend=vm`, `tree`) included: the runner starts the file again
after the test that crashed.

## Selecting tests

`--run=NAME` keeps the tests whose name contains `NAME`. `^` and `$` anchor it
to the start and the end of the name, and `|` separates alternatives, so
`--run='^test_add$|parse'` runs `test_add` and every test with `parse` in its
name. A `/` matches the levels of a subtest name one by one: `--run=test_x/case_1`
runs `test_x` and, inside it, only the subtests whose name contains `case_1`.
`--skip=NAME` takes the same patterns and leaves out what they match; a pattern
with a `/` skips only the subtests, never the parent.

`salam test math_test.salam:23` runs the test whose function holds line 23, which
is what an editor sends for "run the test under the cursor". When that line is in
a `bench_` function, the benchmark runs, as with `--bench`.

Every run remembers its failures, per working directory, in a small file under
the system temporary directory. `salam test --rerun-failed` runs only those
tests, and says so when the last run had none. When a recorded test is no
longer in its file, for example after a rename, the whole file runs. When the
file is gone or has no tests left, the normal selection runs. `--rerun-failed`
keeps a failure recorded until it passes, and one that runs nothing ends with
exit code 1. Any other run replaces the record with its own failures, so after
`salam test one_test.salam` the failures of the other files are forgotten.

## Order and repetition

Files and the tests in a file run in a fixed order: files sorted by path, tests
in the order they are written. `--shuffle` puts both in a random order and
prints the seed:

```
salam test: shuffle seed 482913007
```

`--shuffle=482913007` repeats that order, which is how a test that only fails
after another one is found. `--count=N` runs the tests of each file N times in a
row, to catch a flaky test or warm a cache. With `--count` above 1, a test that
crashes the program ends that file's run: it is reported as failed and the tests
after it do not run. A crash that `testing.ExpectPanic` announced is not a
failure, and the other tests and repetitions still run.

## Watch mode

`salam test --watch` runs the tests once and then waits. When a `.salam` file
under the scanned paths changes, or a file that a test file pulls in with
`include` (followed recursively), it runs the test files that the change
affects: the test file itself, or the test files whose includes reach the
changed file. A change to a `.salam` file that no test file includes (a package
reached through `import`, a new file) runs every test file. Each round prints
which file changed and how many test files run:

```text
salam test: watching for changes; press Ctrl+C to stop

salam test: src/calc.salam changed, running 1 test file(s)
ok   tests/calc_test.salam: 3 tests passed (210.4ms)
PASS: 3 tests in 1 files
```

It checks the modification time and size of the files about twice a second, so
it works the same on every system. Ctrl+C stops it, and the tests that are
running with it.

## Assertions

Every assertion counts a pass or records a failure and lets the test go on. The
generic ones take any type their bound allows and print both values on failure,
and each takes an optional last argument, a label that is printed before the
message (`testing.AssertEq(got, want, "empty input")`).

| Function | Persian | Passes when |
| --- | --- | --- |
| `AssertEq(got, want)` | `ادعای برابری` | `got == want`, for any `Equatable` type: numbers, `str`, `char`, `bool` |
| `AssertNe(got, other)` | `ادعای نابرابری` | `got != other` |
| `AssertLt(a, b)`, `AssertLe`, `AssertGt`, `AssertGe` | `ادعای کمتر بودن`, `ادعای بیشتر نبودن`, `ادعای بیشتر بودن`, `ادعای کمتر نبودن` | `a < b`, `a <= b`, `a > b`, `a >= b`, for any `Ordered` type |
| `AssertNear(got, want, tol)` | `ادعای نزدیکی` | the floats differ by at most `tol`, or by at most `tol` times the larger of the two (so `tol` works as an absolute and a relative tolerance); two NaNs count as near, a NaN and a number do not |
| `AssertEqVector(got, want)` | `ادعای برابری وکتور` | two `Vector<T>` have the same length and items; a failure names the first differing index and both lengths |
| `AssertLen(v, n)` | `ادعای تعداد عضوها` | `v.Len() == n` |
| `AssertStartsWith(s, prefix)`, `AssertEndsWith(s, suffix)` | `ادعای شروع شدن با`, `ادعای ختم شدن با` | the string starts or ends with the other one |
| `AssertNotContains(hay, needle)` | `ادعای شامل نبودن` | `needle` does not occur in `hay` |

The older typed assertions (`AssertEqInt`, `AssertEqInt64`, `AssertEqStr`,
`AssertEqFloat`, `AssertContains`, `AssertTrue`, ...) stay as they were.

Strings are shown in quotes with `\n`, `\t` and other control characters
escaped, so a stray space or newline is visible. When either string has more
than one line, `AssertEqStr` and `AssertEq` print the first line that differs
instead, with the line before and after it for context:

```text
    report_test.salam:12: strings differ at line 2 (-want +got; got 3 lines, want 3)
          "name: salam"
        - "version: 0.7"
        + "version: 0.8"
          "license: MIT"
```

`AssertEq` and the other generic assertions build their message with string
interpolation, so they do not accept enums; compare those with
`AssertTrue(a == b)`. `AssertEq` on strings quotes them only when they are empty
or contain spaces, quotes or control characters; `AssertEqStr` always quotes.

```salam
import testing

func double(n: int): int:
    ret n * 2
end

func main:
    testing.AssertEq(double(2), 4)
    testing.AssertEq(double(0), 0, "zero")
    testing.AssertLt(double(1), 3)
    testing.AssertNear(1.0 / 3.0, 0.3333, 0.001)
    words := ["a", "b"]
    testing.AssertEq(words.Len(), 2)
    testing.AssertStartsWith("salam.toml", "salam")
    ret testing.Summary()
end
```

## Failures: `Fail`, `Fatal`, `Skip` and `Require`

An assertion that fails records the failure and lets the test go on, so one run
shows every broken check. Under `salam test` the failure is printed at once,
under the test it belongs to, with the test file and the line of the call
that failed, inside a `testing.Run` lambda or a `try testing.Require...` too:

```text
=== RUN   test_broken
    math_test.salam:25: ints differ: got 4 want 5
--- FAIL: test_broken
```

Every assertion, `Fail`, `Fatal` and `Require` function takes a
`line: int = 0` parameter marked `@caller_line "line"`: the compiler fills a
call that leaves it out with the line of the call. The `file: str = ""`
parameter after it is marked `@caller_file "file"`: when the call sits in a
file pulled in with `include`, the compiler fills it with that file's path,
so a check inside a shared helper file is reported at the helper file and
its line. In the test file itself it stays empty and the test file's name is
shown. A helper that checks on
behalf of its caller can take the line itself and pass it on, so the failure
points at the helper's caller:

```salam fragment
func check_sorted(v: Vector<int>, line: int):
    repeat v.Len() - 1 in i:
        testing.AssertLe(v.Get(i), v.Get(i + 1), "", line)
    end
end
```

An error that the harness catches from a `throw` test (one that no `Require`
or `Fatal` raised) has no call line, so it is shown at the line of the test
function. `@caller_line` (Persian `@خط‌فراخوان`) works on any package-level
function, not on methods: it names an `int` parameter with a default, and
every parameter between the last argument given and that one needs a literal
default. `@caller_file` (Persian `@پرونده‌فراخوان`) names a `str` parameter
right after that one. It is filled only when the line is filled at the same
call and the call is in another file than the program's entry file, so a
helper that passes a line on keeps the test file's name.

A program that calls the assertions from its own `main` (outside
`testing.Begin` and `testing.End`) still gets `FAIL: message` on standard error.

| Function | Persian | Meaning |
| --- | --- | --- |
| `testing.Fail(msg)` | `ثبت شکست` | record a failure with your message and go on |
| `testing.Fatal(msg)` | `شکست قطعی` | record a failure and stop the test |
| `testing.Skip(reason)` | `رد کردن آزمون` | stop the test and report it as skipped, not failed |
| `testing.RequireTrue(cond)`, `RequireFalse(cond)` | `الزام درستی`, `الزام نادرستی` | like `AssertTrue`/`AssertFalse`, but stop the test on failure |
| `testing.RequireEq(got, want)`, `RequireNe(got, other)` | `الزام برابری`, `الزام نابرابری` | for any `Equatable` type (numbers, `str`, `bool`); stop the test on failure |
| `testing.Skipped()`, `SkipReason()` | `رد شده`, `دلیل رد شدن` | whether the current test called `Skip`, and why |
| `testing.FailErr(e)` | `شکست با خطا` | fail the test with `unexpected error: ...`; the runner calls it |
| `testing.AssertThrows(fn)` | `ادعای بروز خطا` | the `throw` lambda `fn` throws an error |
| `testing.AssertThrowsCode(fn, code)` | `ادعای بروز خطا با کد` | `fn` throws an error whose `code` is `code` |
| `testing.AssertNoThrow(fn)` | `ادعای نبود خطا` | `fn` returns without throwing; a failure prints the error |
| `testing.ExpectPanic()` | `انتظار خطای مرگبار` | the rest of the test must crash the program (see below) |

`Fatal`, `Skip` and the `Require` functions stop the test by throwing, so a
test that uses them is declared `throw` and marks each call with `try`. The
runner catches what the test throws: the errors thrown by `Fatal` and `Skip` are
recognised and not reported twice, and any other error fails the test with
`unexpected error: <message>`.

```salam fragment
import os
import testing

func test_config() throw:
    if not os.Exists("app.toml"):
        try testing.Skip("no app.toml in this checkout")
    end
    text := os.ReadFile("app.toml")
    try testing.RequireTrue(text.Len() > 0)
    testing.AssertContains(text, "port")
end
```

Use `Assert*` for checks that can all fail independently, and `Require*` or
`Fatal` when the rest of the test makes no sense after the failure (a file that
did not open, a value that the next steps index into).

`AssertThrows`, `AssertThrowsCode` and `AssertNoThrow` take a lambda declared
`throw` (or one with no `throw`, which never throws) and an optional label.
The lambda runs once; the test goes on either way.

`Require`, `Fatal` and `Skip` inside that lambda stop only the lambda, not the
test around it:

- A `Require` or `Fatal` that fails there has already reported its failure. It
  counts neither as the expected error nor as an unexpected one, and the test
  still fails.
- `Skip` there also counts as neither. The lines after the assertion still run,
  and the test ends as skipped unless something in it fails.

To stop the whole test, call them outside the lambda.

```salam fragment
func test_parse_errors():
    testing.AssertThrows((): _n := try parse("") end)
    testing.AssertThrowsCode((): _n := try parse("x") end, "bad_number")
    testing.AssertNoThrow((): _n := try parse("42") end, "plain number")
end
```

A test that checks a crash (an index out of range, a `Pop` on an empty
`Vector`, a failed `rule`) calls `testing.ExpectPanic()` first; when the program
then crashes in that test, `salam test` reports the test as passed and goes on
with the next one, on every backend. The test passes only if the crash came and
nothing else failed: a failed assertion or subtest, before or after
`ExpectPanic`, still fails it. Only a panic or a fatal signal counts as a crash;
a call to `os.Exit` does not. A test that returns normally after `ExpectPanic`
fails with `expected a panic`. Call it in the test function itself: a crash ends
the whole test, subtests included, so a call in a subtest fails the test. With `--count=N` the test has to panic in every repetition.

```salam fragment
func test_pop_empty():
    testing.ExpectPanic()
    mut v := Vector {} as Vector<int>
    defer v.Free()
    _x := v.Pop()
end
```

## Helpers: `Log`, `TempDir`, `Cleanup` and subtests

| Function | Persian | Meaning |
| --- | --- | --- |
| `testing.Log(msg)` | `ثبت گزارش` | print a note at once, indented under the test with the file and line of the call, like a failure |
| `testing.TempDir()` | `پوشه موقت آزمون` | create a new, empty directory under the system temp directory; every call gives a different one, and it is removed when the test ends |
| `testing.Cleanup(fn)` | `پاک سازی` | run `fn` when the test (or subtest) ends; functions run in reverse order of registration |
| `testing.Run(name, fn)` | `اجرای زیرآزمون` | run `fn` as a subtest named `parent/name`, with its own verdict; returns `true` when it passed |

A subtest prints its own `=== RUN` and `--- PASS`/`--- FAIL` lines, indented
under its parent, and a failing subtest also fails its parent. `fn` may be a
`throw` lambda, so `Require`, `Fatal` and `Skip` stop only that subtest; a
skipped subtest prints `--- SKIP: name (reason)`. Subtests nest, which makes
table-driven tests report each row by name:

```salam fragment
struct Case:
    pub input: str = ""
    pub want: str = ""
end

func test_slug():
    cases := [
        Case { input = "Hello World", want = "hello-world" },
        Case { input = "Salam", want = "salam" }
    ]
    each c in cases:
        testing.Run(c.input, ():
            testing.AssertEq(slug(c.input), c.want)
        end)
    end
end
```

```text
=== RUN   test_slug
    === RUN   test_slug/Hello World
    --- PASS: test_slug/Hello World
    === RUN   test_slug/Salam
    --- PASS: test_slug/Salam
--- PASS: test_slug
```

`--run=test_slug/Salam` selects subtests: the filter is split at `/`, and each
part is matched against the name at that level (`^` and `$` anchor each part,
as for test names). Levels with no part of their own run everything. A newline
in a subtest name is shown as `\n`, and the filters match the shown name.

## Benchmarks: `bench_` functions

A function named `bench_...` (Persian: the word `محک`, as in `محک جمع`) with no
parameters in a `*_test.salam` file is a benchmark. A normal `salam test` ignores
it. `salam test --bench` runs only the benchmarks, each one in a loop that
doubles until the loop takes at least 100 ms, and prints the mean time:

```
=== RUN   bench_add
bench bench_add: 12.4 ns/op (8388608 runs)
--- PASS: bench_add
```

Without help the whole body runs on every iteration, setup included. Two
functions keep setup out of the measurement:

- `testing.Loop()` (Persian `حلقه محک`): write the setup first, then
  `until testing.Loop():` around the work. The body then runs once, and only the
  loop is timed; `Loop` grows the count itself and prints the `bench` line.
- `testing.BenchReset()` (Persian `بازنشانی زمان محک`): call it after the setup
  in a body without `Loop`, and the time spent so far in that iteration is not
  counted. The setup itself still runs again on every iteration, so a slow
  setup makes the benchmark slow to finish; use `Loop` when the setup is heavy.

A benchmark whose assertion fails during the timed work stops early and prints no
timing. An assertion that fails several times on the same line is printed once,
with a count at the end: `add_test.salam:5: failed 100 times`.

```salam fragment
func bench_sum():
    v := make_numbers(10000)
    defer v.Free()
    until testing.Loop():
        testing.AssertTrue(sum(v) > 0)
    end
end
```

`--benchtime=2s` makes each benchmark run for about two seconds instead of
100 ms, which steadies the numbers of fast functions; it takes `ns`, `us`, `ms`,
`s` and `m`, with a fraction if needed (`1.5s`). `--count=N` measures every
benchmark N times in a row and prints a line for each run, so the spread is
visible. `--run=NAME` picks benchmarks by name and
`--format=teamcity` also emits a `buildStatisticValue` message per benchmark.
Use `--backend=c`, `llvm` or `native` for real numbers; the interpreters
(`vm`, `tree`) run the same code much slower.

`--benchmem` runs the benchmarks (it implies `--bench`) and adds the memory one
iteration asks for, rounded down, to each line:

```
bench bench_join: 41.7 ns/op (2097152 runs), 64 B/op, 1 allocs/op
```

`Loop` and `BenchReset` leave the setup out of these numbers as well, and
`--format=teamcity` emits them as two more `buildStatisticValue` messages.

- The count is built into the test program only with `--benchmem`, so other runs
  pay nothing. Compare times from runs without it.
- It counts what goes through `std/mem`: strings, `new`, closures, `Vector`,
  `HashMap` and calls such as `mem.Allocate`. Memory that a foreign C function
  or an `extern` call to `malloc` takes is not seen.
- A reallocation counts as one allocation of the new size, and memory that is
  freed again still counts.
- The counters are not atomic. In a benchmark that allocates on several threads
  the numbers are approximate.
- The interpreters (`--backend=vm` and `tree`) and `--leaks` refuse it.

## Fuzz tests: `fuzz_` functions

A function named `fuzz_...` (Persian: a name whose first word is `فازینگ`) that
takes one `str` parameter and returns nothing (`throw` is allowed) is a fuzz
test. It states something that must hold for every input: it must not crash,
and its assertions must pass.

```salam fragment
import testing

func fuzz_parse_number(s: str):
    n := parse_number(s)
    if n >= 0:
        testing.AssertEq(parse_number(format_number(n)), n)
    end
end
```

Its inputs are the files of the directory `testdata/fuzz/<name>/` next to the
test file (`testdata/fuzz/fuzz_parse_number/`), one input per file, read
as they are. A plain `salam test` runs the function once for each file, as a
subtest named after the file, so the directory is a set of regression tests:

```text
=== RUN   fuzz_parse_number
    === RUN   fuzz_parse_number/1f6f9de91da3f2ab
        number_test.salam:6: values differ: got 0 want 120
    --- FAIL: fuzz_parse_number/1f6f9de91da3f2ab
    === RUN   fuzz_parse_number/digits
    --- PASS: fuzz_parse_number/digits
--- FAIL: fuzz_parse_number (0.2ms)
```

Without the directory the fuzz test runs no input and passes.
`--run=fuzz_parse_number/digits` runs one file. Files whose name starts with
`.` and subdirectories are ignored.

`salam test --fuzz=NAME` runs the one fuzz function whose name matches `NAME`
(the patterns of `--run`; `^fuzz_parse$` when another name contains it) with
new inputs until `--fuzztime` (default 10 seconds) is up or an input fails.
More than one match, or none, is an error. It first runs the seed files as they
are, then inputs built from them by mutation (a byte replaced by a random one,
an ASCII or Persian character, a zero-width non-joiner, a Persian digit or an
emoji inserted, a span deleted or repeated, a number or punctuation token
inserted, two seed files spliced, the end cut off) and fresh ones from the
property generators (`GenText`, `GenStr`, random bytes). Without seed files
every input is fresh. The other tests of the file do not run. The run ends
with a line that counts the inputs:

```text
=== RUN   fuzz_parse_number
fuzz fuzz_parse_number: 212044 inputs, 2 seed files, seed 482913007
--- PASS: fuzz_parse_number (10.0s)
```

When an input fails an assertion, crashes the program (a panic, an index out
of range, a fatal signal) or does not return before the run's deadline (the
fuzz time plus `--timeout`, or plus 60 seconds), the input is written to
`testdata/fuzz/<name>/<hash>`, where `<hash>` is 16 hex digits computed from
its bytes, and the run stops with the command that repeats it:

```text
=== RUN   fuzz_parse_number
    number_test.salam:6: values differ: got 0 want 120
    fuzz: the failing input is saved as testdata/fuzz/fuzz_parse_number/1f6f9de91da3f2ab
    fuzz: rerun it with: salam test number_test.salam --run=fuzz_parse_number/1f6f9de91da3f2ab
fuzz fuzz_parse_number: 11235 inputs, 2 seed files, seed 482913007
--- FAIL: fuzz_parse_number (112.4ms)
```

Commit the file with the fix: from then on a plain `salam test` runs it with
the other seeds. To repeat a failure, use the printed
command. `SALAM_TEST_SEED=<n>` with the printed seed generates the same inputs
again only while the files in the corpus are the same, because they are what
gets mutated. A fuzz function that calls `testing.Skip` rejects that input: it
is counted as skipped in the last line and the run goes on.
`--format=json`, `junit` and `teamcity` report a fuzz test like any other test,
and `teamcity` adds a `buildStatisticValue` with the number of inputs.
`testing.Fuzz(name, fn)` (Persian `فازینگ`) is what the runner calls; a test
can call it too to run a directory of inputs through any function.

Limits:

- An input is a `str`, so it never contains a NUL byte: the generator leaves
  them out and a seed file is cut at its first NUL. `Vector<u8>` parameters
  are not supported.
- The fuzzing is not guided by coverage, and a failing input is saved as
  found, not minimized.
- Before each call the input is written to a file the runner reads after a
  crash, which costs a few microseconds per input.
- `--fuzz` cannot be combined with `--bench`, `--cover`, `--leaks`,
  `--count`, `--shuffle`, `--watch`, `--update` or `--rerun-failed`.

## Golden files: `testing.AssertGolden`

`testing.AssertGolden(name, got)` (Persian `ادعای خروجی مرجع`) compares `got`
with the file `testdata/<name>.golden` in the directory of the test file, and
prints a line diff when they differ. `name` may contain `/` to use
subdirectories of `testdata`. A name that starts with `/`, has a `..` part,
or contains `\` or `:` is a failure, so a test never reads or writes a file
outside `testdata`. Run the tests with `SALAM_TEST_UPDATE=1`
(what `salam test --update` sets) to write the files instead. A file whose
content changes is listed with `updated <path>`, as for `.out` files. Review the
change with `git diff` and commit the files with the test.

```salam fragment
func test_render_report():
    testing.AssertGolden("report", render(sample_rows()))
end
```

A missing file fails the test with a hint to run with `--update`.

## Properties: `testing.Property` and shrinking

`testing` has a small seeded generator and a property runner that need no
`Option` or `Result`:

| Function | Meaning |
| --- | --- |
| `testing.Seed(n)` | reset the generator; the same seed gives the same numbers |
| `testing.GenInt(lo, hi)`, `GenInt64(lo, hi)` | a number in `lo..hi` (both ends included) |
| `testing.GenBool()` | `true` or `false` |
| `testing.GenStr(maxlen)` | a string of at most `maxlen` printable ASCII characters |
| `testing.GenChar()`, `GenFaChar()` | one character as a `str`: printable ASCII from the `GenStr` set, or a Persian letter |
| `testing.GenText(maxlen)` | a string of at most `maxlen` characters mixing ASCII, Persian letters and digits, ZWNJ, punctuation, other scripts and emoji |
| `testing.GenF64(lo, hi)` | a float in `lo..hi` (`hi` excluded) |
| `testing.GenPick(v)` | one item of a `Vector<T>`, which must not be empty: an empty one stops the program with an index out of range |
| `testing.GenInts(maxlen, lo, hi)` | a `Vector<int>` of at most `maxlen` numbers; the caller frees it |
| `testing.Property(name, runs, prop)` | call `prop(case)` `runs` times, each time with a fresh seed derived from a base seed; the first `false` fails the test and names the case |
| `testing.PropertyInt(name, runs, lo, hi, prop)` | call `prop(x)` with numbers in `lo..hi`; a failing number is shrunk toward the value of the range nearest 0 |
| `testing.PropertyStr(name, runs, maxlen, prop)` | call `prop(s)` with `GenStr` strings; a failing string is shrunk by dropping characters and turning the rest into `a` |
| `testing.PropertyInts(name, runs, maxlen, lo, hi, prop)` | call `prop(v)` with `GenInts` vectors; a failing vector is shrunk by removing items and then shrinking each number |

```salam fragment
func test_reverse_twice():
    testing.Property("reverse twice is the identity", 200, (_k: int):
        v := testing.GenInts(20, -50, 50)
        defer v.Free()
        ret v.Len() <= 20
    end)
end
```

A failure prints the base seed. Set `SALAM_TEST_SEED=<n>` to run the same cases
again. `Property` only knows the case number, because its function makes its
own input. The typed variants generate the input themselves, so when a case
fails they shrink it to a small input that still fails and print both:

```text
    sort_test.salam:9: property sum stays small falsified by [52, 98] (shrunk from [23, -35, 87, 75, -2, 28, 14, 63, 98]) at case 4 (rerun with SALAM_TEST_SEED=20260101)
```

```salam fragment
func test_abs():
    testing.PropertyInt("abs is never negative", 500, -1000, 1000, (x: int):
        ret (x < 0 ? -x : x) >= 0
    end)
end
```

Shrinking calls the property again up to 2000 times. A `PropertyInts` property
owns each vector it gets, since passing a `Vector` moves it, so it frees it:
start the lambda with `defer v.Free()`. A `PropertyStr` property only borrows
its string; `testing` frees it after the call, so keep a `str.Clone` if you
need it later. A property failure points at the line of the `Property*` call.

## Coverage: `--cover`

`salam test --cover` rewrites the source files a unit test file pulls in, so
that it can count what runs: the files named by `include "file.salam"` or
`import "example.com/me/lib"`, recursively, and, when such a file is the entry of
a package directory (`shapes/shapes.salam`), the other files of that directory.
Line numbers in failures and panics stay those of your files. The test files
themselves, the standard library, downloaded packages and `pure` or `server`
functions are not instrumented.

After the run it prints one line per file with the covered and total statement
lines, the lines that never ran, the functions that were never called, the
branches that were not all taken, and a total. A branch is an arm of an `if`
statement (the `else`, written or not, is one too) or an arm of a `switch`; an
arm reached through `fallthrough` counts as taken.
`--cover-out=FILE` also writes an lcov `.info` file with line (`DA`), function
(`FN`) and branch (`BRDA`) records for CI tools. With `--format=json`, `junit`
or `teamcity` the table goes to standard error, so that standard output holds
only the report.

`--cover-min=PERCENT` (a whole number from 0 to 100) turns coverage on and makes
the run fail with exit code 1 when the total line coverage is below it, or when
no source file could be instrumented.

Limits: branches inside one expression (`and`, `or`, `?:`, `match`, an `if` used
as a value) and the bodies of loops are not branches; an `if` or `switch` whose
arm is empty gets no branch record; a function whose body is empty gets no
function record; a statement written after another one on the same line is not
counted as a line; counts reach the report only when the test program exits
normally (a crashing test loses the counts of its run); `--bench` is refused.
The counts are the same under `--backend=vm` and `tree`: the probes are plain
calls in the instrumented source, so every backend runs them.

## Exit codes

- `0`: every selected test passed. Skipped files and tests do not fail the run,
  and a run in which all of them were skipped says so without a `PASS` line.
  `salam test` without arguments in a directory without test files says that it
  found none and also ends with `0`. So does `salam test` without a path or a
  filter when every test is in a platform `if` that is not active here.
- `1`: at least one test failed, a file named by `--report` or `--cover-out`
  could not be written, the line coverage is below `--cover-min`, or there was nothing to run: a named file or directory
  holds no test, `--run` (`--run=parent/sub` included), `--fuzz`, `--bench` or
  `--rerun-failed` matches nothing, or `--skip` or the `[test]` table leaves
  nothing
- `2`: the command itself is wrong (a file cannot be read, an unknown
  `--format`, a `FILE:LINE` that no test function holds)
- `130`: stopped with Ctrl+C (or `SIGTERM`) on Linux and macOS; the running tests
  are ended and their temporary files removed; `--watch` ends with it too

A unit test file passes only when its process says that it ran to the end and
that as many tests ended as were selected. A program that ends early with exit
code 0, for example through `os.Exit(0)` in `setup`, fails with `the program
ended before its tests finished`.

## Reporting

`--format=json` prints one JSON object per line, in file order:

| `event` | Fields |
| --- | --- |
| `file_start` | `file` |
| `start` | `file`, `test`, `line` |
| `output` | `file`, `test` (or `stream`: `stdout`/`stderr` for output outside a test), `text` |
| `pass` | `file`, `test`, `ms` |
| `fail` | `file`, `test`, `line`, `message`, `details`, `ms` |
| `skip` | `file`, `test`, `reason` |
| `file_end` | `file`, `status`, `tests`, `passed`, `failed`, `skipped`, `ms`, `reason` |
| `error` | `message`: why the run ends with exit code 1 although no test failed |
| `summary` | `files`, `failed_files`, `tests`, `failed`, `skipped`, `errors` (the last line) |

In `fail`, `message` is the first line of the first failure of the test, and
`details` lists every failure as `file:line: message`, one after the other; a
failure in a subtest has the subtest's name before the message. When the test
then crashed or ran out of time, that is the last line. `line` is the line of
the test function. JUnit puts the same text in `<failure>`, and TeamCity in the
`details` attribute of `testFailed`.

When nothing ran, or a file named by `--report` or `--cover-out` could not be
written, `errors` is 1 and the `error` line before the summary says why. JUnit
then has `errors="1"` and a test case named `run` with an `<error>`.

JSON and JUnit output is always valid UTF-8: a byte that is not becomes U+FFFD,
and so does a NUL byte. In JUnit other control characters become `?`.

A whole-program or compile-check file is one test named after the file.
`--format=junit` prints a JUnit XML report on standard output, one
`<testsuite>` per file and one `<testcase>` per test with its `file` and
`line`, which the test report actions of GitHub and GitLab read:

```sh
salam test --format=junit > report.xml
```

`--format=teamcity` emits `testSuiteStarted`, `testStarted`, `testFailed`,
`testFinished` (with the test's `duration` in milliseconds) and `testIgnored`
messages for editors and CI. TeamCity output is never shortened: passing tests
are reported too. `--report=FILE`
writes one tab-separated line per file: status (`pass`/`fail`/`skip`/`nomatch`/
`notrun`), path, test count, passed, failed, and a reason. Skipped tests are in
the count but not in `passed`. It is useful from scripts that need a summary
without parsing text. A single-file run (`--one`)
writes the same information in the older three-line form instead.

## Backend conformance

`tests/conformance/` holds small programs for the core semantics (integers,
strings, structs, vectors, maps, closures, switch and match, errors, generics,
interfaces, threads, channels). The output of each one is written at the top
as `// EXPECT: line` comments, one per output line, in order.

```sh
sh tools/ci/conformance.sh                     # every backend this machine has
sh tools/ci/conformance.sh --backends "native c" recursion
sh tools/ci/conformance.sh --update native     # rewrite the EXPECT lines
```

The runner builds and runs each program on native, c, llvm, vm, tree and js
and diffs the output with the expected lines. A backend that is not available
(a compiler without llvm, no node) is skipped. Differences that are understood
and accepted live in `tests/conformance/known-differences.txt`, one
`program backend reason` per line; `--strict` also fails when a listed
difference has started to pass, so the list is removed from as bugs are fixed.
The `Conformance` workflow runs it nightly on main with a compiler built from
the checkout. `salam test tests/conformance` runs the same programs on the
default backend.

## Checking the formatter

`sh compiler/tools/bash/fmt-idempotent.sh <salam> tests examples` copies every
`.salam` file under the given directories, runs `salam format -r` twice, and
fails when the second pass changes anything or when a pass drops or edits a
comment line. All 8573 files under `tests` and `examples` pass.

## Leak checks: `--leaks`

`salam test --leaks` builds each unit test file with AddressSanitizer and debug
information, through the C compiler (gcc or clang; tcc has no sanitizer), and
runs it with leak detection on. When the program ends, LeakSanitizer lists the
blocks that nothing points to any more, with the call stack that allocated
them. Each block is charged to the test whose function is on that stack, and
the test fails with a summary under it:

```text
=== RUN   test_parse
    parse_test.salam:12: leaked 96 byte(s) in 2 allocation(s), allocated at line 15
--- FAIL: test_parse (3.1ms)
```

The line is the first one in the test file on the allocation stack: the call in
the test, or a line of a helper in the same file. Memory allocated outside any
test (in `setup`, `teardown` or global values) and memory that the `testing`
package keeps for its own messages are not counted. Whole-program and
compile-check files run as usual. `--leaks` works on Linux only and needs a
compiled backend; it is refused with `--backend=vm` and `tree`. Run it without
a virtual memory limit (`ulimit -v`), which AddressSanitizer cannot start under.
A leak in the last test of a file can be missed, because the old pointer may
still lie on the stack when the program ends.

## Sanitizers

`salam build --asan` builds with AddressSanitizer through the C backend, and
LeakSanitizer comes with it on Linux. `tools/ci/sanitize.sh` runs a fixed set of
programs from `tests/en` that way:

```sh
sh tools/ci/sanitize.sh --salam ./salam                 # both lists, 3 at a time
sh tools/ci/sanitize.sh --salam ./salam --only clean    # the leak free list
KEEP=1 sh tools/ci/sanitize.sh --salam ./salam          # keep the build folders
```

Programs in `tools/ci/sanitize-clean.txt` must report nothing, leaks included.
Their stdout and stderr together must match the `.out` file, as in
`run-tests.sh`; sanitizer reports go to a separate log.
Programs in `tools/ci/sanitize-leaky.txt` leak today, so they run with leak
detection off and still fail on a memory error or a wrong output; when one is
fixed it moves to the clean list. To reproduce a single failure, build the
program yourself and run it with the same options:

```sh
salam build tests/en/features/counter_closure.salam --asan --output=prog
ASAN_OPTIONS=detect_leaks=1 LSAN_OPTIONS=suppressions=tools/lsan.supp ./prog
```

The `Sanitizers` workflow runs the set every night on main with a compiler built
from the checkout. The whole-suite leak ratchets (`tools/bash/leakcheck-programs.sh`
and the compiler's own budget) stay on the release gate.

## Code blocks in the documents

Every ` ```salam ` block in `docs/*.md` is compiled, as are the blog articles
and the lessons of the learn pages. A block must be a whole program. A partial
snippet, a design sketch, a block that only shows a diagnostic or one that
needs files or flags from elsewhere is marked ` ```salam fragment ` and skipped.
When a block is followed by an ` ```output ` block it is run and the output is
compared.

```sh
SALAM=./salam sh tools/ci/check-docs-code.sh              # every docs/*.md
SALAM=./salam sh tools/ci/check-docs-code.sh docs/TESTING.md
```

The `Docs` workflow runs it when `docs/*.md` changes on main. `docs/design/`,
`docs/ai/`, `SKILL.md` and `README.md` are not covered yet: many of their blocks
are sketches of syntax that does not exist yet and need a pass to mark them.
The `books/` folder is archived (see `books/README.md`) and is not compiled.

## Fuzzing the compiler

`sh tools/fuzz/fuzz.sh` is the local entry point of the nightly `Fuzz` workflow:

```sh
sh tools/fuzz/fuzz.sh --salam ./salam --seconds 120 --diff-count 10 --keep /tmp/fuzz-keep
```

It runs, in order, a set of odd inputs from the frontend audit (unclosed
brackets and strings, invisible or confusable Unicode in names, invalid UTF-8,
a NUL byte), a scaling check on a file with an unclosed `println (1` (the CPU
time for 16000 lines may not exceed 5.5 times that of 8000), mutation fuzzing of
the programs under `tests/` through `salam check` for `--seconds` seconds
(`tools/fuzz/frontfuzz.py`), and with `--diff-count` the generated-program
differential fuzzer `tools/fuzz/salamfuzz.salam`. A crash, a hang, an exit
status other than 0 or 1, or an internal error fails the run, and the offending
input is copied to `--keep`. Known failures are listed in
`tools/fuzz/known-failures.txt` and do not fail the run until they are fixed.
