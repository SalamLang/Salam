---
title: Layers, project layout, settings and start
part: API projects
summary: The folders of an API project and what each may hold, the dependency direction, config.salam with env_prefix, Start, Ready and Stop in main.salam, the store and shared state, lib, migrations with salam migrate, the placement and size warnings W360 to W373, [lint] limits and salam fix --structure
seo_title: Layers and project layout of a Salam API project: services, store, config.salam, migrations, W360 to W373 | Lesson
description: How a Salam API project (type = "api") is laid out: routes, services, store, models, lib, config.salam with api.ConfigFromEnv and env_prefix, Start, Ready and Stop, shared state behind a lock, salam migrate, the placement warnings W360 to W367 and W373, the size warnings W368 to W370 with [lint] max_handler, max_routes and max_func, and salam fix --structure for an old backend.
keywords:
lead: An API project has one shape. Each kind of code has one folder, so a person or a program that opens a project knows at once where the handlers, the business rules, the database code and the settings are. The compiler keeps the code in its folder: a database import in a handler, a request in a service or a global counter in a rule is reported with the file, the line and what to do. This lesson walks the folders, the start of the server, the settings, migrations and every placement and size check.
---

## One shape for every backend {#why}

An old backend is often one file with a router, handlers that build JSON by hand, queries inside handlers and `os.Env` calls everywhere. It works until a second person needs to find something. An API project (`type = "api"` in `salam.toml`) fixes the places instead: the route table is a folder, the rules of the business are another, and the only code that touches a database or a file is a third. The same names work in English and in Persian, and [the first lesson](/learn/api-start/) shows the project in use. This lesson is about where each piece lives and how the compiler checks it.

## The folders {#tree}

`salam init --type=api shop` writes a project with every layer, and it builds and runs as it is (add `--rpc` for an `rpc/` folder, `--lang=fa` for a Persian project). This is what it creates:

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
  routes/sessions/index.salam
  middleware/auth.salam
  services/users.salam
  store/users.salam
  locales/en.toml
  locales/fa.toml
  migrations/001_users.sql
  migrations/001_users.down.sql
  tests/users_test.salam
  README.md
```

| folder or file | holds                                                                               |
| -------------- | ----------------------------------------------------------------------------------- |
| `main.salam`   | `Start`, `Ready` and `Stop`; no handlers                                            |
| `config.salam` | `pub struct Config`: the typed settings read from the environment                   |
| `types/`       | validated value types (`Email`, `UserId`)                                           |
| `inputs/`      | what a client sends, one struct per call                                            |
| `outputs/`     | what a client gets back                                                             |
| `models/`      | what the program keeps (rows, sessions), never sent as they are                     |
| `routes/`      | HTTP: one file per path, one func per method                                        |
| `rpc/`         | gRPC and JSON-RPC: one service per file (optional)                                  |
| `middleware/`  | guards and hooks, wired in `salam.toml` ([previous lesson](/learn/api-middleware/)) |
| `services/`    | the rules of the business                                                           |
| `store/`       | the only code that touches a database, redis or files                               |
| `locales/`     | texts and labels, one file per language                                             |
| `migrations/`  | numbered SQL steps                                                                  |
| `lib/`         | plain helpers, included where they are used                                         |
| `tests/`       | tests that call the API in process                                                  |
| `public/`      | files served as they are (optional)                                                 |

Only `routes/` or `rpc/` is required; leave out a folder you do not need. Folder names stay ASCII in a Persian project, as `pages/` does in a page project. Each source file is read in its own language: a first line `// lang: en` or `// زبان: فارسی` says which, and a file without that line takes the language of `main.salam`. The Persian starter writes the line in every file, but a project whose files were written without it builds and runs the same.

## How the folders join the program {#joining}

