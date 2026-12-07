# Persian and English terms

One table per kind of word, listing the English and the Persian spelling of every
language concept the compiler knows. Persian words that cover two English words
are explained under the table.

This page is generated from `compiler/langpack.salam` and
`compiler/semantic/semantic.salam` by `tools/bash/gen-glossary.py`; do not edit it
by hand. `python3 tools/bash/gen-glossary.py --check` fails when the page is out of
date, and it also fails when a keyword has no description here or a table is not
index aligned. The rules for choosing new names are in
[design/naming-standard.md](design/naming-standard.md).

## Keywords

| Concept                                             | English      | Persian        |
| --------------------------------------------------- | ------------ | -------------- |
| function declaration                                | `func`       | `تابع`         |
| return from a function                              | `ret`        | `برگشت`        |
| conditional                                         | `if`         | `اگر`          |
| else branch                                         | `else`       | `وگرنه`        |
| loop that runs while its condition is true          | `until`      | `تا`           |
| names the type in an `impl Interface on Type` block | `on`         | `بر`           |
| mutable binding                                     | `mut`        | `ناپایا`       |
| constant declaration                                | `const`      | `پایا`         |
| new type built on another type                      | `type`       | `گونه`         |
| struct declaration                                  | `struct`     | `ساختار`       |
| enum declaration                                    | `enum`       | `جداشمار`      |
| end of a block                                      | `end`        | `پایان`        |
| import a package                                    | `import`     | `واردسازی`     |
| type cast                                           | `as`         | `برگردان`      |
| boolean true                                        | `true`       | `درست`         |
| boolean false                                       | `false`      | `نادرست`       |
| null value                                          | `null`       | `پوچ`          |
| the receiver inside a method                        | `this`       | `این`          |
| leave a loop or switch arm                          | `break`      | `بشکن`         |
| next loop iteration                                 | `continue`   | `گذر`          |
| page block (a soft keyword)                         | `page`       | `صفحه`         |
| package declaration                                 | `package`    | `بسته`         |
| print without a newline                             | `print`      | `چاپ`          |
| print with a newline                                | `println`    | `سرچاپ`        |
| print to standard error                             | `printerr`   | `نادرست‌چاپ`   |
| print to standard error with a newline              | `printerrln` | `نادرست‌سرچاپ` |
| read one line from standard input                   | `input`      | `ورودی`        |
| run at scope exit                                   | `defer`      | `دیرکن`        |
| block of foreign function declarations              | `extern`     | `درون‌داد`     |
| interface declaration                               | `interface`  | `میانجی`       |
| public visibility                                   | `pub`        | `همگانی`       |
| inline function                                     | `inline`     | `درخط`         |
| never inline                                        | `noinline`   | `نادرخط`       |
| pure function                                       | `pure`       | `ناب`          |
| function that does not return                       | `noret`      | `نابرگشت`      |
| deprecated declaration                              | `deprecated` | `بی‌کاره`      |
| component declaration                               | `component`  | `بخش`          |
| counting loop                                       | `repeat`     | `تکرار`        |
| implement an interface for a type                   | `impl`       | `کاربست`       |
| range bound in `repeat a to b`                      | `to`         | `تا`           |
| step of a `repeat` range                            | `by`         | `هر`           |
| loop over a collection                              | `each`       | `هر`           |
| iteration source                                    | `in`         | `در`           |
| pattern match expression                            | `match`      | `همخوان`       |
| logical and                                         | `and`        | `و`            |
| logical or                                          | `or`         | `یا`           |
| logical not                                         | `not`        | `وارونه`       |
| switch statement                                    | `switch`     | `ترابرد`       |
| include another source file                         | `include`    | `فراخوانی`     |
| export a symbol                                     | `export`     | `برون‌داد`     |
| call that may throw                                 | `try`        | `تلاش`         |
| catch an error                                      | `catch`      | `گرفتن خطا`    |
| throw an error                                      | `throw`      | `پرتاب خطا`    |

`until` and `to` share the Persian word `تا`, and `by` and `each` share `هر`; the
parser tells them apart by position. The `page` block word is `صفحه` in Persian.
It is a soft keyword, so it can still be used as a name.

## Comparison words

Words that stand for the comparison operators.

| Concept               | English | Persian       |
| --------------------- | ------- | ------------- |
| equal                 | `eq`    | `برابر`       |
| not equal             | `neq`   | `نابرابر`     |
| less than             | `lt`    | `کوچکتر`      |
| greater than          | `gt`    | `بزرگتر`      |
| less than or equal    | `lte`   | `کوچکتربرابر` |
| greater than or equal | `gte`   | `بزرگتربرابر` |

## Entry function

| Concept             | English | Persian |
| ------------------- | ------- | ------- |
| entry function name | `main`  | `ریشه`  |

In Persian source the entry function is `تابع ریشه`.

## Words in `extern` link lists

| Concept                      | English     | Persian  |
| ---------------------------- | ----------- | -------- |
| link kind in an extern block | `link`      | `پیوند`  |
| static linking               | `static`    | `ایستا`  |
| dynamic linking              | `dynamic`   | `پویا`   |
| macOS framework linking      | `framework` | `چارچوب` |

## Built-in functions

