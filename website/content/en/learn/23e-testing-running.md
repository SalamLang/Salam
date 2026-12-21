---
title: Running tests
part: Testing
summary: Pick tests, repeat and shuffle them, watch for changes, measure coverage, find leaks, and report to CI
seo_title: salam test options: run, watch, cover, leaks and CI reports
description: Every way to run Salam tests: choose tests with --run, --skip and file:line, rerun failures, shuffle and repeat, watch mode, coverage, leak checks, timeouts, backends, salam.toml settings, JSON and JUnit reports and exit codes.
keywords: salam test options, coverage, watch mode, leak check, JUnit, CI
lead: A plain salam test is enough for most days. This lesson is about the other days: one test out of hundreds, a test that only fails sometimes, a file that should be tested and is not, and a CI server that wants a report.
---

> [!NOTE]
> Most of this part needs a release newer than 0.7.6. The command `salam version` prints yours.

## Choosing tests {#select}

| Command                             | Runs                                 |
| ----------------------------------- | ------------------------------------ |
| `salam test --run=parse`            | tests with `parse` in their name     |
| `salam test --run='^test_add$'`     | exactly this test                    |
| `salam test --run='add\|sub'`       | tests with either word               |
| `salam test --run=test_table/empty` | this subtest                         |
| `salam test --skip=slow`            | everything but these                 |
| `salam test calc_test.salam:23`     | the test that holds line 23          |
| `salam test --rerun-failed`         | what failed last time in this folder |

`--run` and `--skip` work together. `--rerun-failed` keeps a failure until it passes; any other run starts the list again, so run the failures before you run something else.

## Tests that fail sometimes {#flaky}

```
$ salam test --shuffle
salam test: shuffle seed 482913007
```

`--shuffle` runs files and tests in a random order, which shows tests that depend on each other. Give the printed number back, `--shuffle=482913007`, to get the same order again. `--count=20` runs every test twenty times.

Other switches for a run:

| Option          | Effect                                                                                            |
| --------------- | ------------------------------------------------------------------------------------------------- |
| `--verbose`     | shows passing tests and their output                                                              |
| `--fail-fast`   | starts no more files after the first failure                                                      |
| `--timeout=MS`  | fails a file that runs longer; the build does not count, and without the option there is no limit |
| `--jobs=N`      | runs at most N files at once; the default is one for each CPU core                                |
| `--no-parallel` | runs one file at a time, for tests that share a port or a database                                |
| `--backend=vm`  | runs the tests on the interpreter, with no build step; `native`, `c` and `llvm` build them        |

## Watch mode {#watch}

`salam test --watch` runs the tests and waits. When you save a file, it runs the tests that use that file, and Ctrl+C ends it:

```
salam test: watching for changes; press Ctrl+C to stop

salam test: src/calc.salam changed, running 1 test file(s)
ok   tests/calc_test.salam: 3 tests passed (210.4ms)
PASS: 3 tests in 1 files
```

## Coverage {#cover}

Coverage shows which lines of your code no test has run:

```
$ salam test --cover tests/calc_test.salam
ok   tests/calc_test.salam: 2 tests passed (7.6ms)
coverage
  src/calc.salam                           4/5 80.0%
    uncovered lines: 10
  total                                    4/5 80.0%
PASS: 2 tests in 1 files
```

Line 10 returns `"fail"` for a low score, and no test asks for a low score. That is the use of the number: not to reach 100, but to find what you forgot.

It counts the files that tests bring in with `include` or a local `import`, with the other files of their package directory, but not the tests themselves, the standard library or downloaded packages. It also lists functions that were never called and the lines of an `if` or `switch` where an arm never ran. `--cover-min=80` fails the run when fewer than 80 percent of the lines ran. `--cover-out=cover.info` also writes an lcov file with line, function and branch records for other tools. It needs a compiled backend, so not `vm` or `tree`.

## Memory leaks {#leaks}

On Linux, with gcc or clang installed, `--leaks` fails a test that takes memory and never frees it:

```
$ salam test --leaks leak_test.salam
=== RUN   test_forgets_to_free
    leak_test.salam:4: leaked 72 byte(s) in 1 allocation(s), allocated at line 5
--- FAIL: test_forgets_to_free (0.0ms)
```

The check runs when the program ends and looks for memory that nothing points to any more. A leak in the last test of a file can be missed, because its old pointer may still be lying on the stack. If you are hunting a leak, put another test after it.

## Settings for a project {#toml}

When `salam test` gets no path, it reads the `[test]` table of `salam.toml` in the current folder:

```
[test]
dirs = ["tests", "src"]
exclude = ["tests/slow", "*_wip_test.salam"]
backend = "vm"
flags = ["--ownership=error"]
```

| Key       | Meaning                                                                                |
| --------- | -------------------------------------------------------------------------------------- |
| `dirs`    | folders or files to look in; without it, the whole project                             |
| `exclude` | paths or patterns to leave out: `*` and `?` stay inside one name, `**` crosses folders |
| `backend` | the backend to use; `--backend` on the command line wins                               |
| `flags`   | more compiler options                                                                  |

Everything here is optional. Without the table, `salam test` looks through the whole folder.

## Reports for CI {#ci}

The exit code is enough for a CI job to pass or fail:

| Code  | Meaning                                                                       |
| ----- | ----------------------------------------------------------------------------- |
| `0`   | every test passed; skipped tests do not count against it                      |
| `1`   | a test failed, or there was nothing to run                                    |
| `2`   | the command is wrong, such as an unknown format or a file that does not exist |
| `130` | stopped with Ctrl+C                                                           |

For a list of tests on the CI page, ask for a report:

| Option              | Output                                                      |
| ------------------- | ----------------------------------------------------------- |
| `--format=junit`    | JUnit XML, which GitHub and GitLab can show                 |
| `--format=json`     | one JSON object per line, for your own tools                |
| `--format=teamcity` | TeamCity messages, which editors read                       |
| `--report=FILE`     | a short table, one line per file, next to the normal output |

A job for GitHub Actions needs little more than this, once Salam is installed:

```
- name: Test
  run: salam test --format=junit > report.xml
```

In JSON every event has a name. These are the events of one passing test:

```
$ salam test tests/calc_test.salam --run=great --format=json
{"event":"file_start","file":"tests/calc_test.salam"}
{"event":"start","file":"tests/calc_test.salam","test":"test_great","line":4}
{"event":"pass","file":"tests/calc_test.salam","test":"test_great","ms":0}
{"event":"file_end","file":"tests/calc_test.salam","status":"pass","tests":1,"passed":1,"failed":0,"skipped":0,"ms":1015,"reason":""}
{"event":"summary","files":1,"failed_files":0,"tests":1,"failed":0,"skipped":0,"errors":0}
```

A `fail` event has the first failure in `message`, and all of them, each with its file and line, in `details`.

## Tests that need something {#needs}

A test that needs a server or a key should skip itself when it is not there, with `testing.Skip`. For a program with a golden file, an empty file beside it does the same:

| File               | The test runs only when           |
| ------------------ | --------------------------------- |
| `name.network`     | `SALAM_TEST_NETWORK=1` is set     |
| `name.interactive` | `SALAM_TEST_INTERACTIVE=1` is set |
| `name.redis`       | `SALAM_TEST_REDIS=1` is set       |
| `name.ipv6`        | the machine has IPv6              |
| `name.x11`         | it is Linux with a display        |
| `name.posix`       | it is not Windows                 |