- **Data folders** (`types/`, `inputs/`, `outputs/`, `models/`) join the entry program. Code writes `CreateUser` and `Email`, not `inputs.CreateUser`. A name declared twice across these folders is an error. The compiler reports it as a plain redefinition and points at one of the two files: copying `outputs/users.salam` to `outputs/copy.salam` printed `error[E001]: redefinition of 'UserView'` at `outputs/users.salam:1:5`, and the same for `SessionView`.
- **`services/` is one package** `services` and **`store/` is one package** `store`, spread over their files the way `std/net/http` is one package `http`. A file in these folders has no `package` line; the folder decides it. Code calls `services.Find(id)` and `store.Open()` from any folder. A func without `pub` is private to its folder, and the file order rule of Salam still applies: imports, includes, globals, types, private funcs, then `pub` funcs.
- **`lib/` is included**, file by file, with `include NAME "PATH"` after the imports. A file of `lib/` starts with its own `package` line:

```
package slug

import str

pub func Make(text: str): str:
    ret str.Replace(str.Lower(text), " ", "-")
end
```

```
import crypto
import str

include slug "../lib/slug.salam"

func view(u: User): UserView:
    ret UserView { id = u.id, name = u.name, email = u.email }
end

pub func Handle(name: str): str:
    ret slug.Make(name)
end
```

The first file is `lib/slug.salam`, the second the start of `services/users.salam` of a copy of the starter, which checked clean. A route file reaches `lib/` from the project root with `include page "@/lib/page.salam"` (the `blog` test project of the compiler does). An included file does not see `config`; give it the value as a parameter.

## The direction of use {#direction}

The design is a one-way street. A folder may use the folders below it in this table and nothing above:

| folder               | may use                                                  |
| -------------------- | -------------------------------------------------------- |
| `routes/`, `rpc/`    | `services`, `store`, inputs, outputs, models, types, lib |
| `middleware/`        | `services`, `store`, models, types, lib                  |
| `services/`          | `store`, inputs, models, types, lib                      |
| `store/`             | models, types, lib                                       |
| `outputs/`           | models, types                                            |
| `inputs/`, `models/` | types                                                    |
| `types/`             | lib                                                      |

A handler may call `store` directly, so a plain read needs no service in between; a rule of the business still belongs in `services/`. `services/` returns models, and turning a model into an output is the handler's job, so a service never depends on how a client sees the data. This is a convention the compiler checks only where a break would put a thing in the wrong place: a database in a handler, a request in a service, code in a data folder, shared state outside `store/`. Those are the placement warnings below. It does not follow every call between your own folders: in a copy of the starter, `store/users.salam` calling `services.Find` compiled with no message. Read the table as a rule to keep, and let review catch the rest.

## config.salam: settings from the environment {#config}

Everything a deployment changes (a database address, a secret, a number of days) is a field of `Config`, and nowhere else reads the environment. The struct is the settings document; its fields have types and defaults, and its `rule`s check them together:

```
pub struct Config:
    pub database_url: str = ""
    pub jwt_secret: str = ""
    pub session_days: int = 30
    pub origins: Vector<str> = Vector {}
    rule allornone(database_url, jwt_secret)
end
```

- Each field is read from the variable named after it in upper case, after `env_prefix` from `[api]`. With `env_prefix = "SHOP_"` the fields above come from `SHOP_DATABASE_URL`, `SHOP_JWT_SECRET`, `SHOP_SESSION_DAYS` and `SHOP_ORIGINS`. A space, a dot or a dash in a name becomes `_`.
- A field keeps its default when its variable is not set. A list is split by commas (`SHOP_ORIGINS=a.com,b.com` gave two items) unless the value starts with `[`; objects and maps are read as JSON.
- The checks run once, at start. A failure stops the server before it listens, names every variable at fault, and exits with status 1.
- The value is the global `config`, read only, visible in `main.salam`, in handlers, services and every folder that joins the program.

With `main.salam` reading the config and a route that returns it, three runs of the same program:

```
$ ./conf
database:
days: 30
origins: 0
listening on http://127.0.0.1:40293

$ SHOP_DATABASE_URL=sqlite:a.db SHOP_JWT_SECRET=s SHOP_SESSION_DAYS=7 SHOP_ORIGINS=a.com,b.com ./conf
database: sqlite:a.db
days: 7
origins: 2
listening on http://127.0.0.1:40775

$ SHOP_SESSION_DAYS=many SHOP_DATABASE_URL=x ./conf
salam: configuration is not valid: SHOP_SESSION_DAYS has the wrong type; SHOP_DATABASE_URL can only be sent together with jwt_secret
```