| Concept                          | English          | Persian           |
| -------------------------------- | ---------------- | ----------------- |
| length of a collection or string | `len`            | `طول`             |
| hash of a value                  | `hash`           | `درهم`            |
| environment variable             | `env`            | `متغیر‌محیطی`     |
| command line arguments           | `args`           | `آرگومان‌ها`      |
| language code of the source      | `lang`           | `زبان`            |
| character code of a character    | `char_code`      | `کدنویسه`         |
| character from a code            | `char_from_code` | `نویسه‌ازکد`      |
| start a thread                   | `spawn`          | `نخ‌ساز`          |
| wait for a thread                | `join`           | `نخ‌پیوند`        |
| call a handler                   | `callhandler`    | `فراخوان‌دستگیره` |
| atomic load                      | `atomic_load`    | `اتمی‌بخوان`      |
| atomic store                     | `atomic_store`   | `اتمی‌بنویس`      |
| atomic add                       | `atomic_add`     | `اتمی‌بیفزا`      |
| atomic swap                      | `atomic_swap`    | `اتمی‌جابجا`      |
| atomic compare and swap          | `atomic_cas`     | `اتمی‌مقایسه`     |
| size of a type                   | `size`           | `اندازه`          |

## Primitive types

Persian digits and ASCII digits are both accepted in the numeric types, so the
Persian column lists both spellings.

| Concept           | English        | Persian                       |
| ----------------- | -------------- | ----------------------------- |
| no value          | `void`         | `تهی`                         |
| boolean           | `bool`         | `منطقی`                       |
| character         | `char`         | `نویسه`                       |
| string            | `str`          | `رشته`                        |
| Unicode character | `uchar`        | `یونیکد`                      |
| i8                | `i8`           | `صحیح۸`, `صحیح8`              |
| i16               | `i16`          | `صحیح۱۶`, `صحیح16`            |
| i32               | `i32`, `int`   | `صحیح۳۲`, `صحیح`, `صحیح32`    |
| i64               | `i64`          | `صحیح۶۴`, `صحیح64`            |
| u8                | `u8`           | `طبیعی۸`, `طبیعی8`            |
| u16               | `u16`          | `طبیعی۱۶`, `طبیعی16`          |
| u32               | `u32`, `uint`  | `طبیعی۳۲`, `طبیعی`, `طبیعی32` |
| u64               | `u64`          | `طبیعی۶۴`, `طبیعی64`          |
| usize             | `usize`        | `اندازه مثبت`                 |
| size              | `size`         | `اندازه`                      |
| f32               | `f32`, `float` | `اعشار۳۲`, `اعشار`, `اعشار32` |
| f64               | `f64`          | `اعشار۶۴`, `اعشار64`          |
| i128              | `i128`         | `صحیح۱۲۸`, `صحیح128`          |
| u128              | `u128`         | `طبیعی۱۲۸`, `طبیعی128`        |

## Built-in types

| Concept       | English   | Persian         |
| ------------- | --------- | --------------- |
| built-in type | `Vector`  | `وکتور`         |
| built-in type | `HashMap` | `نگاشت`         |
| built-in type | `MapIter` | `پیمایشگرنگاشت` |
| built-in type | `File`    | `پرونده`        |
| built-in type | `Variant` | `گوناگون`       |

## Built-in methods

The English column is the canonical spelling in the compiler. A PascalCase
front door for these names is described in
[design/naming-standard.md](design/naming-standard.md). These methods are on
`Vector`, `HashMap`, `str` and `File` values.

| English       | Persian             |
| ------------- | ------------------- |
| `push`        | `بیفزا`             |
| `pop`         | `دربیاور`           |
| `get`         | `بگیر`              |
| `get_or`      | `دریافت با پیش فرض` |
| `ref`         | `ارجاع`             |
| `set`         | `بنشان`             |
| `len`         | `طول`               |
| `cap`         | `ظرفیت`             |
| `free`        | `آزادکن`            |
| `put`         | `درج`               |
| `has`         | `دارد`              |
| `remove`      | `حذف`               |
| `size`        | `اندازه`            |
| `is_empty`    | `خالی است`          |
| `iter`        | `پیمایش`            |
| `has_next`    | `داردبعدی`          |
| `key`         | `کلید`              |
| `value`       | `مقدار`             |
| `next`        | `بعدی`              |
| `read`        | `خواندن`            |
| `readline`    | `خواندن خط`         |
| `write`       | `نوشتن`             |
| `seek`        | `جابجایی`           |
| `close`       | `ببند`              |
| `concat`      | `پیوست`             |
| `substr`      | `زیررشته`           |
| `find`        | `بیاب`              |
| `split`       | `بشکاف`             |
| `trim`        | `پیراست`            |
| `to_int`      | `به صحیح`           |
| `to_float`    | `به اعشار`          |
| `char_count`  | `شمارنویسه`         |
| `char_at`     | `نویسه شماره`       |
| `char_substr` | `زیررشته نویسه`     |
| `char_find`   | `بیاب نویسه`        |
| `starts_with` | `شروع با`           |
| `ends_with`   | `ختم با`            |
| `includes`    | `دربردارد`          |
| `copy`        | `رونوشت`            |
| `deep_copy`   | `رونوشت عمیق`       |
| `bytes`       | `بایت ها`           |
| `lower`       | `کوچک`              |
| `upper`       | `بزرگ`              |
| `repeat`      | `تکرار`             |
| `to_str`      | `به رشته`           |

## Names in the standard library

Every public name in `std/` carries both spellings on the line above it
(`@en "Name"` and `@fa "نام"`). `salam translate` converts a file between the
two languages using those names, and `tools/bash/check-fa-names.sh` checks them.
Persian multi-word names use spaces, English names are one word.
