---
title: API projects: the shape of a backend and how to start one
part: API projects
summary: Create a backend with salam init --type=api, learn what each folder holds, run the starter, read salam routes, and set the port, prefix, limits, CORS, health checks and environment with salam.toml, config.salam and main.salam
seo_title: API projects in Salam: salam init --type=api, folders, salam.toml, config.salam and main.salam | Lesson
description: Backend and REST API projects in the Salam programming language: type = "api", the project folders (routes, inputs, outputs, middleware, services, store, locales), the starter, salam run, salam routes, the [api] settings of salam.toml, Config from the environment, Start, Ready and Stop, and the tools salam new, salam test and salam migrate.
keywords: API project, salam init --type=api, Salam backend, REST API, salam.toml, config.salam, Salam tutorial
lead: A Salam backend is written one way. The compiler knows where each kind of code lives: what a client sends, what it gets back, the routes, the rules of the business, the data and the settings. It also knows how a call is read and checked and how a result or a throw becomes an answer, so a handler holds only its own logic. This lesson creates a project, explains every folder, runs the starter, and shows how a server is configured and started. The next lessons go deep on routes, data, errors, middleware, layers, protocols and tools.
---

## What an API project is {#what}

An API project is a project whose `salam.toml` says `type = "api"`. It builds into one native program that listens on a port. You do not register routes by hand, build JSON by hand or write error texts in handlers: the file path is the URL, the function name is the HTTP method, a struct is the input or the output, and the compiler writes the glue.

```
pub func Get(req: Request): UserView throw:
    args := try req.Input() as UserRef
    ret try services.Find(args.id)
end
```

This is a real handler of the starter (`routes/users/[id].salam`). It does not know its protocol. The same handler, with the same input and output types, can be served over HTTP with JSON (or MessagePack, XML, CSV, protobuf), over gRPC and over JSON-RPC: the protocol is a setting and a folder, not a rewrite. The starter answers `GET /users/1`, refuses a bad body with 422 and one message per field, answers in English or Persian by `Accept-Language`, refuses a missing token with 401, never sends a password hash, serves its documentation at `/_docs` and passes `salam test`.

The API lessons build on each other:

| Lesson                                        | What it covers                                                                |
| --------------------------------------------- | ----------------------------------------------------------------------------- |
| [API projects: start](/learn/api-start/)      | This lesson: the project, folders, `salam.toml`, `config.salam`, `main.salam` |
| [Routes and handlers](/learn/api-routes/)     | Files as URLs, methods, parameters, optional segments, `public/`              |
| [Inputs, outputs and types](/learn/api-data/) | Validated types, inputs, outputs, models, formats                             |
| [Errors and languages](/learn/api-errors/)    | `throw`, status codes, messages, `locales/`                                   |
| [Middleware](/learn/api-middleware/)          | `Guard`, `Before`, `After`, `OnError`, `[middleware]`                         |
| [Layers](/learn/api-layers/)                  | `services/`, `store/`, placement and size warnings                            |
| [gRPC and JSON-RPC](/learn/api-protocols/)    | `rpc/`, `[rpc]`, protobuf                                                     |
| [Tools](/learn/api-tools/)                    | Documents, clients, tests, migrations, `salam fix --structure`                |

## Creating a project {#init}

```
salam init --type=api shop
cd shop
salam run
```

`salam init` writes into the folder you name (it is created when it is missing), or into a new subfolder named after the project when that folder already has files. This is what it prints:

```
Created project 'shop':
  shop/main.salam
  shop/config.salam
  shop/types/user.salam
  shop/inputs/users.salam
  shop/outputs/users.salam
  shop/models/user.salam
  shop/models/session.salam
  shop/routes/users/index.salam
  shop/routes/users/[id].salam
  shop/routes/sessions/index.salam
  shop/middleware/auth.salam
  shop/services/users.salam
  shop/store/users.salam
  shop/locales/en.toml
  shop/locales/fa.toml
  shop/migrations/001_users.sql
  shop/migrations/001_users.down.sql
  shop/tests/users_test.salam
  shop/Dockerfile
  shop/compose.yaml
  shop/.dockerignore
  shop/fly.toml
  shop/deploy/api.service
  shop/salam.toml
  shop/.gitignore
  shop/README.md

Next steps:
  cd shop
  salam run
```

