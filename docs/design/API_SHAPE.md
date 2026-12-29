# One shape for every Salam backend

Status: accepted design (2026-12-17), implemented on 2026-12-18 except for the
points listed under "Not done yet" in section 18. Builds on
`APP_SHAPE.md`, `ROUTING.md` and `SERVER.md`. `APP_SHAPE.md` covers front
projects (`type = "dsl"`); this file covers back projects (`type = "api"`).
The front stays a separate project, as `SERVER.md` says.

## Goal

A Salam backend is written one way. The compiler, not a style guide, knows
where each kind of code lives: what a client sends, what it gets back, the
routes, the rules of the business, data access, middleware, settings and
messages. It also knows how a call is read and checked and how a result or a
`throw` becomes an answer, so a handler holds only its own logic.

A handler does not know its protocol. The same handler and the same input and
output types are served over HTTP with JSON (or another format), over gRPC and
over JSON-RPC; the protocol is a setting and a folder, not a rewrite.

The test for the whole design:

> `salam init --type=api shop`, `salam run`, and the starter answers
> `GET /users/1`; refuses a bad body with 422 and one message per field, in
> Persian for `Accept-Language: fa` and in English for `en`; refuses a missing
> token with 401; never sends the password hash of a user; serves its OpenAPI
> document at `/_docs`; answers the same calls over gRPC once `[rpc]` is
> turned on; and `salam test` passes. No route is registered by hand, no JSON
> is built by hand and no error text is written in a handler.

## Contents

1. Project layout
2. Inputs and outputs
3. Routes
4. Handlers and `Request`
5. Middleware
6. Validated types
7. Errors
8. Languages
9. Protocols and formats
10. Settings and start
11. Built-in operations
12. What is generated
13. Documents, clients, tests and migrations
14. Tools
15. Placement and size rules
16. Diagnostics
17. A complete example
18. Order of work

## Where things were before this design (2026-12-17)

- `salam init --type=http` writes one `main.salam` (`tpl_http_main` in
  `compiler/cli/cli_init.salam`).
- Routes are registered by hand with `router.Get(r, "/path", fn)`, where `fn`
  is an `i64` (`std/net/router`). `ai/backend` has 149 such lines.
- A handler takes the raw request id `ctx: i64` and builds its JSON by
  concatenation, as in ``send(ctx, 200, `{"sub":"` + t.claims.sub + `"}`)``
  (`tests/en/apps/auth/api_refresh.salam`). A value with a quote in it breaks
  the JSON.
- Nothing separates what is stored from what is sent: a handler that returns a
  stored row sends every field of it.
- Authentication is repeated in each handler: `uid := need_user(ctx)` followed
  by `if uid == 0: ret end` appears 32 times in `ai/backend`.
- `std/net/http/middleware` has header setters that a handler calls itself.
  There is no chain; `router.Group` only joins a prefix to a path.
- Input is checked by hand with `std/net/http/validate` (`Required`,
  `Length`, `IsEmail`), one field at a time, and error texts are written in
  handlers, in one language.
- Std has servers for gRPC (`std/grpc`), JSON-RPC (`std/rpc`) and GraphQL
  (`std/graphql`) and codecs for JSON, msgpack, XML, protobuf and forms
  (`std/encoding`), but each is set up by hand and none shares handlers with
  another.
- Settings are read with `os.Env` wherever they are needed (about 60 `env_or`
  calls in `ai/backend/main.salam`), and SQL is written inside handlers.
- The server router matches `:name` segments and a trailing `*`, which does not
  capture the rest of the path. It has no optional segments. A trailing `/` is
  already ignored.

Kept as they are: the router and its dispatch, the epoll worker pool,
`std/net/http/swagger`, `std/grpc`, `std/rpc`, `std/encoding`, `std/db/migrate`,
`std/jwt`, `std/ctx`, `std/i18n`, struct `rule`s, struct embedding
(`pub use`), distinct types (`type Meters: int ... end`) and `throw`/`try`.

## 1. Project layout

```
salam.toml        type = "api"; [api], [rpc], [middleware], [api.errors], [api.i18n], [lint]
main.salam        Start, Stop and Ready only; no handlers
config.salam      pub struct Config: typed settings read from the environment

types/            validated value types: Email, Age, UserId
inputs/           what a client sends: one struct per call
outputs/          what a client gets back
models/           what the program keeps: rows, sessions; never sent as they are

routes/           HTTP: the route table, one resource per file
rpc/              gRPC and JSON-RPC: one service per file (optional)
middleware/       one middleware per file; wired in salam.toml

services/         rules of the business; package services
store/            the only code that touches db, redis, files; package store

locales/          en.toml, fa.toml, ar.toml: labels and messages
migrations/       001_users.sql and 001_users.down.sql
lib/              plain helpers, included where they are used
tests/            tests with the in process client
public/           files served as they are (optional)
```

`main.salam` is required (an empty file is enough) and so is `routes/` or
`rpc/`; a folder that is not needed is left out.

- Declarations of `types/`, `inputs/`, `outputs/` and `models/` join the entry
  program, like the types in `server/` of a front project: code writes
  `CreateUser` and `Email`, not `inputs.CreateUser`. A name used twice across
  these folders is E001 (redefinition), which names one of the files.
- `services/` is one package `services` and `store/` is one package `store`,
  spread over their files the way `std/net/http` is one package `http`. A file
  in these folders has no `package` line; the folder decides it. A func
  without `pub` is private to its folder.
- Folder names stay ASCII in Persian projects, as `pages/` does.
- Each source file is read in its own language: a `// زبان: فارسی` or
  `// lang: en` line first, else the keywords it uses, as for a single file.
  A file that does not show one takes the language of the project: that of
  `main.salam`, else `--lang`, else the language most of the other files use,
  else English. So a Persian project needs neither the line nor the flag, and
  there is no key for it in `salam.toml`. This is about the source only; the
  language of an answer is section 8.
- A file may use another language than `main.salam`. It then writes the names
  of its own language (`Request` and `config`, or `درخواست` and `تنظیمات`).

### Dependency direction

| folder                    | may use                                                |
| ------------------------- | ------------------------------------------------------ |
| `routes/`, `rpc/`         | `services`, `store`, inputs, outputs, models, types, lib |
| `middleware/`             | `services`, `store`, models, types, lib                |
| `services/`               | `store`, inputs, models, types, lib                    |
| `store/`                  | models, types, lib                                     |
| `outputs/`                | models, types                                          |
| `inputs/`, `models/`      | types                                                  |
| `types/`                  | lib                                                    |

The direction is checked by the placement warnings W360 to W367 and W373, not
on an import graph: `store/` calling `services/` compiles.
`routes/` may call `store` directly, so a plain read needs no service in
between; a rule of the business still belongs in `services/`. `services/`
returns models; turning a model into an output is the handler's job, so
services never depend on how a client sees the data.

## 2. Inputs and outputs

The contract of the API is two folders of plain structs. They hold fields,
`rule`s and a `check`, nothing else: no I/O, no other methods.

### Inputs: what a client sends

```salam
// inputs/users.salam
pub struct UserRef:
    pub id: UserId
end

pub struct CreateUser:
    pub name: Name
    pub email: Email
    pub age: Age = 18
    pub password: Password
end

pub struct UpdateUser:
    pub id: UserId
    pub name: Name = ""
    pub email: Email = ""
    rule anyof(name, email)
end

pub struct SearchUsers:
    pub use api.Paging
    pub name: str = ""
end
```

- One input per call, named after what the call does (`CreateUser`,
  `SearchUsers`, `UserRef`).
- An input is read with `try req.Input() as T`, and `T` must be a type of
  `inputs/` (E372).
- Over HTTP its fields are filled by name from the path, the query string and
  the body (section 4). Over gRPC and JSON-RPC the whole input is the message.
  So one input works for every protocol.
- `api.Paging` brings `cursor: str = ""` and `limit: int = 20` (1 to 100),
  embedded with `pub use`.

### Outputs: what a client gets back

```salam
// outputs/users.salam
pub struct UserView:
    pub id: UserId
    pub name: Name
    pub email: Email
end
```

```salam
// models/user.salam
pub struct User:
    pub id: UserId
    pub name: Name
    pub email: Email
    pub password_hash: str
    pub created: i64 = 0
end
```

- A handler's result is a type of `outputs/`, a `Vector` or `api.Page` of
  one, a scalar (`str`, `int`, `bool`), `api.FileResponse`, or nothing (E363). A model
  is never a result, so a stored field such as `password_hash` cannot reach a
  client by mistake.
- `as` turns a model into an output by copying the fields of the same name:

  ```salam
  ret try services.GetUser(args.id) as UserView
  ```

  Each field of the output must have a field of the same name and type in the
  model, or a default (E373). It works through nested structs and `Vector`s:
  `users as Vector<UserView>`.
- A field of an output named like a secret (`password`, `token`, `secret`,
  `hash`, `key`, or a name ending in one) is W373.
- `api.Page<T>` is the one shape of a list: `items`, `next` (the cursor of the
  next page, `""` at the end) and `total` (`-1` when it is not counted).

### How an output is written

```toml
[api.output]
keys = "snake"        # or "camel": created_at <-> createdAt, both ways
envelope = "none"     # or "data"
omit_empty = false
```

- With `envelope = "none"` the body is the output itself: `{"id": 1, ...}`.
- With `envelope = "data"` it is `{"data": {...}, "meta": {"request_id":
  "...", "lang": "fa"}}`, and a page puts `next` and `total` in `meta`.
- `keys = "camel"` renames keys at the edge, for inputs and outputs, so Salam
  code keeps `snake_case` and a JavaScript client gets `camelCase`. Only
  struct fields are renamed; the keys of a `HashMap` and the case names of an
  enum are data and stay as they are, also in the `field` of an error.
- An enum that carries data is written as `encoding/json` writes it, the case
  name with its fields (`{"Rect": {"w": 2, "h": 3}}`) or only the name of a
  case without fields (`"Dot"`). It may be a field of an input or an output,
  and the OpenAPI document lists its cases under `oneOf`. Every field of a
  case is required unless it is optional, and a struct inside a case keeps
  its defaults.
- Errors have their own fixed shape (section 7), whatever the envelope.

## 3. Routes

The file path is the URL; the function name is the HTTP method.

| file                                    | URL                       |
| --------------------------------------- | ------------------------- |
| `routes/users/index.salam`              | `/users`                  |
| `routes/users/[id].salam`               | `/users/:id`              |
| `routes/users/[id]/posts.salam`         | `/users/:id/posts`        |
| `routes/news/([category])/[slug].salam` | `/news/:category?/:slug`  |
| `routes/docs/([topic]).salam`           | `/docs/:topic?`           |
| `routes/files/[...path].salam`          | `/files/*path`            |
| `routes/v2/users/index.salam`           | `/v2/users`               |

`[api] prefix = "/api"` puts every route under `/api`. Segment names are
ASCII letters, digits, `-` and `_`, as in `pages/`. A version is a folder
(`routes/v2/`); nothing else is needed for it.

### Methods

In a route file, `pub func Get`, `Post`, `Put`, `Patch` and `Delete` are
handlers. The Persian spellings are the ones the router already uses:
`دریافت`, `ارسال`, `قراردادن`, `وصله`, `حذف`. Other funcs of the file are
helpers. Every func of a route file is renamed per file (`name__salamfileN`),
as in `pages/`, so each file can have its own `Get`.

- HEAD is answered by `Get`, without the body.
- OPTIONS is answered with the methods the file defines.
- Any other method gets 405 with an `Allow` header.
- `deprecated` on a handler is planned: today it adds no `Deprecation` header
  and no OpenAPI mark, and it raises a spurious W013.

### Optional segments

`([name])` makes a segment optional, as a filename or as a folder name, so it
can sit in the middle of a path. The compiler registers one concrete route for
each form, so the router itself does not change and matching stays a table
lookup:

```
routes/news/([category])/[slug].salam
    /news/:category/:slug
    /news/:slug
```

- `/news/tech/hello` gives `category = "tech"`, `slug = "hello"`.
- `/news/hello` gives `slug = "hello"`, and `category` keeps the default of its
  input field: when one segment is present, it fills the required one.
- A fixed file wins over a parameter: `routes/news/latest.salam` answers
  `/news/latest`.
- Two forms that match the same addresses are E368, as in
  `/([a])/([b])/[slug]`, where `/x/hello` could mean either.
- `([name])` is the only optional form, in `routes/` and in `pages/`; a
  file or folder named `[[name]]` is an invalid name (E284). `([...rest])` is
  an optional rest: the route also answers without it.
- Windows, macOS and Linux all allow `(`, `)`, `[` and `]` in filenames;
  quote such paths in a shell: `salam new route 'news/([category])'`.

### The rest of the path

`[...path]` matches the rest of the path, one segment or more, and fills the
input field `path` without the leading `/`. The router's `*` learns to capture
its text for this.

### Trailing slash

```toml
[api]
trailing_slash = "ignore"   # or "redirect"
```

`ignore` (the default) answers `/users/` like `/users`. `redirect` answers it
with 308 to `/users`.

## 4. Handlers and `Request`

Every handler has one shape: one parameter `req: Request`, a result or none,
and `throw` when it can fail. Middleware uses the same `req`, and so do the
handlers of `rpc/` (section 9).

```salam
// routes/users/[id].salam
pub func Get(req: Request): UserView throw:
    args := try req.Input() as UserRef
    ret try services.GetUser(args.id) as UserView
end

pub func Patch(req: Request): UserView throw:
    args := try req.Input() as UpdateUser
    me := req.Auth() as Session
    ret try services.UpdateUser(me, args) as UserView
end

pub func Delete(req: Request) throw:
    args := try req.Input() as UserRef
    me := req.Auth() as Session
    try services.RemoveUser(me, args.id)
end
```

A handler that does not read `req` names it `_req`, the usual rule for an
unused parameter. A handler with another signature is E361.

`Request` is a handle over one call, like `http.Context` (one `i64`), so `req`
is passed by value and its setters change that one call, also when a `Guard`
calls them.

