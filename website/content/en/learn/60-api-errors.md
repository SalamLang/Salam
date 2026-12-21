---
title: Errors and languages
part: API projects
summary: How every failure of an API becomes one answer: the status of each error, api.Fail, FieldError and Invalid, the RFC 9457 format, OnError, and messages in the caller's language with locales, labels, plurals and build-time checks
seo_title: API errors and languages in Salam: api.Fail, validation errors, RFC 9457 and locales | Lesson
description: Errors and messages of an API project in the Salam programming language: the answer shape, the status and code of every error, api.Fail, api.FieldError, api.Invalid and With, [api.errors] settings, the problem format, OnError, [api.i18n] language detection, locales/*.toml with labels, placeholders and plurals, the built-in English, Persian and Arabic texts, and the checks E370, E371, W371 and W372.
keywords: Salam API errors, api.Fail, validation error, RFC 9457, problem json, i18n, locales, Persian error messages, Accept-Language
lead: An API fails in many ways, and a client should handle all of them the same way. This lesson shows the one shape every error answer has, the status and code of each kind of failure, how to throw your own errors, how to switch to the RFC 9457 format or add keys to every error, and how the same error is written in English, Persian or Arabic according to the user, with texts in locales files that the compiler checks at build time.
---

## One shape for every error {#shape}

A client never has to guess how a failure looks. Whatever went wrong, the answer has the same shape, whichever `envelope` the successful answers use: a status, a short English `code` for programs, a `message` for people in the language of the call, and the id of the request, which is also in the server log. A field error adds `fields`.

```
$ curl -i localhost:8080/products/99
HTTP/1.1 404 Not Found
Content-Language: en
{"error":{"status":404,"code":"product_not_found","lang":"en","message":"No product has this id","request_id":"8ae25346-5"}}
```

No handler writes the text of an error. A handler names the failure with a code, and `locales/` holds the words in every language ([below](#locales)). The value the client sent is never repeated in a message, and the 500 text never shows what went wrong inside. The project of this lesson is the `shelf` project of [the data lesson](/learn/api-data/), with a route `routes/trouble.salam` that throws whatever `?kind=` asks for, and with the middleware of [the OnError section](#onerror) wired. That middleware adds a key `help` to every error it sees; the samples below leave it out so that the base shape stays visible.

## The status of each error {#status}

The status is an HTTP status everywhere; gRPC and JSON-RPC map it to their own codes ([the protocols lesson](/learn/api-protocols/)).

| case                                                   | status                                | code                                                           |
| ------------------------------------------------------ | ------------------------------------- | -------------------------------------------------------------- |
| a body that does not decode                            | 400                                   | `malformed_body`                                               |
| a key sent in two places (path and query, for example) | 400                                   | `duplicate_key`                                                |
| a path parameter of the wrong type                     | 400                                   | `invalid_param`                                                |
| field errors: type, missing, unknown, settings, rules  | 422 (or 400, see `validation_status`) | `validation_failed`                                            |
| body larger than `body_limit`                          | 413                                   | `body_too_large`                                               |
| a `Content-Type` the API does not take                 | 415                                   | `unsupported_media_type`                                       |
| an `Accept` the API cannot answer                      | 406                                   | `not_acceptable`                                               |
| no route                                               | 404                                   | `not_found`                                                    |
| method not defined for the route                       | 405, with an `Allow` header           | `method_not_allowed`                                           |
| `rate_limit` refuses                                   | 429                                   | `too_many_requests`                                            |
| the call ran past `timeout`                            | 504                                   | `timeout`                                                      |
| a `Guard` throws something other than `api.Fail`       | 401, or 403 for `PermissionDenied`    | `unauthorized`, `forbidden`                                    |
| `throw api.Fail(status, code)`                         | that status                           | that code                                                      |
| any other `throw` of an `Error`                        | from its kind, below                  | the code of the error if it has one, else the code of its kind |
| anything unexpected                                    | 500                                   | `internal`                                                     |

A `throw` of a plain `Error` is turned into a status by its `ErrorKind`:

| kind                                                                                                    | status | code in the answer |
| ------------------------------------------------------------------------------------------------------- | ------ | ------------------ |
| `NotFound`                                                                                              | 404    | `not_found`        |
| `AlreadyExists`                                                                                         | 409    | `already_exists`   |
| `PermissionDenied`                                                                                      | 403    | `forbidden`        |
| `InvalidArgument`, `MissingKey`, `TypeMismatch`, `Syntax`, `OutOfRange`, `UnexpectedEnd`, `InvalidUtf8` | 400    | `invalid_argument` |
| `Timeout`                                                                                               | 504    | `timeout`          |
| `Unavailable`                                                                                           | 503    | `unavailable`      |
| `Unsupported`                                                                                           | 501    | `unsupported`      |
| `Other`, `Io`, `Canceled`, `Internal`                                                                   | 500    | `internal`         |

```
$ curl -i 'localhost:8080/trouble?kind=missing'
HTTP/1.1 404 Not Found
{"error":{"status":404,"code":"not_found","lang":"en","message":"Not found","request_id":"8ae5d3a3-3"}}

$ curl -i 'localhost:8080/trouble?kind=down'
HTTP/1.1 503 Service Unavailable
{"error":{"status":503,"code":"unavailable","lang":"en","message":"The service is not available right now","request_id":"8ae5d3a3-5"}}

$ curl -i -X DELETE localhost:8080/products/1
HTTP/1.1 405 Method Not Allowed
Allow: GET, HEAD, OPTIONS
{"error":{"status":405,"code":"method_not_allowed","lang":"en","message":"This method is not allowed here","request_id":"8ae5d3a3-a"}}
```

For a 500 the client gets only the generic text of `internal`. The real text goes to the server's standard error with the request id, so you can find it from the id a user reports:

```
$ curl -i 'localhost:8080/trouble?kind=boom'
HTTP/1.1 500 Internal Server Error
{"error":{"status":500,"code":"internal","lang":"en","message":"Something went wrong on the server","request_id":"8af5c3dc-4"}}

api: request 8af5c3dc-4 failed: password for db is hunter2
```

## Throwing your own errors {#throw}

Four calls cover what a handler or a service needs. The first three are in the file `routes/trouble.salam`:

```
throw api.Fail(409, "email_taken")
throw api.Fail(429, "too_many_tries").With("minutes", str.FromInt(args.minutes as i64))
throw api.FieldError("email", "taken")
throw api.Invalid("reserved")
```

| call                          | answer                                                                | message key                             |
| ----------------------------- | --------------------------------------------------------------------- | --------------------------------------- |
| `api.Fail(status, code)`      | that status and code                                                  | `error.<code>`                          |
| `api.FieldError(field, code)` | 422 `validation_failed` with one entry for the field                  | `<Input>.<field>.<code>`, then `<code>` |
| `api.Invalid(code)`           | in a type's `check`: a field error for the field that holds the value | `<Input>.<field>.<code>`, then `<code>` |
| `.With(name, value)`          | fills `{name}` in the message; `api.With(e, name, value)` is the same |                                         |

```
$ curl -i 'localhost:8080/trouble?kind=taken'
HTTP/1.1 409 Conflict
{"error":{"status":409,"code":"email_taken","lang":"en","message":"This email is already registered","request_id":"8ae5d3a3-1"}}

$ curl -i 'localhost:8080/trouble?kind=slow&minutes=12'
HTTP/1.1 429 Too Many Requests
{"error":{"status":429,"code":"too_many_tries","lang":"en","message":"Too many tries, try again in 12 minutes","request_id":"8ae5d3a3-8"}}

$ curl -i 'localhost:8080/trouble?kind=field'
HTTP/1.1 422 Unprocessable Entity
{"error":{"status":422,"code":"validation_failed","lang":"en","message":"1 field is not valid","request_id":"8ae5d3a3-2",
 "fields":[{"field":"email","code":"taken","message":"This email is already registered"}]}}
```

`api.Fail` keeps its own status everywhere, also in a guard: a guard that throws `api.Fail(429, "too_many_tries")` answers 429. A field error from a service looks exactly like a failed setting, so a client handles every field error one way. Use `FieldError` for what only the database knows (an email is taken), and put what one value can know in its type.

## The entries of fields {#fields}

Each entry of `fields` has the full `field` path (`address.city`, `items[2].qty`) with the keys as written to the client (so `keys = "camel"` applies), the `code`, the `message`, and the bounds of the setting that failed (`min`, `max`, `values`, `pattern`, `format`) next to them. The codes are:

| code                                                | means                                                             |
| --------------------------------------------------- | ----------------------------------------------------------------- |
| `required`                                          | a field with no default was not sent                              |
| `type`                                              | the value has the wrong JSON type (also `null` for a plain field) |
| `unknown`                                           | a key that the input does not have                                |
| `duplicate`                                         | a key sent twice in one body or query                             |
| `length`, `range`, `format`, `pattern`, `values`    | the setting of the type with that name failed                     |
| `needs`, `oneof`, `anyof`, `allornone`, `atmostone` | a `rule` of the input failed                                      |
| your own                                            | the code of `api.Invalid` or `api.FieldError`                     |

Failures are found in two stages (the shape of the input first, then the values), as [the data lesson](/learn/api-data/#checks) shows. In the stage that fails, every failure is in the answer.

## Settings of the error answer {#settings}

```
[api.errors]
format = "problem"
validation_status = 400
details = "dev"
log = true
```

| setting             | values                           | effect                                                                                   |
| ------------------- | -------------------------------- | ---------------------------------------------------------------------------------------- |
| `format`            | `"salam"` (default), `"problem"` | `"problem"` answers in the RFC 9457 format, `application/problem+json`                   |
| `validation_status` | `422` (default), `400`           | the status of `validation_failed`                                                        |
| `details`           | `"never"` (default), `"dev"`     | `"dev"` sends the real text of a 500 to the client; use it only on a developer's machine |
| `log`               | `true` (default)                 | writes each 500 to standard error with the request id                                    |

With `format = "problem"` the answer is `type`, `title`, `status`, `detail`, `instance`, `code`, `lang`, `request_id`, and `errors` in place of `fields`. `instance` is the route pattern, not the address:

```
$ curl -i -X POST localhost:8080/products -H 'content-type: application/json' -d '{"sku":"abc","title":"","price":0}'
HTTP/1.1 400 Bad Request
Content-Type: application/problem+json
{"type":"about:blank","title":"Bad Request","status":400,"detail":"1 field is not valid","instance":"/products","code":"validation_failed","lang":"en","request_id":"8ae4fb1b-1",
 "errors":[{"field":"email","code":"anyof","message":"Send at least one of: email, phone","values":["email","phone"]}]}

$ curl -i localhost:8080/products/99
HTTP/1.1 404 Not Found
Content-Type: application/problem+json
{"type":"about:blank","title":"Not Found","status":404,"detail":"No product has this id","instance":"/products/:id","code":"product_not_found","lang":"ar","request_id":"8ae4fb1b-4"}
```

With `details = "dev"` the 500 of `?kind=boom` carries the real text:

```
{"error":{"status":500,"code":"internal","lang":"en","message":"password for db is hunter2","request_id":"8ae67d58-1"}}
```

## Changing every answer: OnError {#onerror}

Customizing goes from small to full: the settings above, then the texts in `locales/`, then the codes your code throws, and last a middleware. An `OnError` function in a file of `middleware/` receives every error answer of the calls it is wired to, before it is sent, as a `Problem` with `status`, `code`, `message`, `lang`, `request_id` and `fields`. It may change any of them or add a key with `p.Set(name, value)`. File `middleware/errors.salam`:

```
pub func OnError(_req: Request, p &: Problem):
    p.Set("help", "https://shelf.example.com/errors/" + p.code)
end
```

Wiring it in `salam.toml` ([the middleware lesson](/learn/api-middleware/) has the rest of the rules):

```
[middleware]
"*" = ["errors"]
```

```
$ curl -i 'localhost:8080/trouble?kind=taken'
{"error":{"status":409,"code":"email_taken","lang":"en","message":"This email is already registered","request_id":"8ae5d3a3-1","help":"https://shelf.example.com/errors/email_taken"}}
```

An `OnError` sees the errors that handlers, guards and the input check throw. The answers of the router itself, the 404 for an unknown path and the 405 for a wrong method, are written before any middleware is chosen and do not pass through it. Wired to `"/admin"` only, an `OnError` makes `/admin` answer differently from the rest.

## Languages {#languages}

Every message has a text per language, and each call gets the language of its user. One server answers a user of the Persian site in Persian and a user of the English site in English, with no code in the handlers.

```
[api.i18n]
default = "en"
languages = ["en", "fa", "ar"]
detect = ["user", "query:lang", "cookie:lang", "host", "header"]
digits = "native"

[api.i18n.hosts]
"salamlang.ir" = "fa"
"salamlang.com" = "en"
```

| setting     | meaning                                                                                                    |
| ----------- | ---------------------------------------------------------------------------------------------------------- |
| `default`   | the language used when no source gives one of `languages` (`"en"` if not set)                              |
| `languages` | the languages the API answers in; empty means only `default`                                               |
| `detect`    | the sources of the language, in order; empty means all five below, with `lang` as the name                 |
| `hosts`     | the language of each host name, for the `host` source                                                      |
| `digits`    | `"native"` (default) writes the numbers of a message in the digits of the language, `"latin"` keeps 0 to 9 |

The sources of `detect` are tried in the order written, and the first that gives a language of `languages` wins:

| source        | means                                                                          |
| ------------- | ------------------------------------------------------------------------------ |
| `user`        | the language a `Guard` set with `req.SetLang(...)`, for a signed-in user       |
| `query:lang`  | `?lang=fa` in the address (the name after the colon is yours)                  |
| `cookie:lang` | the cookie `lang=fa`, for a site with a language switch                        |
| `host`        | the host of the request, through `[api.i18n.hosts]`                            |
| `header`      | `Accept-Language` with its q values (for gRPC, the `accept-language` metadata) |

When none gives one the language is `default`. A guard runs after the other sources, so an error that the guard itself throws is in the language of the other sources. A front project built with Salam sends the language of its page as `Accept-Language` on every call, so a Persian page gets Persian errors with no setting. Each HTTP answer has `Content-Language`, and `Vary: Accept-Language` when the header decided. With the settings above and a guard that sets `fa` for a signed-in user:

```
$ curl -i 'localhost:8080/trouble?kind=taken'
HTTP/1.1 401 Unauthorized
Content-Language: en
{"error":{"status":401,"code":"unauthorized","lang":"en","message":"Sign in to continue", ...}}

$ curl -i 'localhost:8080/trouble?kind=taken' -H 'X-User: 1' -H 'Accept-Language: ar'
HTTP/1.1 409 Conflict
Content-Language: fa
{"error":{"status":409,"code":"email_taken","lang":"fa","message":"این ایمیل پیش‌تر ثبت شده است", ...}}

$ curl -i 'localhost:8080/products/99?lang=fa' -H 'Accept-Language: ar'
Content-Language: fa
$ curl -i localhost:8080/products/99 -H 'Cookie: lang=fa' -H 'Accept-Language: ar'
Content-Language: fa
$ curl -i localhost:8080/products/99 -H 'Host: salamlang.ir' -H 'Accept-Language: ar'
Content-Language: fa
$ curl -i localhost:8080/products/99 -H 'Accept-Language: ar'
Vary: Accept-Language, Accept-Encoding
Content-Language: ar
$ curl -i localhost:8080/products/99 -H 'Accept-Language: fr'
Content-Language: en
```

The guard that set the language:

```
pub func Guard(req: Request): Session throw:
    who := req.Header("X-User")
    if who == "":
        throw api.Fail(401, "unauthorized")
    end
    req.SetLang("fa")
    ret Session { user = 1, lang = "fa" }
end
```

## Built-in messages {#builtin}

Salam ships the text of every built-in message, the field codes, the statuses and `validation_failed`, in English, Persian and Arabic. So the `[api.i18n]` lines alone already give Persian and Arabic validation errors, with no `locales/` file for them. Only the texts your own code introduces (your `api.Fail` codes, labels, custom rules) need a file.

```
$ curl -X POST localhost:8080/products -H 'content-type: application/json' -H 'Accept-Language: fa' \
    -d '{"sku":"abc","title":"","price":0,"color":"pink","email":"x"}'
{"error":{"status":422,"code":"validation_failed","lang":"fa","message":"۵ فیلد معتبر نیست","request_id":"8ae25346-a",
 "fields":[
  {"field":"sku","code":"pattern","message":"کد کالا شکل درستی ندارد","pattern":"^[A-Z]{3}-[0-9]{3}$"},
  {"field":"title","code":"length","message":"عنوان باید بین ۱ تا ۸۰ نویسه باشد","min":1,"max":80},
  {"field":"price","code":"range","message":"Price باید بین ۱ و ۱۰۰۰۰۰۰ باشد","min":1,"max":1000000},
  {"field":"color","code":"values","message":"Color باید یکی از این‌ها باشد: red، green، blue","values":["red","green","blue"]},
  {"field":"email","code":"format","message":"Email معتبر نیست","format":"email"}]}}

$ curl -X POST localhost:8080/products -H 'content-type: application/json' -H 'Accept-Language: ar' \
    -d '{"sku":"abc","title":"","price":0,"email":"a@b.co"}'
{"error":{"status":422,"code":"validation_failed","lang":"ar","message":"3 حقول غير صالحة", ...
 "fields":[
  {"field":"sku","code":"pattern","message":"SKU ليس بالشكل المطلوب","pattern":"^[A-Z]{3}-[0-9]{3}$"},
  {"field":"title","code":"length","message":"يجب أن يكون طول Title بين 1 و80 حرفًا","min":1,"max":80},
  {"field":"price","code":"range","message":"يجب أن تكون قيمة Price بين 1 و1000000","min":1,"max":1000000}]}
```

In the Persian answer only `sku` and `title` have labels in `locales/fa.toml`; for `price`, `color` and `email` the field name itself fills `{label}`, so give every field a label. The Arabic call was made on a project with `digits = "latin"`, which is why its numbers are not Arabic digits. A text for a language that has no file, such as the Arabic `No product has this id` above, falls back to the `default` language.

## locales/: your own texts {#locales}

One TOML file per language, read at build time and built into the server. Section `[labels]` gives each field its name in the language, used as `{label}`; section `[messages]` gives texts by key. File `locales/fa.toml` of the project with changed keys:

```
[labels]
"NewProduct.price" = "قیمت"
"NewProduct.sku" = "کد کالا"
"NewProduct.title" = "عنوان"

[messages]
"error.product_not_found" = "کالایی با این شناسه نیست"
"reserved" = "این شناسه رزرو شده است"
"Register.password.same_as_handle" = "گذرواژه نباید با شناسه یکی باشد"
"error.too_many_tries" = "تلاش‌ها زیاد بود، {minutes} دقیقه‌ی دیگر دوباره امتحان کنید"
"range" = "{label} باید بین {min} تا {max} باشد"
"validation_failed.one" = "یک فیلد را درست کنید"
"validation_failed.other" = "{count} فیلد را درست کنید"
```

The text of a field error is the first match of these keys, in this order:

1. `<Input>.<field>.<code>`: one field of one input, such as `NewProduct.price.range`;
2. the `message` setting of the type, but only for the `default` language;
3. `<code>`: the project's text for a code everywhere, such as `range` or `reserved`;
4. the text Salam ships for the code;
5. the same steps in the `default` language when the call's language has no text.

A key of the form `<Type>.<code>` (for example `Price.range`) is not looked up: in a test it was ignored, and the bare code was used. Write the bare code, or the input-field form. The `error.<code>` keys are the messages of `api.Fail`. The `message` setting of a type is its text in the default language, so a Persian project can write Persian there and keep `fa.toml` short. With these keys, calls give:

File `locales/en.toml` (changed keys):

```
[messages]
"NewProduct.price.range" = "Price must be between {min} and {max}"
"validation_failed.one" = "Fix one field"
"validation_failed.other" = "Fix {count} fields"
```

```
$ curl -X POST localhost:8080/products -H 'content-type: application/json' -H 'Accept-Language: fa' \
    -d '{"sku":"abc","title":"","price":0,"email":"a@b.co"}'
{"error":{"status":422,"code":"validation_failed","lang":"fa","message":"۳ فیلد را درست کنید", ...
 {"field":"price","code":"range","message":"قیمت باید بین ۱ تا ۱۰۰۰۰۰۰ باشد","min":1,"max":1000000} ...

$ curl -X POST localhost:8080/products -H 'content-type: application/json' \
    -d '{"sku":"abc","title":"","price":0,"email":"a@b.co"}'
"message":"Fix 3 fields" ...
 {"field":"price","code":"range","message":"Price must be between 1 and 1000000","min":1,"max":1000000} ...

$ curl -X POST localhost:8080/products -H 'content-type: application/json' \
    -d '{"sku":"abc","title":"x","price":5,"email":"a@b.co"}'
"message":"Fix one field" ...
```

- **Placeholders** are `{label}`, `{field}`, `{min}`, `{max}`, `{count}`, `{values}` and the names you give to `.With`. A placeholder a message cannot fill is the build error E370.
- **Plurals** follow the language: `validation_failed.one` and `validation_failed.other` for English and Persian; Arabic also has `zero`, `two`, `few` and `many`. `{count}` is the number of failed fields.
- **Digits**: with `digits = "native"` the numbers of a message are written in Persian digits (۱۸) or Arabic ones (١٨); `"latin"` keeps 18. The numbers in `min` and `max` of the entry stay JSON numbers either way.
- **Success texts**: `req.T("key")` gives the text of a key in the language of the call, for answers that are not errors.

## Checks at build time {#buildchecks}

The files are read when you build, so a missing or wrong text is a message from the compiler, not a surprise in production:

| code | kind    | meaning                                                                                                                                  |
| ---- | ------- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| E370 | error   | a placeholder the message cannot fill                                                                                                    |
| E371 | error   | a literal code of `api.Fail`, `api.FieldError` or `api.Invalid` with no message in the default language (built-in codes always have one) |
| W371 | warning | a key that the default language has and another language lacks; that language shows the default text                                     |
| W372 | warning | a key that nothing uses                                                                                                                  |

```
E371: error code 'product_not_found' has no message in en (services/products.salam:3:15)
  help: add "error.product_not_found" = "..." to [messages] of locales/en.toml

E370: message 'error.too_many_tries' uses {mins}, which it cannot fill (./locales/en.toml:10:1)
  help: a message can use {label}, {field}, {min}, {max}, {count}, {values} and the names given with With

warning[W371]: 'NewProduct.price.range' has no fa text; the en text is shown
 --> ./locales/fa.toml:1:1
  = help: add the key to locales/fa.toml

warning[W372]: message 'never_used_key' is never used
 --> ./locales/en.toml:3:1
```

`salam new locale ar` writes `locales/ar.toml` as a starting file with a placeholder entry in each section (`not_found` and `email`, both empty); fill it from your other files.

## Testing the answers {#test}

`api.Call(method, path, body, lang)` calls the API in process, with no socket, and gives a `CallResult`: `status`, `body`, `code`, `message`, `lang`, `fields`, `Header(name)` and `Field(name)`. File `tests/errors_test.salam`, run by `salam test` ([the tools lesson](/learn/api-tools/)):

```
import testing

func test_field_errors():
    res := api.Call("POST", "/products", `{"sku": "abc", "title": "", "price": 5, "email": "a@b.co"}`, "fa")
    testing.AssertEqInt(res.status, 422)
    testing.AssertEqStr(res.code, "validation_failed")
    testing.AssertEqStr(res.lang, "fa")
    testing.AssertEqInt(res.fields.Len(), 2)
    f := res.Field("title")
    testing.AssertEqStr(f.code, "length")
end

func test_fail():
    res := api.Call("GET", "/products/99", "", "en")
    testing.AssertEqInt(res.status, 404)
    testing.AssertEqStr(res.code, "product_not_found")
end
```

```
$ salam test
shelf ready
ok   tests/errors_test.salam: 2 tests passed (43.3ms)
PASS: 2 tests in 1 files
```

## Common mistakes {#mistakes}

| symptom                                       | cause                                                                                        | fix                                                                                                 |
| --------------------------------------------- | -------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------- |
| E371 on build                                 | a code thrown with `api.Fail`, `FieldError` or `Invalid` has no text in the default language | add `"error.code"` (for `Fail`) or `"code"` to `[messages]`                                         |
| every code reports E371 at once               | the TOML file does not parse, for example a key written twice                                | fix the file; keys must be unique per section                                                       |
| your text for `Type.code` is ignored          | that key form is not looked up                                                               | use `Input.field.code` or the bare `code`                                                           |
| Persian answer shows the English field name   | no label for the field in that language                                                      | add `"Input.field"` to `[labels]`                                                                   |
| a Persian client gets English                 | the language is not in `languages`, or an earlier source in `detect` decided                 | list it, and check the order of `detect`                                                            |
| the client sees the real 500 text             | `details = "dev"` is set                                                                     | remove it before deploying                                                                          |
| 404 and 405 have no `help` key from `OnError` | router answers do not pass through middleware                                                | nothing to fix: they keep the standard shape; add the key in the proxy or the client if you need it |

## Summary {#summary}

| you want                                  | write                                                                 |
| ----------------------------------------- | --------------------------------------------------------------------- |
| stop with your own status and code        | `throw api.Fail(409, "email_taken")`, text in `"error.email_taken"`   |
| put a value in a message                  | `.With("minutes", "12")` and `{minutes}` in the text                  |
| mark one field from a service             | `throw api.FieldError("email", "taken")`                              |
| fail inside a type's check                | `throw api.Invalid("reserved")`, text under `"reserved"`              |
| RFC 9457 answers, or 400 for field errors | `[api.errors]` `format = "problem"`, `validation_status = 400`        |
| see 500 text while developing             | `details = "dev"`                                                     |
| add or change keys of every error         | `pub func OnError(req: Request, p &: Problem)` in `middleware/`       |
| answer in the user's language             | `[api.i18n]` with `default`, `languages`, `detect`, `hosts`, `digits` |
| name fields and write texts               | `locales/xx.toml` with `[labels]` and `[messages]`                    |
| test an error answer                      | `api.Call(method, path, body, lang)`                                  |

The inputs whose failures these are come from [the data lesson](/learn/api-data/). Guards that set the language or throw 401 are in [middleware](/learn/api-middleware/), and the gRPC and JSON-RPC forms of these errors are in [protocols and formats](/learn/api-protocols/).
