---
title: Strings and text
part: Getting started
summary: String literals and escapes, joining text, bytes and characters, the str package, comparing text and reading numbers from text
seo_title: Strings and text in Salam | Lesson 5 of the Salam course
description: Strings in Salam: escapes, raw and multi-line strings, joining with +, bytes versus characters, string methods, the str package and StringBuilder, comparing text, and reading numbers written with Persian digits.
keywords:
lead: Strings hold text, and Salam is Unicode from the ground up, so text in any script behaves like any other text. The one thing to keep in mind is that a string is stored as UTF-8 bytes, and some operations count bytes while others count characters.
---

## Ways to write a string {#literals}

- `"..."` is an ordinary string. Escapes work inside it: `\n` (a new line), `\t` (a tab), `\"`, `\\`, `\e` (the escape character, used for terminal colours), and `\uHHHH` or `\u{H...}` for any Unicode character by its code (`\u{1F600}` is a smiley).
- `` `...` `` (backticks) is a raw string: everything inside stays exactly as written, backslashes and quotes included, and it may span several lines. It is the easy way to write file paths, regular expressions and JSON.
- `"""..."""` is a multi-line string in which escapes still work.

{{example.str-literals}}

An ordinary `"..."` string has to end on the line where it starts; for text over several lines use `"""` or backticks. Persian files have one more form, `«...»`, which an English file does not accept.

## Joining strings {#concat}

Join strings with `+`. When one side is a number or a `bool`, it is turned into text for you, so no separate conversion is needed. `+=` adds to the end of a `mut` string. To put a value into the middle of a text, write it inside `${{ }}`: `"Hello ${{name}}, you are ${{age + 1}}"` has the same value as `"Hello " + name + ", you are " + (age + 1)`. Any expression fits between the braces, and `"${name}"` with a single brace is plain text. To write the characters `${{` themselves, double the dollar sign: `$${{`.

{{example.str-concat}}

Look at the second line of output. `+` works from left to right, so `"Total: " + 2` is already text by the time `3` arrives, and the result is `Total: 23`. Put the arithmetic in parentheses when you want the sum.

## Bytes and characters {#chars}

A string is stored as UTF-8. An English letter takes one byte, but `é` takes two, and so does a Persian letter. That is why there are two kinds of length and two kinds of position:

- `len()`, `substr` and `find` count **bytes**. They are fast, and exact for ASCII text.
- `char_count()`, `char_substr`, `char_at` and `char_find` count **characters**. Use them whenever the text might not be plain English.

{{example.str-chars}}

`"سلام"` is 8 bytes but 4 characters, and the letter `م` is character 3 but byte 6. The `preview` function cuts a title to a number of characters, which is what a reader expects. Cutting it with `substr` could split a letter in half and print a broken symbol. Indexing with `word[0]` also reads a single byte, as a `char`, so it is only the right tool for ASCII.

To visit every character, walk the string with `each`. `each ch in s` gives each character as a short `str`, so `ch` can be compared with `"ی"` or printed directly, and `each i, ch in s` adds the character number. It reads the string once from start to end, which is much faster on long text than calling `char_at(i)` in a `repeat` loop. When you really want the raw bytes, write `each b in s.bytes()`: `b` is a `char`, and the number beside it is the byte position.

{{example.str-each}}

A character here is one Unicode code point. Most letters are a single code point, but some symbols the eye sees as one, such as a waving hand with a skin tone, are two; `str.Graphemes(s)` splits text into those visible units.

## String methods {#methods}

These methods are built into every string. None of them changes the string it is called on; they give back a new value.

{{example.str-methods}}

| Method                                                   | What it does                                                              |
| -------------------------------------------------------- | ------------------------------------------------------------------------- |
| `len()`                                                  | The length of the string in bytes                                         |
| `char_count()`                                           | The number of characters, which differs from the byte count outside ASCII |
| `substr(start, count)`                                   | Cut a piece out of the string, counted in bytes                           |
| `char_substr(start, count)`, `char_at(i)`                | The same, counted in characters                                           |
| `find(text)`, `char_find(text)`                          | Where some text starts (in bytes or in characters), or `-1`               |
| `starts_with(text)`, `ends_with(text)`, `includes(text)` | Test the start, the end, or anywhere in the string                        |
| `split(separator)`                                       | Break the string into a `Vector<str>` of pieces                           |
| `trim()`                                                 | Remove the spaces at both ends                                            |
| `concat(text)`                                           | Join text onto the end                                                    |
| `upper()`, `lower()`, `repeat(n)`                        | Change the case, or repeat the text `n` times                             |
| `to_int()`, `to_float()`                                 | Turn text into a number                                                   |

A string can never be changed in place: `s[0] = 'x'` is a compile error. Build a new string instead.

## The str package {#str}

For more than the built-in methods, import the [str](/std/str/) package. It splits and joins, trims prefixes and suffixes, replaces, counts and changes case. The example reads a settings line of the kind you find in a config file or a form.

{{example.str-parse}}

`Split` and `Fields` return a `Vector`, which has to be freed, hence the `defer ... free()` lines. `Fields` splits on any run of spaces, so it is the one to use on words a person typed.

## Building text in pieces {#builder}

Every `+` makes a new string. That is fine for a line or two, but text built up in a loop is better made with a `StringBuilder`: `str.NewBuilder` starts one, `str.BufAppend` adds text, `str.BufStr` reads out the result and `str.BufFree` releases it. `fmt.PadLeft` and `fmt.PadRight` from the [fmt](/std/fmt/) package pad text to a width in characters, which lines up the columns of this receipt.

{{example.str-builder}}

## Comparing strings {#compare}

`==` and `!=` compare the contents of two strings, and `<` and `>` put them in order. `str.Compare` gives `-1`, `0` or `1`, the shape a sort function wants. `str.EqualFold` compares without caring about upper and lower case, which is what you want for usernames and email addresses.

{{example.str-compare}}

The order is the order of the character codes, not dictionary order. Every capital letter comes before every small one, so `"Zebra" < "apple"` is true. Persian has the same catch: the letters `پ چ ژ گ` have higher codes than the rest of the alphabet, so `"گل" < "لاله"` is false even though `گ` comes before `ل` in Persian.

## Text and numbers {#numbers}

`to_int()` and `to_float()` read a number from the start of a string, and they accept Persian and Arabic digits as well as English ones. They never report an error: they stop at the first character that is not part of the number, and text with no number at all gives `0`. So when the text comes from a user, check it first. The example cleans up a phone number typed with Persian digits and then checks that only digits are left.

{{example.str-digits}}

`str.ToEnglishDigits` and `str.ToPersianDigits` convert the digits inside a string and leave everything else alone. Salam always prints numbers with English digits, so `ToPersianDigits` is the last step when the output is for Persian readers.

## Things to watch for {#pitfalls}

- `len()` counts bytes. For anything a person reads (a character limit, a column width, a preview) use `char_count()` and the `char_` methods.
- `+` goes left to right: `"n" + 3 + 4` is `"n34"`, and `3 + 4 + "n"` is `"7n"`.
- `"12abc".to_int()` is `12` and `"abc".to_int()` is `0`; neither tells you something was wrong.
- A string ends at its first zero byte: `"a\0b".len()` is `1`. Keep binary data in a byte buffer, not in a `str`.
- Ordering with `<` follows character codes, not the alphabet of any language.

> [!NOTE]
> The full list of text functions, including Unicode classification, normalization and grapheme clusters, is on the [str](/std/str/) page of the library reference.