`net/api` is imported into every file of the project folders without an
`import` line, as `web.load` is for `load(...)` in a front project. The three
types every handler names, `Request`, `Response` and `Problem`, are written
without the package name; functions and other types keep it (`api.Fail`,
`api.Page`).

### Where an HTTP input comes from

`req.Input() as T` fills each field of `T` by its name:

1. from the path, when the route has a segment of that name;
2. then from the query string, for `Get` and `Delete`;
3. or from the body, for `Post`, `Put` and `Patch`, decoded by its
   `Content-Type` (section 9).

A key sent in two places is a 400. A segment of the route with no field of the
same name in the input is E362, and so is a path field whose type is not
`int`, `str` or a validated type of them. The input of a `Get` or `Delete`
holds only what a query string can carry: scalars, validated types and
`Vector`s of them (E367).

### What `Request` offers

| call                        | gives                                                          |
| --------------------------- | -------------------------------------------------------------- |
| `try req.Input() as T`      | the input, fully checked (section 6)                           |
| `req.Auth() as T`           | what the nearest `Guard` in the chain returned (section 5)     |
| `req.Header("name")`        | a header, or gRPC metadata; `""` when absent                   |
| `req.Cookie("name")`        | a cookie (HTTP only), `""` when absent                         |
| `req.Client()`              | the client address                                             |
| `req.Id()`                  | the request id, also in logs and error answers                 |
| `req.Lang()`                | the language of this call (section 8)                          |
| `req.T("key")`              | a message of `locales/` in that language                       |
| `req.Protocol()`            | `"http"`, `"grpc"` or `"jsonrpc"`                               |
| `req.Context()`             | a `ctx.Context` that ends at the call's deadline or when the client leaves |
| `req.SetStatus(201)`        | another success status (HTTP)                                  |
| `req.SetHeader(name, value)` | a response header, or gRPC trailing metadata                  |
| `req.SetCookie(cookie)`, `req.ClearCookie(name)` | cookies (HTTP only)                 |
| `req.SetLang(lang)`         | the language of the answer                                     |
| `req.Raw()`                 | the raw `http.Context`, see below                              |

A result is written in the format the client asked for (section 9), with
status 200, or 204 when the handler has no result. `req.Context()` is what a
handler hands to `store` and to outbound calls, so slow work stops when the
call's time is up (`[api] timeout`, section 10).

`req.Raw()` is the way out for code that needs full control: server sent
events, websockets, odd formats. After it is called the handler writes the
answer itself; the handler has no result, and the route is marked as raw in the
OpenAPI document. `salam fix --structure` moves old handlers into this form
(section 14).

### What the compiler checks on `req`

These calls are known to the compiler, the same way `load(...)` is in a front
project:

- `req.Input() as T`: `T` is a type of `inputs/` (E372), fits the route
  (E362, E367), and is what the OpenAPI document and the `.proto` file show;
- `req.Auth() as T`: a `Guard` in the handler's chain returns `T` (E366);
- the result type is an output (E363).

## 5. Middleware

Middleware code lives in `middleware/`, one middleware per file, named after
the file. Which calls use which middleware is written in `salam.toml`.

```
middleware/
  auth.salam          Guard: who is calling, gives a Session
  admin_only.salam    Guard: the Session must be an admin, gives an Admin
  audit.salam         After
  errors.salam        OnError
```

A middleware file may define four funcs and private helpers, nothing else
(E365):

| func      | Persian      | runs                                                            |
| --------- | ------------ | --------------------------------------------------------------- |
| `Guard`   | `نگهبان`     | before the handler; returns who is calling, or throws           |
| `Before`  | `پیش از`     | before the handler, after the guards; throws to stop the call   |
| `After`   | `پس از`      | after the handler, also after an error; may change headers      |
| `OnError` | `هنگام خطا`  | when the answer is an error; may change it (section 7)          |

```salam
// middleware/auth.salam
pub func Guard(req: Request): Session throw:
    s := try services.SessionFromToken(req.Header("Authorization"))
    req.SetLang(s.lang)
    ret s
end
```

```salam
// middleware/admin_only.salam
pub func Guard(req: Request): Admin throw:
    s := req.Auth() as Session
    if not s.admin:
        throw api.Fail(403, "admins_only")
    end
    ret Admin { user = s.user }
end
```

```salam
// middleware/audit.salam
pub func After(req: Request, res &: Response):
    services.Audit(req.Id(), req.Auth() as Admin, res.Status())
end
```

A guard can build on an earlier one: `admin_only` reads the `Session` that
`auth` returned, and its own result `Admin` is what handlers after it read with
`req.Auth() as Admin`.

### Wiring

```toml
[middleware]
"*" = ["rate_limit", "errors"]
"/users" = ["auth"]
"GET /users" = ["-auth"]
"/admin" = ["auth", "admin_only", "audit"]
"rpc:Users" = ["auth"]
"rpc:Users.DeleteUser" = ["admin_only"]
```

- Keys: `"*"` is every call; `"/admin"` is that path and every path below it;
  `"POST /posts"` is one method of one path; `"rpc:Users"` is a service of
  `rpc/` and `"rpc:Users.DeleteUser"` one of its methods.
- Lists add up from the most general key to the most specific, in the order
  written. `"-auth"` removes one that a more general key added, so a public
  `GET /users` can sit under a protected `/users`.
- Order of one call: the `Guard`s, then the `Before`s, in the order of the
  chain; then the handler; then the `After`s in the reverse order. The
  `OnError`s of the chain run in its order.
- `rate_limit` is a built-in middleware (`[api.rate_limit]`, section 10); a project file may
  not use a built-in name.

### Checks

- A name in `[middleware]` with no file in `middleware/` and no built-in of
  that name, and a key that matches no route or service, are E374. So a renamed
  route cannot lose its guard without a word.
- `req.Auth() as T` with no guard returning `T` in the chain, and a guard that
  reads a type no earlier guard of the chain returns, are E366.
- `salam routes` prints every call with its input, its output and its chain:

  ```
  GET    /users              SearchUsers -> api.Page<UserView>   rate_limit, errors
  POST   /users              CreateUser  -> UserView             rate_limit, errors, auth
  DELETE /admin/users/:id    UserRef     -> -                    rate_limit, errors, auth, admin_only, audit
  rpc    Users.GetUser       UserRef     -> UserView             rate_limit, errors, auth
  ```

  Who can reach what is one table to read, for a review or an audit.

Behaviour every call shares is a setting, not middleware: CORS, security
headers, compression, the access log, the body limit, the request id
(section 10). `middleware.Secure`, `middleware.NoCache` and
`middleware.AllowAll` stay in std for programs that are not projects.

## 6. Validated types

Input is checked in three places, each with one job:

| check                                         | where                                   |
| --------------------------------------------- | --------------------------------------- |
| one value: length, range, format, pattern     | a validated type in `types/`            |
| several fields together                       | `rule`s and `check` of the input        |
| anything that needs the database              | `services/`, with `api.FieldError`      |

### One value: the type knows what valid means

A validated type is a distinct type (`type Name: base ... end`, which Salam
already has) whose body holds settings:

```salam
// types/user.salam
pub type UserId: int
    range = 1 to 2147483647
end

pub type Email: str
    format = "email"
    length = 3 to 254
end

pub type Name: str
    length = 1 to 80
end

pub type Age: int
    range = 18 to 120
    message = "You must be 18 or older"
end

pub type Username: str
    length = 3 to 32
    pattern = "^[a-z0-9_]+$"
    func check() throw:
        if this == "admin" or this == "root":
            throw api.Invalid("reserved")
        end
    end
end
```

| setting   | Persian  | base             | example                          |
| --------- | -------- | ---------------- | -------------------------------- |
| `length`  | `طول`    | `str`            | `length = 1 to 80` (characters)  |
| `range`   | `بازه`   | `int`, `float`   | `range = 18 to 120`              |
| `format`  | `قالب`   | `str`            | `format = "email"`               |
| `pattern` | `الگو`   | `str`            | `pattern = "^[a-z0-9_]+$"`       |
| `values`  | `مقادیر` | `str`, `int`     | `values = "user", "admin"`       |
| `message` | `پیام`   | any              | the default language text        |

- Bounds are Salam ranges and include both ends. A setting that does not fit
  the base (`range` on a `str`) or a pattern that does not compile is E369.
- Built-in formats: `email`, `url`, `uuid`, `date`, `datetime`, `time`,
  `phone` (E.164), `ip`, `hostname`, `slug`, and for Iran `national_id_ir`
  (کد ملی), `mobile_ir`, `iban_ir` (شبا) and `postal_code_ir`.
- `func check() throw` (Persian `بررسی`) runs after the settings, for a rule
  that needs code. `api.Invalid(code)` names the failure; its message is found
  in `locales/` (section 8).
- A distinct type is built on a number, `bool`, `char` or `str` (E012
  otherwise), so there is no validated list type. The number of items of a
  `Vector` field is checked in the input's `check`.
- The setting words are not keywords and mean settings only inside a type
  body; `بازه` is also the Persian name of `Range`, which does not clash there.
- What exists today: distinct types on `str`, `int` and `float`, methods on
  them, and `as` between a distinct type and its base. What is new: settings
  in the body, `check`, and `as` that checks.

### A valid value stays valid

Turning a value into a validated type with `as` checks it, and the check can
fail, so it is written with `try`:

```salam
email := try text as Email
```

A `as` to a validated type without `try` is E155 (an unmarked throwing call),
with a hint that names the type. Inside the type's own body `as` does not
check, so its methods can build values. So a function that takes an `Email`
can trust it; the check is part of the type, not only of the edge of the API.

A constant that passes needs no `try` (`"a@b.co" as Email`), and a constant
that fails is E369 at build time. A struct literal does not convert a plain
value on its own: a validated field is filled with `as`, like any distinct
type. `Validate(v)` checks a whole value (a validated type, a struct, a
`Vector` of them) and returns every failure as a `Vector<Error>`; the API
layer uses it after decoding. It has no record of which keys were sent, so it
treats a field as set when it differs from its default; the layer that decodes
the body applies the "key present" rule below. See
[VALIDATED_TYPES.md](VALIDATED_TYPES.md).

### Several fields: the input

```salam
// inputs/users.salam
pub struct Register:
    pub email: Email = ""
    pub phone: Phone = ""
    pub username: Username
    pub password: Password
    rule anyof(email, phone)

    func check() throw:
        if this.username == this.password:
            throw api.FieldError("password", "same_as_username")
        end
    end
end
```

`rule`s keep their meaning and are now also checked on decoded values. `check`
runs after the fields and the rules.

### Defaults mean "not given"

The default of a field is what the field holds when the client did not send
it, so it is not checked: `email: Email = ""` is legal although `""` is not
an email.

- A key that is absent keeps the field's default, and the default is not
  checked; a default is written as a plain value of the base type, with no
  `try`.
- A key that is present is checked, even when its value equals the default.
- For the input's `rule`s, a field is set when its key was present, the same
  meaning `rule` has for struct literals ("written in the literal").
- A field with no default is required, and its absence is the field error
  `required`.

So in `Register`, a body with only `phone` passes `anyof(email, phone)`, and a
body with `"email": ""` fails `format` for `email`. Settings read by
`config.salam` follow the same rule.

### What `try req.Input() as T` does

1. Refuses a body over `body_limit` (413), a `Content-Type` the API does not
   take (415) and a body that does not decode (400).
2. Fills the fields (section 4): wrong types, unknown keys, keys sent twice and
   missing fields are field errors.
3. Checks each field of a validated type that was sent: its settings, then its
   `check`.
4. Checks the input's `rule`s, then its `check`.
5. Collects every failure, not only the first, and throws them as one
   validation error, which answers 422 with one entry per field.

### Checks that need the database

```salam
// services/users.salam
pub func CreateUser(args: CreateUser): User throw:
    if store.EmailTaken(args.email):
        throw api.FieldError("email", "taken")
    end
    ret try store.InsertUser(args)
end
```

`api.FieldError` gives the same answer as a failed setting, so a client
handles every field error one way.

## 7. Errors

### Status of each error

The status is an HTTP status everywhere; gRPC and JSON-RPC map it to their own
codes (section 9).

| case                                          | status | `code`                    |
| --------------------------------------------- | ------ | ------------------------- |
| a body that does not decode                   | 400    | `malformed_body`          |
| a key sent in two places                      | 400    | `duplicate_key`           |
| field errors (type, missing, settings, rules) | 422    | `validation_failed`       |
| body larger than `body_limit`                 | 413    | `body_too_large`          |
| a `Content-Type` the API does not take        | 415    | `unsupported_media_type`  |
| an `Accept` the API cannot answer             | 406    | `not_acceptable`          |
| no route                                      | 404    | `not_found`               |
| method not defined for the route              | 405    | `method_not_allowed`      |
| `rate_limit` refuses                          | 429    | `too_many_requests`       |
| the call ran past `timeout`                   | 504    | `timeout`                 |
| a `Guard` throws (not `api.Fail`)             | 401    | `unauthorized`            |
| a `Guard` throws `PermissionDenied`           | 403    | `forbidden`               |
| `throw api.Fail(status, code)`                | status | `code`                    |
| any other `throw`                             | from its kind, below | the error's `code`, or the kind |
| anything unexpected                           | 500    | `internal`                |

`api.Fail` keeps its own status everywhere, also in a guard: a guard that
throws `api.Fail(429, "too_many_tries")` answers 429.

A `throw` of a plain `Error` maps its `core.ErrorKind` to a status:

| kind                                                                                          | status |
| --------------------------------------------------------------------------------------------- | ------ |
| `NotFound`                                                                                    | 404    |
| `AlreadyExists`                                                                               | 409    |
| `PermissionDenied`                                                                            | 403    |
| `InvalidArgument`, `MissingKey`, `TypeMismatch`, `Syntax`, `OutOfRange`, `UnexpectedEnd`, `InvalidUtf8` | 400 |
| `Timeout`                                                                                     | 504    |
| `Unavailable`                                                                                 | 503    |
| `Unsupported`                                                                                 | 501    |
| `Other`, `Io`, `Canceled`, `Internal`                                                         | 500    |

