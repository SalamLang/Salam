---
title: Middleware, auth and the settings every call shares
part: API projects
summary: Guard, Before, After and OnError in the middleware folder, wiring them in salam.toml, req.Auth() as T, salam routes, and the built-in behaviour of every call: rate limit, CORS, security headers, request id, access log, body limit, timeout, ETag, compression and the operations routes
seo_title: Middleware and auth in Salam API projects: Guard, Before, After, OnError, rate limit, CORS and compression | Lesson
description: Middleware in the Salam programming language for API projects (type = "api"): the middleware folder, Guard and req.Auth() as T, Before, After and OnError, the [middleware] table of salam.toml with "-name", salam routes, the errors E361, E365, E366 and E374, and the shared settings: [api.rate_limit], cors, secure_headers, request_id, access_log, body_limit, timeout, etag, [api.compression] and /_health, /_ready and /_metrics.
keywords:
lead: Some work belongs to many calls at once: who is calling, how often they may call, what every answer carries. In an API project this work does not sit in the handlers. It is either a middleware, a small file of the middleware folder that you wire to paths in salam.toml, or a setting that the runtime already applies to every call. This lesson shows both: the four hooks, the order they run in, the checks that stop a guard from being lost, and each built-in behaviour with the request that proves it.
---

## Two kinds of shared work {#why}

A handler answers one method of one path (see [the routes lesson](/learn/api-routes/)). Everything around it falls into two groups:

- **Middleware** is code you write: a sign-in check, an audit line, a change to an error answer. One file in `middleware/` per middleware, and a table in `salam.toml` says which calls use it. The compiler knows the table, so `salam routes` can print who reaches what.
- **Settings** are behaviour every call shares and that needs no code: CORS, security headers, the request id, the access log, the body limit, the timeout, ETag, compression and the rate limit. They live in `[api]` and its tables, with safe defaults.

Every example below is one small project, `notes`, which was built and called with `curl`. The output shown is what it printed; only the `Server`, `X-Powered-By` and `Connection` header lines are left out. The project has `type = "api"`, a `main.salam` with a `Start` func, and these files (the other lessons of this part explain `inputs/`, `outputs/` and `services/`):

```
notes/
  salam.toml
  main.salam
  models/session.salam
  inputs/notes.salam
  outputs/notes.salam
  middleware/auth.salam
  middleware/admin_only.salam
  middleware/require_client.salam
  middleware/audit.salam
  middleware/errors.salam
  routes/notes/index.salam
  routes/admin/stats.salam
  routes/report.salam
  routes/slow.salam
  services/sessions.salam
```

## The middleware folder {#files}

A middleware file is named after the middleware: `middleware/auth.salam` is `auth` in the table. It may define up to four `pub` funcs, each with a fixed name and signature, plus private helpers (a func without `pub`). Nothing else is allowed in the file.

| func      | signature                                      | runs                                                                                    |
| --------- | ---------------------------------------------- | --------------------------------------------------------------------------------------- |
| `Guard`   | `Guard(req: Request): T throw`                 | before the handler; returns who is calling, as a value of type `T`, or throws to refuse |
| `Before`  | `Before(req: Request)` (may be marked `throw`) | before the handler and after the guards; throws to stop the call                        |
| `After`   | `After(req: Request, res &: Response)`         | after the handler, and also after an error; may set headers                             |
| `OnError` | `OnError(req: Request, p &: Problem)`          | when the answer is an error; may change it or add keys                                  |

A file may define any of the four. A file that defines `Before` and `After` together is normal (a timer, for example). The first parameter must be `req: Request`; a hook that has another shape is error E361 (see the checks below). A parameter you do not use must start with `_`, as in `_req`, or the compiler reports it as unused (E062).

## Guard: who is calling {#guard}

A guard reads the request and returns a value that describes the caller, or throws. It is where authentication lives. Here the session type is a plain struct of `models/`, and the guard turns the `Authorization` header into one:

```
pub struct Session:
    pub user: str
    pub admin: bool = false
end

pub struct Admin:
    pub user: str
end
```

```
pub func Guard(req: Request): Session throw:
    ret try services.SessionFromToken(req.Header("Authorization"))
end
```

