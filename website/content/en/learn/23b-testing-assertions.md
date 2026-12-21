---
title: Assertions
part: Testing
summary: Every check in the testing package, what its failure looks like, and how to test errors and crashes
seo_title: Assertions in Salam tests: values, text, errors and panics
description: All assertions of the Salam testing package with examples: AssertEq, AssertNear, AssertEqVector, labels, text differences, Require and Fatal to stop a test, Skip, AssertThrows for errors and ExpectPanic for crashes.
keywords: Salam assertions, AssertEq, Require, AssertThrows, ExpectPanic, testing package
lead: An assertion states what must be true. Choosing the right one matters, because it decides what you read when it fails. This lesson shows all of them, then how to stop a test early and how to test code that fails or crashes on purpose.
---

> [!NOTE]
> Most of this part needs a release newer than 0.7.6. The command `salam version` prints yours.

## The checks you will use most {#checks}

{{example.test-assert_test}}

| Assertion                                                    | Passes when                                                          |
| ------------------------------------------------------------ | -------------------------------------------------------------------- |
| `AssertEq(got, want)`, `AssertNe(got, other)`                | the two values are equal, or differ                                  |
| `AssertLt(a, b)`, `AssertLe`, `AssertGt`, `AssertGe`         | `a < b`, `a <= b`, `a > b`, `a >= b`                                 |
| `AssertNear(got, want, tol)`                                 | two floats differ by at most `tol`, or by `tol` times the larger one |
| `AssertContains(text, part)`, `AssertNotContains`            | the text has the part in it, or does not                             |
| `AssertStartsWith(text, start)`, `AssertEndsWith(text, end)` | the text starts or ends with the other one                           |
| `AssertLen(v, n)`                                            | the `Vector` has `n` items                                           |
| `AssertEqVector(got, want)`                                  | two `Vector`s have the same items in the same order                  |
| `AssertTrue(cond)`, `AssertFalse(cond)`                      | the condition is true, or false                                      |
| `AssertMsg(cond, text)`                                      | the condition is true; a failure prints your text                    |
| `AssertNil(p)`, `AssertNotNil(p)`                            | a pointer is `null`, or is not                                       |

`AssertEq` takes numbers, text, characters and booleans. Enums and structs do not fit it, so compare those with `AssertTrue(a == b)`.

Compare floats with `AssertNear` and never with `AssertEq`: `0.1 + 0.2` is not exactly `0.3`.

`AssertLen` and `AssertEqVector` take a `Vector`. A literal such as `[1, 2, 3]` is an [array](/learn/arrays/), which is why the example has a small helper that fills a `Vector`. For an array write `AssertEq(len(a), 3)`, or `AssertTrue(a == b)`.

There are also versions for one type: `AssertEqInt`, `AssertEqInt64`, `AssertEqStr`, `AssertEqBool`, `AssertNeInt`, `AssertNeStr`, and `AssertEqFloat(got, want, eps)`. They work as they always did. `AssertEqStr` is worth knowing, because it always puts quotes around the text.

## What a failure says {#messages}

Here every test fails on purpose, so you can see the messages:

{{example.test-messages_test}}

- The order is always what you got first and what you want second.
- The last argument of the newer assertions is a label, printed before the message. Use it in a loop, where one line of code checks many cases.
- Text is shown in quotes, so a space at the end is visible. A newline shows as `\n`.
- For text of several lines you see the first line that differs, with the line before and after it. `-` marks what was wanted and `+` what came.

## Stop the test, or skip it {#stop}

An `Assert` goes on after a failure. When the rest of the test makes no sense without it, use a function that stops:

| Function                                                                       | What it does                                                     |
| ------------------------------------------------------------------------------ | ---------------------------------------------------------------- |
| `testing.Fail(text)`                                                           | records a failure and goes on                                    |
| `try testing.Fatal(text)`                                                      | records a failure and stops the test                             |
| `try testing.RequireEq(got, want)`, `RequireNe`, `RequireTrue`, `RequireFalse` | like the `Assert` of that name, but stops the test on failure    |
| `try testing.Skip(reason)`                                                     | stops the test and reports it as skipped, which is not a failure |

These stop the test by throwing an [error](/learn/defer/), so the test is declared `throw` and each call is marked with `try`:

{{example.test-stop_test}}

In `test_require` the second check never runs. In `test_error` nothing caught the error from `port_of`, so the test failed with `unexpected error` and its message. That means a test can call functions that throw without any extra code: mark the test `throw`, and an error fails it.

`Skip` is for a test that cannot run here: no network, no database, another operating system. A skipped test is counted on its own line, so it is not forgotten.

## Testing errors {#errors}

Good tests also check that wrong input is refused. Give the call to one of these as a lambda:

{{example.test-errors_test}}

| Assertion                    | Passes when                                     |
| ---------------------------- | ----------------------------------------------- |
| `AssertThrows(fn)`           | `fn` throws any error                           |
| `AssertThrowsCode(fn, code)` | `fn` throws an error with this `code`           |
| `AssertNoThrow(fn)`          | `fn` does not throw; a failure prints the error |

Check the `code` where you can: a plain `AssertThrows` also passes when the function fails for another reason. To look at the whole error, catch it yourself as in `test_error_value`, and do not forget the `Fail` after the call.

A `Require`, `Fatal` or `Skip` inside such a lambda stops only the lambda. To stop the whole test, call it outside.

## Testing a crash {#panic}

Some mistakes end the program: an index out of range, `Pop` on an empty `Vector`, a broken [rule](/learn/rules/). When that is the right behaviour, say so first with `testing.ExpectPanic()`:

{{example.test-panic_test}}

- `test_short_vector` crashed as announced, so it passed.
- `test_long_vector` announced a crash that never came: `expected a panic`.
- `test_unexpected_crash` crashed without announcing it, so it failed, with the reason and the line.
- `test_after_the_crash` still ran. A crash ends the process, and `salam test` starts it again after the test that crashed.

`ExpectPanic` covers the rest of the test. Call it in the test function itself and not in a subtest, right before the line that should crash. A check that fails in the same test still fails it, and a call to `os.Exit` does not count as a crash.