| Option                              | Meaning                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| ----------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `--type=api`                        | A backend. `--type=http` is still read, with the note `note: --type=http is now written --type=api`. The other types are `cli` (the default) and `dsl` (an app written in the page language).                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `--name=NAME`, `--description=TEXT` | The project name (default: the folder name) and a one line description for `salam.toml`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `--platforms=A,B` or `all`          | The systems to build for. For `cli` and `api` they are `linux`, `macos` and `windows`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| `--rpc`                             | Also writes `rpc/users.salam` and an `[rpc]` section, so the calls are served over gRPC and JSON-RPC too. Without it there is no `rpc/` folder.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| `--db=sqlite`                       | Keeps the users in a SQLite database through `db.orm` instead of in memory: `store/users.salam` uses `orm.Pool`, `orm.Migrate` (which applies `migrations/`), `orm.Page`, `orm.Insert`, `orm.Get` and `orm.Delete`, reads users by email with `queries/users.sql` through `import queries`, `Config` gains `database_url` (the `DATABASE_URL` variable; empty means a database in memory), and the Dockerfile, `fly.toml` and systemd unit set it to a file under `/data` or `/var/lib/salam-api`. It needs `libsqlite3`. The default stays in memory. With `--type=cli` it writes a small notes program that saves to `notes.db` the same way. |
| `--lang=fa`                         | Writes the starter in Persian: Persian keywords, names and texts, and `default = "fa"` in `[api.i18n]`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `-y`, `--yes`                       | Takes the default for every question that is left. In a terminal, `salam init` asks the questions an option did not answer.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |

With `--rpc` the tree gains `rpc/users.salam` and `salam.toml` gains this section:

```
[rpc]
package = "rpcshop.v1"
transports = ["jsonrpc", "grpc"]
```

## The folders {#layout}

Each kind of code has a folder. A project needs `salam.toml`, a `main.salam` (it may be an empty file) and at least one call in `routes/` or `rpc/`; every other folder is left out until it is needed.