```
pub func SessionFromToken(header: str): Session throw:
    if header == "Bearer ada":
        ret Session { user = "ada" }
    end
    if header == "Bearer root":
        ret Session { user = "root", admin = true }
    end
    throw api.Fail(401, "unauthorized")
end
```

The first file is `middleware/auth.salam`, the second `services/sessions.salam`. (A real project verifies a signed token there, as the `authapi` test project of the compiler does with `jwt`; two fixed tokens keep this lesson short.) A handler that comes after the guard in the chain reads the result with `req.Auth() as Session`:

```
pub func Post(req: Request): NoteView throw:
    args := try req.Input() as NewNote
    me := req.Auth() as Session
    req.SetStatus(201)
    ret NoteView { id = 2, text = args.text, by = me.user }
end
```

The type after `as` is the key: `req.Auth() as Session` returns what the guard that returns `Session` produced. A guard with no `throw` mark cannot refuse a call. A guard may also call `req.SetLang(lang)` to answer in the language of the signed-in user.

When a guard throws, the handler does not run. A thrown `api.Fail(401, "unauthorized")` becomes the error answer with that status. A guard that throws any other error answers 401, or 403 for a permission error, as the status table of [the errors lesson](/learn/api-errors/) says. Called without a token:

```
$ curl -si -X POST -H 'Content-Type: application/json' -d '{"text":"x"}' localhost:PORT/notes
HTTP/1.1 401 Unauthorized
Content-Length: 171
Content-Type: application/json
X-Request-Id: 8ade71ea-2
Content-Language: en
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
Referrer-Policy: no-referrer
Vary: Accept-Encoding

{"error":{"status":401,"code":"unauthorized","lang":"en","message":"Sign in to continue","request_id":"8ade71ea-2","help":"https://notes.example.com/errors/unauthorized"}}
```

The `help` key comes from the `OnError` middleware shown below.

## A guard that builds on an earlier one {#chain}

A second guard may read what an earlier guard of the same chain returned. `admin_only` reads the `Session` of `auth` and returns an `Admin`:

```
pub func Guard(req: Request): Admin throw:
    s := req.Auth() as Session
    if not s.admin:
        throw api.Fail(403, "forbidden")
    end
    ret Admin { user = s.user }
end
```

A handler or an `After` later in the chain reads it with `req.Auth() as Admin`. Each guard keeps its own value under its own type, so the chain `auth, admin_only` gives the handler both a `Session` and an `Admin`. The compiler checks that the guard you read from exists earlier in the chain (E366, below), so the order in `salam.toml` is part of the program.

## Before, After and OnError {#before-after}

`Before` runs after the guards and before the handler. It returns nothing; it either lets the call go on or throws to stop it:

```
pub func Before(req: Request) throw:
    if req.Header("X-Client") == "":
        throw api.Fail(400, "invalid_request")
    end
end
```

`After` runs when the handler is done. It gets the `Response` by reference, can read the status with `res.Status()` and set headers with `res.SetHeader(name, value)`. It also runs after an error answer, and then a guard that never ran has left its type empty, so check the status first:

```
pub func After(req: Request, res &: Response):
    admin := req.Auth() as Admin
    if res.Status() == 200:
        res.SetHeader("X-Audited-By", admin.user)
    end
end
```

Without the `if`, a user who is signed in but not an admin gets a 403 and the header `X-Audited-By` with an empty value, because `admin_only` threw before it produced an `Admin`. This is what a call as `ada` and as `root` shows with the code above:

```
$ curl -si -H 'Authorization: Bearer ada' localhost:PORT/admin/stats | head -1
HTTP/1.1 403 Forbidden
$ curl -si -H 'Authorization: Bearer root' localhost:PORT/admin/stats
HTTP/1.1 200 OK
Content-Length: 11
Content-Type: application/json
X-Request-Id: 8ade71ea-5
Content-Language: en
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
Referrer-Policy: no-referrer
ETag: W/"b-3dd3f65a02ab6570"
Vary: Accept-Encoding
X-Audited-By: root

{"notes":2}
```

`OnError` runs for every error answer of the calls it is wired to, before the answer is written. It receives the answer as a `Problem` with `status`, `code`, `message`, `lang`, `request_id` and `fields`. It may change any of them, and `p.Set(name, value)` adds a string key next to `code` and `message`:

