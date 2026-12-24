---
title: Tools: init, docs, clients, tests, migrations and deployment
part: API projects
summary: Everything around the handlers: salam init and salam new, salam routes, the OpenAPI document and the .proto file, generated Salam and TypeScript clients, in-process tests with api.Call, migrations, fix --structure, memory rules for handlers and running the server in production
seo_title: Salam API tools: init, new, routes, OpenAPI, clients, api.Call tests, migrate and deployment | Lesson
description: The tools of a Salam API project: salam init --type=api and salam new, salam routes and --source, OpenAPI at [api] docs and --openapi, generated clients with --client=salam and --client=ts, tests with api.Call and api.CallRpc, salam migrate, salam fix --structure, handler memory rules, PORT, HOST, GRPC_PORT, health and metrics, and a walk through the starter.
keywords:
lead: The earlier lessons wrote handlers. This one is about the work around them: starting a project, adding a file in the right place, listing every call, publishing a document and a typed client for the API, testing it without a port, changing the database, moving an old backend into the new shape, and finally running the program on a server. Every command here was run, and the output shown is what it printed.
---

## The toolbox {#why}

An API project has one source of truth, the folders you wrote, and the tools read it instead of asking you to repeat it. The same project gives you a server, a route table, an OpenAPI document, a `.proto` file, two kinds of client and a test harness:

| Command                                               | What it does                                                       |
| ----------------------------------------------------- | ------------------------------------------------------------------ |
| `salam init --type=api [--rpc]`                       | writes a working starter project                                   |
| `salam new KIND NAME`                                 | writes one file in the right folder                                |
| `salam routes [dir] [--source]`                       | lists every call, or prints the generated code                     |
| `salam build` with `--openapi`, `--proto`, `--client` | builds the server and writes the documents and clients             |
| `salam test`                                          | runs `tests/` against the API in process                           |
| `salam migrate up\|down\|status`                      | applies the steps of `migrations/`                                 |
| `salam fix --structure`                               | moves an old hand-routed backend into `routes/` and `config.salam` |

## Starting: salam init {#init}

```
$ salam init --type=api --rpc shop
Created project 'shop':
  shop/main.salam
  shop/config.salam
  shop/rpc/users.salam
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
  shop/salam.toml
  shop/.gitignore
  shop/README.md

Next steps:
  cd shop
  salam run
```

- `--type=api` is the starter of this series. `--type=http` is still read as `api`.
- `--rpc` adds `rpc/users.salam` and the `[rpc]` section (package from the project name, `transports = ["jsonrpc", "grpc"]`). Without it there is no `rpc/`.
- `--lang=fa` writes the whole project in Persian (`// زبان: فارسی` on the first line of every file, Persian keywords, std names and field names), with Persian as the default of `[api.i18n]`.
- Without a terminal and without `--name`, a folder that is not empty gets a subfolder named after the project. `README.md` lists the layout and the commands; `.gitignore` hides the build folder and the executable.

The starter's `salam.toml` is the whole configuration:

```
[package]
name = "shop"
version = "0.1.0"
salam = ">=0.7.6"

[project]
type = "api"
platforms = ["linux", "macos", "windows"]

[api]
port = 8080

[middleware]
"*" = ["rate_limit"]
"DELETE /users" = ["auth"]

[api.i18n]
default = "en"
languages = ["en", "fa"]
detect = ["query:lang", "header"]

[rpc]
package = "shop.v1"
transports = ["jsonrpc", "grpc"]

[dependencies]
```

`salam run` in the folder builds and starts it: `PORT=0 HOST=127.0.0.1 salam run` prints `listening on http://127.0.0.1:43585` and `grpc listening on port 50051`. An API project's `main.salam` needs no `main` function: the compiler generates one that reads the settings, registers the routes and services and serves. `main.salam` may hold only `Start()`, `Ready()` and `Stop()`.

## Adding files: salam new {#new}

`salam new` inside a project writes one file, in the right folder, with a starter body, in the language of the project. It refuses to overwrite.