The second error is the `allornone` rule: a database address without a secret is refused. A missing field that has no default is reported as `SHOP_NAME is required` in the same message.

The same function is public as `api.ConfigFromEnv(prefix, out, required)` for programs that are not projects. It reads the fields the same way and throws one `InvalidArgument` error with the whole list.

Reading the environment anywhere else is warning W367 (below), so a deployment has one list of what it can set. `salam fix --structure` moves existing `os.Env` reads into `Config` for you (see the end of the lesson).

## main.salam: Start, Ready and Stop {#main}

`main.salam` holds no handler. It may define three funcs, and the generated program calls them:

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

- **`Start`** runs once, after `config` is filled and before the server listens: open the database, start the log writer, warm a cache. It may be marked `throw`; when it throws, the program prints the error and exits with status 1 and never listens (example below).
- **`Ready`** answers `/_ready` (the previous lesson): 200 when it returns `true`, 503 when not, and always 200 when the project has no `Ready`. With the config above and no database address, `/_ready` answered 503; with one, 200. Keep it cheap, since a balancer calls it often.
- **`Stop`** runs when the process gets SIGTERM or SIGINT: the server stops taking connections, lets the running calls finish, then calls `Stop` (close the database, flush the log). After `kill -TERM` the program above printed `bye`.

A `Start` marked `throw` that throws `api.Fail(503, "unavailable")` when `database_url` is empty:

```
pub func Start() throw:
    if config.database_url == "":
        throw api.Fail(503, "unavailable")
    end
    println "database:", config.database_url
end
```

```
$ ./conf2
salam: Start failed: unavailable
```

The generated `main` fills `config`, calls `Start`, registers the routes and services, reads `PORT` and `HOST` from the environment (when `PORT` is not set the port of `[api] port` is used, else 8080; `PORT=0` picks a free port; with `port = 18765` the program printed `listening on http://127.0.0.1:18765`), prints `listening on http://HOST:PORT` and serves. A project may write its own `func main` instead: `config` is filled before it runs (a program with `println config.greeting, config.retries` in its `main` and `DEMO_GREETING=salam` printed `salam 3`).

## store: the data, behind a lock {#store}

A server runs handlers on many threads, so anything the program keeps between calls is shared. `store/` is the one place for that: a database connection, a cache, a table in memory. The starter keeps its data in memory so that it needs no driver; this is the start of `store/users.salam`:

```
import str
import sync
import crypto

mut g_lock := sync.Mutex {}
mut g_users := Vector {} as Vector<User>
mut g_next := 1
mut g_sessions := HashMap {} as HashMap<str, int>
mut g_open := false

pub func Open():
    g_lock = sync.NewMutex()
    g_open = true
end

pub func Close():
    sync.Destroy(g_lock)
    g_open = false
end

pub func IsOpen(): bool:
    ret g_open
end
```

Every func that touches the state takes the lock (`sync.Lock(g_lock)` ... `sync.Unlock(g_lock)`), so two calls cannot change a list at the same moment. A service sees only the funcs (`store.List(name)`, `store.Find(id, user)`), and the rule of the business stays in `services/`:

```
pub func Remove(me: Session, id: UserId) throw:
    if me.user != id:
        throw api.Fail(403, "forbidden")
    end
    if not store.Remove(id):
        throw api.Fail(404, "user_not_found")
    end
end
```

and the handler asks for the typed input, calls the service and returns:

```
pub func Delete(req: Request) throw:
    args := try req.Input() as UserRef
    me := req.Auth() as Session
    try services.Remove(me, args.id)
end
```

Called through the running starter, the layers look like this from outside:

```
$ curl -si -X POST -H 'Content-Type: application/json' -d '{"name":"Sara","email":"sara@example.com","password":"salam-salam-1"}' localhost:PORT/users
HTTP/1.1 201 Created
Content-Length: 49
Content-Type: application/json
X-Request-Id: 8af4d5ad-1

{"id":1,"name":"Sara","email":"sara@example.com"}

$ curl -si -X DELETE localhost:PORT/users/1 | head -1
HTTP/1.1 401 Unauthorized
```