```
pub func OnError(_req: Request, p &: Problem):
    p.Set("help", "https://notes.example.com/errors/" + p.code)
end
```

That is where the `help` key of the 401 above comes from. Wired to `"/admin"` only, it would change only the errors under `/admin`. The built-in errors of the runtime (a 429 from the rate limit, a 413 from the body limit, a 415) go through it as well.

## Wiring: the middleware table {#wiring}

Which calls use which middleware is written once, in `salam.toml`. A file of `middleware/` that no key mentions never runs.

```
[middleware]
"*" = ["rate_limit", "errors"]
"/notes" = ["auth"]
"GET /notes" = ["-auth"]
"POST /notes" = ["require_client"]
"/admin" = ["auth", "admin_only", "audit"]
```

- **Keys.** `"*"` is every call. `"/admin"` is that path and every path below it. `"POST /notes"` is one method of one path. A key may name a route with its parameters, written `"/users/:id"` or `"/users/[id]"` (`salam routes` prints the first form). `"rpc:Users"` is a service of `rpc/` and `"rpc:Users.DeleteUser"` one of its methods.
- **Lists add up** from the most general key to the most specific, in the order written. `POST /notes` gets `rate_limit` and `errors` from `"*"`, `auth` from `"/notes"` and `require_client` from its own key.
- **A name that starts with `-` removes** one that a more general key added. `"GET /notes" = ["-auth"]` makes the list of notes public under a protected `/notes`.
- `rate_limit` is built in: it has no file and is configured in `[api.rate_limit]` (see below). A project file may not use that name.

The order of one call is fixed: first the **guards** of the chain, then the **Before** funcs, then the handler, then the **After** funcs in the reverse order; the **OnError** funcs run in the order of the chain if the answer is an error. A small project (`order`) with `"*" = ["first", "gate", "second"]`, where `first` and `second` each have a `Before` and an `After` and `gate` has a `Guard`, printed this for one call to `/ping`:

```
gate: guard
first: before
second: before
handler
second: after
first: after
```

The guard ran first although `gate` is second in the list, because all guards come before all `Before` funcs.

## salam routes: who can reach what {#routes}

`salam routes` prints every call with its input, its output and its chain. It is the table to read in a review or an audit, and it runs without building:

```
$ salam routes
GET    /admin/stats    -       -> Stats      rate_limit, errors, auth, admin_only, audit
GET    /notes          -       -> NoteView   rate_limit, errors
POST   /notes          NewNote -> NoteView   rate_limit, errors, auth, require_client
GET    /report         -       -> Report     rate_limit, errors
GET    /slow           -       -> Report     rate_limit, errors
```

Read the chain left to right as the order the guards and the `Before` funcs run in. `GET /notes` has no `auth` because of the `-auth` key. A service of `rpc/` is listed with the word `rpc` in the method column and the same chain (the test project `rpc` of the compiler has `"rpc:Users" = ["auth"]` and `"rpc:Users.Ping" = ["-auth"]`, and its table shows `Users.Ping` with no `auth`). The files of `public/` go through the same table: `"*"` covers them, a key such as `"/private"` covers one folder, and `salam routes` lists them as `GET /files/:id/*  -> public/` with their chain.

## What the compiler checks {#checks}

A guard that silently stops guarding is the worst bug of an API, so the table is checked against the files and the routes. All of these are errors; each output below was printed by `salam check .` on a copy of the project with one change.

**E374**: a name in `[middleware]` with no file and no built-in of that name.

```
[middleware]
"/notes" = ["auth", "logger"]
```

```
error[E374]: middleware 'logger' does not exist
 --> ./salam.toml:10:1
   |
10 | "/notes" = ["auth", "logger"]
   | ^
   |
   = help: add middleware/logger.salam, or use a built-in: rate_limit
```

**E374** again: a key that matches no route and no service. A renamed route cannot lose its guard without a word.

```
error[E374]: 'GET /nowhere' in [middleware] matches no route or service
 --> ./salam.toml:11:1
   |
11 | "GET /nowhere" = ["audit"]
   | ^
   |
   = help: fix the key or remove it; a renamed route keeps its middleware only when the key follows it
```

**E374** a third time: a file named like a built-in, here `middleware/rate_limit.salam`.

