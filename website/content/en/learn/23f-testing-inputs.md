---
title: Properties and fuzzing
part: Testing
summary: Let the computer look for the input you did not think of, with random properties and fuzz tests
seo_title: Property tests and fuzz tests in Salam
description: Find bugs with generated input in Salam: testing.Property and the Gen functions, failures shrunk to the smallest case, repeating a run with its seed, and fuzz_ functions with salam test --fuzz.
keywords: Salam property testing, fuzzing, fuzz test, random input, shrinking
lead: So far you chose every input yourself, and you only test what you think of. In this lesson you write down a rule that must hold for every input, and the computer looks for one that breaks it.
---

> [!NOTE]
> Most of this part needs a release newer than 0.7.6. The command `salam version` prints yours.

## A rule instead of an example {#property}

{{example.test-property_test}}

`testing.Property(name, runs, fn)` calls `fn` as many times as you say. `fn` makes its own random input, and returns `true` when the rule held. Here a list that is reversed twice must be the same list again, for 200 random lists.

`testing.PropertyInt` makes the number for you. The rule in `test_clamp` is broken for every number below zero. Look at what it reports: the number it found was -672, and it went on looking for a simpler one until it had `-1`. This is called shrinking, and `-1` shows the mistake at once.

| Function                                       | What `fn` gets                                                       |
| ---------------------------------------------- | -------------------------------------------------------------------- |
| `Property(name, runs, fn)`                     | the number of the case; it makes its own input, which is not shrunk  |
| `PropertyInt(name, runs, lo, hi, fn)`          | a number from `lo` to `hi`                                           |
| `PropertyStr(name, runs, maxlen, fn)`          | a text of at most `maxlen` characters                                |
| `PropertyInts(name, runs, maxlen, lo, hi, fn)` | a `Vector<int>`, which `fn` has to free: start with `defer v.Free()` |

## Making random input {#generators}

| Function                             | Gives                                                                      |
| ------------------------------------ | -------------------------------------------------------------------------- |
| `GenInt(lo, hi)`, `GenInt64(lo, hi)` | a whole number, both ends included                                         |
| `GenF64(lo, hi)`                     | a float; `hi` itself never comes                                           |
| `GenBool()`                          | `true` or `false`                                                          |
| `GenStr(maxlen)`                     | text of plain ASCII characters                                             |
| `GenText(maxlen)`                    | text with Persian letters and digits, half-spaces, other scripts and emoji |
| `GenChar()`, `GenFaChar()`           | one ASCII character, or one Persian letter                                 |
| `GenInts(maxlen, lo, hi)`            | a `Vector<int>`; free it when you are done                                 |
| `GenPick(v)`                         | one item of a `Vector` that is not empty                                   |

Use `GenText` for anything that handles text. Most mistakes with Persian text never show up with ASCII.

## The same numbers again {#seed}

The numbers are random but not new on every run: they start from a fixed seed, so a failure today is the same failure tomorrow. The message names the seed. To try other numbers, or to repeat a run from another machine, set it yourself:

```
SALAM_TEST_SEED=7 salam test
```

Inside a test, `testing.Seed(7)` does the same for the `Gen` functions.

## Good rules {#rules}

- There and back: decode what you encoded and get the start again.
- Twice is the same as once: sorting a sorted list, trimming a trimmed text.
- Compare with a simple version: the fast function agrees with the slow and obvious one.
- A limit: the result is never longer than the input, or always between two numbers.

## Fuzz tests {#fuzz}

A fuzz test is for code that reads text from outside: a parser, a file format, a command. It is a function whose name starts with `fuzz_` (in Persian, the word `فازینگ`), with one `str` parameter:

{{example.test-fuzz_test}}

It must not crash, and its checks must pass, whatever the text is.

A plain `salam test` runs it only with the inputs you saved: each file in `testdata/fuzz/fuzz_first_word/`, next to the test file, is one input. Without any it passes. To look for new ones, name the function:

```
salam test test-fuzz_test.salam --fuzz=fuzz_first_word --fuzztime=30s
```

It runs until the time is up (10 seconds if you do not say) or an input fails. It changes your saved inputs at random and makes new ones of its own.

## What a find looks like {#find}

This parser trusts that every character is a digit:

```salam
func parse_digits(text: str): int:
    mut n := 0
    repeat text.Len() in i:
        n = n * 10 + (text[i] as int - '0' as int)
    end
    ret n
end

func fuzz_parse_digits(text: str):
    testing.AssertGe(parse_digits(text), 0)
end
```

```
$ salam test number_test.salam --fuzz=fuzz_parse_digits --fuzztime=2s
=== RUN   fuzz_parse_digits
    number_test.salam:12: expected -490 >= 0
    fuzz: the failing input is saved as testdata/fuzz/fuzz_parse_digits/0699d6024ee421bf
    fuzz: rerun it with: salam test number_test.salam --run=fuzz_parse_digits/0699d6024ee421bf
fuzz fuzz_parse_digits: 5 inputs, 1 seed files, seed 7
--- FAIL: fuzz_parse_digits (0.4ms)
```

The input is saved as a file, so from now on every `salam test` tries it again. Fix the function, and commit the file with the fix: the mistake cannot come back unseen.

- A crash and a call that never returns are saved in the same way.
- Put a few good examples in the folder first. Changing real input finds more than starting from nothing.
- To refuse an input that is not interesting, declare the function `throw` and call `try testing.Skip("reason")`.
- The text never contains a zero byte, and a saved input is kept as it was found, not made smaller.
- `testing.Fuzz(name, fn)` runs the saved files of a folder through any function, from a normal test.