```
$ salam new route orders/[id]
created routes/orders/[id].salam
$ salam new service billing
created services/billing.salam
$ salam new model Invoice
created models/invoice.salam
$ salam new input NewInvoice
created inputs/new_invoice.salam
$ salam new output InvoiceView
created outputs/invoice_view.salam
$ salam new type Money
created types/money.salam
$ salam new middleware audit
created middleware/audit.salam
$ salam new locale ar
created locales/ar.toml
$ salam new rpc Orders
created rpc/orders.salam
$ salam new migration add_invoices
created migrations/002_add_invoices.sql
created migrations/002_add_invoices.down.sql
```

The bodies, copied from the files that were written:

```
pub func Get(_req: Request): str throw:
    ret "hello"
end

pub func Billing(text: str): str:
    ret text
end

pub struct NewInvoice:
    pub name: str = ""
end

pub type Money = str

pub func Before(req: Request) throw:
    if req.Header("Authorization") == "":
        throw api.Fail(401, "unauthorized")
    end
end

pub func Ping(req: Request):
    req.SetStatus(204)
end
```

- The first is `routes/orders/[id].salam`, then `services/billing.salam`, `inputs/new_invoice.salam` (outputs and models are the same shape), `types/money.salam`, `middleware/audit.salam` and `rpc/orders.salam`. A name in camelCase becomes a snake_case filename.
- The `rpc` starter has one method, `Ping`, with no input and no result, so it is served over gRPC as soon as it exists.
- A new migration takes the next number and writes the up file and the empty down file. `locale` writes `[messages]` and `[labels]` with empty texts: a key left empty shows as warning W371 (`'taken' has no ar text; the en text is shown`) until you fill it.
- Kinds: `route`, `rpc`, `input`, `output`, `type`, `model`, `middleware`, `service`, `migration`, `locale`.

## Listing calls: salam routes {#routes}

```
$ salam routes
POST   /sessions       Login       -> SessionView          rate_limit
GET    /users          SearchUsers -> api.Page<UserView>   rate_limit
POST   /users          CreateUser  -> UserView             rate_limit
GET    /users/:id      UserRef     -> UserView             rate_limit
DELETE /users/:id      UserRef     -> -                    rate_limit, auth
rpc    Users.Create    CreateUser  -> UserView             rate_limit
rpc    Users.Find      UserRef     -> UserView             rate_limit
```

Each row is one call: the method (or `rpc`), the path, the input type, the output type and the middleware chain in the order it runs. `-` means none; a route that serves a folder shows `-> public/`. The command reads the project without building it, takes the folder as an argument (`salam routes shop`), and a project without a language line is read in the language of `main.salam`, else `--lang`.

`salam routes --source` prints the generated program instead (about four hundred lines for the starter); `SALAM_API_DUMP=1` prints it during a build. Its first lines show what the compiler derives from your folders:

```
$ salam routes --source | head -24
const __API_SCHEMA := "package shop.v1\nservice Users\nrpc Find UserRef UserView\n..."
const __API_LOCK := "UserRef.id = 1 int32\nUserView.id = 1 int32\n..."

mut config := Config {}

type Request = api.Request
type Response = api.Response
type Problem = api.Problem

func __api_in_0(req: api.Request): Login throw:
    mut v := Login {}
    try api.Read(req, v, "email,password")
    ret v
end

func __api_in_1(req: api.Request): UserRef throw:
    mut v := UserRef {}
    try api.Read(req, v, "id")
    ret v
end
```

`try req.Input() as UserRef` becomes a call to `__api_in_1`, which builds the struct and reads it with the list of required keys. There is one wrapper per handler that begins the call, runs the chain, calls your function, sends the result or the error, and ends the call. Diagnostics inside generated code point at the virtual file `.salam-api.salam`.

## The OpenAPI document {#docs}

The document is built at compile time from the same folders: paths from `routes/`, parameters and bodies from the inputs, answers from the outputs, errors from the status table. It is served by the program at `[api] docs` (default `/_docs`, a viewer page) with the JSON at `/_docs/openapi.json`, and `--openapi=FILE` writes it at build time:

```
$ salam build --openapi=openapi.json
$ curl -s -o /dev/null -w '%{http_code}\n' localhost:8080/_docs
200
$ curl -s -o /dev/null -w '%{http_code}\n' localhost:8080/_docs/openapi.json
200
```