```
error[E374]: middleware/rate_limit.salam uses the name of a built-in middleware
 --> middleware/rate_limit.salam:1:1
  |
1 | pub func Guard(req: Request): Session throw:
  | ^
  |
  = help: rename the file; rate_limit is set in [api.rate_limit] of salam.toml
```

**E365**: a public func other than the four hooks in a middleware file. Shared code belongs in `services/` or `lib/`.

```
pub func Report():
    println "report"
end
```

```
error[E365]: a middleware may define only Guard, Before, After and OnError; move 'Report'
 --> middleware/audit.salam:8:5
  |
8 | pub func Report():
  |     ^
  |
  = help: put shared code in services/ or lib/; a private helper func without 'pub' may stay
```

**E366**: `req.Auth() as T` with no guard returning `T` earlier in the chain. It is raised in a handler (when the `"/notes" = ["auth"]` key is removed, so `POST /notes` has no guard) and in a guard that reads a type no earlier guard returns (when `"/admin"` lists `admin_only` without `auth`):

```
error[E366]: req.Auth() as Session needs a Guard in this chain that returns Session
 --> routes/notes/index.salam:7:11
  |
7 |     me := req.Auth() as Session
  |           ^
  |
  = help: wire a middleware whose Guard returns Session before it, in [middleware] of salam.toml
```

```
error[E366]: req.Auth() as Session needs a Guard in this chain that returns Session
 --> middleware/admin_only.salam:2:10
  |
2 |     s := req.Auth() as Session
  |          ^
  |
  = help: wire a middleware whose Guard returns Session before it, in [middleware] of salam.toml
```

**E361**: a hook with the wrong signature. A guard without `req` prints (an E366 may follow, because the guard no longer counts):

```
error[E361]: a Guard takes one parameter, req: Request, and returns who is calling
 --> middleware/auth.salam:1:5
  |
1 | pub func Guard(): Session throw:
  |     ^
  |
  = help: a middleware hook has a fixed signature; see the middleware section of docs/design/API_SHAPE.md
```

The other three hooks have their own text: `a Before takes one parameter, req: Request`, `an After takes req: Request and res &: Response` and `an OnError takes req: Request and p &: Problem`.

## Settings instead of middleware {#settings}

The behaviour that every call shares is a setting, not a middleware. The runtime applies it to routes, to the files of `public/` and to calls of `rpc/` alike. This is the part of `salam.toml` the next sections use, with the values of the `notes` project:

```
[api]
cors = ["https://notes.example.com"]
body_limit = "1kb"
timeout = "1s"
access_log = true

[api.rate_limit]
requests = 100
per = "1m"

[api.compression]
min_size = "1kb"
skip = ["/slow"]

[api.ops]
metrics = "/_metrics"
```

The defaults are the safe ones. A project that writes nothing gets: CORS closed, security headers on, request ids on, the access log on, a 1 MB body limit, a 10 MB upload limit, a 30 second timeout, ETags on, compression on, 60 calls per minute per client, and `/_health`, `/_ready` and `/_docs` served. Each of `access_log`, `secure_headers`, `request_id` and `etag` can be set to `false`, and `compression.enabled = false` turns compression off; each one was tried in a build of `notes` and the header, the log line or the encoding was gone.

| setting             | default                           | effect                                                        |
| ------------------- | --------------------------------- | ------------------------------------------------------------- |
| `cors`              | `[]`                              | origins that may call from a browser; empty keeps CORS closed |
| `secure_headers`    | `true`                            | three safety headers on every answer                          |
| `request_id`        | `true`                            | an id per call, sent as `X-Request-Id`                        |
| `access_log`        | `true`                            | one log line per call                                         |
| `body_limit`        | `"1mb"`                           | largest request body; above it is 413                         |
| `upload_limit`      | `"10mb"`                          | largest file of a multipart upload                            |
| `timeout`           | `"30s"`                           | deadline of a call; after it the answer is 504                |
| `etag`              | `true`                            | weak ETag on GET answers, 304 for a match                     |
| `[api.rate_limit]`  | `60` per `"1m"`, `by = "client"`  | 429 above the limit                                           |
| `[api.compression]` | on, `min_size = "1kb"`            | Brotli, Zstandard or gzip by `Accept-Encoding`                |
| `[api.ops]`         | `/_health`, `/_ready`, no metrics | paths of the operations routes                                |

