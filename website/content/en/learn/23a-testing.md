---
title: Your first tests
part: Testing
summary: Write a test file, run it with salam test, read a failure, and decide where tests live in a project
seo_title: Writing tests in Salam: your first test file and salam test
description: Learn to test Salam programs: write test_ functions in a _test.salam file, run them with salam test, read what a failure says, keep tests in the same file, beside the code or in a tests folder, and test a package.
keywords: Salam testing, salam test, unit tests, test file, testing tutorial
lead: A test is a small function that runs your code and checks the answer. Salam has everything for it built in: the testing package to write checks with, and the salam test command to find and run them. This lesson takes you from an empty file to a tested project.
---

> [!NOTE]
> Most of this part needs a release newer than 0.7.6. The command `salam version` prints yours.

## A test file {#first}

Put tests in a file whose name ends in `_test.salam`. Import `testing`, and write each test as a function whose name starts with `test_`, with no parameters and no result:

{{example.test-first_test}}

There is no `main`: `salam test` writes one for you, calls every test and counts the results. `testing.AssertEq(got, want)` compares two values. When they are equal nothing is printed, so passing tests stay quiet; `--verbose` names each one.

In a Persian file the name of a test starts with the word `آزمون`, as in `آزمون جمع`, and the package is called `آزمایش`.

## When a test fails {#failure}

This `discount` has a bug: it takes away the percentage as if it were an amount of money.

{{example.test-broken_test}}

Read the output from the top:

- `=== RUN` and `--- FAIL` name the test that failed. The one that passed is not shown.
- Each line between them is one failed check: the file, the line of the check, and the two values. `got` is what your code gave and `want` is what the test expects.
- The second check ran although the first had failed. An assertion records the failure and goes on, so one run shows every problem.
- The last line counts the whole run, and the command ends with exit code 1, which is how a script or a CI job notices.

Fix the function (`price - price * percent / 100`), run the command again, and the file passes.

## Which files are found {#files}

| Command                      | What it runs                              |
| ---------------------------- | ----------------------------------------- |
| `salam test`                 | every test file under the current folder  |
| `salam test src tests`       | every test file under these folders       |
| `salam test math_test.salam` | one file                                  |
| `salam test --list`          | nothing; it prints the files it would run |

A file is a test file when its name ends in `_test.salam` or `.test.salam`. These English endings are used in Persian projects too. A program with its expected output in a file beside it is also a test; the lesson on [testing whole programs](/learn/testing-programs/) covers that. Folders named `.git`, `node_modules`, `build`, `out`, `target`, `dist`, `vendor`, `bin` and `obj` are skipped.

Every file runs in a process of its own and several run at once, so a crash in one file does not touch the others. The output still comes in a fixed order.

## Where to put tests {#where}

Salam does not force a layout. There are three places, and one command finds them all.

### In the same file

A program of one file can keep its tests next to its code, even with a `main`:

```salam
import testing

func double(x: int): int:
    ret x * 2
end

func test_double():
    testing.AssertEq(double(4), 8)
    testing.AssertEq(double(-1), -2)
end

func main:
    println "twice five is", double(5)
end
```

```
$ salam run app.salam
twice five is 10

$ salam test app.salam
ok   app.salam: 1 tests passed (8.7ms)
PASS: 1 tests in 1 files
```

`salam run` and `salam build` do not complain that `test_double` is never called, and leave it out of the finished program. `salam test app.salam` runs the tests and not your `main`. Name the file: `salam test` on its own only looks at files with a test name.

### Beside the code

Put `calc_test.salam` next to `calc.salam` and include the file under test:

```salam
import testing
include calc "calc.salam"

func test_add():
    testing.AssertEq(calc.Add(2, 3), 5)
end
```

Such a test sees what any other user of the file sees: the `pub` functions. This is the usual choice for a project with several files.

### In a tests folder

Put tests that use several parts of the project together, and tests of the whole program, in `tests/`, and include the code with a path such as `"../src/calc.salam"`.

## Testing a package folder {#package}

A [package folder](/learn/packages/) can hold its own tests. With `calc/calc.salam` as the package, write `calc/calc_test.salam`, starting with `include calc "calc.salam"`. The test file is not part of the package, so programs that include the package are built without it. A file with a test name joins the package only when its first line is the package's own `package calc`.

## Things to know {#notes}

- A `test_` function that takes a parameter or returns a value is not a test. `salam test` prints a warning with its name and the reason.
- A test that sits in a file you `include` does not run from your test file. A warning names it and the command that runs it.
- Tests run in the order they are written, but do not rely on it: a test that needs another one to run first breaks when you run it alone.
- When nothing ran, for example because you misspelled a name in `--run`, the command ends with exit code 1. A green result always means that tests ran.

## Run tests from the editor {#editor}

The Visual Studio Code extension shows **Run test** above every test and **Run benchmark** above every benchmark, and lists them in the Testing view, with each failure marked on its line. The JetBrains plugin shows the tests as a tree.