For a 500 the error is logged with the request id and the client gets the
generic message of `internal`; the real text is sent only under `salam run`
(`[api.errors] details = "dev"`).

### Throwing your own errors

```salam
throw api.Fail(409, "email_taken")
throw api.Fail(429, "too_many_tries").With("minutes", str.FromInt(wait))
throw api.FieldError("email", "taken")
throw api.Invalid("reserved")
```

| call                          | answer                                         | message key                                     |
| ----------------------------- | ---------------------------------------------- | ----------------------------------------------- |
| `api.Fail(status, code)`      | that status and code                           | `error.<code>`                                  |
| `api.FieldError(field, code)` | 422, one entry for the field                   | `<Input>.<field>.<code>`, then `<code>`         |
| `api.Invalid(code)`           | in a type's `check`: a field error for the field holding it | `<Type>.<code>`                    |
| `.With(name, value)`          | fills `{name}` in the message (`api.With(e, name, value)` is the same; Persian `با`) |                    |

No handler writes the text of an error. The code names it and `locales/`
holds its words (section 8). The compiler checks that each literal code has a
message in the default language (E371).

### The answer

```json
{
  "error": {
    "status": 422,
    "code": "validation_failed",
    "lang": "fa",
    "message": "۲ فیلد معتبر نیست",
    "request_id": "a1b2c3",
    "fields": [
      {"field": "age", "code": "range", "message": "برای ثبت‌نام باید دست‌کم ۱۸ سال داشته باشید", "min": 18, "max": 120},
      {"field": "email", "code": "taken", "message": "این ایمیل قبلاً ثبت شده است"}
    ]
  }
}
```

- `code` is the same English word in every language, for programs. `message`
  is in the language of the call, for people.
- `fields` is there only for field errors. `field` is the full path
  (`address.city`, `items[2].qty`), with keys as written to the client
  (`keys = "camel"` applies), so a form can put each message next to its
  input. The bounds of the setting come with it (`min`, `max`, `values`).
- The value the client sent is never repeated in a message.
- Field codes: `required`, `type`, `unknown`, `duplicate`, `length`,
  `range`, `format`, `pattern`, `values`, the struct rule names (`needs`,
  `oneof`, `anyof`, `allornone`, `atmostone`) and the codes of `api.Invalid`
  and `api.FieldError`.

### Customizing errors

From small to full:

1. **Settings.**

   ```toml
   [api.errors]
   format = "salam"          # or "problem": RFC 9457 application/problem+json
   validation_status = 422   # or 400
   details = "dev"           # "dev": real text of a 500 under salam run only; "never"
   ```

   With `format = "problem"` the answer is `{"type", "title", "status",
   "detail", "instance", "code", "lang", "errors": [...]}`, where `errors` has
   the entries of `fields`.

2. **Messages.** Every text, built-in or the project's own, can be replaced
   per language in `locales/` (section 8), and per type with `message`.
3. **Errors from code.** `api.Fail`, `api.FieldError` and `api.Invalid` choose
   the status and the code.
4. **`OnError` middleware.** It receives every error answer of the calls it is
   wired to, before it is sent, as a `Problem` with `status`, `code`,
   `message`, `lang` and `fields`. It may change any of them or add keys with
   `p.Set(name, value)`:

   ```salam
   // middleware/errors.salam
   pub func OnError(req: Request, p &: Problem):
       p.Set("help", "https://shop.example.com/errors/" + p.code)
   end
   ```

   Wired to `"/admin"` only, it makes `/admin` answer differently from the
   rest.

## 8. Languages

Every message has a text per language, and each call gets the language of its
user. One server answers a user of the Persian site in Persian and a user of
the English site in English, with no code in the handlers.

### Settings

```toml
[api.i18n]
default = "en"
languages = ["fa", "en", "ar"]
detect = ["user", "query:lang", "cookie:lang", "host", "header"]
digits = "native"

[api.i18n.hosts]
"salamlang.ir" = "fa"
"salamlang.com" = "en"
```

Salam has the text of every built-in message (field codes, statuses,
`validation_failed`) in English, Persian and Arabic, so these lines alone give
Persian validation errors with no `locales/` file.

### How a call's language is chosen

The sources of `detect` are tried in the order written; the first that gives a
language of `languages` wins:

| source        | means                                                            | used when                             |
| ------------- | ---------------------------------------------------------------- | ------------------------------------- |
| `user`        | the language a `Guard` set with `req.SetLang(user.lang)`         | the user has signed in                |
| `query:lang`  | `?lang=fa` in the address                                        | tests, shared links                   |
| `cookie:lang` | the cookie `lang=fa`                                             | the site has a language switch        |
| `host`        | the host of the request, through `[api.i18n.hosts]`              | one server for a Persian and an English domain |
| `header`      | `Accept-Language`, with its q values; for gRPC the `accept-language` metadata | the default              |

When none gives one, the language is `default`. A guard runs after the other
sources, so an error a guard itself throws uses the language of the other
sources.

A front project built with Salam sends its page language (`lang` of `page:`)
as `Accept-Language` on every server call, so a Persian page gets Persian
errors with no setting. A front written in anything else sends the same header.

Every HTTP answer has `Content-Language`, and `Vary: Accept-Language` when the
header decided.

### `locales/`

One file per language, read at build time and built into the server, so a
missing key is a build message, not a surprise in production:

```toml
# locales/fa.toml
[labels]
"CreateUser.name" = "نام"
"CreateUser.age" = "سن"
"CreateUser.email" = "ایمیل"

[messages]
"length" = "{label} باید بین {min} تا {max} نویسه باشد"
"Age.range" = "برای ثبت‌نام باید دست‌کم ۱۸ سال داشته باشید"
"Username.reserved" = "این نام کاربری رزرو شده است"
"Register.password.same_as_username" = "گذرواژه نباید با نام کاربری یکی باشد"
"error.email_taken" = "این ایمیل قبلاً ثبت شده است"
"error.too_many_tries" = "تلاش‌ها زیاد بود؛ {minutes} دقیقه‌ی دیگر دوباره امتحان کنید"
"validation_failed.one" = "یک فیلد معتبر نیست"
"validation_failed.other" = "{count} فیلد معتبر نیست"
"order_placed" = "سفارش شما ثبت شد"
```

```toml
# locales/en.toml
[labels]
"CreateUser.age" = "Age"

[messages]
"Age.range" = "You must be at least 18 to sign up"
"error.email_taken" = "This email is already registered"
"error.too_many_tries" = "Too many tries; try again in {minutes} minutes"
"order_placed" = "Your order was placed"
```

```toml
# locales/ar.toml
[labels]
"CreateUser.age" = "العمر"

[messages]
"Age.range" = "يجب أن يكون عمرك ١٨ عامًا على الأقل"
"error.email_taken" = "هذا البريد الإلكتروني مسجّل مسبقًا"
"validation_failed.zero" = "لا توجد حقول غير صالحة"
"validation_failed.one" = "حقل واحد غير صالح"
"validation_failed.two" = "حقلان غير صالحين"
"validation_failed.few" = "{count} حقول غير صالحة"
"validation_failed.many" = "{count} حقلًا غير صالح"
"validation_failed.other" = "{count} حقل غير صالح"
```

- `[labels]` gives each field its name in the language, used as `{label}`.
- `[messages]` keys are found in this order, first match wins:
  1. `<Input>.<field>.<code>`: one field of one input;
  2. `<Type>.<code>`: every field of a validated type;
  3. `<code>`: the project's text for a field code everywhere;
  4. the text Salam ships for the code;
  5. the same steps in the `default` language.
- `error.<code>` keys are the messages of `api.Fail`.
- The `message` setting of a type is its text in the `default` language, so a
  Persian project can write Persian there and keep `locales/fa.toml` short.
- Placeholders: `{label}`, `{field}`, `{min}`, `{max}`, `{count}`, `{values}`
  and the names given with `.With`. A placeholder the message cannot fill is
  E370.
- Plural forms follow the language's rules: `one` and `other` for English and
  Persian, and `zero`, `one`, `two`, `few`, `many`, `other` for Arabic.
  `std/i18n` (whose `Plural` knows `one` and `other` only) learns these rules.
- `digits = "native"` writes the numbers of a message in the digits of the
  language: ۱۸ in Persian, ١٨ in Arabic. `"latin"` keeps 18.
- `req.T("order_placed")` and `req.T("key").With(...)` give the same texts for
  success answers.

### Checks at build time

- E370: a placeholder the message cannot fill (`{mx}`).
- E371: a literal code of `api.Fail`, `api.FieldError` or `api.Invalid` with
  no message in the `default` language (built-in codes always have one).
- W371: a key that the `default` language has and another language lacks; that
  language shows the default text.
- W372: a key that nothing uses.
- How each of these four decides is in section 15, "How the checks decide".
- `salam new locale ar` writes `locales/ar.toml` with every key the project
  uses, the default language text beside each, ready to translate.

## 9. Protocols and formats

A handler reads `req.Input()` and returns an output; it never sees bytes. How
the bytes look is decided at the edge, by the protocol and the format. Inputs,
outputs, validation, middleware, errors and languages work the same for all of
them.

### HTTP formats

```toml
[api]
formats = ["json", "msgpack", "form"]
```

| format     | `Content-Type` and `Accept`                                    | std codec             | in        | out |
| ---------- | -------------------------------------------------------------- | --------------------- | --------- | --- |
| `json`     | `application/json`                                             | `encoding/json`       | yes       | yes |
| `msgpack`  | `application/msgpack`                                          | `encoding/msgpack`    | yes       | yes |
| `xml`      | `application/xml`                                              | `encoding/xml`        | yes       | yes |
| `form`     | `application/x-www-form-urlencoded`, `multipart/form-data`     | `encoding/query`      | yes       | no  |
| `csv`      | `text/csv`                                                     | `encoding/csv`        | no        | a `Vector` or `api.Page` of a flat output |
| `protobuf` | `application/x-protobuf`, `application/protobuf`                 | `encoding/protobuf`   | POST, PUT and PATCH | yes |

- The names are checked: one that is not in this table is E376.
- `json` is always on and is the default. The body is decoded by its
  `Content-Type` (415 for a format not listed), and the answer is encoded by
  `Accept` (406 when nothing listed fits).
- An input field of type `api.Upload` takes a file of a multipart body:
  `name`, `type`, `size` and its bytes. `[api] upload_limit` caps one file;
  a file over it is a field error `too_large`.
- A handler whose result type is `api.FileResponse` answers with a file:
  `ret try api.File("data/report.csv")`. `File` is the built-in file type of
  the language, so the result type has the longer name. The value holds a path,
  a content type (empty means the type of the filename) and a download name.
  A missing file is the normal 404 answer. `api.FileIn(dir, name)` takes a name
  that came from the client and keeps it inside the folder. The file is sent
  with `Range`, `ETag` and 304, and from its compressed copy when one exists.
  The OpenAPI document lists it as a binary answer, the generated clients leave
  the route out, and an `rpc/` method cannot return it (E363). Bytes made in
  memory are sent with `req.Raw()`.

### Protobuf over HTTP

`formats = ["protobuf"]` reads and writes the same messages as gRPC, with no
need for an `rpc/` folder. The field numbers come from `rpc.lock` (below), and
from nowhere else: the input of every POST, PUT and PATCH route and the result
of every route join the same file as the types of `rpc/`, so a struct used by
both has one message and one set of numbers.

- A check or a build writes `rpc.lock`. Commit it: without it the numbers are
  given again, in the order of the fields.
- A result that is not a struct is wrapped, as protobuf has only messages:
  `Vector<UserView>` is `UserViewList { repeated UserView items = 1; }`, and
  `str`, `int`, `i64`, `bool` and `float` are `StringValue`, `Int32Value`,
  `Int64Value`, `BoolValue` and `DoubleValue` with the field `value = 1`, which
  have the same bytes as the types of `google/protobuf/wrappers.proto`.
- `[api.output]` (`keys`, `envelope`, `omit_empty`) shapes the text formats
  only. An error answer is JSON, whatever the `Accept`.
- proto3 does not send zero values, so a required field that is left out is
  read as `""`, 0 or `false`, as over gRPC. Use a validated type to refuse it.
  A field that the path fills (`[id]`) may be left out; sent in both places it
  is `duplicate_key`.
- A `char` is a `string`, as in JSON. A `u64` in an input above the largest
  `i64` is refused, also as in JSON.
- A type with no protobuf form in a route is E375. A route with an
  `api.Upload` input takes no protobuf body (415), and one that returns
  `api.FileResponse` sends the file.
- `body_limit` counts the body after `Content-Encoding`. A body that is cut
  short, declares a length past its end, has a zero byte in a string or nests
  deeper than 32 messages is 400 `malformed_body`. Memory follows the bytes
  that came, never a declared length, and a small body that would unpack to
  more than 16 times `body_limit` is 413.

### gRPC and JSON-RPC: `rpc/`

`rpc/` holds services that are called by name instead of by path. One file is
one service, named after the file; each `pub func` is one method, with the
same handler shape as `routes/`:

```salam
// rpc/users.salam
pub func GetUser(req: Request): UserView throw:
    args := try req.Input() as UserRef
    ret try services.GetUser(args.id) as UserView
end

pub func CreateUser(req: Request): UserView throw:
    args := try req.Input() as CreateUser
    ret try services.CreateUser(args) as UserView
end
```

```toml
[rpc]
package = "shop.v1"
transports = ["grpc", "jsonrpc"]
port = 50051            # gRPC; JSON-RPC answers on the HTTP port
jsonrpc_path = "/rpc"
```

- `rpc/users.salam` is the gRPC service `shop.v1.Users`, method
  `/shop.v1.Users/GetUser`, served by `std/grpc` over HTTP/2. The same methods
  answer JSON-RPC 2.0 (`std/rpc`) at `POST /rpc` with
  `{"method": "Users.GetUser", "params": {...}}`.
- The folder of a file is not part of the name, so `rpc/users.salam` and
  `rpc/admin/users.salam` are the same service, which is E364.