## Rate limit {#rate-limit}

`rate_limit` is the one built-in middleware. Name it in `[middleware]` where you want it (the starter project of `salam init --type=api` has `"*" = ["rate_limit"]`) and set the numbers in its table:

```
[api.rate_limit]
requests = 5
per = "1m"
by = "client"
```

`requests` is the number of calls one key may make in one window of length `per` (`"30s"`, `"1m"`). The windows are fixed: they are cut from the clock, not from the first call. `by = "client"` counts per client address; `by = "user"` counts per `Authorization` value and falls back to the address when the header is missing. A value of `requests = 0` turns the check off. With the limit at 5, seven calls to `GET /notes` in a row answered:

```
200
200
200
200
200
429
429
```

```
$ curl -si localhost:PORT/notes
HTTP/1.1 429 Too Many Requests
Content-Length: 196
Content-Type: application/json
X-Request-Id: 8ae0b68f-c
Retry-After: 4
Content-Language: en
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
Referrer-Policy: no-referrer
Vary: Accept-Encoding

{"error":{"status":429,"code":"too_many_requests","lang":"en","message":"Too many requests; try again later","request_id":"8ae0b68f-c","help":"https://notes.example.com/errors/too_many_requests"}}
```

`Retry-After` is the number of seconds until the window ends. The counts are kept in memory of one process: with several copies of a server behind a balancer, each counts for itself. The operations routes (below) are not counted.

## CORS {#cors}

CORS is closed by default: no answer carries `Access-Control-Allow-Origin`. List the origins that may call from a browser, or `"*"` for any:

```
[api]
cors = ["https://notes.example.com"]
```

```
$ curl -si -H 'Origin: https://notes.example.com' localhost:PORT/notes | grep -i "access-control\|vary\|HTTP"
HTTP/1.1 200 OK
Access-Control-Allow-Origin: https://notes.example.com
Vary: Origin, Accept-Encoding
$ curl -si -H 'Origin: https://evil.example.com' localhost:PORT/notes | grep -i "access-control\|vary\|HTTP"
HTTP/1.1 200 OK
Vary: Accept-Encoding
```

A listed origin is echoed back with `Vary: Origin`; any other origin gets nothing, and the browser refuses the answer. An `OPTIONS` request to a path answers 204 with an `Allow` header that lists the methods of the path (`Allow: GET, HEAD, POST, OPTIONS` for `/notes`), and a method the path does not have answers 405 with the same header.

## Security headers and the request id {#headers}

With `secure_headers = true` (the default) every answer that the runtime writes carries three headers, which you can see in every output of this lesson:

| header                   | value         |
| ------------------------ | ------------- |
| `X-Content-Type-Options` | `nosniff`     |
| `X-Frame-Options`        | `DENY`        |
| `Referrer-Policy`        | `no-referrer` |

Set `secure_headers = false` only when a proxy in front adds its own. `request_id = true` gives every call an id that is sent back as `X-Request-Id`, written into error answers as `request_id` and into the access log, and read by a handler with `req.Id()`. A client may send its own id, and the server keeps it when it has 1 to 64 characters from letters, digits, `-`, `.` and `_`; any other value is replaced by a generated one (a per-process prefix and a counter, such as `8ade71ea-2`). So one id can follow a call through a proxy, this server and the logs.

## Access log {#access-log}

`access_log = true` (the default) writes one line per call through `std/log`: method, path, status, milliseconds, id and language. This is the log of the calls above, including the one that timed out:

```
2026-12-18 20:36:03 [INFO] api method=GET path=/notes status=200 ms=0 id=8ade71ea-1 lang=en
2026-12-18 20:36:03 [INFO] api method=POST path=/notes status=401 ms=0 id=8ade71ea-2 lang=en
2026-12-18 20:36:03 [INFO] api method=POST path=/notes status=201 ms=0 id=8ade71ea-3 lang=en
2026-12-18 20:40:40 [INFO] api method=GET path=/slow status=504 ms=1500 id=8ae2a4e3-7 lang=en
```

A server that handles many calls should call `log.StartAsync` in `Start` so the write stays off the call. A call of `rpc/` is logged with `method=RPC`, the method name and the protocol.

## Body limit and timeout {#limits}