| Path           | Holds                                                                                             |
| -------------- | ------------------------------------------------------------------------------------------------- |
| `salam.toml`   | `type = "api"` and the settings: `[api]`, `[db]`, `[rpc]`, `[middleware]`, `[api.i18n]`, `[lint]` |
| `main.salam`   | `Start`, `Ready` and `Stop` only, never a handler                                                 |
| `config.salam` | `pub struct Config`: typed settings read from the environment                                     |
| `types/`       | Validated value types such as `Email` and `UserId`                                                |
| `inputs/`      | What a client sends: one struct per call                                                          |
| `outputs/`     | What a client gets back                                                                           |
| `models/`      | What the program keeps (rows, sessions); never sent as they are                                   |
| `routes/`      | HTTP: one file per path, the function name is the method                                          |
| `rpc/`         | gRPC and JSON-RPC: one service per file (optional)                                                |
| `middleware/`  | One middleware per file, wired in `[middleware]`                                                  |
| `services/`    | The rules of the business, package `services`                                                     |
| `store/`       | The only code that touches the database, files or a cache, package `store`                        |
| `locales/`     | `en.toml`, `fa.toml`, `ar.toml`: messages and field labels                                        |
| `migrations/`  | `001_users.sql` and `001_users.down.sql`                                                          |
| `lib/`         | Plain helpers, included where they are used                                                       |
| `tests/`       | Tests that call the API in the same process                                                       |
| `public/`      | Files served as they are (optional); see [the routes lesson](/learn/api-routes/#public)           |

- The declarations of `types/`, `inputs/`, `outputs/` and `models/` join the entry program. Code writes `CreateUser` and `Email`, not `inputs.CreateUser`. A name used twice across these folders is an error (`E001: redefinition of 'Plain'`).
- `services/` is one package `services` and `store/` is one package `store`, spread over their files. A file in these folders has no `package` line; the folder decides it. Calls read `services.Find(id)` and `store.Open()`. A func without `pub` is private to its folder.
- Folder names stay ASCII in Persian projects too.
- With `[db]` and a `dialect` in `salam.toml` (the starter uses `sqlite`), a struct with `table = "users"`, `key(...)` and `unique(...)`, like `User` in `models/user.salam`, is a stored struct, and the build compares it with `migrations/*.sql` (E465 to E470). No database is needed for the check.
- `net/api` is imported into every file of these folders without an `import` line. The three types a handler names, `Request`, `Response` and `Problem`, are written without the package name; everything else keeps it (`api.Fail`, `api.Page`).
- Which folder may use which is checked as warnings (W360 to W373); the [layers lesson](/learn/api-layers/) lists them.

## The language of the source {#language}

Each source file is read in its own language. A first line `// lang: en` or `// زبان: فارسی` decides; without one the file's keywords decide; a file that shows nothing takes the language of the project, which is the language of `main.salam`. A Persian project built with `salam init --lang=fa` has the header line in every file, and it also builds with the lines removed, because the other files are Persian. A file may use another language than `main.salam`; it then writes the names of its own language. The language of an answer is a different matter: it is chosen per call, see [the errors lesson](/learn/api-errors/).

The names the compiler knows have a Persian spelling, the ones of `std/net/api` and the router:

| English            | Persian          | English               | Persian               |
| ------------------ | ---------------- | --------------------- | --------------------- |
| `Get`              | `دریافت`         | `Request`             | `درخواست`             |
| `Post`             | `ارسال`          | `Response`            | `پاسخ`                |
| `Put`              | `قراردادن`       | `Problem`             | `مشکل`                |
| `Patch`            | `وصله`           | `Config`              | `پیکربندی`            |
| `Delete`           | `حذف`            | `config` (the global) | `تنظیمات`             |
| `Start`            | `آغاز`           | `Ready`               | `آمادگی`              |
| `Stop`             | `توقف`           | `net/api`             | `رابط‌برنامه`         |
| `req.Input()`      | `ری.داده()`      | `req.Auth()`          | `ری.هویت()`           |
| `req.Header(name)` | `ری.سرصفحه(نام)` | `req.SetStatus(201)`  | `ری.تنظیم وضعیت(201)` |

Two traps in Persian projects. The JSON keys are the field names you wrote, so a field called `نام` is sent and read as `"نام"`; a client that sends `"name"` gets a 422 with `"code":"unknown"` for it. And a field that fills a path segment must be named like the file segment, which is ASCII (`id` for `[id].salam`), as in the starter's `ارجاع‌کاربر`.

## A tour of the starter {#starter}

The entry file holds the three hooks. `main.salam`:

```
pub func Start():
    store.Open()
end

pub func Ready(): bool:
    ret store.IsOpen()
end

pub func Stop():
    store.Close()
end
```

A route file answers the methods it defines. `routes/users/index.salam` answers `/users`:

```
pub func Get(req: Request): api.Page<UserView> throw:
    args := try req.Input() as SearchUsers
    ret services.Search(args)
end

pub func Post(req: Request): UserView throw:
    args := try req.Input() as CreateUser
    req.SetStatus(201)
    ret try services.Create(args)
end
```

Every handler has one shape: one parameter `req: Request`, a result or none, and `throw` when it can fail. `try req.Input() as CreateUser` reads the body, checks it and gives a typed value, or fails the call with a 4xx answer. The input and the output are plain structs. `inputs/users.salam`, in part:

```
pub struct CreateUser:
    pub name: Name
    pub email: Email
    pub age: int = 18
    pub password: Password
end

pub struct SearchUsers:
    pub use api.Paging
    pub name: str = ""
end
```

`Name`, `Email` and `Password` are validated types from `types/user.salam`. A field with a default is optional; a field without one is required:

```
pub type Email: str
    format = "email"
    length = 3 to 254
end
```

`outputs/users.salam` holds what is sent. The user that the program keeps (`models/user.salam`) has a password hash, and the output does not:

```
pub struct UserView:
    pub id: UserId
    pub name: str
    pub email: str
end
```

The next lessons explain each part; for now run it.

## Running it {#run}

`salam run` builds the project and starts the server. A server built with `salam build` is one executable that you copy to a machine and start; it needs nothing else.

```
salam build . --output=shop
PORT=8080 HOST=127.0.0.1 ./shop
```

The server prints one line and waits:

```
listening on http://127.0.0.1:8080
```

Create a user. `-i` shows the headers; the answer has status 201, the request id, the language, the security headers, and no password:

```
curl -i -X POST localhost:8080/users -H 'Content-Type: application/json' -d '{"name":"Ada","email":"ada@example.com","password":"correct horse battery"}'
```

```
HTTP/1.1 201 Created
Content-Length: 47
Connection: keep-alive
Server: Salam/0.7.6
X-Powered-By: Salam/0.7.6
Content-Type: application/json
X-Request-Id: 8adce04e-1
Content-Language: en
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
Referrer-Policy: no-referrer
Vary: Accept-Encoding

{"id":1,"name":"Ada","email":"ada@example.com"}
```

Read it back, ask for a user that does not exist, try a method the route does not have, and delete without a token:

```
curl -s localhost:8080/users/1
{"id":1,"name":"Ada","email":"ada@example.com"}

curl -s localhost:8080/users/
{"items":[{"id":1,"name":"Ada","email":"ada@example.com"}],"next":"","total":1}

curl -s -i -X PUT localhost:8080/users/1
HTTP/1.1 405 Method Not Allowed
Allow: GET, HEAD, DELETE, OPTIONS
{"error":{"status":405,"code":"method_not_allowed","lang":"en","message":"This method is not allowed here","request_id":"8adce04e-6"}}

curl -s -X DELETE localhost:8080/users/1
{"error":{"status":401,"code":"unauthorized","lang":"en","message":"Sign in to continue","request_id":"8adce04e-5"}}
```

Every error has the same shape: `status`, a stable `code`, the `lang` of the message, the `message` and the `request_id` that also appears in the access log. The [errors lesson](/learn/api-errors/) covers them. `salam test` runs the tests of `tests/` in the same process, with no port:

```
ok   tests/users_test.salam: 5 tests passed (50.3ms)
PASS: 5 tests in 1 files
```

## Listing the calls: salam routes {#routes-cmd}

`salam routes` prints every call of the project: the method, the path, the input type, the output type and the middleware chain that runs for it. It is the quickest way to see what a project answers.

```
salam routes
```

```
POST   /sessions     Login       -> SessionView          rate_limit
GET    /users        SearchUsers -> api.Page<UserView>   rate_limit
POST   /users        CreateUser  -> UserView             rate_limit
GET    /users/:id    UserRef     -> UserView             rate_limit
DELETE /users/:id    UserRef     -> -                    rate_limit, auth
```

A dash is "none": a call with no input shows `-` in the third column, a call with no result shows `-` after the arrow, a call with no middleware shows `-` at the end. A project with `rpc/` lists its methods after the routes, as `rpc    Users.Find      UserRef     -> UserView             rate_limit`. `salam routes --source` prints the code the compiler generated for the project instead (the file `.salam-api.salam`); setting `SALAM_API_DUMP=1` prints it during a build.

## salam.toml {#toml}

The starter's `salam.toml`:

```
[package]
name = "shop"
version = "0.1.0"
salam = ">=0.7.7"

[project]
type = "api"
platforms = ["linux", "macos", "windows"]

[db]
dialect = "sqlite"

[api]
port = 8080

[middleware]
"*" = ["rate_limit"]
"DELETE /users" = ["auth"]

[api.i18n]
default = "en"
languages = ["en", "fa"]
detect = ["query:lang", "header"]

[dependencies]
```

`[package]` names and versions the program (the name and version also go into the generated documentation). `[project]` sets the type and the platforms. `[middleware]` wires middleware to calls ([next but one lesson](/learn/api-middleware/)); `[api.i18n]` sets the languages of answers ([errors](/learn/api-errors/)); `[rpc]` turns on gRPC and JSON-RPC ([protocols](/learn/api-protocols/)). Everything under `[api]` is the server's own settings. The defaults are the safe ones: CORS closed, security headers on, a 1 MB body limit, a 30 second timeout, compression on.

| Key of `[api]`   | Default    | What it does                                                                                                           |
| ---------------- | ---------- | ---------------------------------------------------------------------------------------------------------------------- |
| `port`           | `8080`     | The port. The environment variable `PORT` wins over it.                                                                |
| `prefix`         | `""`       | Puts every route under a path such as `"/api"`. `"api/"` is read as `/api`.                                            |
| `docs`           | `"/_docs"` | Where the documentation page is served; `""` turns it off.                                                             |
| `formats`        | `[]`       | Formats besides JSON: `msgpack`, `xml`, `form`, `csv`, `protobuf`. Another name is E376. See [data](/learn/api-data/). |
| `cors`           | `[]`       | Origins that may call from a browser; closed when empty.                                                               |
| `secure_headers` | `true`     | `X-Content-Type-Options`, `X-Frame-Options` and `Referrer-Policy` on every answer.                                     |
| `access_log`     | `true`     | One log line per call.                                                                                                 |
| `body_limit`     | `"1mb"`    | The largest request body; a bigger one gets 413 `body_too_large`. It counts the decoded size.                          |
| `upload_limit`   | `"10mb"`   | The largest uploaded file part; see [data](/learn/api-data/).                                                          |
| `timeout`        | `"30s"`    | A call that runs longer gets 504 `timeout`; `req.Context()` ends at the same moment.                                   |
| `etag`           | `true`     | A weak `ETag` on every GET answer; `If-None-Match` gets 304.                                                           |
| `request_id`     | `true`     | An `X-Request-Id` header (a valid one from the client is kept) and the id in the logs and error answers.               |
| `trailing_slash` | `"ignore"` | `/users/` is answered like `/users`; `"redirect"` answers it with 308 to `/users`.                                     |
| `env_prefix`     | `""`       | A prefix for the environment variables of `Config`.                                                                    |

There are four sub tables: `[api.rate_limit]` (`requests = 60`, `per = "1m"`, `by = "client"` or `"user"`), `[api.compression]` (`enabled = true`, `encodings` from `br`, `zstd`, `gzip`, `min_size = "1kb"`, `skip = []`), `[api.ops]` (below) and `[api.errors]` and `[api.output]`, which later lessons describe. Here is a file that uses several of them:

```
[api]
port = 9090
prefix = "/api"
cors = ["https://shop.example.com"]
body_limit = "1kb"
trailing_slash = "redirect"
env_prefix = "SHOP_"

[api.rate_limit]
requests = 5
per = "1m"
by = "client"

[api.ops]
metrics = "/_metrics"

[middleware]
"*" = ["rate_limit"]
```

What the server does with it, as cURL saw it (the log lines are from the server's output):

```
curl -i localhost:9090/users
HTTP/1.1 404 Not Found

curl -i localhost:9090/api/users/
HTTP/1.1 308 Permanent Redirect
Location: /api/users

curl -i localhost:9090/api/users -H 'Origin: https://shop.example.com'
HTTP/1.1 200 OK
Access-Control-Allow-Origin: https://shop.example.com
Vary: Origin, Accept-Encoding

curl -i -X OPTIONS localhost:9090/api/users -H 'Origin: https://shop.example.com' -H 'Access-Control-Request-Method: POST'
HTTP/1.1 204 No Content
Allow: GET, HEAD, POST, OPTIONS
Access-Control-Allow-Methods: GET, HEAD, POST, OPTIONS
Access-Control-Allow-Headers: Content-Type, Authorization, Accept-Language
Access-Control-Max-Age: 600
```

An origin that is not listed gets the answer without `Access-Control-Allow-Origin`, so the browser refuses it. After five calls in a minute from one client the sixth one gets:

```
HTTP/1.1 429 Too Many Requests
Retry-After: 38
{"error":{"status":429,"code":"too_many_requests","lang":"en","message":"Too many requests; try again later","request_id":"8addcd9b-b"}}
```

Rate limiting is a built-in middleware named `rate_limit`: it only applies to the calls that `[middleware]` gives it to, and `"*"` is every call. The access log has one line per call (the id is the one in the `X-Request-Id` header):

```
2026-12-18 20:35:22 [INFO] api method=GET path=/api/users status=200 ms=0 id=8addcd9b-2 lang=en
```

Compression needs no setting: a client that sends `Accept-Encoding: gzip` gets a 3600 byte JSON text as 48 bytes with `Content-Encoding: gzip` and `Vary: Accept-Encoding`, and an answer under `min_size` is sent as it is. A call that takes longer than `timeout` ends like this:

```
HTTP/1.1 504 Gateway Timeout
{"error":{"status":504,"code":"timeout","lang":"en","message":"The request took too long","request_id":"8ae7465e-1"}}
```

## Port and host {#port}

The server reads `PORT` and `HOST` from the environment. `HOST` is `127.0.0.1` when it is not set; use `0.0.0.0` inside a container. The port is `PORT`, else `[api] port`, else 8080; `PORT=0` picks a free port, and the line the server prints says which:

```
PORT=0 HOST=127.0.0.1 ./shop
listening on http://127.0.0.1:42815
```

The server is meant to sit behind a reverse proxy such as Caddy or nginx, which handles HTTPS.

## Documentation, health and metrics {#ops}

Four addresses are not routes of yours. They sit at the root of the server, outside `[api] prefix`, and are on or off by settings:

| Address     | Setting             | Answer                                                                                                                                                                              |
| ----------- | ------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `/_docs`    | `[api] docs`        | An HTML page that documents every call, generated from the inputs, the outputs and the errors; `docs = ""` removes it (then `/_docs` is a 404)                                      |
| `/_health`  | `[api.ops] health`  | 200 with `{"status":"ok"}`: the process is alive                                                                                                                                    |
| `/_ready`   | `[api.ops] ready`   | The result of your `Ready()`: 200 with `{"status":"ready"}`, or 503 with `{"status":"unavailable"}` when it returns `false`. Without a `Ready` it is always ready.                  |
| `/_metrics` | `[api.ops] metrics` | Off until you name a path. Then a Prometheus text with `api_requests_total`, `api_errors_total` (5xx only) and `api_request_duration_seconds`, per method, route pattern and status |

All of them answer with `Cache-Control: no-store` except the documentation page. The paths can be renamed in `[api.ops]` (`health`, `ready`, `metrics`). The metrics show a call to an unknown address under the route name `unmatched`:

```
api_requests_total{method="GET",route="unmatched",status="404"} 1
api_requests_total{method="GET",route="/api/users",status="200"} 5
api_requests_total{method="GET",route="/api/users",status="429"} 4
```

## config.salam: settings from the environment {#config}

Values that change between machines (a database address, a secret) are not written in the code. `config.salam` declares them as a struct and the program reads them from the environment at start:

```
pub struct Config:
    pub max_page: int = 100
    pub token_key: str
    pub greeting: str = "hello"
end
```

- Each field is read from the variable named after it in capitals, after `env_prefix`: with `env_prefix = "SHOP_"` the fields above come from `SHOP_MAX_PAGE`, `SHOP_TOKEN_KEY` and `SHOP_GREETING`. A space, a dot or a dash in the name becomes `_`. In a Persian project the variable carries the Persian field name, such as `SHOP_کلید_توکن`.
- A field with a default keeps it when the variable is not set. A field without a default is required.
- A list is split at commas (unless the text starts with `[`, which is read as JSON). A field may have a validated type, and it is checked like any input.
- The value is the read only global `config`, visible in `main.salam` and in every folder that joins the program. A file of `lib/` does not see it: give it the value as a parameter.
- `pub struct Config` may carry a `rule` such as `rule allornone(database_url, jwt_secret)`, as any struct can.

The checks run once, before the server listens. A failure prints a message that names every variable and exits with status 1:

```
./shop
salam: configuration is not valid: SHOP_TOKEN_KEY is required

SHOP_TOKEN_KEY=k SHOP_MAX_PAGE=abc ./shop
salam: configuration is not valid: SHOP_MAX_PAGE has the wrong type
```

Use it in `main.salam`:

```
pub func Start():
    println "starting with", config.greeting
    store.Open()
end
```

```
SHOP_TOKEN_KEY=k SHOP_GREETING=salam ./shop
starting with salam
listening on http://127.0.0.1:9090
```

## main.salam: Start, Ready and Stop {#main}

`main.salam` holds no handler. It may define three hooks, all optional:

| Hook                             | When it runs                                                                                          |
| -------------------------------- | ----------------------------------------------------------------------------------------------------- |
| `pub func Start()` (may `throw`) | After `Config` is read and before the server listens: open the database, run migrations, warm a cache |
| `pub func Ready(): bool`         | Every time `/_ready` is asked                                                                         |
| `pub func Stop()`                | After the server stopped taking connections: close what `Start` opened                                |

The compiler generates the real `main`, which does this, in order: apply the settings of `salam.toml`, start the async access log, read `Config`, load `locales/`, call `Start`, register the routes and the rpc methods, mount the trailing slash rule, the health and metrics addresses, JSON-RPC and the documentation, read `HOST` and `PORT`, print `listening on ...` and serve. On SIGTERM or SIGINT it stops taking connections, lets the running calls finish, calls `Stop` and flushes the log:

```
starting with salam
listening on http://127.0.0.1:9090
stopping
```

The last line is what a `Stop` that prints `stopping` wrote after `kill`. If `Start` throws, the server never listens, the message goes to the error output and the exit status is 1. The thrown code needs a message in `locales/`, like every code (E371 otherwise):

```
pub func Start() throw:
    if config.max_page < 10:
        throw api.Fail(500, "forbidden")
    end
    store.Open()
end
```

```
SHOP_MAX_PAGE=3 ./shop
salam: Start failed: forbidden
```

A project may define its own `func main` in `main.salam`. The compiler then generates none: nothing listens unless you start it, and `config` is filled before your `main` runs. Use it only when you need full control; `salam fix --structure` (below) moves an old hand written backend into the new shape step by step.

## The tools {#tools}

| Command                              | What it does                                                                                                                                                       |
| ------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `salam run`                          | Builds the project and runs the server; no filename is needed, the generated `main` is found                                                                       |
| `salam build . --output=shop`        | Builds the executable. `--openapi=FILE` and `--proto=FILE` also write the OpenAPI document and the `.proto` file (see [tools](/learn/api-tools/))                  |
| `salam check`                        | Finds errors without building: E360 to E376 and the warnings W360 to W373 of an API project                                                                        |
| `salam routes`                       | Lists every call (above)                                                                                                                                           |
| `salam test`                         | Builds the project with the tests of `tests/` and runs them in the same process                                                                                    |
| `salam migrate up`, `down`, `status` | Applies, undoes or lists the SQL steps of `migrations/`; `DATABASE_URL` or `--database=URL` names the database, for example `sqlite:app.db`                        |
| `salam explain E360`                 | Explains a diagnostic code with a wrong and a right example                                                                                                        |
| `salam fix --structure`              | Moves an old hand written backend into this shape: each `router.Get(r, "/x/:id", h)` becomes `routes/x/[id].salam`, each `os.Env("NAME")` becomes a `Config` field |

`salam new` writes a file in the right folder with a starter body, so you never create the folders by hand. The names you give are turned into filenames:

| Command                            | File it creates                                                                  |
| ---------------------------------- | -------------------------------------------------------------------------------- |
| `salam new route users/[id]`       | `routes/users/[id].salam` with a `Get` handler                                   |
| `salam new middleware auth`        | `middleware/auth.salam` with a `Guard`                                           |
| `salam new input CreatePost`       | `inputs/create_post.salam` with `pub struct CreatePost`                          |
| `salam new output PostView`        | `outputs/post_view.salam`                                                        |
| `salam new type Slug`              | `types/slug.salam` with `pub type Slug = str`                                    |
| `salam new model Post`             | `models/post.salam`                                                              |
| `salam new service billing`        | `services/billing.salam` with a `pub func`                                       |
| `salam new locale ar`              | `locales/ar.toml` with `[messages]` and `[labels]`                               |
| `salam new rpc Users`              | `rpc/users.salam`, the service `Users` with a `Ping` method                      |
| `salam new migration add_invoices` | `migrations/002_add_invoices.sql` and its `.down.sql`, with the next free number |

Quote a path that has brackets or parentheses in a shell: `salam new route 'news/([category])'` prints `created routes/news/([category]).salam`. The starter body of a route is:

```
pub func Get(_req: Request): str throw:
    ret "hello"
end
```

## Common mistakes {#mistakes}

- **No `main.salam`.** The build stops with `no main.salam in '...': a project's entry file must be named main.salam`. An empty file is enough.
- **A route file without a handler.** `error[E360]: 'routes/ping.salam' has no handler; add pub func Get, Post, Put, Patch or Delete`. A helper func in a route file is not a handler; move helpers to `lib/` or `services/`.
- **A code with no message.** `error[E371]: error code 'max_page_too_small' has no message in en`, with the help `add "error.max_page_too_small" = "..." to [messages] of locales/en.toml`. Every `api.Fail` code needs a text.
- **A missing variable.** `salam: configuration is not valid: SHOP_TOKEN_KEY is required`. Give the field a default, or set the variable.
- **A `public/` folder the server cannot find.** It is looked up in the working directory and then next to the executable. Otherwise the server prints `salam: no public folder in ... or next to the program in ...; its files are not served` and goes on.
- **A wrong key in `salam.toml`.** A key the compiler does not know, or a value it cannot read, is ignored without a message, and the default stays. Only `formats` is checked (E376). Compare with `salam routes` and a cURL when a setting seems to have no effect.
- **English keys in a Persian project.** The JSON keys are the Persian field names; see [the language section](#language).
- **Handlers in `main.salam`.** They are not routes. Put them in `routes/`.

## Summary {#summary}

| You want                       | Do this                                                                                                                          |
| ------------------------------ | -------------------------------------------------------------------------------------------------------------------------------- |
| A new backend                  | `salam init --type=api shop` (`--rpc` for gRPC too, `--lang=fa` for Persian)                                                     |
| An address for a call          | A file in `routes/`; the path is the URL and `Get`, `Post`, `Put`, `Patch`, `Delete` are the methods                             |
| To see what the server answers | `salam routes`                                                                                                                   |
| A port, a prefix, limits, CORS | `[api]` in `salam.toml`; `PORT` and `HOST` override the port and host                                                            |
| Secrets and addresses          | Fields of `Config` in `config.salam`, read from the environment (`env_prefix`)                                                   |
| Open and close a database      | `Start` and `Stop` in `main.salam`; `Ready` answers `/_ready`                                                                    |
| Documentation, health, metrics | `/_docs`, `/_health`, `/_ready`, `/_metrics` (`[api.ops] metrics` turns the last on)                                             |
| A new file in the right folder | `salam new KIND NAME` (KIND: `route`, `middleware`, `input`, `output`, `type`, `model`, `service`, `locale`, `rpc`, `migration`) |
| To test and to migrate         | `salam test`, `salam migrate up`                                                                                                 |

Next: [routes and handlers](/learn/api-routes/), then [inputs, outputs and types](/learn/api-data/).