The model `User` has a `password_hash`; the output `UserView` has not, so the hash cannot be sent (W373 stops a field named like a secret in an output). Swapping the in-memory store for a database changes `store/` and `main.salam` and nothing else.

## Migrations {#migrations}

`migrations/NNN_name.sql` is an up step and `NNN_name.down.sql` undoes it. `salam migrate` runs them against a database, each step in its own transaction, and records them in a table `schema_migrations`:

```
$ salam migrate status --database=sqlite:app.db
pending: 001_users
salam migrate: 0 applied, 1 pending
$ salam migrate up --database=sqlite:app.db
ran 001_users
salam migrate: applied 1 step(s)
$ salam migrate status --database=sqlite:app.db
applied: 001_users
salam migrate: 1 applied, 0 pending
$ salam migrate down --database=sqlite:app.db
undone 001_users
$ salam new migration add_invoices
created migrations/002_add_invoices.sql
created migrations/002_add_invoices.down.sql
```

- `up` applies every pending step, `down` undoes the last applied one, `status` lists both. The command runs in the project folder, or takes it as an argument (`salam migrate status shop`).
- The database is `--database=URL`, else the variable that fills the `database_url` field of `Config` (`env_prefix` + `DATABASE_URL`, so `SHOP_DATABASE_URL`, or `DATABASE_URL` without a prefix), else the default of that field in `config.salam`. `sqlite:FILE`, `postgres://user:pass@host/db` and `mysql://user:pass@host/db` (also `mariadb://`) are understood. On MySQL and MariaDB a step that fails half way leaves a mark that stops the next `up`; see [the tools lesson](/learn/api-tools/#migrate). With none of them: `salam migrate: no database; set DATABASE_URL, give database_url a default in config.salam, or pass --database=URL`.
- The compiler does not link a database driver into your project. `salam migrate` writes and runs a small helper program that imports `db` and the driver, so sqlite needs `libsqlite3` where it runs. A password in the address is shown as `***` and never written into the helper.
- A step numbered below the last applied one is reported as skipped. A `down` for a step without its `.down.sql` is refused.
- The starter's store is in memory, so it does not run them. A store on a database applies the same files in `Start` with `std/db/migrate` (`db.AddMigration` for each pair, then `db.MigrateUp`).

## Placement warnings {#placement}

Placement is checked in a project (`type = "api"` with the entry `main.salam`). Each check reads a file by its own imports and declarations, and when it cannot be sure it stays quiet. The codes are warnings: `salam check` and `salam build` print them and still exit 0 in this release, and the next minor release is planned to make them errors, so fix them now. An import is judged by its std path, so a Persian import counts as the same package. The files of `lib/` are plain helpers, so only the rules that name the one place of a thing apply to them: W361, W366 and W367.

| code | fires when                                                                                                                                                                                                                                                                   |
| ---- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| W360 | a func named like a handler (`Get`, `Post`, `Put`, `Patch`, `Delete`) that takes a `Request` sits in `services/`, `store/`, `config.salam` or a data folder; or a func of `main.salam` takes a `Request`                                                                     |
| W361 | a file of `routes/`, `rpc/`, `middleware/`, `services/` or `lib/` imports `db` or a package under it                                                                                                                                                                         |
| W362 | a file of `services/` imports a protocol package (`net.http`, `net.router`, `net.websocket`, `grpc`, `rpc`, `graphql` and the like), or a func of it takes a `Request` or a `Response`. `net.api` is not a protocol here: services throw `api.Fail`                          |
| W363 | a file of `types/`, `inputs/`, `outputs/` or `models/` imports a package that does I/O, names `store.` or `services.`, or has a func that takes a `Request`                                                                                                                  |
| W364 | W362 for `store/`                                                                                                                                                                                                                                                            |
| W365 | a handler (or middleware) builds JSON by hand: a `+` chain with a value that is not a literal and a literal holding `{"` or `":`                                                                                                                                             |
| W366 | a top level `mut` outside `store/` and `main.salam`; `const` and plain `:=` globals are fine                                                                                                                                                                                 |
| W367 | `os.Env`, the built-in `env` or `getenv`, or a call of the `env` package anywhere but `config.salam`                                                                                                                                                                         |
| W373 | a field of an `outputs/` struct is named `password`, `token`, `secret`, `hash` or `key`, or ends in one (`password_hash`, `api_key`); `token` and `key` are allowed in an output whose name says it carries a credential (`Session`, `Token`, `Login`, `Auth`, `Credential`) |

Each of these was printed by `salam check .` on a project of a few lines. In every case `routes/ping.salam` is `pub func Get(req: Request): str` returning `req.Lang()` unless the example shows it.

**W360**, the same `Get` in `services/users.salam`:

```
warning[W360]: 'Get' belongs in routes/
 --> services/users.salam:1:5
  |
1 | pub func Get(req: Request): str:
  |     ^
  |
  = help: a handler answers one method of one path; move it to the file of routes/ named after its path, or to rpc/
```

**W361**, `routes/ping.salam` with `import db` and `ret db.QuoteLiteral(req.Lang())`:

```
warning[W361]: 'routes/ping.salam' uses 'db'; data access belongs in store/
 --> routes/ping.salam:1:8
  |
1 | import db
  |        ^
  |
  = help: move the queries to a func of store/ and call it as store.Name(...)
```

**W362**, `services/users.salam` with `pub func Lang(req: Request): str`:

```
warning[W362]: services/ uses 'Request'; protocols belong in routes/ and rpc/
 --> services/users.salam:1:5
  |
1 | pub func Lang(req: Request): str:
  |     ^
  |
  = help: take the values a rule needs as parameters; the handler reads them from the request
```

**W363**, `types/ids.salam` with a func that takes a `Request`:

```
warning[W363]: 'types/ids.salam' uses 'Request'; types, inputs, outputs and models hold data only
 --> types/ids.salam:3:5
  |
3 | pub func Who(req: Request): str:
  |     ^
  |
  = help: keep fields, rules and a check here; move the code that uses it to services/ or store/
```

**W364**, the same `Lang` in `store/users.salam`:

```
warning[W364]: store/ uses 'Request'; protocols belong in routes/ and rpc/
 --> store/users.salam:1:5
  |
1 | pub func Lang(req: Request): str:
  |     ^
  |
  = help: take plain values as parameters; the handler reads the request
```

**W365**, a handler that returns `str` built from JSON text:

```
pub func Get(req: Request): str:
    ret `{"lang":"` + req.Lang() + `"}`
end
```

```
warning[W365]: this JSON is built by hand; return an output
 --> routes/ping.salam:2:9
  |
2 |     ret `{"lang":"` + req.Lang() + `"}`
  |         ^
  |
  = help: declare a struct in outputs/ and return it; the answer is encoded for you, quotes and all
```

**W366**, `services/cache.salam` with a counter (`lib/count.salam` gives the same text with its own path):

```
mut hits := 0

pub func Hit(): int:
    hits++
    ret hits
end
```

```
warning[W366]: shared state 'hits' belongs in store/ (handlers run on many threads)
 --> services/cache.salam:1:1
  |
1 | mut hits := 0
  | ^
  |
  = help: move it to a file of store/ with the funcs that change it, behind a lock
```

**W367**, `services/keys.salam` reading the environment (for a file of `lib/` the help adds that `lib/` does not see `config`, so take the value as a parameter):

```
import os

pub func Key(): str:
    ret os.Env("API_KEY")
end
```

```
warning[W367]: 'Key' reads the environment; make it a field of Config
 --> services/keys.salam:4:9
  |
4 |     ret os.Env("API_KEY")
  |         ^
  |
  = help: add a field to Config in config.salam; it is read from the environment once at start, and code reads it from config
```

**W373**, an output with a `password` field:

```
warning[W373]: output 'UserView' has a field 'password'; outputs are sent to clients
 --> outputs/users.salam:3:9
  |
3 |     pub password: str
  |         ^
  |
  = help: leave the field out of the output; keep it in a model, which stays on the server
```

## Size limits {#size}

A handler that grows is a rule that has not found its service. Three warnings count statements (every statement of a block, also those inside an `if`, a loop or a lambda), and the limits are written in `[lint]`:

```
[lint]
max_handler = 30
max_routes = 5
max_func = 60
```

| code | key (default)      | fires when                                                                                                                                                                                      |
| ---- | ------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| W368 | `max_handler` (30) | a handler has more statements. A handler is a `pub` func of `routes/` named after a method whose first parameter is a `Request`, or a `pub` func of `rpc/` whose first parameter is a `Request` |
| W369 | `max_routes` (5)   | a file of `routes/` or `rpc/` has more handlers. A route file has at most five methods, so at the default it fires only for `rpc/`                                                              |
| W370 | `max_func` (60)    | a func of `services/` or `store/`, private ones too, has more statements                                                                                                                        |

With the limits lowered to 2, 1 and 2 in three small projects:

```
warning[W368]: this handler has 3 statements, more than 2
 --> routes/ping.salam:1:5
  |
1 | pub func Get(req: Request): str:
  |     ^
  |
  = help: move the rules to services/, or raise max_handler in [lint] of salam.toml

warning[W369]: 'routes/ping.salam' has 2 handlers, more than 1
 --> routes/ping.salam:1:1
  |
1 | pub func Get(req: Request): str:
  | ^
  |
  = help: split the file, or raise max_routes in [lint] of salam.toml

warning[W370]: 'Shout' has 3 statements, more than 2
 --> services/users.salam:1:5
  |
1 | pub func Shout(s: str): str:
  |     ^
  |
  = help: split it into smaller funcs, or raise max_func in [lint] of salam.toml
```

A limit must be a whole number of 1 or more. A size limit can be raised, not turned off: `max_handler = 0` or `max_handler = "x"` is an error (and fails `salam routes` too):

```
error: salam.toml: [lint] max_handler must be a whole number of 1 or more; a size limit can be raised, not turned off
 --> ./salam.toml:9:1
  |
9 | max_handler = 0
  | ^
  |
  = help: write a whole number above the default to raise the limit, or remove the key to keep the default
```

## Moving an old backend: salam fix --structure {#fix}

An old program that registers routes by hand with `router.Get(r, "/x/:id", h)` can be moved mechanically. `salam fix --structure` in an API project (or a project with a `main.salam` that uses `net/router`) writes each route as a file of `routes/`, turns `os.Env` reads into `Config` fields and sets `type = "api"`. This `main.salam` had two routes and one read:

```
import net.http
import net.router
import os

func hello(ctx: i64):
    http.Json(ctx, `{"hello":"` + os.Env("GREETING") + `"}`)
end

func user(ctx: i64):
    id := http.Param(ctx, "id")
    http.Json(ctx, `{"id":"` + id + `"}`)
end

func main:
    mut r := router.NewRouter()
    router.Get(r, "/hello", hello)
    router.Get(r, "/users/:id", user)
    mut s := http.NewServer(8081)
    http.Use(s, r)
    http.Run(s)
end
```

```
$ salam fix --structure .
moved GET /hello to routes/hello.salam
moved GET /users/:id to routes/users/[id].salam
removed func main: the generated main reads salam.toml and serves the routes
the funcs and consts that the handlers use stay in main.salam; route files reach them by name
set [project] type = "api" in salam.toml
set [api] port = 8081 in salam.toml
read GREETING from the Config field 'greeting' in routes/hello.salam
run 'salam check .' to confirm the project still builds
```

The result is `config.salam` with `pub struct Config:` and `pub greeting: str = ""`, an empty `main.salam`, and two route files. Each handler is moved in as a `Get` that calls `req.Raw()` for the raw request, which is always possible, so the old code keeps working and gets typed one handler at a time:

```
import net.http

pub func Get(req: Request):
    ctx := req.Raw()
    http.Json(ctx, `{"hello":"` + config.greeting + `"}`)
end
```

```
$ salam routes
GET    /hello        - -> -   -
GET    /users/:id    - -> -   -
$ salam check .
[2026-12-18 20:45:08][DRIVER][WARN] W365: this JSON is built by hand; return an output (routes/hello.salam:5:20)
  help: declare a struct in outputs/ and return it; the answer is encoded for you, quotes and all
[2026-12-18 20:45:08][DRIVER][WARN] W365: this JSON is built by hand; return an output (routes/users/[id].salam:6:20)
  help: declare a struct in outputs/ and return it; the answer is encoded for you, quotes and all
main.salam: no errors
```

Run it twice and it says `nothing to move: routes and settings are already in their folders`. The warnings left over (W365 here, one per hand-built answer) are your list of what to type next. Because this project has an empty `main.salam`, the warnings print as log lines, as above; a project whose `main.salam` has code prints them in the boxed form of the other examples. A `os.Env` read stays, with the reason printed, when it is in `config.salam` itself, in an included file, outside a func, after the program changes the environment (`env.Set`, `env.LoadDotEnv`), or when `config` or `Config` is already a name in the project. A route registered somewhere other than `main` (for example `Static`) is listed as `kept`, with the reason.

## Writing the files for you {#scaffolds}

`salam new` writes a starter file in the right folder, in the project's language ([the tools lesson](/learn/api-tools/) covers the rest of the commands):

```
salam new route orders/[id]       routes/orders/[id].salam
salam new input CreateOrder       inputs/create_order.salam
salam new output OrderView        outputs/order_view.salam
salam new type Sku                types/sku.salam
salam new model Invoice           models/invoice.salam
salam new middleware audit        middleware/audit.salam
salam new service billing         services/billing.salam
salam new migration add_invoices  migrations/002_add_invoices.sql and .down.sql
salam new locale ar               locales/ar.toml
salam new rpc Orders              rpc/orders.salam (a Ping method)
```

Each line was run in a copy of the starter, and the project still checked (a new locale starts with warnings W371 for the keys it lacks, see [the errors lesson](/learn/api-errors/)).

## Common mistakes {#mistakes}

- **A database call in a handler.** W361. Write the query in a func of `store/` and call `store.Name(...)`.
- **Passing the `Request` down.** A service that takes a `Request` is W362. The handler reads the values and passes plain parameters.
- **A global counter or cache in a service.** W366. Handlers run on many threads; keep state in `store/` behind a lock.
- **Reading `os.Env` where it is needed.** W367. Add a field to `Config` and read `config.field`; a file of `lib/` takes it as a parameter.
- **Hand-built JSON.** W365. Return an output; quotes in a value then cannot break the answer.
- **A password field in an output.** W373. Keep it in the model.
- **Raising a limit to silence W368.** Possible in `[lint]`, but a long handler usually holds a rule that wants a service.
- **Waiting for the warnings to become errors.** They are warnings in this release and are planned to turn into errors in the next minor one.

## Summary {#summary}

| thing                         | where                                           | check                 |
| ----------------------------- | ----------------------------------------------- | --------------------- |
| handler                       | `routes/`, `rpc/`                               | W360, W368, W369      |
| business rule                 | `services/` (package `services`)                | W362, W370            |
| database, files, shared state | `store/` (package `store`)                      | W361, W364, W366      |
| data shapes                   | `types/`, `inputs/`, `outputs/`, `models/`      | W363, W373            |
| JSON                          | an output struct                                | W365                  |
| settings                      | `config.salam` and `[api] env_prefix`           | W367                  |
| start and stop                | `main.salam`: `Start`, `Ready`, `Stop`          | W360                  |
| helpers                       | `lib/`, `include`                               | W361, W366, W367      |
| schema                        | `migrations/`, `salam migrate up\|down\|status` |                       |
| limits                        | `[lint] max_handler, max_routes, max_func`      | a number of 1 or more |
| an old backend                | `salam fix --structure`                         |                       |

The next lesson, [protocols and formats](/learn/api-protocols/), shows how the same handlers answer over JSON, MessagePack, XML, gRPC and JSON-RPC.