- A project may have both `routes/` and `rpc/`. Both call the same `services`
  with the same inputs and outputs, so the logic is written once; a handler is
  a few lines in each folder.
- The input is the request message and the output the response message.
  `req.Header` reads metadata and `req.SetHeader` writes trailing metadata.

### Protobuf messages and their field numbers

`salam build --proto=FILE` writes the `.proto` file of every service, built from
the inputs, outputs and validated types (a validated type is its base type,
with its settings as comments). Protobuf needs a field number that never
changes, so the numbers are kept in `rpc.lock`, written by the compiler and
committed:

```
CreateUser.name = 1 string
CreateUser.email = 2 string
CreateUser.age = 3 int32
CreateUser.tags = 4 string repeated
CreateUser.password = 5 string reserved
```

Each line keeps the field's protobuf type too, so a type change can be found
without the old source.

- A new field gets the next free number.
- A removed field's number is kept as `reserved` and is never given again.
- A change of a field's type that is not wire compatible is E375.

So reordering the fields of a struct, or adding one, never breaks a client.
Renaming a struct starts a new message, whose numbers begin again at 1.

A `.proto` file takes ASCII names only. A package part, service, method or
message whose name is not an identifier is written in Latin letters, followed
by `_` and eight hex digits (the 32 bit FNV-1a hash of its UTF-8 text), with
the real name in a comment:

```proto
// کاربران
service Karbran_6d4caeeb {
  // یافتن
  rpc Yaftn_86558394(Karbr_f37c8029) returns (Nmay_karbr_7b11c6dc);
}
```

The name depends on the text alone, not on the order or on the other names, so
it stays until the name itself changes. The server answers both
`/shop.v1.Karbran_6d4caeeb/Yaftn_86558394` and the path with the Persian names.
A field becomes `field_<number>` with its real name as `json_name`. A message
with the name of a service gets `Message` at its end, since a `.proto` file
cannot hold both; message names do not travel on the wire.

### Errors over gRPC and JSON-RPC

| status     | gRPC                       | JSON-RPC `error.code` |
| ---------- | -------------------------- | --------------------- |
| 400, 422   | `INVALID_ARGUMENT` (3)     | -32602                |
| 401        | `UNAUTHENTICATED` (16)     | -32001                |
| 403        | `PERMISSION_DENIED` (7)    | -32003                |
| 404        | `NOT_FOUND` (5)            | -32004 (-32601 for an unknown method) |
| 409        | `ALREADY_EXISTS` (6)       | -32009                |
| 413, 429   | `RESOURCE_EXHAUSTED` (8)   | -32029                |
| 501        | `UNIMPLEMENTED` (12)       | -32601                |
| 503        | `UNAVAILABLE` (14)         | -32050                |
| 504        | `DEADLINE_EXCEEDED` (4)    | -32040                |
| 500        | `INTERNAL` (13)            | -32603                |

- gRPC: the status message is the translated `message`. The field errors go in
  the status details as `google.rpc.BadRequest` (one violation per field), and
  the code and language in `google.rpc.ErrorInfo` and
  `google.rpc.LocalizedMessage`.
- JSON-RPC: `error.message` is the translated message, and `error.data` holds
  the whole `error` object of section 7 (`status`, `code`, `lang`, `fields`).

## 10. Settings and start

### `salam.toml`

```toml
[project]
name = "shop"
type = "api"

[api]
port = 8080
prefix = "/api"
docs = "/_docs"              # "" turns the document off
formats = ["json"]
cors = ["https://shop.example.com"]
secure_headers = true
access_log = true
body_limit = "1mb"
upload_limit = "10mb"
timeout = "30s"
etag = true
request_id = true
trailing_slash = "ignore"
env_prefix = "SHOP_"

[api.rate_limit]
requests = 60
per = "1m"
by = "client"                # or "user": one count per Authorization value

[api.compression]
encodings = ["br", "zstd", "gzip"]   # [] means the default list; enabled = false turns it off
enabled = true
min_size = "1kb"
skip = []                    # paths that never compress
```

The defaults are the safe ones: CORS closed, security headers on, a 1 MB body
limit, a 30 second timeout, and compression on.

- `timeout` ends a call that runs too long with 504; `req.Context()` ends at
  the same moment, so the work under it stops too.
- `etag = true` gives every `Get` answer a weak `ETag` and answers
  `If-None-Match` with 304.

### Compression

Compression is on by default, with Brotli, Zstandard and gzip:

- The encoding is chosen from the client's `Accept-Encoding` and its q values.
  When the client takes several equally, the order of `encodings` decides
  (`br`, then `zstd`, then `gzip`). An answer always carries
  `Vary: Accept-Encoding`.
- Only answers worth it are compressed: at least `min_size`, of a
  compressible type (`http.Compressible`: JSON, text, XML, msgpack is not),
  and not already encoded. Protobuf and files that are already compressed
  (images, archives) are sent as they are.
- Answers made per call use fast levels (Brotli 4, Zstandard 3, gzip 6), so
  compression costs less time than it saves on the wire.
- Files of `public/` are compressed once at build time at the highest level
  (`.br`, `.zst`, `.gz` next to each file) and served from those copies, the
  way `editor.salamlang.ir` serves its `.br` bundle today.
- Request bodies of routes sent with `Content-Encoding: br`, `zstd` or `gzip` are
  decoded before `req.Input()` (not for `/rpc`, which answers -32700), and `body_limit` applies to the decoded size,
  so a small compressed body cannot expand into a huge one.
- `skip` lists paths that never compress. An answer that holds a secret and
  also repeats what the client sent can leak the secret through its
  compressed size (the BREACH attack); such routes, a login page that echoes
  the username next to a token for example, belong in `skip`.
- gRPC uses its own per message compression (`grpc-encoding: gzip`), already
  in `std/grpc`.

`std/compress` has Brotli, Zstandard and gzip encoders and decoders
(`BrotliCompressLevel`, `BrotliDecompressMax`). `std/net/http` has the pieces
the framework calls: `ChooseEncoding` and `NegotiateEncoding` pick the
encoding, `CompressBody` compresses an answer and sets `Content-Encoding` and
`Vary`, and `DecodeBody` decodes a request body under a size cap (413 over it,
415 for an unknown encoding). The Brotli writer has no context modeling, so
level 11 is close to level 9; level 4 is the per call level above.

### `config.salam`

```salam
// config.salam
pub struct Config:
    pub database_url: str = ""
    pub jwt_secret: str = ""
    pub session_days: int = 30
    rule allornone(database_url, jwt_secret)
end
```

- Each field is read from the environment variable named after it in upper
  case, after `env_prefix`: `SHOP_DATABASE_URL`. A field may be of a
  validated type, and is checked like input.
- A field keeps its default when the variable is not set.
- The checks run once at start. A failure stops the server with a message that
  names the variables.
- The value is the global `config`, read only, visible in `main.salam` and in
  every folder that joins the program. A file that is included, as those of
  `lib/` are, does not see it: give it the value as a parameter.
- With a `func main` of its own, `config` is filled before `main` runs; without
  one, right before `Start`. A global outside a func is set earlier, so it
  cannot read `config`.

### `main.salam`

`main.salam` holds no handler. It may define:

```salam
pub func Start() throw:
    try store.Open(config.database_url)
    try store.Migrate()
end

pub func Ready(): bool:
    ret store.Ping()
end

pub func Stop():
    store.Close()
end
```

The generated `main` reads `Config`, calls `Start`, registers the routes and
services, reads `PORT` and `HOST` as the SSR server does (default 8080),
prints `listening on http://HOST:PORT` and serves. On SIGTERM or SIGINT it
stops taking connections, lets running calls finish, and calls `Stop`.

## 11. Built-in operations

These answer without a file in `routes/`, outside `prefix`, and each can be
moved or turned off in `[api.ops]`:

| path        | answers                                                                     |
| ----------- | --------------------------------------------------------------------------- |
| `/_health`  | 200 while the process runs                                                  |
| `/_ready`   | 200 when `Ready()` of `main.salam` is true (or it has none), else 503       |
| `/_metrics` | Prometheus text: calls, errors and time per route and status                |
| `/_docs`    | the OpenAPI document and its viewer (`[api] docs`)                          |

```toml
[api.ops]
health = "/_health"
ready = "/_ready"
metrics = ""             # "" turns it off; off by default outside salam run
```

## 12. What is generated

- `__salam_api_register(r &: router.Router)` registers one wrapper per HTTP
  handler, one route per form of an optional segment. The wrappers have the
  `fn: i64` form the router takes today, so dispatch and the worker pool do
  not change. `rpc/` methods are registered with `grpc.RegisterMethod` and the
  JSON-RPC table the same way.