Set `docs = "/api-docs"` to move it (then `/_docs` is 404) or `docs = ""` to turn it off (both paths are 404). A comment line directly above a handler becomes the summary of the operation, so `// Greets a person by name` above `pub func Get` shows up as the summary of that route. Validated types become their constraints. The starter's `CreateUser` in the document:

```
"CreateUser": {
  "title": "CreateUser",
  "type": "object",
  "properties": {
    "name": {"type": "string", "minLength": 1, "maxLength": 80},
    "email": {"type": "string", "format": "email", "minLength": 3, "maxLength": 254},
    "age": {"type": "integer", "format": "int32"},
    "password": {"type": "string", "minLength": 12, "maxLength": 128}
  },
  "required": ["name", "email", "password"],
  "additionalProperties": false
}
```

Each operation also lists the error answers (400, 413, 415, 422, 429 and 500 for a route with a body, with the shared `Error` schema), and gets an `operationId` such as `get_users_id`. Routes of `rpc/` are not in the OpenAPI document; the `.proto` file describes them (`salam build --proto=FILE`, see [protocols](/learn/api-protocols/#proto)).

The flags `--openapi` and `--proto` build the program for this computer and run it once to write the file; when the program cannot be run for that, the compiler says `--openapi and --proto need an API project built for this computer, with the generated main` and the file is not written.

## Generated clients {#clients}

`--client=salam:DIR` and `--client=ts:DIR` (with `salam build` or `salam check`, repeatable) write a client after the project is checked. They read the project like `salam routes`, so a client can be written without building the server. Run them in the project folder with no input file:

```
$ salam build --client=salam:client --client=ts:client
wrote the client client/shop.salam
wrote the client client/client.ts
```

**The Salam client** is one file, `DIR/NAME.salam`, where NAME is the package name. It needs only `net/http` and `encoding/json` from std. A program includes it:

```
include shop "client/shop.salam"

func show(e: Error):
    p := shop.ProblemOf(e)
    println "error", shop.StatusOf(e), e.code, e.message
    each f in p.fields:
        println "  field", f.field, f.code, f.message
    end
end

func main:
    shop.Connect("http://127.0.0.1:8099")
    shop.SetLang("en")
    try:
        u := shop.PostUsers(shop.CreateUser { name = "Sara" as shop.Name, email = "sara@example.com" as shop.Email, password = "salam-salam-12" as shop.Password })
        println "created", u.id, u.name
        page := shop.GetUsers(shop.SearchUsers { limit = 10 })
        println "page", page.items.Len(), page.total
        r := shop.Find(shop.UserRef { id = u.id })
        println "rpc", r.name
        shop.GetUsersById(shop.UserRef { id = 99 })
    catch e:
        show(e)
    end
end
```

Against the running starter this prints:

```
created 1 Sara
page 1 1
rpc Sara
error 404 user_not_found No user has this id
```

- Settings are package state: `Connect(base)`, `SetLang(lang)` (sent as `Accept-Language`), `SetHeader(name, value)` and `SetToken(token)` (`Authorization: Bearer`).
- One function per route: the method word, then the path in PascalCase, with `By<Param>` for a parameter. `GET /users/:id` is `GetUsersById`, `POST /users` is `PostUsers`, `DELETE /users/:id` is `DeleteUsersById`, and `/` is `Index`. One function per rpc method, named as in the source (`Find`, `Create`); when two services share a method name, the service goes in front (`UsersFind`).
- A call takes the input struct (nothing when the route has none) and returns the output. Path fields go in the path, GET and DELETE send the rest in the query, POST, PUT and PATCH send JSON, and an rpc call is a JSON-RPC 2.0 request to `[rpc] jsonrpc_path`.
- The client declares only the types its calls use, with the validated types as plain named types (the server checks them), `Page<T>` and, with `[api.output] keys = "camel"`, the matching `@json` names. `api.Upload` inputs are not supported yet and such a route is left out.
- An error is a thrown `Error` with the `code` and `message` of the answer. `StatusOf(e)` is the HTTP status, `ProblemOf(e)` reads the whole object into a `Problem` (`status`, `code`, `message`, `lang`, `request_id`, `fields`). A server that cannot be reached gives status 0 and code `unavailable`.

Use it from a front project's `server func` or from another Salam service. **The TypeScript client** is `DIR/client.ts`: an interface per struct, a union of strings per enum, `Page<T>`, an `ApiError` class (`status`, `code`, `lang`, `requestId`, `fields`, `body`, `field(name)`) and a `Client` class with one async method per call, named like the Salam function with a lower first letter. It uses `fetch` and nothing else, and compiles under `tsc --strict`:

```
import { connect, ApiError } from "./client/client";

async function main() {
  const api = connect("http://127.0.0.1:8099", { lang: "en" });
  try {
    const u = await api.postUsers({ name: "Sara", email: "sara@example.com", password: "salam-salam-12" });
    console.log("created", u.id, u.name);
    await api.getUsersById({ id: 99 });
  } catch (e) {
    if (e instanceof ApiError) console.log(e.status, e.code, e.message);
  }
}
main();
```

```
$ tsc --strict --target es2020 --lib es2020,dom --module commonjs --outDir out use.ts client/client.ts
$ node out/use.js
created 1 Sara
404 user_not_found No user has this id
```

`connect(base, { lang, token, headers, fetch })` makes the client; `setLang` and `setToken` change it later, and `fetch` lets a test pass a fake. In a Persian project the Salam client is Persian too (`اتصال`, `تنظیم زبان`, `دریافت users با id`, `یافتن`), as the Persian twin of this lesson shows.

## Tests without a port {#tests}

Files named `tests/*_test.salam` call the API in process. `api.Call(method, path, body, lang)` sends a request through the real router, middleware and handlers; `api.CallRpc(method, params, lang)` does the same for an rpc method. Nothing listens on a port, so tests run in parallel without clashes:

```
import testing

func test_missing_field():
    res := api.Call("POST", "/users", `{"email": "sara@example.com", "password": "salam-salam-1"}`, "en")
    testing.AssertEqInt(res.status, 422)
    testing.AssertEqStr(res.Field("name").code, "required")
end

func test_unknown_user():
    res := api.Call("GET", "/users/42", "", "en")
    testing.AssertEqInt(res.status, 404)
    testing.AssertEqStr(res.code, "user_not_found")
end

func test_find_over_rpc():
    res := api.CallRpc("Users.Find", `{"id": 42}`, "en")
    testing.AssertEqInt(res.status, 404)
end
```

```
$ salam test --verbose
=== RUN   test_create_user
--- PASS: test_create_user (5.8ms)
=== RUN   test_missing_field
--- PASS: test_missing_field (0.0ms)
...
ok   tests/users_test.salam: 6 tests passed (38.4ms)
$ salam test
ok   tests/users_test.salam: 6 tests passed (44.2ms)
PASS: 6 tests in 1 files
```

- A test is a function whose name starts with `test_`. The last argument of both calls is the language, so you can test the Persian texts too.
- The result (`CallResult`) has `status`, `body` (the answer text), `code`, `message` and `lang` of the error object, `rpc_code` (the JSON-RPC code), `fields`, `Field(name)` (the problem of one field), `Header(name)` and `Free()`.
- `salam test` runs the tests with the project's `Start` and `Stop`, its settings, `locales/` and `config`, with the access log off. A test that checks that `Start` ran can call a route that reads the state it set.
- `salam test --run=rpc` runs the tests whose name contains `rpc`; `--list`, `--jobs=N`, `--format=junit` and the other options are the same as for any project.
- `api.Call` has no headers argument. A test of a guarded route checks the refusal (`DELETE /users/1` answers 401); to test the allowed path, give the guard something the test can set, or test the service function directly.

## Migrations {#migrate}

`migrations/NNN_name.sql` is the up step and `NNN_name.down.sql` the down step. The steps are recorded in the table `schema_migrations` by `std/db/migrate`. The starter's first pair:

```
CREATE TABLE users (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL
);

DROP TABLE users;
```

Add a step with `salam new migration add_invoices`, put SQL in both new files, then:

```
$ salam migrate status --database=sqlite:shop.db
pending: 001_users
pending: 002_add_invoices
salam migrate: 0 applied, 2 pending
$ salam migrate up --database=sqlite:shop.db
ran 001_users
ran 002_add_invoices
salam migrate: applied 2 step(s)
$ salam migrate status --database=sqlite:shop.db
applied: 001_users
applied: 002_add_invoices
salam migrate: 2 applied, 0 pending
$ salam migrate down --database=sqlite:shop.db
undone 002_add_invoices
$ salam migrate sideways
salam migrate: say what to do: up, down, status or diff
```

- `up` applies every pending step, each in its own transaction. `down` undoes the last applied one. `status` lists both kinds. The folder is the current one or an argument (`salam migrate status shop`).
- The database is, in this order: `--database=URL`; the environment variable that fills the `database_url` field of `Config` (`env_prefix` plus `DATABASE_URL`, so `SHOP_DATABASE_URL` with the prefix `SHOP_`); the default of that field in `config.salam`. The starter's `Config` has no such field, so pass `--database` or add `pub database_url: str = ""`.
- Understood addresses: `sqlite:FILE` (also `sqlite://FILE` or a path ending in `.db`, `.sqlite`, `.sqlite3`; relative to the project), `postgres://user:pass@host/db` and `mysql://user:pass@host:3306/db` (`mariadb://` is the same). Another scheme is refused, and a password is shown as `***`: `salam migrate: 'ftp://u:***@h/db' is not a database address salam migrate knows; use sqlite:FILE, postgres://... or mysql://...`.
- The compiler links no database driver. `salam migrate` writes a small program that imports the driver and the SQL of each step, builds it, runs it once and prints its report. sqlite needs `libsqlite3` where it is built. The address travels in the environment (`SALAM_MIGRATE_TARGET`), never in the program.
- A down step with no `.down.sql` file is refused: `001_users has no down step; write migrations/001_users.down.sql`..
- MySQL and MariaDB cannot roll back a `CREATE`, `ALTER` or `DROP`: each one commits at once. So `salam migrate` marks a step as started (table `schema_migrations_started`) before its first statement, and the mark goes away when the step finishes. When a later statement fails after an earlier one was committed, the mark stays: the error says how many statements were applied, no step runs, and `salam migrate: migration 2 was started and did not finish; check the database by hand, then delete its row from schema_migrations_started` is printed (by `status` as well, with exit status 1). Repair the database, then delete the row. A step with more than one `CREATE`, `ALTER` or `DROP` prints `salam migrate: warning: ...` when it runs, because it cannot be undone as a whole. In your own program the same are `db.StartedVersion`, `db.ClearStarted` and `db.MigrationWarning` (see [db](/std/db/)).
- The starter's `store/` keeps its data in memory, so it builds with no database. A store on a database runs the same files in `Start` with `std/db/migrate` (`db.AddMigration` for each pair, then `db.MigrateUp`). A program with a `[db]` `dialect` needs none of that: `orm.Migrate(c)` applies the files, which are built into it, and shares the history of `salam migrate`. With `salam init --type=api --db=sqlite` the store is on SQLite through `db.orm` and applies `migrations/` with `orm.Migrate` when the server starts; the migration files stay the way to change that table later, checked against the `User` model by `[db]`.

### Steps from your models {#migrate-diff}

When `salam.toml` has a `[db]` `dialect` and structs carry `table = "..."`, `salam migrate diff add_bio` compares them with the schema your migrations build and writes `migrations/NNN_add_bio.sql` with its `.down.sql`. It opens no database and applies nothing: read the files, then run `salam migrate up`. A change that cannot be undone, such as a dropped table, gets no `.down.sql`. The folder is the current one or a second argument. On SQLite, a change that needs the table to be rebuilt keeps its rows, and `diff` refuses it when the migrations hold a trigger, view or `CHECK` that would be lost.

In such a project `salam new model Order` writes `models/order.salam` with a table, and `salam new query orders` writes an empty `queries/orders.sql` to fill in. A console program includes its model files itself; the command prints the line.

A NOT NULL column added to an existing table needs a default. A rename needs `was(new, "old")`. A column with no field is kept unless you pass `--allow-drop` (a NOT NULL one with no default stops the command until you do, or write `was`), and a table with no model is kept unless you name it with `--drop-table=NAME`. A change that cannot be written safely, such as text turned into a number on SQLite, or another primary key, is refused and you write that step yourself.

When the default of a field changes, `diff` writes the new one (on SQLite by rebuilding the table). It compares values, so a hand written `'18'` matches `18`, and it leaves alone what it cannot compare, such as `CURRENT_TIMESTAMP`. A column with no default does not get `0`, `false` or `""`. A field with no default never removes a default: `diff` says that it is kept.

## Moving an old backend: salam fix --structure {#fix}

A backend written with `router.Get(r, "/x/:id", h)` and `os.Env` can move into the new shape mechanically:

```
import net.http
import net.router
import os

func hello(ctx: i64):
    http.Json(ctx, `{"hello":"` + os.Env("GREETING") + `"}`)
end

func item(ctx: i64):
    http.Json(ctx, `{"id":"` + http.Param(ctx, "id") + `"}`)
end

func main:
    mut r := router.NewRouter()
    router.Get(r, "/", hello)
    router.Get(r, "/items/:id", item)
    mut s := http.NewServer(8081)
    http.Use(s, r)
    http.Run(s)
end
```

```
$ salam fix --structure
moved GET / to routes/index.salam
moved GET /items/:id to routes/items/[id].salam
removed func main: the generated main reads salam.toml and serves the routes
the funcs and consts that the handlers use stay in main.salam; route files reach them by name
set [project] type = "api" in salam.toml
set [api] port = 8081 in salam.toml
read GREETING from the Config field 'greeting' in routes/index.salam
run 'salam check .' to confirm the project still builds
$ cat routes/index.salam
import net.http

pub func Get(req: Request):
    ctx := req.Raw()
    http.Json(ctx, `{"hello":"` + config.greeting + `"}`)
end
$ cat config.salam
pub struct Config:
    pub greeting: str = ""
end
$ salam routes
GET    /             - -> -   -
GET    /items/:id    - -> -   -
$ salam fix --structure
nothing to move: routes and settings are already in their folders
```

The move is mechanical and always possible: each registered route becomes a file whose `Get` (or `Post`, ...) calls `req.Raw()` and the old handler body, so the program works at once and you type one handler at a time. `os.Env("NAME")` reads become `Config` fields; a read stays, with a reason printed, when it sits in `config.salam` itself, in an included file or outside a function, when the program changes the environment after `Config` is filled, or when `config` is already a name in the project. Run `salam check .` afterwards. `--lang=fa` prints the messages in Persian.

## Memory rules for handlers {#memory}

A backend runs for months, so each call frees what it made when it ends: the decoded input, the encoded answer, the request's own strings and the parts of an upload. Two rules follow.

- **An input lives as long as its call.** A handler reads it, passes it on and returns it in its output. A text that must live longer (in `store/`, in a cache, in a thread that outlives the call) is copied first with `str.Clone`. A header or a path parameter is the same. Binding it to a query of `std/db` needs no copy.
- **Never call `mem.Free` or `FreeAll` on the texts of a decoded input.** The lists of the input are lent to the handler: `Push`, `Put` and `Reserve` copy a lent list first, and `Free` on a lent list does nothing, so a handler may change its copy in any way. A list the handler grew is its own, and `defer args.sizes.Free()` is right whether it grew or not.

The starter's store shows the pattern: the new user keeps copies, not the request's strings.

```
pub func Insert(name: str, email: str, password: str): User:
    hash := crypto.HashPassword(password)
    _l := sync.Lock(g_lock)
    u := User { id = g_next, name = str.Clone(name), email = str.Clone(email), password_hash = hash }
    g_next++
    g_users.Push(u)
    _u := sync.Unlock(g_lock)
    ret u
end
```

Not yet: a list that a handler makes and returns in its output stays in memory (about 100 bytes for a short list per call), because `store/` may still hold the same list. `tools/bash/test-api-rss.sh` in the Salam repository builds the starter and the `tests/en/api/input_memory` project, sends thousands of valid, refused and large inputs and fails when the resident set grows; `ASAN=1` runs the same calls under the address sanitizer. It printed `ok` for 1000 calls of each kind.

## Running in production {#deploy}

```
$ salam build --output=shop-server
$ PORT=8080 HOST=0.0.0.0 ./shop-server
listening on http://0.0.0.0:8080
grpc listening on port 50051
```

- The result is one executable. `PORT` (default 8080, `0` picks a free port) and `HOST` (default `127.0.0.1`) choose the address, `GRPC_PORT` the gRPC port. Put a reverse proxy such as Caddy or nginx in front for HTTPS; the server speaks plain HTTP.
- On SIGTERM or SIGINT the server stops taking connections, lets running calls finish, closes the gRPC port and calls `Stop()`.
- Settings come from `salam.toml` at build time and secrets from the environment. Each field of `Config` is read from the variable named after it in upper case, after `[api] env_prefix`, and checked once at start. A wrong value stops the start:

```
$ MAX_PAGE=abc PORT=0 ./shop-server
salam: configuration is not valid: MAX_PAGE has the wrong type
$ echo $?
1
```

- `/_health` answers 200 while the process runs. `/_ready` answers 200 when `Ready()` of `main.salam` returns true (or there is none) and 503 otherwise, which is what a load balancer should poll. `/_metrics` is off until you name a path. All three can be moved in `[api.ops]`; an empty string turns one off.
- The access log goes to the standard output as `api method=GET path=/users/1 status=404 ms=0 id=8ae29ee4-2 lang=en` (`[api] access_log`). The `id` is the request id, also sent as `x-request-id`.

```
[api.ops]
health = "/healthz"
metrics = "/_metrics"
```

```
$ curl -s localhost:8080/healthz
{"status":"ok"}
$ curl -s localhost:8080/_metrics | head -6
# HELP api_requests_total Calls answered, by method, route and status.
# TYPE api_requests_total counter
api_requests_total{method="GET",route="unmatched",status="404"} 1
api_requests_total{method="GET",route="/users/:id",status="404"} 1
api_requests_total{method="GET",route="/users",status="200"} 1
# HELP api_errors_total Calls answered with a status of 500 or more.
```

The metrics are Prometheus text: counts of calls by method, route pattern and status, a count of answers of 500 and more, and a duration histogram per route. With `health` moved, `/_health` is a 404.

## A walk through the starter {#example}

Start the starter (`salam init --type=api --rpc shop`, `cd shop`, `salam run`) and call it. Every POST needs `Content-Type: application/json` unless you list `form`. First a bad body, in Persian and in English. The name is empty, the email has no domain and the password is short; the validated types of `types/user.salam` collect all three at once:

```
$ curl -s -i localhost:8080/users -H 'Content-Type: application/json' -H 'Accept-Language: fa' \
    -d '{"name":"","email":"sara@","age":9,"password":"short"}'
HTTP/1.1 422 Unprocessable Entity
{"error":{"status":422,"code":"validation_failed","lang":"fa","message":"۳ فیلد معتبر نیست","request_id":"8ae3dc46-1","fields":[{"field":"name","code":"length","message":"نام باید بین ۱ تا ۸۰ نویسه باشد","min":1,"max":80},{"field":"email","code":"format","message":"ایمیل معتبر نیست","format":"email"},{"field":"password","code":"length","message":"گذرواژه باید بین ۱۲ تا ۱۲۸ نویسه باشد","min":12,"max":128}]}}
$ curl -s localhost:8080/users -H 'Content-Type: application/json' \
    -d '{"name":"","email":"sara@","age":9,"password":"short"}'
{"error":{"status":422,"code":"validation_failed","lang":"en","message":"3 fields are not valid","request_id":"8ae3dc46-2","fields":[{"field":"name","code":"length","message":"Name must be 1 to 80 characters","min":1,"max":80},{"field":"email","code":"format","message":"Email is not a valid email address","format":"email"},{"field":"password","code":"length","message":"Password must be 12 to 128 characters","min":12,"max":128}]}}
```

Now a good one, a login, and the guarded delete. The route `POST /users` sets the status 201 itself; `DELETE /users/:id` has the `auth` guard from `[middleware]` and returns 204 because it has no result:

```
$ curl -s -i localhost:8080/users -H 'Content-Type: application/json' \
    -d '{"name":"Sara","email":"sara@example.com","password":"salam-salam-12"}'
HTTP/1.1 201 Created
{"id":1,"name":"Sara","email":"sara@example.com"}
$ curl -s localhost:8080/sessions -H 'Content-Type: application/json' \
    -d '{"email":"sara@example.com","password":"salam-salam-12"}'
{"token":"e0b12dc16669df4fed25172ca59e4e1f121729b50ae9a7ced1adb888919248df"}
$ curl -s -i -X DELETE localhost:8080/users/1
HTTP/1.1 401 Unauthorized
{"error":{"status":401,"code":"unauthorized","lang":"en","message":"Sign in to continue","request_id":"8ae3c313-5"}}
$ curl -s -i -X DELETE localhost:8080/users/1 -H "Authorization: Bearer $TOKEN" | head -1
HTTP/1.1 204 No Content
```

A missing user over JSON-RPC (the call ends in the same `services.Find` as `GET /users/:id`, so it is the same `user_not_found`), then the document, the clients and the tests of the same project:

```
$ curl -s localhost:8080/rpc -d '{"jsonrpc":"2.0","id":3,"method":"Users.Find","params":{"id":99}}'
{"jsonrpc":"2.0","error":{"code":-32004,"message":"No user has this id","data":{"status":404,"code":"user_not_found","lang":"en","message":"No user has this id","request_id":"8add776d-3"}},"id":3}
$ salam build --openapi=openapi.json --proto=shop.proto --client=salam:client --client=ts:client
$ salam test
ok   tests/users_test.salam: 6 tests passed (44.2ms)
PASS: 6 tests in 1 files
```

Where each thing came from: the 422 texts from `types/user.salam` and `locales/`, the 401 from the `Guard` of `middleware/auth.salam`, the 404 on a missing user from `throw api.Fail(404, "user_not_found")` in `services/users.salam`, and the five new files (`openapi.json`, `shop.proto`, `rpc.lock` and the two clients) from the folders alone.

## Common mistakes {#mistakes}

| Symptom                                            | Cause and fix                                                                                                                         |
| -------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| `--client needs an API project`                    | The folder has no `type = "api"` in `[project]`, or you ran it in the wrong folder. Run it where `salam.toml` is, with no input file. |
| `--proto` writes nothing                           | The project has no rpc methods and no `protobuf` format: `this project has no rpc/ methods and no protobuf format`.                   |
| `salam migrate` cannot find a database             | Pass `--database=sqlite:file.db`, or add a `database_url` field to `Config`.                                                          |
| Garbage in a stored name after a call              | The handler kept a text of the input. Copy it with `str.Clone`.                                                                       |
| Crash after `FreeAll` in a handler (a double free) | Never free the texts of a decoded input; the framework does when the call ends.                                                       |
| `configuration is not valid` at start              | An environment variable of a `Config` field has the wrong type or a required one is missing. The message names the variable.          |
| `/_metrics` is 404                                 | It is off until `[api.ops] metrics` names a path.                                                                                     |
| gRPC port busy when two servers run                | Give each its own `GRPC_PORT`; `PORT=0` only moves HTTP.                                                                              |

## Summary {#summary}

| Task            | Command or setting                                                                              |
| --------------- | ----------------------------------------------------------------------------------------------- |
| new project     | `salam init --type=api [--rpc] [--lang=fa] NAME`                                                |
| new file        | `salam new route\|rpc\|input\|output\|type\|model\|middleware\|service\|migration\|locale NAME` |
| see every call  | `salam routes [dir]`, `--source` for the generated code                                         |
| API document    | `[api] docs` at runtime, `salam build --openapi=FILE`                                           |
| protobuf schema | `salam build --proto=FILE`                                                                      |
| clients         | `--client=salam:DIR`, `--client=ts:DIR`                                                         |
| tests           | `tests/*_test.salam`, `api.Call`, `api.CallRpc`, `salam test`                                   |
| database steps  | `migrations/`, `salam migrate up\|down\|status --database=URL`                                  |
| old backend     | `salam fix --structure`                                                                         |
| production      | `PORT`, `HOST`, `GRPC_PORT`, `Config` from the environment, `/_ready`, `[api.ops]`              |

The earlier lessons are [start](/learn/api-start/), [routes](/learn/api-routes/), [data](/learn/api-data/), [errors](/learn/api-errors/), [middleware](/learn/api-middleware/), [layers](/learn/api-layers/) and [protocols](/learn/api-protocols/).
