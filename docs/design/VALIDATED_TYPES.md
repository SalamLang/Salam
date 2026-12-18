# Validated types and struct to struct `as`

Status: implemented.

A validated type is a distinct type (`type Name: base ... end`) whose body
holds settings, a `check` method, or both. Turning a value into it with `as`
checks the value. `as` between two structs copies the fields that have the
same name. The API layer (see [API_SHAPE.md](API_SHAPE.md), section 6) is
built on both.

## Settings

```salam
type Name: str
    length = 1 to 80
end

type Age: int
    range = 18 to 120
    message = "You must be 18 or older"
end

type Username: str
    length = 3 to 32
    pattern = "^[a-z0-9_]+$"
    func check() throw:
        if this == "admin" or this == "root":
            throw Error.New(ErrorKind.InvalidArgument, "reserved").WithCode("reserved")
        end
    end
end
```

| setting   | Persian  | base               | meaning                                   |
| --------- | -------- | ------------------ | ----------------------------------------- |
| `length`  | `طول`    | `str`              | number of characters, both ends included  |
| `range`   | `بازه`   | integers, floats   | smallest and largest value                |
| `format`  | `قالب`   | `str`              | one of the built-in formats below         |
| `pattern` | `الگو`   | `str`              | a regular expression the text must match  |
| `values`  | `مقادیر` | `str`, integers    | the only values allowed                   |
| `message` | `پیام`   | any                | the text of every failure of this type    |

- Formats: `email`, `url`, `uuid`, `date` (`2026-12-17`), `datetime`
  (`2026-12-17T10:00:00Z`, with `Z` or an offset), `time` (`10:00` or
  `10:00:00`), `phone` (E.164, `+989121234567`), `ip` (v4 or v6), `hostname`,
  `slug`, and for Iran `national_id_ir` (check digit included), `mobile_ir`
  (`09121234567` or `+989121234567`), `iban_ir` (`IR` and 24 digits, checked
  with mod 97) and `postal_code_ir` (10 digits).
- `pattern` uses `std/regex` and is a search: write `^` and `$` to match the
  whole text. A pattern that does not compile is E369 at build time.
- The words are settings only at the start of a line in a type body, so they
  are not reserved anywhere else.
- E369 covers every mistake in the body: an unknown setting, a setting given
  twice, a setting that does not fit the base (`length` on an `int`), empty or
  non constant bounds, an unknown format, a pattern that does not compile, and
  a body with only `message` (it would check nothing).
- `func check() throw` (Persian `بررسی`) runs after the settings, and only
  when they pass. The code of the thrown error becomes the failure code
  (`check` when it has none).
- A distinct type without settings and without `check` is a plain distinct
  type, as before: `as` does not check and needs no `try`.

## `as` checks

```salam
name := try text as Name
age := try n as Age catch 18 as Age
```

- `as` to a validated type can fail, so it is written with `try` (or inside
  `try: ... catch`). Without it the error is E155, with a hint that names the
  type.
- The thrown `Error` has kind `InvalidArgument`, the failing setting as `code`
  (`length`, `range`, `format`, `pattern`, `values`), its bounds as `context`
  (`min=1;max=80`, `values=user,admin`, `format=email`, `pattern=...`), and as
  `message` the `message` setting or, when there is none,
  `not a valid Name: length min=1;max=80`. These texts are constants, so a
  failed `as` allocates nothing.
- When `check` throws, its error passes on with kind `InvalidArgument`, code
  `check` when it had none, and the `message` setting (or `not a valid Name`)
  when it had no message.
- A constant is checked at build time. A constant that passes needs no `try`
  (`"a@b.co" as Email`); one that fails is E369. When the type has a `check`,
  the constant is still checked at runtime.
- The zero value of the base (`""`, `0`, `0.0`) is not checked, so
  `"" as Name` is a placeholder a struct can hold before it is filled (the API
  layer does this before it reads a request). `Validate` still reports it when
  the field has no default.
- Inside the type's own methods `as` does not check, so they can build
  values freely.
- A default of a field (`pub age: Age = 18`) is a plain value of the base
  type. It is not checked and needs no `try`: a default means "not given".
- A struct literal does not convert a plain value on its own. A validated
  field is filled with `as`, like any other distinct type:
  `User { name = "Ali" as Name }`. With a constant that is checked at build
  time; with a variable it needs `try`.