`body_limit` caps the request body that `req.Input()` reads; a larger body is answered 413 `body_too_large` and the handler never sees it. The cap counts the decoded size, so a small compressed body cannot grow past it. Sizes are strings: `"512kb"`, `"1mb"`. With `body_limit = "1kb"`, a 2000 byte text in `POST /notes` answers:

```
HTTP/1.1 413 Content Too Large
Content-Length: 185
Content-Type: application/json
X-Request-Id: 8ae0b68f-2
Content-Language: en
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
Referrer-Policy: no-referrer
Vary: Accept-Encoding

{"error":{"status":413,"code":"body_too_large","lang":"en","message":"The request body is too large","request_id":"8ae0b68f-2","help":"https://notes.example.com/errors/body_too_large"}}
```

A body of the wrong type is 415 `unsupported_media_type`. File uploads have their own cap, `upload_limit`, which is added to `body_limit` for a multipart body (see [the protocols lesson](/learn/api-protocols/)).

`timeout` gives each call a deadline. The handler is not killed: a running handler cannot be interrupted. Instead `req.Context()` is cancelled at the deadline so a long database query or client call can stop, and the answer becomes 504 `timeout` as soon as the handler reads, sends or returns after the deadline. An error thrown after the deadline keeps its own status. The route below sleeps 1500 ms under `timeout = "1s"`:

```
import sync

pub func Get(req: Request): Report:
    sync.SleepMs(1500)
    ret Report { text = req.Id() }
end
```

```
$ curl -si localhost:PORT/slow
HTTP/1.1 504 Gateway Timeout
Content-Length: 117
Content-Type: application/json
X-Request-Id: 8ae2a4e3-7
Content-Language: en
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
Referrer-Policy: no-referrer

{"error":{"status":504,"code":"timeout","lang":"en","message":"The request took too long","request_id":"8ae2a4e3-7"}}
```

The 504 took 1500 ms in the log above, since the handler had to finish first. Hand the context to the work you can stop (`req.Context()` is a `ctx.Context`) to make the answer come near the deadline.

## ETag and compression {#compression}

With `etag = true` every 200 answer to GET or HEAD gets a weak `ETag` of the encoded body, and a request whose `If-None-Match` matches (a list, `*` and `W/` tags are understood) gets 304 and no body. Using `GET /report`, which returns a text of 2000 bytes:

```
pub func Get(_req: Request): Report:
    ret Report { text = "note ".Repeat(400) }
end
```

```
$ curl -si -H 'If-None-Match: W/"7db-1567e80ee3f3742f"' localhost:PORT/report | head -3
HTTP/1.1 304 Not Modified
Content-Length: 0
Connection: keep-alive
```

Compression is on by default. The server picks the encoding from the `Accept-Encoding` header and its q values; when the client accepts several equally, the order of `encodings` decides (`br`, then `zstd`, then `gzip`). An answer carries `Vary: Accept-Encoding`. Only answers worth it are compressed: at least `min_size` bytes, of a compressible type (JSON, text, XML; MessagePack and protobuf are sent as they are), and not already encoded. Error answers are compressed too. The 2011 byte answer of `/report`, asked in four ways:

| Accept-Encoding | Content-Encoding | Content-Length |
| --------------- | ---------------- | -------------- |
| (none)          | (none)           | 2011           |
| `gzip`          | `gzip`           | 50             |
| `br, gzip`      | `br`             | 30             |
| `zstd`          | `zstd`           | 37             |

The text is very repetitive, so the sizes are far smaller than real data would give. Settings of the table:

```
[api.compression]
encodings = ["br", "gzip"]
min_size = "1kb"
skip = ["/report", "/exports/*"]
```

- `encodings` is the offer, in order of preference, from `br`, `zstd` and `gzip`. Empty means all three. `enabled = false` turns compression off: the same call with `Accept-Encoding: br` then got the plain 2011 bytes.
- `skip` lists paths that never compress: a path matches exactly, or as a prefix when it ends with `*`. With `skip = ["/report"]` the same call with `Accept-Encoding: br` got the plain 2011 bytes. An answer that holds a secret and also repeats what the client sent can leak the secret through its compressed size (the BREACH attack), so such a route belongs in `skip`.
- A request body sent with `Content-Encoding: gzip`, `br` or `zstd` is decoded before `req.Input()`. A gzip body `{"text":"zipped"}` to `POST /notes` answered 201 with `{"id":2,"text":"zipped","by":"ada"}`; an unknown encoding (`rot13`) answered 415.
- The files of `public/` get `.br`, `.zst` and `.gz` copies at `salam build` time and are served from them.