- A wrapper builds the `Request`, picks the language, runs the chain's
  `Guard`s and `Before`s, calls the handler, writes the result or the error
  (through the chain's `OnError`s), then runs the `After`s.
- The decode and encode code of each input and output, per format, comes from
  the generator of `server func` (`srv_wrapper_source` and the wire type checks
  in `compiler/semantic/sema_server_gen.salam` and `sema_server.salam`), which
  learns the other codecs. Handlers are not marked `server func`, so W280 does
  not apply to them.
- Validated types get a generated check function per type and one per input
  that holds them; `as` to a validated type calls it. `as` from a model to an
  output becomes a field by field copy.
- `locales/` becomes a table built into the program, one entry per key and
  language.
- Route discovery reuses the `pages/` walk of
  `compiler/sal_layout/layout_pages.salam`; attaching folders and the
  placement checks reuse `layout_project.salam`.

Memory: a backend runs for months, so a call frees what it made when it ends:
the decoded input, the encoded answer, the request's own strings and the parts
of an upload. Strings given to a header are handed over with `http.Own`.
Messages come from the built-in table and are not copied.

**An input lives as long as its call.** A handler reads it, passes it on and
returns it in its output. A text that has to live longer (in `store/`, in a
cache, in a thread that outlives the call) is copied first, like a header or a
path parameter: `User { name = str.Clone(name) }`. Binding it to a query of
`std/db` needs no copy.

How it works:

- `Read` hands each string and each list buffer that the decoder made to the
  call (`json._claim`, a function per type that the compiler derives next to
  the decoder), also when it refuses the input. A field that keeps its default
  is left alone.
- The handler gets the lists of its input lent: `Push`, `Put` and `Reserve`
  copy a lent list first, and `Free` on it does nothing. So a handler may
  change its copy of the input in any way. A list that it grew is its own:
  `defer args.sizes.Free()` is right whether the list grew or not. It must not
  call `mem.Free` or `FreeAll` on the texts.
- A list that a handler makes and returns, as `Vector<T>` or as the `items` of
  `api.Page<T>`, is freed after the answer is sent when the compiler can show
  that this call made it: it is made in the handler or in a function it calls
  and is not stored anywhere else. A list that `store/` or a global also holds,
  and every shape the compiler cannot follow keep today's behaviour: nothing
  is freed, so the list stays in memory (about 100 bytes for a short list on
  each call) and nothing is freed twice. A list a std function returns, such as
  `str.CodePoints`, is fresh and is freed like any other, also inside a struct.
  Only the buffer of the list is freed, not what its items point to, with one
  exception: a handler that returns a `Vector<str>` has it freed with `FreeAll`
  when the summary shows that every text in it is owned. A text pushed fresh
  counts, and so does a list forwarded from another function with that proof,
  also with `try`. A literal counts only in a handler that does not throw,
  where the return clones it. In a project with a database a handler that throws
  keeps the texts, because a `FreeAll` would stop the wrapper from freeing the
  row texts. Otherwise a handler that throws frees the buffer
  only, so those texts stay in memory. The texts of the `Vector<str>` fields of
  an output struct are freed with the lists when the project has no database,
  every return of the handler writes the struct at the `ret` or returns a local
  struct that is only read and written in its other fields, and every such
  field is given a local list of fresh texts or the result of a function with
  that proof. A literal text, a borrowed list, or a local struct whose lists or
  methods are used before the `ret` keeps the texts of all its fields. An output
  struct of the project (not a generic one) frees each of its public `Vector`
  fields the same way, when every field the handler sets is fresh. One local
  `Vector` named in two fields of the same struct is freed once (the wrapper
  skips a field whose buffer is the same as that of a later field). The same
  holds for a local list named in two different structs of the output, when
  every struct that names it is part of the output (the wrapper compares the
  buffers of all nested lists and frees each buffer once). The struct may be written at the `ret` or kept in
  one local first; a local list that goes into such a local struct is followed
  when it is not used again after that line. A method call on the local struct
  is fine when the method only reads or grows the lists of `this` and never
  assigns a list that is not fresh, passes `this` on or calls another method on
  it; any other method keeps today's behaviour, because it may store a list that
  somebody else holds. The lists of structs up to sixteen levels inside the
  output are freed when each of those structs is a literal, or a local that is
  handed to the output once and otherwise only read, and its lists are fresh in
  the same way.
- The texts and blobs of rows read through `db.orm` or `queries/` are freed
  after the answer is sent when nothing can keep them past the call. A blob is
  handed out lent, so a handler may call `Free` on it, or grow a copy, without
  freeing it twice. The compiler decides
  this per route, over every function of the project the route calls and every
  method the project defines (operators are called without their name), and keeps
  them when in doubt: when a global that is not a number or a `bool` is written,
  or a list, map, struct or pool
  in a global is used for anything but reading a number or text from it,
  `Has`, `Len`, `Get` of `Vector` and `HashMap`, `sync.Lock` and `Unlock` or
  `orm.Acquire` and `Begin`; when a global text is passed by reference; on a
  call of a function value, a `dyn` method of the project, an `extern`
  function, `Free` of a text, `FreeAll`, destructuring, or a std function
  outside the packages that are known not to keep their arguments, and on a
  cast of a pointer such as `row.data.data` to any other type. A returned
  `Vector<str>` that the wrapper frees with `FreeAll` also turns it off.
  `tools/bash/test-api-rows.sh` checks these cases with the address sanitizer.
- `tools/bash/test-api-rss.sh` builds the starter,
  `tests/en/api/input_memory` and `tests/en/api/output_lists`, sends thousands of valid, refused and large
  inputs and fails when the resident set grows. `ASAN=1` runs the same calls
  with the address sanitizer.

What batch 1 generates today (`compiler/sal_layout/layout_apiproj.salam`):

- The generated code is one virtual file, `.salam-api.salam` next to
  `main.salam`. `salam routes --source` prints it, and `SALAM_API_DUMP=1`
  prints it during a check or build. Diagnostics in it point at that file.
- A wrapper whose result is an `api.Page<T>` or a `Vector<T>` has a local
  `__api_own := false` and `if __api_own: r.items.Free() end` (or `r.Free()`)
  after the answer is sent. The compiler sets the `false` to `true` when its
  summary of the handler says that the list was made in the call. For a `Vector<str>` result the local is
  `__api_own_all` and the call is `r.FreeAll()`; the compiler also needs the
  summary to say that the texts are owned. A handler that
  throws gets both locals, and the compiler turns on at most one of them.
  An output struct with `Vector<str>` fields also gets `__api_own_txt`, which
  turns their `Free` into `FreeAll`.
- `try req.Input() as T` becomes a call to a helper per input type,
  `__api_in_N(req)`, which builds `T {}` and calls
  `api.Read(req, v, "<required>")`. `req.Auth() as T` becomes
  `__api_au_N(req)`, which calls `api.AuthGet`. The helpers are compiler
  written, so E028 and the struct rules do not apply to their `T {}`.
- The required list holds the JSON key of every field with no default that is
  not optional, `+Name` for every `use` embed, `Name.key` for every field of
  that embed with no default, and nested keys as `address.city` and
  `items[].qty`. A value of a map has the path of the map itself
  (`by_label.city`), and a field of an enum case follows the case name
  (`loads[].Box.label`). The helper also builds a nested or embedded struct that has
  a required field, so the defaults of its other fields are kept.
- `__api_w_N(ctx)` is the wrapper of one handler and method; `__api_g_N` runs
  a Guard and `__api_f_N` writes a Problem, both only when something in the
  chain can throw.
- When `main.salam` has no `main`, a `main` is generated, in this order:
  `api.Configure` with salam.toml; the `--openapi`/`--proto` writer (below);
  `log.StartAsync` when `access_log` is on; `Config` from the environment;
  `locales/`; `Start()`; the router with `__salam_api_register(r)`,
  `api.TrailingSlash(r)`, `api.MountOps(r, (): ret Ready() end)` (or
  `(): ret true end`), `api.MountJsonRpc(r, jsonrpc_path)` and
  `api.MountDocs(r, docs, __salam_api_spec())`; `api.UseProto` when gRPC is
  on; `HOST` and `PORT`; `api.RunGrpc` (port from `[rpc] port`, or
  `GRPC_PORT`); then, on SIGINT or SIGTERM, `api.StopGrpc(10000)` when gRPC
  is on, `Stop()` and `log.StopAsync()`.
  Persian hook names are `آغاز`, `آمادگی` and `توقف`.
- `salam run` and `salam build` with no file find the generated `main`:
  an API project's `main.salam` needs no `main` of its own.
- The prefix is joined into each route when it is compiled, by the rule of
  `api.JoinPrefix` (one slash between them), since it comes from salam.toml.
- `config.salam` with `pub struct Config` (Persian `پیکربندی`) becomes the
  global `config` (Persian `تنظیمات`), filled by
  `api.ConfigFromEnv(env_prefix, config, "<required>")` with the required
  list of `api.Read`. A missing or wrong variable stops the start with
  `salam: configuration is not valid: ...`, exit 1. With your own `main`
  it is filled too, before `main` runs: the global is initialized by a
  generated `__api_cfg_load()` that calls `api.ConfigFromEnv` the same way
  and stops with the same message and exit 1. It is left at its defaults
  when `SALAM_API_OPENAPI` or `SALAM_API_PROTO` is set, so `--openapi` and
  `--proto` still run without the variables.
- `rpc/<file>.salam` is the service named after the file (`users` is
  `Users`, `user_accounts` is `UserAccounts`); each `pub func` taking
  `req: Request` is a method `Service.Method` (a space in a Persian name
  becomes `_`). Its wrapper is the HTTP one with
  `api.BeginRpc(ctx, "Service.Method")`, registered with `api.RpcMethod`.
  `"rpc:Service"` and `"rpc:Service.Method"` keys of `[middleware]` apply,
  after `"*"`. `salam routes` lists the methods as `rpc` rows after the
  routes.
- `[rpc]`: `transports` (default `["jsonrpc"]`), `jsonrpc_path` (default
  `/rpc`), `port` (default 50051) and `package`. The schema text of section
  9 is written from the inputs and outputs (`str` string, `int` int32,
  `i64` int64, `f64` double, `bool`, `Vector` repeated, `HashMap` map, a
  struct a message, `api.Page<T>` a message `TPage`, a field with a default
  or `T?` optional, no input or no result `Empty`), merged with `rpc.lock`
  by the rules of `api.LockMerge`, and kept as `__API_SCHEMA` and
  `__API_LOCK`. A check or a build writes `rpc.lock` back when gRPC or the
  `protobuf` format is on or the file exists; the language server does not.
  An incompatible change, and with gRPC or `protobuf` on a type with no
  protobuf form (a `Vector` of `Vector`s, a type the project does not
  declare), is E375.
- With `protobuf` in `formats` the schema has a `route` line for each route,
  and `__salam_api_register` calls `api.UseProto(__API_SCHEMA)`, so a project
  with its own `main` gets it too.
- `__salam_api_spec()` builds the OpenAPI document with `api.NewDoc` (the
  package name and version) and one `api.DocRoute` per route form, or
  `swagger.Route` with `DocInput`, `DocOutput`, `DocNoResult` and
  `DocErrors` when a handler has no input or no result. The required
  string is the one given to `api.Read`; a Guard adds 401 and 403 and
  `rate_limit` 429 to the errors. `[api] docs = ""` leaves `/_docs` out.
- The comment right above a handler, `//` lines or one `/* */` block, is
  its OpenAPI summary: the `summary` of `DocRoute`, or `swagger.Summary`
  after `swagger.Route`. Lines that are a language line (`// زبان: فارسی`)
  or a test directive are left out, and the lines are joined with spaces.
- `salam test` in an API project (`compiler/sal_layout/layout_apitest.salam`):
  a test file under the project (`tests/users_test.salam`) is built with
  the whole project, as `main.salam` would be: the folders, `main.salam`
  (a `main` of its own is renamed and not called) and the generated code.
  In place of the generated `main` the generated code has
  `__salam_api_test_begin()`: the settings of salam.toml with `access_log`
  turned off, `locales/`, `Start()` (a failure prints
  `salam: Start failed: ...` and exits 1), the router as the generated
  `main` builds it (routes, rpc methods, ops, JSON-RPC, docs), then
  `api.UseRouter(r)`; and `__salam_api_test_end()`, which calls `Stop()`.
  The test harness calls the first before the tests and the second after
  them, so `api.Call` and `api.CallRpc` reach the project with no port.
  `config` is filled as with your own `main`.
- `salam build --openapi=FILE --proto=FILE` builds, then runs the program
  once with `SALAM_API_OPENAPI` and `SALAM_API_PROTO` set; the generated
  `main` writes the files and exits before it reads `Config` or listens.
  It needs a build for the computer it runs on.
- In a Persian project the generated code calls the Persian names of
  `net/api`, `net/router`, `net/http`, `net/http/swagger`, `os`,
  `os/signal`, `time`, `conv`, `io` and `log`.
- The access log writes an rpc call as one line with `method=RPC`, the
  method name and its protocol, in place of the local path:
  `method=RPC rpc=Users.GetUser protocol=grpc status=200 ms=0 lang=en`.

The runtime part is a new std package `net/api` (Persian `رابط‌برنامه`, one
word with a half space, as `وب‌سوکت`): `Request`, `Response`, `Problem`,
`Page`, `Paging`, `Upload`, `File`, `Fail`, `FieldError`, `Invalid`, the
status tables, the codecs' glue, language detection, `rate_limit` and the test
client. Each pub symbol has an `@fa` name, `doc.` and `ex.` keys in both site
languages, and tests in English and Persian.

### The runtime: `net/api` as built

The package is `std/net/api` (`api.salam`, `state.salam`, `messages.salam`,
`errors.salam`, `input.salam`, `output.salam`, `edge.salam`, `formats.salam`,
`upload.salam`, `ops.salam`, `public.salam`). What the generated code calls:

```salam
api.Configure(s: api.Settings)
api.AddMessage(lang: str, key: str, text: str)
api.AddLabel(lang: str, key: str, text: str)
api.Begin(ctx: i64, method: str, pattern: str): api.Request
api.End(req: api.Request)
api.IsRaw(req: api.Request): bool
api.Read<T>(req: api.Request, out &: T, required: str) throw
api.Send<T>(req: api.Request, v: T)
api.SendNone(req: api.Request)
api.AuthPut<T>(req: api.Request, key: str, v: T)
api.AuthGet<T>(req: api.Request, key: str, out &: T): bool
api.ProblemOf(req: api.Request, e: Error, from_guard: bool): api.Problem
api.WriteProblem(req: api.Request, p: api.Problem)
api.ResponseOf(req: api.Request): api.Response
api.Allow(ctx: i64, allow: str)
api.MethodNotAllowed(ctx: i64, allow: str)
api.NotFound(ctx: i64)
api.RateLimit(req: api.Request) throw
api.Fail(status: int, code: str): Error
api.FieldError(field: str, code: str): Error
api.Invalid(code: str): Error
api.With(e: Error, name: str, value: str): Error
api.StatusOf(e: Error): int
api.MountPublic(r &: router.Router, dir: str)
api.RoutePublic(prefix: str, fn: i64)
api.CheckPublic(): bool
api.SendPublic(req: api.Request)
api.File(path: str): api.FileResponse throw
api.FileIn(dir: str, path: str): api.FileResponse throw
api.SendFile(req: api.Request, f: api.FileResponse)
```

- When the project has `public/`, the generated registration ends with
  `api.MountPublic(r, "public")` instead of `router.SetFallback(r,
  api.NotFound)`. A GET or HEAD that no route takes is answered from the
  folder at `/`, without `[api] prefix`, so a route always wins over a file. A
  folder answers with its `index.html` and is never listed; without the last
  slash it redirects (308). Anything else is `api.NotFound`. Names that start with `.`, `..`, `\`, `:` and `%00` are
  refused, and the file must stay inside the folder after links are
  followed. The server looks for `public/` in its working directory first and
  then next to its executable (links to the executable are followed). When
  neither has it, the generated main prints one line at start, from
  `api.CheckPublic()`, and the server goes on without the files.
- The files go through `[middleware]` like routes. `"*"` covers them, a plain
  key such as `"/private"` covers that folder, and in a pattern `:id` or
  `[id]` is any one name and a last `*rest` or `[...rest]` is one name or more,
  so `"/files/:id"` covers `files/plan.txt` and everything deeper. `:id?`,
  `*rest?` and `([id])` may be absent. `"GET /x"` covers GET and HEAD, and
  `"-name"` removes a name. A key with more parts is the more specific one; with
  as many parts a plain name comes after `:id`, and `:id` after `*rest`. Case is
  ignored for the letters A to Z.
- A key is compared with the path of the file that would be sent, after
  decoding: `/files/` is `files/index.html`, and `/notes.txt.br` is guarded like
  `/notes.txt`, unless a key names the copy. A path with a doubled slash is 404.
  On Windows and macOS, when a key other than `"*"` covers files, the path must
  spell each name as the folder has it, so a short name or another spelling is
  404 and cannot pass a guard.
- A key written for a route also covers the files at that address: with
  `"/:id" = ["auth"]` every file of `public/` needs `auth`. Give the open ones a
  more specific key, such as `"/assets" = ["-auth"]`. The values of a pattern are
  not set for a file.
- A key that cannot be followed for files is E374 when the project has
  `public/`: a part such as `*.txt`, or a `*rest` that is not last. So are keys
  that overlap in more than 256 ways, and a key that matches no route, service
  or file of `public/`.
- The generated code registers one wrapper per key, and per overlap of two
  keys, with `api.RoutePublic`; each wrapper runs its guards before
  `api.SendPublic`. `salam routes` lists each one that has files as
  `GET /files/:id/*  -> public/` with its middleware.
- An answer from `public/` has the content type of its name, an `ETag` (with
  `[api] etag`) and 304, one `Range` with 206 or 416, and
  `Cache-Control: no-cache`, so a browser asks again and gets the 304. An
  `After` middleware can set a longer life. It is in the access log and has the
  secure headers; it has no `Content-Language`.
- `salam test` mounts `public/` too, so `api.Call("GET", "/app.css", "", "en")`
  finds the file, with its middleware, and `body` holds its text.
- `salam build` writes `.br` (Brotli 11), `.zst` (Zstandard 19) and `.gz`
  copies next to each text file of `public/` (HTML, CSS, JavaScript, JSON, SVG,
  Wasm, fonts and the like, 256 bytes or more), and only when the copy is
  smaller. A copy newer than its file is not written again. `MountPublic`
  sends the copy that `Accept-Encoding` prefers among the fresh copies that
  exist, with `Content-Encoding` and `Vary: Accept-Encoding`, and the type of
  the original file; with none it sends the file.
- `Settings` has one field per key of `[api]`, `[api.errors]`,
  `[api.i18n]`, `[api.output]`, `[api.rate_limit]` and `[api.compression]`,
  with the same names; sizes and durations stay strings (`"1mb"`, `"30s"`).
  An empty `languages` means only `default`; an empty `detect` means the
  order of section 8.
- `Read` gets the struct with its defaults already in it and fills only the
  keys the client sent. `required` is written by the compiler: the JSON keys
  of the fields that have no default, dotted for nested ones
  (`address.city`, `items[].qty`), and `+name` for each embedded struct
  (`+Paging`; in Persian `+برگه بندی`), whose fields are read flat and whose
  own required keys follow as `Paging.page`; an
  embed without its `+` entry is read as a nested object. An embed below the
  top level is such an object, with entries like `first.Paging` and
  `first.Paging.page`. This
  exists because json's schema and strict decode count every field without
  `optional` as required, also a field with a default.
- `try req.Input() as T` becomes `mut in := T { <fields without a default> =
  <zero> }` and `try api.Read(req, in, "<required>")`. The wrapper frees the
  decoded strings when the call ends.
- Read checks, all collected: `unknown`, `type`, `duplicate`, `values`,
  `required` and the struct rules (`anyof`, `oneof`, `atmostone`,
  `allornone`, `needs`), then calls the validation hook
  (`_validate<T>` in `input.salam`, replaced by the compiler's `Validate`).
  Query values are converted by the field's type, and Persian and Arabic
  digits are accepted.
- An error from `Fail`, `FieldError` and `Invalid` is a core `Error` with a
  marker in `line`; the status of a `Fail` is in `column`, the field of a
  `FieldError` in `path`, and the placeholders in `context` as `k=v;k=v`
  (with `\` before `;`, `=` and `\` in a value). The keys `min`, `max`,
  `values` and `format` also become members of the field's entry. `Validate`
  writes the same shape.
- Message and label keys turn a half space into a space, as the JSON codec does in
  names, so `ساخت‌کاربر.email` finds the input `ساخت‌کاربر`.
- `std/i18n` gained `PluralCategory(lang, n)`, `Negotiate(header,
  available)` and `NativeDigits(s, lang)`; the router's `*name` captures
  the rest of the path, and swagger writes it as `{name}`.

#### Settings at work

`edge.salam`, `formats.salam`, `upload.salam` and `ops.salam` make every
field of `Settings` do something. New calls for the generated `main` and
for handlers:

```salam
req.Context(): ctx.Context
api.JoinPrefix(prefix: str, pattern: str): str
api.TrailingSlash(r &: router.Router)
api.MountDocs(r &: router.Router, path: str, spec: str)
api.MountOps(r &: router.Router, ready: func () bool)
api.MetricsText(): str
api.ConfigFromEnv<T>(prefix: str, out &: T, required: str) throw
```

- `Settings.ops` (`[api.ops]`) holds `health` (`/_health`), `ready`
  (`/_ready`) and `metrics` (empty, so off). The generated `main` should
  call `api.Configure` first, then register the routes with
  `api.JoinPrefix(prefix, pattern)`, then call `api.TrailingSlash(r)`,
  `api.MountOps(r, (): ret Ready() end)` (or `(): ret true end` when the
  project has no `Ready`) and `api.MountDocs(r, docs, spec)`. The generated
  main makes these calls and reads the `ops.*` keys, `trailing_slash` and
  `docs` of `salam.toml`.
- `access_log` writes one line per call with `log.InfoKV("api", ...)`:
  method, path, status, ms, id and lang. The line goes through `std/log`,
  so a server should call `log.StartAsync` to keep the write off the call.
- `timeout` sets a deadline at `Begin`. The handler cannot be interrupted;
  `req.Context()` is cancelled at the deadline (built on the first call,
  freed by `End`), and `Read`, `Send` and `SendNone` answer 504 `timeout`
  once it has passed. An error thrown after the deadline keeps its own
  status.
- `etag` gives a 200 answer to GET or HEAD a weak `W/"<len>-<fnv>"` tag of
  the encoded body (before compression). `If-None-Match` with a list, `*`
  or `W/` tags gets 304 with no body.
- `[api.compression]` compresses answers with `http.CompressBody`: the
  offer is `encodings` (empty means br, zstd, gzip), `min_size`
  is parsed as a size, and `skip` matches a path exactly or as a prefix
  when it ends with `*`. Types that do not compress well (MessagePack) are
  sent as they are. Error answers are compressed too. A request body with
  `Content-Encoding` is decoded by `http.DecodeBody` before it is read,
  and `body_limit` counts the decoded size (413 above it, 415 for an
  unknown encoding).
- Formats. Input: JSON always; `form` adds urlencoded and multipart,
  `msgpack` and `xml` add those. Anything else is 415. Output follows
  `Accept` with q values and specificity, ties go to JSON: JSON always,
  and MessagePack, XML, CSV and protobuf when listed in `formats`; 406 when nothing
  fits. The converters work on the marshalled JSON in one pass: XML has a
  `<response>` root with `<item>` for array members; CSV takes an array of
  flat objects or the items of a `Page`, quotes `,`, `"`, CR and LF, and
  guards a leading `=`, `+`, `-` or `@`; a value that is not flat is 406.
  XML input is read by the input's schema (repeated elements become an
  array, leaves are converted by the field's type), MessagePack input is
  turned into JSON. Errors are always JSON.
- `upload_limit` and `api.Upload`. A multipart body may be as large as
  `body_limit + upload_limit`. A file part for a field of type
  `api.Upload` larger than `upload_limit` is a `too_large` field error
  with `max`; other parts are read as text, like a urlencoded form. An
  `Upload` field can only be filled from a file part: the same shape sent
  as JSON is a `type` error, because `data` is an address. `data` and
  `Bytes()` are valid until `End`; `Text()` copies and `Save(path)`
  writes the file.
- `[api.output]`: `keys = "camel"` renames keys on the way out and in;
  `envelope = "data"` puts a `Page`'s `next` and `total` in `meta` with
  `data` set to its items; `omit_empty` drops empty values.
- `trailing_slash`: literal routes are matched by exact hash, so
  `TrailingSlash` (called after the routes) registers the slashed twin:
  the same handler for `ignore`, a 308 redirect that keeps the query for
  `redirect`. A dynamic route already accepts a trailing slash, under both
  settings.
- Metrics (when `ops.metrics` names a path) are kept per method, route
  pattern (`unmatched` for none) and status: `api_requests_total`,
  `api_errors_total` (5xx only) and `api_request_duration_seconds` with
  buckets from 5 ms to 10 s.
- `ConfigFromEnv` names the variable `prefix` + the JSON key in capitals,
  with a space, `.` or `-` turned into `_` (`SHOP_DATABASE_URL`). A list
  is split by commas unless it starts with `[`, objects and maps are read
  as JSON. It throws one `InvalidArgument` error that names every variable
  of the wrong type and every required one that is missing: `configuration
  is not valid: SHOP_PORT has the wrong type; SHOP_SECRET is required`.

Cost on a 10189 byte JSON answer (140 rows), microseconds per call, the
lowest of 8 runs of 300 rounds each. The host had a load average near 39,
so treat these as rough; the best single run had marshal at 109 and
MessagePack at 79.

| Step | µs |
| --- | --- |
| marshal to JSON | 172 |
| JSON to MessagePack (7827 bytes) | 178 |
| JSON to XML | 133 |
| JSON to CSV | 162 |
| MessagePack to JSON (input) | 130 |
| ETag hash | 12 |
| gzip | 327 |
| br, level 4 | 226 |
| zstd, level 3 | 534 |

The first versions went through `serde` and `value` and took about 1900 µs
for XML and 3300 µs for MessagePack, and the MessagePack reader leaked
strings; the converters above replaced them.

### Protocols, documents and a test client (as built)

Files: `rpc.salam` (the rpc start and the status table), `jsonrpc.salam`,
`grpc.salam` (the transcoder and the gRPC server), `rpcschema.salam` (the
schema text, `rpc.lock` and `.proto` writing; it imports only `str` and
`mem`, so the compiler can reuse it), `docs.salam` (OpenAPI) and
`testclient.salam`.

```salam
api.RpcMethod(name: str, fn: i64)
api.BeginRpc(ctx: i64, method: str): api.Request
api.GrpcCode(status: int): int
api.JsonRpcCode(status: int): int
api.JsonRpcAnswer(body: str, lang: str): str
api.MountJsonRpc(r &: router.Router, path: str)
api.ProtoToJson(schema: str, message: str, data: compress.ByteBuf): str throw
api.JsonToProto(schema: str, message: str, text: str): compress.ByteBuf throw
api.UseProto(schema: str): str
api.RunGrpc(port: int): int
api.StopGrpc(wait_ms: int): bool
api.LockMerge(lock: str, schema: str): api.LockResult
api.ProtoFile(schema: str, lock: str): str
api.NewDoc(title: str, version: str): swagger.Doc
api.DocInput<In>(d &: swagger.Doc, method: str, required: str, sample: In)
api.DocOutput<Out>(d &: swagger.Doc, status: int, sample: Out)
api.DocNoResult(d &: swagger.Doc, status: int)
api.DocErrors(d &: swagger.Doc, statuses: str)
api.DocRoute<In, Out>(d &: swagger.Doc, method: str, pattern: str, required: str,
    sample_in: In, sample_out: Out, status: int, errors: str, summary: str,
    is_deprecated: bool)
api.UseRouter(r: router.Router)
api.Call(method: str, path: str, body: str, lang: str): api.CallResult
api.CallRpc(method: str, params: str, lang: str): api.CallResult
api.CallWith(method: str, path: str, body: str, lang: str, headers: Vector<str>): api.CallResult
api.CallRpcWith(method: str, params: str, lang: str, headers: Vector<str>): api.CallResult
```

- An rpc wrapper is the HTTP wrapper with `api.BeginRpc(ctx, "Svc.Method")`
  in place of `api.Begin`, registered with `api.RpcMethod("Svc.Method",
  __api_w_n)`. The ctx it gets is a local request of `net/http`
  (`NewLocal`, `DispatchLocal`, new in `std/net/http/local.salam`): a POST
  with the params as a JSON body, the rpc metadata as headers, and
  `Accept-Language` set. So `Read`, `Send`, guards and `WriteProblem` work
  unchanged; `WriteProblem` hands the problem to the rpc layer, and the
  `{"data": ...}` envelope is taken off the result. `req.Protocol()` is
  `grpc` or `jsonrpc`.
- JSON-RPC: one call or a batch, notifications get no answer (204 over HTTP
  when nothing is left), -32700 for a body that is not JSON, -32600 for a
  call that is not valid (also `[]`), -32601 for an unknown method and
  -32602 for params that are not an object. `error.data` is the error
  object of section 7.
- gRPC: the server of `std/grpc`, one thread per connection (at most
  `max_conns`, 1024 by default); calls on one connection run in order. One
  path `/package.Service/Method` per `rpc` line of the schema. An unknown
  path answers UNIMPLEMENTED and logs `method=RPC protocol=grpc status=404`
  with no rpc name; a body that ends inside a message answers INTERNAL.
  `api.StopGrpc(wait_ms)` stops taking connections, lets running calls
  finish for up to `wait_ms`, then closes each connection with GOAWAY; it
  returns false when calls had to be cut off. `api.RunGrpc` may be called
  again after it. The status message
  is the translated message, and `grpc-status-details-bin` is a
  `google.rpc.Status` holding `BadRequest` (one violation per field),
  `ErrorInfo` (reason = code, domain = the package, metadata lang, status and
  request id) and `LocalizedMessage`. `std/grpc` gained `SetTrailer`,
  `SetTrailerBinary` and `CallCtx.trailers`.
- The schema text, written by the compiler:

  ```
  package shop.v1
  service Users
  rpc GetUser UserRef UserView
  route POST NewUser UserView /users
  route GET - UserViewList /users
  message UserRef
  field id = 1 int64
  field tags = 4 string repeated
  field age = 3 int32 optional
  field counts = 6 map<string,int32>
  field address = 5 Address optional
  ```

  A number of 0 means not given yet (`LockMerge` fills it). Types are the
  protobuf scalars, a message name, or `map<K,V>`. An embedded struct must
  be written flat; a JSON answer nests it under the name of the struct, and
  its fields are found there. Lines starting with `#` are skipped. A `route` line names
  the body and the answer of an HTTP route for the `protobuf` format, `-` for
  none, with the path given to `api.Begin` last.
- Presence: a field marked `optional` (it has a default) is left out when
  absent; any other field is written as its zero value (`""`, 0, false, `[]`,
  `{}`, an empty message) when the protobuf message does not carry it, as
  proto3 does not tell absent from zero. So over gRPC a missing required
  scalar is not reported as `required`.
- `LockMerge`: kept fields keep their number, a new field gets the next free
  number of its message (19000 to 19999 are skipped), a removed field is
  kept as `reserved`, and a field added again with a compatible type gets
  its old number back. Compatible groups: int32, int64, uint32, uint64 and
  bool; sint32 and sint64; fixed32 and sfixed32; fixed64 and sfixed64;
  string and bytes; a message and another message or bytes; maps by key and
  value; repeated and single only for length-delimited types. Other changes
  are listed in `problems` (E375 in the compiler).
- `.proto`: names that are not identifiers are written as section 9 says,
  and `UseProto` answers the paths made of them besides the real ones.
- OpenAPI: `DocRoute` adds the route and calls `DocInput`, `DocOutput` or
  `DocNoResult`, and `DocErrors` with 400, the validation status, 413 and
  415 for a body, the given statuses and 500. Path parameters get their
  type, GET and DELETE inputs become query parameters (an embedded struct
  flat), and a body's `required` follows the `required` text, not json's
  schema (which lists every field). json's schema does not carry
  `minLength`, `maxLength`, `pattern`, `format` or `enum`, so those rules
  are not in the document yet, and `camel` keys are not applied to it.
- `Call` and `CallRpc` run in the process without a socket and read the
  error in both formats; `CallResult.Field(name)` gives one field's problem.

## 13. Documents, clients, tests and migrations

- **OpenAPI.** Built at compile time with `std/net/http/swagger`: paths from
  `routes/`, parameters and bodies from the inputs, answers from the outputs,
  errors from the status table and the error shape. Each validated type is a
  named schema with `minLength`, `maxLength`, `minimum`, `maximum`, `pattern`,
  `format` and `enum` from its settings, so the document and the checks cannot
  drift apart. Served at `[api] docs`; `salam build --openapi=FILE` writes it.
  A doc comment above a handler becomes its summary.
- **Proto.** `salam build --proto=FILE` writes the `.proto` file of `rpc/` and
  of the routes when `protobuf` is in `formats` (section 9).
- **Clients.** `salam build --client=salam:DIR` writes a Salam package with one
  typed function per call (`shop.GetUser(UserRef { id = 1 })`), the inputs,
  the outputs and the error type, for a front project's `server func` or
  another Salam service. `--client=ts:DIR` writes the same for TypeScript.
- **Tests.** `tests/*_test.salam` call the API in process, with no port:

  ```salam
  func test_new_user_too_young():
      res := api.Call("POST", "/users", `{"name": "Sara", "age": 9}`, "fa")
      testing.AssertEqInt(res.status, 422)
      testing.AssertEqStr(res.Field("age").code, "range")
  end

  func test_get_user_rpc():
      res := api.CallRpc("Users.GetUser", `{"id": 1}`, "en")
      testing.AssertEqInt(res.status, 200)
  end
  ```

  The last argument is the language. A test is a func whose name starts
  with `test_` (Persian `آزمون`), as everywhere in `salam test`.
  `salam test` runs the tests with the project's `Start` and `Stop`, its
  settings, `locales/` and `config`, and with the access log off (section
  12). The starter has `tests/users_test.salam`.
- **Migrations.** `migrations/NNN_name.sql` is the up step and
  `NNN_name.down.sql` the down step. `salam migrate up` applies every
  pending step, each in its own transaction, `down` undoes the last applied
  one and `status` lists the applied and the pending steps; they run in the
  project folder or take it as an argument (`salam migrate status shop`).
  The steps are recorded by `std/db/migrate` in `schema_migrations`.
  `salam new migration add_invoices` writes the next numbered pair
  (`002_add_invoices.sql` and `002_add_invoices.down.sql`).
  - The database is `--database=URL`, else the variable that fills the
    `database_url` field of `Config` (`env_prefix` + `DATABASE_URL`, so
    `SHOP_DATABASE_URL`, or `DATABASE_URL` with no prefix), else the
    default of that field in `config.salam`. `sqlite:FILE` (also
    `sqlite://FILE` or a path ending in `.db`, `.sqlite` or `.sqlite3`;
    a relative path is taken from the project folder) and
    `postgres://user:pass@host/db` and `mysql://user:pass@host/db` (also
    `mariadb://`) are understood.
  - The compiler does not link a database driver: `salam migrate` writes a
    small program that imports `db` and `db.sqlite`, `db.postgres` or `db.mysql`, holds
    the SQL of each step, and calls `db.AddMigration`, `db.IsApplied`,
    `db.MigrateUp` and `db.Rollback`. It builds and runs that program once
    and prints its report in the language of the command line. The database
    address is passed to it in the environment (`SALAM_MIGRATE_TARGET`), never
    written into the program, and a password in it is shown as `***`. sqlite
    needs `libsqlite3` where it is built, as any program using `db.sqlite`.
  - A step numbered below the last applied one is applied like any other.
    A down undoes the step applied last (`db.LastApplied`), not the highest
    number. A down without its `.down.sql` file is refused.
  - MySQL and MariaDB commit each `CREATE`, `ALTER` and `DROP` at once. Before
    a step the program marks it in `schema_migrations_started` and removes the
    mark when the step ends. When a later statement fails after an earlier one
    was committed the mark stays, no step runs, and `salam migrate` (also
    `status`) says `migration N was started and did not finish; check the
    database by hand, then delete its row from schema_migrations_started`
    and exits with 1. A step with more than one such statement prints
    `salam migrate: warning: ...` when it runs. `db.StartedVersion`,
    `db.ClearStarted` and `db.MigrationWarning` are the same for a program of
    your own.
  - The starter's store keeps its data in memory, so it has no `Migrate`
    and the starter builds with no database or driver. A store on a
    database runs the same files in `Start` with `std/db/migrate`
    (`db.AddMigration` for each pair, then `db.MigrateUp`); the starter's
    `migrations/001_users.sql` creates the table of its `User` model.

### Clients (as built)

`salam build --client=salam:DIR` and `--client=ts:DIR` (also `salam check`,
and the flag may be given more than once) write a client after the project
is checked. They read the project the way `salam routes` does, so a client
can be written without building the server.

The Salam client is one file, `DIR/<package>.salam`, where `<package>` is
`name` of `[package]`. A program includes it (`include shop
"client/shop.salam"`); it needs only `net/http` and `encoding/json` from std.

```salam
include shop "client/shop.salam"

func main:
    shop.Connect("http://127.0.0.1:8080")
    shop.SetLang("fa")
    shop.SetToken(token)
    try:
        u := shop.PostUsers(shop.CreateUser { name = "Sara" as shop.Name, email = "sara@example.com" as shop.Email })
        page := shop.GetUsers(shop.SearchUsers { limit = 10 })
        found := shop.Find(shop.UserRef { id = u.id })
        shop.DeleteUsersById(shop.UserRef { id = u.id })
    catch e:
        p := shop.ProblemOf(e)
        println shop.StatusOf(e), e.code, e.message, p.fields.Len()
    end
end
```

- Settings are package state: `Connect(base)`, `SetLang(lang)` (sent as
  `Accept-Language`), `SetHeader(name, value)` and `SetToken(token)`
  (`Authorization: Bearer`). Persian: `اتصال`, `تنظیم زبان`,
  `تنظیم سرصفحه`, `تنظیم توکن`.
- One function per route: the method word, then the path in PascalCase,
  with `By<Param>` for a parameter (`GET /users/:id` is `GetUsersById`,
  `/` is `Index`). Persian uses the method word (`دریافت`, `ارسال`,
  `قراردادن`, `وصله`, `حذف`), the path words and `با <param>`
  (`دریافت users با id`). One function per rpc method, named as the source
  names it (`Find`, `یافتن`); when two services share a method name, the
  service is put in front (`UsersFind`). A name that meets a helper of the
  client gets a number.
- A call takes the input struct, or nothing when the route has no input,
  and returns the output, or nothing for a call without a result. Path
  fields go in the path (an optional segment is left out when its field is
  empty), GET and DELETE send the rest in the query (arrays as repeated keys),
  and POST, PUT and PATCH send it as JSON. An rpc call is a JSON-RPC 2.0
  request to `[rpc] jsonrpc_path`.
- The client declares only what its calls use: the inputs, the outputs, the
  types they mention and `Page<T>`. An embedded struct is written out flat in
  the input of a call, because the server reads it flat there. In an answer
  and in a nested struct it is an object under its own name
  (`{"Stamp": {"by": "..."}}`), as `encoding/json` writes it, and the client
  keeps `pub use Stamp`. An input that is also nested elsewhere is flat only
  when its call has path fields or is a GET or DELETE. Validated types stay distinct types
  with their base, without the settings: the server checks them. With
  `output.keys = "camel"` the fields get `@json` names, and with
  `output.envelope` the answer's `data` is unwrapped.
- An error is a thrown `Error` with `code` and `message` from the answer, the
  HTTP status in `column` (`StatusOf(e)`) and the whole error object as JSON
  in `context`. `ProblemOf(e)` reads it into a `Problem` (`status`, `code`,
  `message`, `lang`, `request_id`, `fields`). A server that cannot be reached
  gives status 0 and code `unavailable`. The error kind follows the status:
  0, 429 and 503 are `Unavailable`, 404 `NotFound`, 409 `AlreadyExists`, 401
  and 403 `PermissionDenied`, 504 `Timeout`, other 5xx `Internal` and other
  4xx `InvalidArgument`.
- In a Persian project the client is Persian: the keywords, the std names
  and the names of the source as they are written.
- Upload inputs (`api.Upload`) are not supported by the client yet; such a
  call is left out.

`--client=ts:DIR` writes `DIR/client.ts`: an interface per struct, a union
of strings per enum, a type per alias, `Page<T>`, an `ApiError` class
(`status`, `code`, `lang`, `requestId`, `fields`, `body`, `field(name)`) and
a `Client` class with one async method per call (the Salam name with a
lower first letter: `getUsersById`). `connect(base, { lang, token, headers,
fetch })` makes a client. It uses `fetch` and nothing else, and passes
`tsc --strict`.

## 14. Tools

- `salam init --type=api` writes the example of section 17, in English or
  Persian, with `migrations/001_users.sql` and `tests/users_test.salam`;
  `--rpc` adds `rpc/users.salam` and `[rpc]` (the package from the project
  name, `transports = ["jsonrpc", "grpc"]`) and an rpc test. Without `--rpc`
  there is no `rpc/`. `--type=http` is still read, with a note that says
  to write `api`.
- `salam new route users/[id]`, `salam new rpc Users`, `salam new input
  CreateUser`, `salam new output UserView`, `salam new type Email`,
  `salam new model User`, `salam new middleware auth`, `salam new service
  billing`, `salam new migration add_invoices`, `salam new locale ar`: write the
  file in the right folder with a starter body, in the project's language.
  `salam new rpc Users` writes `rpc/users.salam` with a `Ping` method that
  takes no input and returns nothing, so it is served over gRPC too.
- `salam migrate up|down|status [dir] [--database=URL]` (section 13).
- `salam routes`: every call with its input, output and middleware chain
  (section 5).
- `salam fix --structure` on an API project:
  - turns each `router.Get(r, "/x/:id", h)` into `routes/x/[id].salam`, with
    `h` moved in as a `Get` that calls `req.Raw()`. That move is always
    possible, so an old backend moves mechanically and gets typed one handler
    at a time;
  - turns each `os.Env("NAME")` read into a `Config` field, also when a
    `func main` stays. A read stays, with its reason, in `config.salam`
    itself, in an included file, outside a func, when the program changes the
    environment after `Config` is filled (`env.LoadDotEnv`, `env.Set` and the
    like), and when `config` or `Config` is already a name in the project;
  - fixes W360 and W367.
- The language server lists the routes and services of a project, goes from a
  URL to its file, and from a message code to its `locales/` entries.

## 15. Placement and size rules

Placement is checked in project mode (`type = "api"`, entry `main.salam`). As
in `APP_SHAPE.md`, the first release reports the W codes as warnings and the
next minor release makes them errors. Size limits can be raised in `[lint]`,
not turned off.

```toml
[lint]
max_handler = 30     # statements in one handler
max_routes = 5       # handlers in one route or rpc file
max_func = 60        # statements in one func of services/ or store/
```

A limit must be a whole number of 1 or more; `0`, a negative number or a
value that is not a number is an error that names the key. A lower limit is
allowed.

### How the checks decide (as built)

The checks live in `compiler/sal_layout/layout_apilint.salam`. They read each
file of the project before it joins the program, so a file is judged by its own
imports and declarations. The rule everywhere: when a check cannot be sure, it
stays quiet. `salam check` and `salam build` print the W codes and still exit
0; E370 and E371 fail them, and `salam routes` too.

Folders are named by the first part of the path: `routes/`, `rpc/`,
`middleware/`, `services/`, `store/`, the data folders `types/`, `inputs/`,
`outputs/` and `models/`, plus `main.salam`, `config.salam` and `lib/`. An
import is judged by its std path, so a Persian import (`واردسازی دیتابیس`)
counts as `db`.

`lib/` holds plain helpers, so only the rules that name the one place of a
thing apply to it: W361 (the database belongs in `store/`), W366 (shared state
belongs in `store/`) and W367 (the environment is read in `config.salam`).
Which protocol a helper knows, how long it is and what it returns are its own
business: W360, W362 to W365, W368 to W370 and W373 say nothing there, and
E371 does not look for the text of a code written there. All files of `lib/`
are read, included or not; a file that does not parse is left to the compiler,
which reports it where it is included.

| code | fires when |
| ---- | ---------- |
| W360 | a func of `main.salam` takes a `Request`; or a func named like a handler (`Get`, `Post`, `Put`, `Patch`, `Delete`, or the Persian names) that takes a `Request` sits in `services/`, `store/`, `config.salam` or a data folder |
| W361 | a file of `routes/`, `rpc/`, `middleware/`, `services/` or `lib/` imports `db` or a package under it (`db.postgres`, `db.redis`, `db.sqlite`, ...) or `queries` (`main.salam` and `config.salam` too for `queries`): store/ is the only code that touches the database |
| W362 | a file of `services/` imports a protocol package (`net.http` and the packages under it, `net.router`, `net.websocket`, `net.socketio`, `web`, `grpc`, `rpc`, `graphql`), or a func of it takes a `Request` or a `Response`. `net.api` is not a protocol here: services throw `api.Fail` and build `api.Page` |
| W363 | a file of a data folder imports a package that does I/O (the protocol packages, `db`, `os`, `io`, `fs`, `log`, any `net.*` but `net.api`), names `store.` or `services.`, or has a func that takes a `Request` |
| W364 | the W362 rule, for `store/` |
| W365 | in `routes/` or `rpc/`, a `ret`, or an argument of a call named `Send`, `Text`, `Json` or `Write` (and the like) in those folders and `middleware/`, is a `+` chain with at least one value that is not a literal and a literal holding `{"` or `":` |
| W366 | a top level `mut` outside `store/`, `main.salam` and `lib/` included; `const` and plain `:=` globals are fine |
| W367 | `os.Env`, the built-in `env` or `getenv`, or a call of the `env` package, anywhere but `config.salam`, `lib/` included |
| W368 | a handler has more than `max_handler` statements. Every statement of a block counts, those inside an `if`, a loop or a lambda too. A handler is a `pub` func of `routes/` named after a method whose first parameter is a `Request`, or a `pub` func of `rpc/` whose first parameter is a `Request` |
| W369 | a file of `routes/` or `rpc/` has more than `max_routes` handlers. A route file has at most five, so at the default it fires only for `rpc/` |
| W370 | a func of `services/` or `store/`, private ones too, has more than `max_func` statements, counted as for W368 |
| W371 | a `[messages]` or `[labels]` key of the `default` language's file is missing from another file of `locales/`; only languages that have a file are compared, so `languages = ["ar"]` with no `ar.toml` says nothing |
| W372 | a `[messages]` key is used by nothing (labels are not checked). A key is used when it, or the code after `error.`, is a built-in code; when its first part names a type, input, output or model (`Age.range`, `CreateUser.password.same_as_username`); when it or its code is written as a string literal in any `.salam` file of the project (`req.T("order_placed")`, `api.Fail(409, "email_taken")`); W372 says nothing at all when a project passes a code that is not a literal to `Fail`, `FieldError`, `Invalid` or `T` |
| W373 | a field of a struct of `outputs/` is named `password`, `token`, `secret`, `hash` or `key`, or ends in one (`password_hash`, `api_key`, `apiKey`, Persian `گذرواژه`, `رمز`, `توکن`, `درهم`, `کلید`, `راز`). `token` and `key` are allowed in an output whose name says it carries a credential (it holds `Session`, `Token`, `Login`, `Auth` or `Credential`, Persian `نشست`, `توکن`, `ورود`, `هویت`): a login answers with a token on purpose, as `SessionView` of the starter does |
| E370 | a `{name}` in a `[messages]` text is not one of `label`, `field`, `min`, `max`, `count`, `values`, is not a literal name given to `With` in the code, and is not written as a string literal in any `.salam` file. Text in braces with a space, a quote, a `:` or a `,` is not a placeholder. When a `With` name is not a literal, E370 says nothing |
| E371 | the literal code of `api.Fail` has no `error.<code>` key in the `[messages]` of the `default` language, or the literal code of `api.FieldError` or `api.Invalid` has no key that is the code or ends in `.<code>` there; built-in codes (the ones `std/net/api/messages.salam` has a text for, `format.*` and `validation_failed.*` included) never need one |

## 16. Diagnostics

E364 also covers two `rpc/` files with one service name, as `'rpc Users'`.

The codes below were free on main on 2026-12-17. Check again with
`git grep -ohE "[EW]3[6-7][0-9]" origin/main -- compiler` and the help text in
`compiler/cli/cli_api.salam` before taking them.

| code | kind    | message                                                                              |
| ---- | ------- | ------------------------------------------------------------------------------------ |
| E360 | error   | `'%s' has no handler; add pub func Get, Post, Put, Patch or Delete` / `'%s' has no method; add a pub func that takes req: Request` |
| E361 | error   | `a handler takes one parameter, req: Request`                                        |
| E362 | error   | `input '%s' has no field for the path segment '%s'` / `path field '%s' must be int or str` |
| E363 | error   | `'%s' cannot be a result; return a type of outputs/`                                 |
| E364 | error   | `'%s %s' is answered by both '%s' and '%s'`                                          |
| E365 | error   | `a middleware may define only Guard, Before, After and OnError; move '%s'`           |
| E366 | error   | `req.Auth() as %s needs a Guard in this chain that returns %s`                       |
| E367 | error   | `field '%s' of a %s input cannot travel in a query string`                           |
| E368 | error   | `optional segments make '%s' and '%s' match the same addresses`                      |
| E369 | error   | `'%s' does not apply to a %s type` / `pattern does not compile: %s`                  |
| E370 | error   | `message '%s' uses {%s}, which it cannot fill`                                       |
| E371 | error   | `error code '%s' has no message in %s`                                               |
| E372 | error   | `req.Input() reads a type of inputs/; '%s' is not one`                               |
| E373 | error   | `'%s' has no field '%s' of type %s to fill '%s.%s'`                                  |
| E374 | error   | `middleware '%s' does not exist` / `'%s' in [middleware] matches no route or service` |
| E375 | error   | `field '%s' changed type; protobuf clients would read it wrong` / `'%s' has no protobuf form` |
| E376 | error   | `[api] formats has no format named '%s'`                                             |
| W360 | warning | `'%s' belongs in routes/`                                                            |
| W361 | warning | `'%s' uses '%s'; data access belongs in store/`                                      |
| W362 | warning | `services/ uses '%s'; protocols belong in routes/ and rpc/`                          |
| W363 | warning | `'%s' uses '%s'; types, inputs, outputs and models hold data only`                   |
| W364 | warning | `store/ uses '%s'; protocols belong in routes/ and rpc/`                             |
| W365 | warning | `this JSON is built by hand; return an output`                                       |
| W366 | warning | `shared state '%s' belongs in store/ (handlers run on many threads)`                 |
| W367 | warning | `'%s' reads the environment; make it a field of Config`                              |
| W368 | warning | `this handler has %d statements, more than %d`                                       |
| W369 | warning | `'%s' has %d handlers, more than %d`                                                 |
| W370 | warning | `'%s' has %d statements, more than %d`                                               |
| W371 | warning | `'%s' has no %s text; the %s text is shown`                                          |
| W372 | warning | `message '%s' is never used`                                                         |
| W373 | warning | `output '%s' has a field '%s'; outputs are sent to clients`                          |

An `as` to a validated type without `try` reuses E155, with a hint that names
the type. Each message has a Persian text in `compiler/i18n.salam` and an
error fixture with its Persian twin. `salam explain` has a text with a wrong and
a right example for each code (`compiler/cli/cli_explain.salam`).

## 17. A complete example

What `salam init --type=api --rpc shop` writes:

```
shop/
  salam.toml
  main.salam
  config.salam
  types/user.salam
  inputs/users.salam
  outputs/users.salam
  models/user.salam
  models/session.salam
  routes/users/index.salam
  routes/users/[id].salam
  rpc/users.salam
  middleware/auth.salam
  services/users.salam
  store/users.salam
  locales/en.toml
  locales/fa.toml
  migrations/001_users.sql
  migrations/001_users.down.sql
  tests/users_test.salam
```

```toml
# salam.toml
[project]
name = "shop"
type = "api"

[api]
port = 8080
docs = "/_docs"

[rpc]
package = "shop.v1"
transports = ["grpc"]

[middleware]
"*" = ["rate_limit"]
"POST /users" = ["auth"]
"DELETE /users" = ["auth"]
"rpc:Users.CreateUser" = ["auth"]

[api.i18n]
default = "en"
languages = ["en", "fa"]
detect = ["user", "query:lang", "header"]
```

```salam
// types/user.salam
pub type UserId: int
    range = 1 to 2147483647
end

pub type Name: str
    length = 1 to 80
end

pub type Email: str
    format = "email"
    length = 3 to 254
end

pub type Age: int
    range = 18 to 120
end

pub type Password: str
    length = 12 to 128
end
```

```salam
// inputs/users.salam
pub struct UserRef:
    pub id: UserId
end

pub struct CreateUser:
    pub name: Name
    pub email: Email
    pub age: Age = 18
    pub password: Password
end

pub struct SearchUsers:
    pub use api.Paging
    pub name: str = ""
end
```

```salam
// outputs/users.salam
pub struct UserView:
    pub id: UserId
    pub name: Name
    pub email: Email
end
```

```salam
// models/user.salam
pub struct User:
    pub id: UserId
    pub name: Name
    pub email: Email
    pub password_hash: str
    pub created: i64 = 0
end
```

```salam
// models/session.salam
pub struct Session:
    pub user: UserId
    pub lang: str = ""
end
```

```salam
// routes/users/index.salam
pub func Get(req: Request): api.Page<UserView> throw:
    args := try req.Input() as SearchUsers
    ret try store.ListUsers(args) as api.Page<UserView>
end

pub func Post(req: Request): UserView throw:
    args := try req.Input() as CreateUser
    req.SetStatus(201)
    ret try services.CreateUser(args) as UserView
end
```

```salam
// routes/users/[id].salam
pub func Get(req: Request): UserView throw:
    args := try req.Input() as UserRef
    ret try services.GetUser(args.id) as UserView
end

pub func Delete(req: Request) throw:
    args := try req.Input() as UserRef
    me := req.Auth() as Session
    try services.RemoveUser(me, args.id)
end
```

```salam
// rpc/users.salam
pub func GetUser(req: Request): UserView throw:
    args := try req.Input() as UserRef
    ret try services.GetUser(args.id) as UserView
end

pub func CreateUser(req: Request): UserView throw:
    args := try req.Input() as CreateUser
    ret try services.CreateUser(args) as UserView
end
```

```salam
// middleware/auth.salam
pub func Guard(req: Request): Session throw:
    s := try services.SessionFromToken(req.Header("Authorization"))
    req.SetLang(s.lang)
    ret s
end
```

```salam
// services/users.salam
pub func CreateUser(args: CreateUser): User throw:
    if store.EmailTaken(args.email):
        throw api.FieldError("email", "taken")
    end
    ret try store.InsertUser(args)
end
```

A call and its two answers:

```
POST /users   Accept-Language: fa
{"name": "", "email": "sara@", "age": 9, "password": "salam-salam-1"}

422
{"error": {"status": 422, "code": "validation_failed", "lang": "fa",
  "message": "۳ فیلد معتبر نیست",
  "fields": [
    {"field": "name", "code": "length", "message": "نام باید بین ۱ تا ۸۰ نویسه باشد", "min": 1, "max": 80},
    {"field": "email", "code": "format", "message": "ایمیل معتبر نیست"},
    {"field": "age", "code": "range", "message": "برای ثبت‌نام باید دست‌کم ۱۸ سال داشته باشید", "min": 18, "max": 120}]}}

POST /users   Accept-Language: en
(same body)

422
{"error": {"status": 422, "code": "validation_failed", "lang": "en",
  "message": "3 fields are not valid",
  "fields": [
    {"field": "name", "code": "length", "message": "Name must be 1 to 80 characters", "min": 1, "max": 80},
    {"field": "email", "code": "format", "message": "Email is not a valid email address"},
    {"field": "age", "code": "range", "message": "You must be at least 18 to sign up", "min": 18, "max": 120}]}}
```

The same call over gRPC, `/shop.v1.Users/CreateUser` with `accept-language:
fa`, ends with `INVALID_ARGUMENT`, the message `۳ فیلد معتبر نیست`, and the
three violations in its `BadRequest` details.

## 18. Order of work

| batch | content |
| ----- | ------- |
| 1 | `type = "api"`, project mode, the `routes/` walk with `([opt])` anywhere, `[...rest]` capture in the router, `trailing_slash`, `Request` with `Header`, `Cookie`, `Raw`, generated `main` and registration, HEAD, OPTIONS and 405, `middleware/` with `Guard`, `Before`, `After` and the `[middleware]` table, `salam routes`, `salam init --type=api`, `salam new route`; E360, E361, E364, E365, E366, E368, E374 |
| 2 | inputs and outputs: `inputs/`, `outputs/`, `models/`, `req.Input()` from path, query and JSON body, output encoding, `as` from model to output, `api.Page`, `api.Paging`, `[api.output]`, the status table, the error answer, `api.Fail`, `OnError`, `[api.errors]`, `net/api`; E362, E363, E367, E372, E373, W373; the RSS check |
| 3 | validated types (compiler: settings in a type body, `check`, `as` that checks and needs `try`), `types/`, struct `rule`s at decode time, every failure collected, `api.FieldError`, `api.Invalid`; E369 |
| 4 | languages: `[api.i18n]`, `detect`, `locales/`, built-in English, Persian and Arabic texts, plural rules in `std/i18n`, native digits, `req.T`, `salam new locale`; E370, E371, W371, W372 |
| 5 | layers: `services/`, `store/`, `config.salam`, `main.salam` hooks, timeouts and `req.Context()`, `[api]` safety settings, `rate_limit`, built-in operations; W360 to W367 |
| 6 | formats (`msgpack`, `xml`, `protobuf`, `form`, `csv`), `api.Upload`, `api.File` with `api.FileResponse`, `etag`, `[api.compression]` with Zstandard and gzip, a Brotli encoder and decoder in `std/compress`, build-time compressed `public/` |
| 7 | `rpc/`: gRPC and JSON-RPC, `rpc.lock`, `--proto`, the error mapping, `api.CallRpc`; E375 |
| 8 | OpenAPI at build time and `/_docs`, `--client=salam` and `--client=ts`, the in process test client, `migrations/` and `salam migrate` |
| 9 | size rules W368 to W370, `salam fix --structure` for API projects, the language server |
| 10 | the old web framework test programs move to `tests/en/api/<name>/`; a part of `ai/backend` moves once a release ships batches 1 to 5; the warnings become errors in the next minor release |

### Not done yet

Batches 1 to 9 are merged, except for these points:

- batch 10: `ai/backend` and the change from warnings to errors wait for a
  release.

New syntax (the settings in a type body, `as` that checks, `as` between
structs) can be used by projects as soon as it is merged. Std, the site and
`ai/backend` build with the previous release, so they adopt it one release
later.

## Later

- WebSocket channels: a `channels/` folder, one channel per file, with
  `OnJoin`, `OnMessage` and `OnLeave` handlers that read typed inputs and send
  outputs, under the same middleware, errors and languages (`std/net/websocket`).
- Streams: a result of `api.Stream<T>` sent as server sent events over HTTP,
  server streaming over gRPC and messages over a channel.
- GraphQL: the outputs as GraphQL types and a `graphql/` folder of queries and
  mutations, served by `std/graphql`.
- Background jobs and scheduled tasks (`jobs/`, with `std/cron`), with inputs
  as their payloads.
- Idempotency keys for `Post` (`Idempotency-Key`), a stored answer replayed
  for a repeated key.
- A `count` setting for lists, which needs distinct types built on `Vector`.
- Persian spellings of the `Request` methods are chosen with batch 1, under
  the naming standard.

### Known gaps found while writing the lessons (2026-12-18)

- A wrong value in `salam.toml` (an unknown `[api]` key, `trailing_slash =
  "sideways"`, `body_limit = "lots"`) is accepted silently; only `formats` is
  checked (E376).
- `api.Paging` does not enforce limit 1..100: 0 and 500 are accepted.
- A Persian field name with a ZWNJ becomes a JSON key with a plain space, and
  that key is then reported as `unknown`.
- A key sent with a value equal to its default is not checked.
- A duplicate key or broken TOML in a `locales/` file makes every code report
  E371.
- OpenAPI inlines the limits of a validated type into each struct's schema
  instead of naming the type.
- `<Type>.<code>` message keys are never looked up.
- `salam build` writes `.br`, `.gz` and `.zst` copies into the source
  `public/` folder.
