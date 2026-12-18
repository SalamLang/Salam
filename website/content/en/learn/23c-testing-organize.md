---
title: Subtests, setup and helpers
part: Testing
summary: Test many cases with a table, share setup and cleanup, use temporary folders, and write your own checks
seo_title: Table tests, subtests, setup and helpers in Salam
description: Organise Salam tests: table driven tests with named subtests, setup and teardown functions, Log, TempDir and Cleanup, and your own check functions that report the line of the caller.
keywords: Salam subtests, table driven tests, setup teardown, TempDir, test helpers
lead: After the first few tests the same lines start to repeat. This lesson shows how to test many cases with one test, prepare and clean up around tests, and write your own checks that still point at the right line.
---

> [!NOTE]
> Most of this part needs a release newer than 0.7.6. The command `salam version` prints yours.

## A table of cases {#table}

Write the cases as data, and run each one as a subtest with `testing.Run(name, fn)`:

{{example.test-table_test}}

The name of the failed case tells you what is wrong: the rule that every fourth century is a leap year is missing. A new case is one more line in the table.

- A subtest has its own result, and a failed subtest also fails the test around it.
- Its full name is `test_leap_years/four centuries`. Run only this one with `salam test --run="test_leap_years/four centuries"`.
- Subtests can hold subtests.
- `Require`, `Fatal` and `Skip` inside a subtest stop only that subtest. The lambda you give to `Run` may throw, so no `throw` is needed on the test for that.
- `testing.Run` returns `true` when the subtest passed, for a test whose next step needs it.

When the cases are very small, a label does the job with less code: `testing.AssertEq(is_leap(c.year), c.leap, c.name)`.

## Before and after the tests {#setup}

{{example.test-setup_test}}

| Name       | Persian      | When it runs                            |
| ---------- | ------------ | --------------------------------------- |
| `setup`    | `آماده سازی` | once, before the first test of the file |
| `teardown` | `پاک سازی`   | once, after the last one                |

Both take nothing and return nothing. They run once for the file and not around every test. If a check in `setup` fails, none of the tests run and the file fails, because their results would mean nothing. A failed check in `teardown` fails the file too.

For work around a single test, use these inside it:

| Function              | What it does                                                                                       |
| --------------------- | -------------------------------------------------------------------------------------------------- |
| `testing.TempDir()`   | makes a new empty folder and gives its path; the folder is removed when the test ends              |
| `testing.Cleanup(fn)` | runs `fn` when the test ends, also after a failed check or an error; the last one added runs first |
| `testing.Log(text)`   | prints a note under the test, with its line                                                        |

The output of a passing test is hidden, so a `Log` costs nothing to leave in. You see it when the test fails, or with `--verbose`. Write test files only into a `TempDir`: tests run at the same time, and two that write the same file break each other.

## Your own checks {#helpers}

When three tests repeat the same lines, make them a function. One problem appears: a failure would now point at the line inside the helper, and you want the line of the test that called it. Mark the helper with `@caller_line`:

{{example.test-helper_test}}

`@caller_line "line"` names an `int` parameter with a default value. When a call leaves it out, the compiler fills in the line of the call. The helper passes it on to the assertion, and the failure points into the test.

- It works on functions of a file, not on methods.
- In a helper that lives in another file, add a `file: str = ""` parameter right after `line` and mark it with `@caller_file "file"`, and pass both on. Without it, failures inside an included helper file are reported at that file and its line, which is often good enough.
- The Persian names are `@خط‌فراخوان` and `@پرونده‌فراخوان`.

A check made of several assertions needs nothing more than this: the test sees each failure as its own.

## Good habits {#habits}

- One test checks one behaviour, and its name says which: `test_empty_cart_costs_nothing` tells more than `test_cart2`.
- Test the edges: nothing, one, many, negative, the largest value, text in Persian.
- When you fix a bug, write the test that fails because of it first. Then fix it.
- Do not test how the code works inside. Test what it promises, and you can rewrite it without touching the tests.