## `Validate`

```salam
errs := Validate(user)
each e in errs:
    println e.path, " ", e.code, " ", e.context
end
```

`Validate(v)` (Persian `اعتبارسنجی`) is a built-in like `Error`: no import is
needed. It takes a value of any type and returns a new `Vector<Error>`, empty
when the value is valid. It walks the value:

- a field of a validated type: its settings, then its `check`;
- a nested struct: its fields, its `rule`s, then its own `check`;
- a `Vector`: every item, with the index in the path;
- an optional field: its value, when present.

Each failure is one `Error`, of kind `InvalidArgument`:

| field     | value                                                               |
| --------- | ------------------------------------------------------------------- |
| `path`    | the field path, `address.city`, `items[2].qty`; `""` for the value  |
| `code`    | `length`, `range`, `format`, `pattern`, `values`, a rule name, `needs`, or the code thrown by a `check` (`check` when empty) |
| `context` | `min=1;max=80`, `values=a,b`, `format=email`, `fields=a,b` for a group rule, `field=a` (and `;value=x`) for `needs`; `Validate` adds `;type=Name` after a rule of a validated type, which `net.api` uses to find the message `Name.length` |
| `message` | the type's `message` setting, the message thrown by a `check`, or `""` |

- A field that still holds its default is treated as not given: its own
  checks and the `rule`s use the same meaning of "set" (differs from the
  default; a `Vector` is set when it has items, an optional when it is
  present). A field with no default is always checked.
- A struct's own `check` runs only when its fields and rules passed, so it
  can rely on them. A path in an error thrown by a nested `check` is joined
  under the field path.
- Each `Error` owns its path. The caller calls `Release()` on each error and
  then `Free()` on the vector:

  ```salam
  mut errs := Validate(user)
  repeat errs.Len() in i:
      mut e := errs.Get(i)
      e.Release()
  end
  errs.Free()
  ```

- The code is generated per type when `Validate` is used, in C and in LLVM
  builds alike; a type with nothing to check gets a function that returns an
  empty vector.

## JSON

`json.Marshal`, `json.Unmarshal` and `json.Schema` treat a distinct type as
its base. `Unmarshal` does not check settings (it fills a value; call
`Validate` after it). `Schema` adds the settings: `minLength` and `maxLength`
for `length`, `minimum` and `maximum` for `range`, `pattern`, `format`
(`url` is written `uri`, `datetime` is `date-time`, the others as they are)
and `enum` for `values`.

## Struct to struct `as`

```salam
view := model as UserView
views := models as Vector<UserView>
```

- Each field of the target is filled from the field of the source with the
  same name. A field the source does not have keeps its default; with no
  default it is E373. A field whose type cannot be filled is E373 too.
- Field types may differ when they convert: a nested struct (copied the same
  way), a `Vector` of structs, a distinct type and its base.
- Filling a validated field from a plain one checks it, so the whole `as`
  needs `try`.
- `as` between two structs that were already castable (for example the same
  type) keeps its old meaning.

## Persian

The settings have Persian names (`طول`, `بازه`, `قالب`, `الگو`, `مقادیر`,
`پیام`), `check` is `بررسی` and `Validate` is `اعتبارسنجی`. `salam translate`
turns the setting words in both directions; values such as format names stay
as they are. A type with a `pattern` makes the compiler import the regular expression
package for its generated code; the program does not import it.

## Limits

- A `pattern` is compiled each time it is checked.
- The regular expression engine of `std/regex` keeps state in globals, so `pattern` checks
  are not safe to run on two threads at the same time. The API layer checks
  each request on its own thread, so this should be fixed in `std/regex`
  before patterns are used in handlers that run in parallel.
- The tree-sitter grammar is left as it is: a setting line parses there as an
  assignment.
- A `Vector` field cannot be a validated type (a distinct type is built on a
  scalar); the number of items is checked in the struct's `check`.

## Where the code is

- Parser: `parse_distinct_setting` in `compiler/parser/parser_decl.salam`
  stores each setting as a rule node of the type.
- Checks and generated code: `compiler/semantic/sema_vtypes.salam`. Each
  validated type `T` gets `__T__vcheck` (adds failures to a vector) and
  `__T__vcast` (the throwing `as`); `Validate` and struct `as` derive helper
  functions on first use.
- Runtime helpers and formats: `std/core/validate.salam`.
