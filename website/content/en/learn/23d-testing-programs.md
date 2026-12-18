---
title: Testing whole programs
part: Testing
summary: Check the output, exit code and errors of a program, keep expected output in files, and test that wrong code is refused
seo_title: Testing whole programs in Salam: EXPECT lines and golden files
description: Test complete Salam programs: EXPECT comments for output and exit codes, golden .out files with input and exit code, salam test --update, AssertGolden, and compile checks with EXPECT-CODE.
keywords: Salam golden files, EXPECT directive, salam test update, AssertGolden, compile check
lead: Some things are only worth testing from the outside: what a program prints, what it ends with, how it treats its input. A test file with its own main is run as a program, and you describe the result you expect.
---

> [!NOTE]
> Most of this part needs a release newer than 0.7.6. The command `salam version` prints yours.

## Expectations in comments {#expect}

A test file that has `main` and no `test_` functions is run as a program. It passes when it ends with exit code 0. Comments at the top of the file say more about what you expect:

{{example.test-program_test}}

The most useful ones:

| Comment                    | Meaning                                                |
| -------------------------- | ------------------------------------------------------ |
| `// EXPECT: text`          | the output contains this text                          |
| `// EXPECT-NOT: text`      | the output does not contain it                         |
| `// EXPECT-LINE: text`     | one line of the output is exactly this                 |
| `// EXPECT-STDERR: text`   | the error output contains this text                    |
| `// EXPECT-EXIT: 3`        | the program ends with this exit code                   |
| `// EXPECT-FILE: want.txt` | the output equals this file                            |
| `// TIMEOUT: 5000`         | stop the program after this many milliseconds and fail |
| `// ONLY-OS: linux, mac`   | run it only there; elsewhere it is skipped             |
| `// SKIP: reason`          | do not run it for now                                  |

They go before the first line of code, one per line, and a file may have several of the same kind. Each has a Persian spelling, such as `// انتظار: سلام`. A name that looks like one of these but is misspelled gets a warning. The [reference](/learn/testing-reference/) lists them all.

The program can use assertions as well: a failed `testing.AssertEq` in its `main` fails the test.

## Expected output in a file {#golden}

For more than a few lines, keep the expected output in a file with the name of the program and the ending `.out`. Such a program is a test whatever its name is:

```
tests/table.salam
tests/table.out
```

The output has to equal the file exactly. When it does not, you see the first line that differs:

```
$ salam test tests/table.salam
FAIL tests/table.salam: 1 check(s) failed (770.9ms)
  output does not match tests/table.out
  line 3: want 3 8
  line 3: got  3 9
```

Look at the difference first. If the new output is the right one, let `salam test` write it:

```
$ salam test --update tests/table.salam
updated tests/table.out
ok   tests/table.salam (684.7ms)
PASS: 1 tests in 1 files
```

`--update` believes the program, so read the change with `git diff` before you commit it. It also rewrites `// EXPECT:` lines. A program that crashed, ran out of time or ended with the wrong exit code is not updated.

More files can stand beside the program:

| File                                                 | Meaning                                                               |
| ---------------------------------------------------- | --------------------------------------------------------------------- |
| `name.out`                                           | the expected output, with the error output mixed in as it was printed |
| `name.err`                                           | the expected error output, kept apart from `name.out`                 |
| `name.in`                                            | what the program reads as its input                                   |
| `name.exit`                                          | the exit code it must end with; 0 without this file                   |
| `name.linux.out`, `name.windows.out`, `name.mac.out` | used instead of `name.out` on that system                             |

`name.in` is how you test a program that asks questions: write the answers into the file, one per line.

A file whose name starts with `_` is never a golden test, which is handy for helpers.

## Golden files inside a test {#assertgolden}

A unit test can compare a long result with a file too:

```salam
func test_report():
    testing.AssertGolden("report", render())
end
```

The expected text is in `testdata/report.golden` next to the test file. You do not write it by hand: the first run says it is missing, and `--update` creates it.

```
$ salam test golden_test.salam --update
updated ./testdata/report.golden
ok   golden_test.salam: 1 tests passed (8.7ms)
PASS: 1 tests in 1 files
```

When the result changes later:

```
$ salam test golden_test.salam
=== RUN   test_report
    golden_test.salam:8: golden ./testdata/report.golden differs at line 2 (-want +got; got 3 lines, want 3)
          "name: salam"
        - "stars: 5"
        + "stars: 4"
          ""
--- FAIL: test_report (0.0ms)
```

Commit the files in `testdata` together with the tests.

## Code that must not compile {#compile}

A library often wants to be sure that wrong use is refused. `// EXPECT-CODE:` turns a file into a compile check: it is not run, and it passes when the compiler reports that error.

```salam
// EXPECT-CODE: E059
func main:
    unused := 1
end
```

| Comment                 | Meaning                              |
| ----------------------- | ------------------------------------ |
| `// EXPECT-CODE: E059`  | the compiler reports this code       |
| `// EXPECT-MSG: text`   | its output contains this text        |
| `// EXPECT-WARNINGS: 2` | it prints exactly this many warnings |
| `// EXPECT-FIXES: 1`    | it offers exactly this many fixes    |

If the code compiles after all, the test fails:

```
FAIL check_test.salam: 1 check(s) failed (194.4ms)
  expected error code E059
  --- compiler output ---
  check_test.salam: no errors
```

## Options for one file {#options}

| Comment                  | Meaning                                                            |
| ------------------------ | ------------------------------------------------------------------ |
| `// FLAGS: --backend=vm` | compiler options for this file                                     |
| `// DEFINE: DEBUG`       | defines a name for [compile time](/learn/compile-time/) conditions |
| `// CONST: LIMIT=42`     | sets a constant                                                    |