## Health, readiness and metrics {#ops}

Three routes answer without a file in `routes/`, outside the `prefix`, and they do not go through the middleware table or the rate limit:

| path        | answers                                                                                    |
| ----------- | ------------------------------------------------------------------------------------------ |
| `/_health`  | 200 `{"status":"ok"}` while the process runs                                               |
| `/_ready`   | 200 `{"status":"ready"}` when `Ready()` of `main.salam` is true (or it has none), else 503 |
| `/_metrics` | Prometheus text; off unless `[api.ops] metrics` names a path                               |

```
[api.ops]
health = "/_health"
ready = "/_ready"
metrics = "/_metrics"
```

Give a path an empty string to leave the route out. `/_ready` is for a load balancer or an orchestrator: it should say "not yet" while the database is still opening (the layers lesson shows `Ready`). The documents route `/_docs` is set by `[api] docs` (`""` turns it off). The metrics are counted per method, route pattern (`unmatched` for none) and status:

```
$ curl -s localhost:PORT/_metrics | head -5
# HELP api_requests_total Calls answered, by method, route and status.
# TYPE api_requests_total counter
api_requests_total{method="GET",route="/report",status="200"} 5
api_requests_total{method="GET",route="/report",status="429"} 1
api_requests_total{method="GET",route="/slow",status="429"} 1
```

The other series are `api_errors_total` (status 500 and above) and `api_request_duration_seconds`, a histogram with buckets from 5 ms to 10 s.

## Common mistakes {#mistakes}

- **Writing the guard and forgetting the key.** A file in `middleware/` with no key in `[middleware]` never runs, and nothing warns; `salam routes` shows the empty chain. Read that table after each change.
- **Reading `req.Auth()` in an `After` without a status check.** After an error the guard may not have run; the value is empty, not an error.
- **Putting shared code in a middleware file.** A public func besides the four hooks is E365. Put it in `services/`.
- **Using a custom code in `api.Fail` without a message.** A code that is not built in needs a text in `locales/` (error E371, see [the errors lesson](/learn/api-errors/)). The guards above use the built-in codes `unauthorized`, `forbidden` and `invalid_request`.
- **Trusting a rate limit across servers.** It counts in memory of one process.
- **An unused parameter.** `pub func OnError(req: Request, ...)` that never reads `req` is E062; write `_req`.
- **Putting a secret next to user input in a compressed answer.** Add the path to `skip`.

## Summary {#summary}

| you want                      | use                                                                                                   |
| ----------------------------- | ----------------------------------------------------------------------------------------------------- |
| to know who is calling        | `Guard` in `middleware/NAME.salam`, read with `req.Auth() as T`                                       |
| to refuse a call early        | `Before` that throws, or a `Guard`                                                                    |
| to add a header to the answer | `After` with `res.SetHeader`                                                                          |
| to change every error answer  | `OnError` with `p.Set`                                                                                |
| to choose which calls use it  | `[middleware]` keys: `"*"`, `"/path"`, `"GET /path"`, `"rpc:Service.Method"`, and `"-name"` to remove |
| to see the result             | `salam routes`                                                                                        |
| to limit the rate             | `"rate_limit"` in the table, `[api.rate_limit]` for the numbers (429, `Retry-After`)                  |
| to allow a browser origin     | `cors = [...]`                                                                                        |
| to cap and time calls         | `body_limit` (413), `timeout` (504, `req.Context()`)                                                  |
| to make answers smaller       | `[api.compression]`, `etag`                                                                           |
| to watch the server           | `access_log`, `X-Request-Id`, `/_health`, `/_ready`, `/_metrics`                                      |

Errors of this lesson: E361 (a hook with the wrong signature), E365 (an extra public func in a middleware file), E366 (`req.Auth() as T` without a guard that returns `T`), E374 (an unknown middleware, a key that matches nothing, or a file named like a built-in). The next lesson, [layers and the project layout](/learn/api-layers/), shows where the code behind a guard lives and how the compiler keeps it there.
