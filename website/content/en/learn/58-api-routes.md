---
title: Routes and handlers: files as URLs
part: API projects
summary: Write the HTTP side of an API project: the file path is the URL, the function name is the method, [id], ([optional]) and [...rest] segments, the handler shape and the Request, HEAD, OPTIONS and 405, the trailing slash and the public folder
seo_title: Routes and handlers in Salam API projects: files as URLs, [id], optional and rest segments, Request, public/ | Lesson
description: HTTP routes in a Salam backend: routes/ files become URLs, Get Post Put Patch Delete handlers, path parameters, optional segments written ([name]), the rest of the path [...path], req.Input() from path, query and body, Request methods, 405 and OPTIONS, trailing_slash, serving public/ files and the errors E360 to E368, E372 and E284.
keywords: Salam routes, API routes, path parameters, optional segments, public folder, Salam tutorial
lead: In an API project there is no routing table to maintain. The file path is the URL and the name of a function in the file is the HTTP method. This lesson builds one small project that uses every kind of route, shows what the server answers for each address, then goes through the handler shape, what a Request offers, where the input of a call comes from, and how files of public/ are served next to the routes.
---

## The file path is the URL {#url}

Every file of `routes/` is an address, and `index.salam` is the address of its folder. The project of this lesson is a small news service:

```
routes/index.salam
routes/me.salam
routes/search.salam
routes/users/index.salam
routes/users/[id].salam
routes/users/[id]/posts.salam
routes/news/([category])/[slug].salam
routes/news/latest.salam
routes/docs/([topic]).salam
routes/files/[...path].salam
routes/wiki/([...rest]).salam
routes/tags/[id].salam
routes/v2/users/index.salam
```

Run `salam routes` to see what the compiler made of them (the columns are the method, the address, the input type, the output type and the middleware):

```
GET    /                         -        -> Plain        -
GET    /docs/:topic?             TopicRef -> TopicEcho    -
GET    /files/*path              FileRef  -> FileEcho     -
GET    /me                       -        -> Who          -
GET    /news/:category?/:slug    StoryRef -> StoryEcho    -
GET    /news/latest              -        -> Plain        -
GET    /search                   Search   -> SearchEcho   -
PATCH  /tags/:id                 Rename   -> Title        -
GET    /users                    -        -> Plain        -
POST   /users                    -        -> Plain        -
GET    /users/:id                UserRef  -> UserEcho     -
DELETE /users/:id                UserRef  -> -            -
GET    /users/:id/posts          UserRef  -> UserEcho     -
GET    /v2/users                 -        -> Plain        -
GET    /wiki/*rest?              WikiRef  -> WikiEcho     -
```

| File                                    | Address                  |
| --------------------------------------- | ------------------------ |
| `routes/index.salam`                    | `/`                      |
| `routes/users/index.salam`              | `/users`                 |
| `routes/users/[id].salam`               | `/users/:id`             |
| `routes/users/[id]/posts.salam`         | `/users/:id/posts`       |
| `routes/news/([category])/[slug].salam` | `/news/:category?/:slug` |
| `routes/docs/([topic]).salam`           | `/docs/:topic?`          |
| `routes/files/[...path].salam`          | `/files/*path`           |
| `routes/v2/users/index.salam`           | `/v2/users`              |

- A segment name is ASCII letters, digits, `-` and `_`. This holds in Persian projects too: the folders and files of `routes/` are written in ASCII.
- `[name]` is a parameter: one segment, any text. `([name])` is an optional segment, and `[...name]` is the rest of the path. Both are explained below.
- `[api] prefix = "/api"` in `salam.toml` puts every route under `/api`; `salam routes` then lists `/api/users` and so on. The documentation, health and metrics addresses stay outside the prefix.
- A version is a folder, `routes/v2/`; nothing else is needed.
- A fixed name wins over a parameter: `routes/news/latest.salam` answers `/news/latest` even though `/news/:slug` could match it. Two files that would answer the same method and path are an error, see E364 below.
- The routes are known at build time. The compiler registers them for you, one wrapper per handler; there is no `router.Get(...)` to write.

## Methods {#methods}

In a route file, the `pub func` named `Get`, `Post`, `Put`, `Patch` or `Delete` is the handler of that HTTP method. The Persian spellings are `دریافت`, `ارسال`, `قراردادن`, `وصله` and `حذف`. `routes/users/index.salam`:

```
pub func Get(_req: Request): Plain:
    ret Plain { route = "/users", note = "list" }
end

pub func Post(req: Request): Plain:
    req.SetStatus(201)
    ret Plain { route = "/users", note = "created" }
end
```

Other funcs of the file are helpers: a private one must be called by a handler (an unused one is E066), and a file with only helpers is E360. A file can define every method; each file has its own `Get`. What the server does around them:

- **HEAD** is answered by `Get`, with the headers and no body.
- **OPTIONS** is answered with 204 and an `Allow` header that lists the methods of the file.
- **Any other method** gets 405 with the same `Allow` header.

```
curl -i -X OPTIONS localhost:8080/users
HTTP/1.1 204 No Content
Allow: GET, HEAD, POST, OPTIONS

curl -i -X PUT localhost:8080/users
HTTP/1.1 405 Method Not Allowed
Allow: GET, HEAD, POST, OPTIONS
{"error":{"status":405,"code":"method_not_allowed","lang":"en","message":"This method is not allowed here","request_id":"8aded4f0-11"}}

curl -i -X DELETE localhost:8080/users/7/posts
HTTP/1.1 405 Method Not Allowed
Allow: GET, HEAD, OPTIONS
```

An address that no route and no file of `public/` has is a 404 in the same error shape, with the code `not_found`. When `[api] cors` lists the caller's origin, an OPTIONS call with `Access-Control-Request-Method` also gets the `Access-Control-Allow-*` headers (see [the start lesson](/learn/api-start/#toml)).

## The shape of a handler {#handler}

Every handler has the same shape: one parameter `req: Request`, a result or none, and `throw` when it can fail. `routes/users/[id].salam`:

```
pub func Get(req: Request): UserEcho throw:
    args := try req.Input() as UserRef
    ret UserEcho { route = "/users/:id", id = args.id }
end

pub func Delete(req: Request) throw:
    args := try req.Input() as UserRef
    println "deleted", args.id
end
```

- A handler that does not read `req` names it `_req`, the usual rule for an unused parameter.
- A handler with another signature is E361, whose message is `a handler takes one parameter, req: Request`, with the help `write 'pub func Get(req: Request): Result throw:'; name it _req when the handler does not read it`.
- The result is written in the format the client asked for, with status 200. A handler with no result answers 204 with no body: `DELETE /users/7` above gives `HTTP/1.1 204 No Content`.
- The result type is a struct of `outputs/`, a `Vector` or an `api.Page` of one, or `str`, `int` or `bool`. A model, or any other type, is E363: `'Thing' cannot be a result; return a type of outputs/`. Outputs are the subject of [the data lesson](/learn/api-data/).
- `req.SetStatus(201)` sets another success status; a call that fails answers through `throw` ([errors](/learn/api-errors/)).
- A handler does not know its protocol: the same function can be a method of `rpc/` as well ([protocols](/learn/api-protocols/)).

## What a Request offers {#request}

`Request` is a handle over one call, so `req` is passed by value, and its setters change that one call. Middleware takes the same `req`. `routes/me.salam` reads several things:

```
pub func Get(req: Request): Who:
    req.SetHeader("X-Served-By", "news")
    ret Who {
        user = req.Header("X-User"),
        lang = req.Lang(),
        protocol = req.Protocol(),
        has_id = req.Id().Len() > 0,
        has_client = req.Client().Len() > 0,
        session = req.Cookie("session"),
    }
end
```

```
curl -i localhost:8080/me -H 'X-User: ada' -H 'Cookie: session=abc'
HTTP/1.1 200 OK
Content-Type: application/json
X-Served-By: news

{"user":"ada","lang":"en","protocol":"http","has_id":true,"has_client":true,"session":"abc"}
```

| Call                                             | Gives                                                                                                        |
| ------------------------------------------------ | ------------------------------------------------------------------------------------------------------------ |
| `try req.Input() as T`                           | The input, fully checked (next sections and [data](/learn/api-data/))                                        |
| `req.Auth() as T`                                | What the nearest `Guard` of the chain returned ([middleware](/learn/api-middleware/))                        |
| `req.Header("name")`                             | A request header (gRPC metadata over gRPC); `""` when absent                                                 |
| `req.Cookie("name")`                             | A cookie (HTTP only); `""` when absent                                                                       |
| `req.Client()`                                   | The client address                                                                                           |
| `req.Id()`                                       | The request id, the same one as in the `X-Request-Id` header, the logs and the error answers                 |
| `req.Lang()`                                     | The language of this call; `en` unless `[api.i18n]` says otherwise ([errors](/learn/api-errors/))            |
| `req.T("key")`                                   | A message of `locales/` in that language                                                                     |
| `req.Protocol()`                                 | `"http"`, `"grpc"` or `"jsonrpc"`                                                                            |
| `req.Context()`                                  | A `ctx.Context` that ends at the deadline of `[api] timeout` or when the client leaves; pass it to slow work |
| `req.SetStatus(201)`                             | Another success status                                                                                       |
| `req.SetHeader(name, value)`                     | A response header (trailing metadata over gRPC)                                                              |
| `req.SetCookie(cookie)`, `req.ClearCookie(name)` | Cookies of the answer (HTTP only)                                                                            |
| `req.SetLang(lang)`                              | The language of the answer                                                                                   |
| `req.Raw()`                                      | The raw `http.Context`, for the rare handler that writes its own answer                                      |

The compiler knows `req.Input()` and `req.Auth()`: `T` in `req.Input() as T` must be a type of `inputs/` (E372) that fits the route (E362, E367), and the one in `req.Auth() as T` must be what a `Guard` of the handler's chain returns (E366).

`req.Raw()` is the way out for server sent events, WebSockets or an HTML page. After it is called the handler writes the answer itself and has no result; `salam routes` shows `-` as its output. A file `routes/page.salam` (it is not in the tree above) is listed with `-` for its input and its output:

```
import net.http

pub func Get(req: Request):
    http.Html(req.Raw(), "<h1>hello</h1>")
end
```

```
curl -i localhost:8080/page
HTTP/1.1 200 OK
Content-Type: text/html; charset=utf-8

<h1>hello</h1>
```

## Where the input comes from {#input}

`req.Input() as T` fills each field of `T` by its name, from three places in this order:

1. the path, when the route has a segment of that name;
2. then the query string, for `Get` and `Delete`;
3. or the body, for `Post`, `Put` and `Patch`, decoded by its `Content-Type` (JSON always; see [data](/learn/api-data/) for the other formats).

A path parameter becomes a field with the same name. `inputs/refs.salam` of the project has the input of `[id]`:

```
pub struct UserRef:
    pub id: int
end
```

```
curl -s localhost:8080/users/7
{"route":"/users/:id","id":7}

curl -s localhost:8080/users/7/posts
{"route":"/users/:id/posts","id":7}

curl -s -i localhost:8080/users/abc
HTTP/1.1 400 Bad Request
{"error":{"status":400,"code":"invalid_param","lang":"en","message":"A parameter of the address is not valid","request_id":"8aded4f0-5"}}
```

A path field has to be an `int`, a `str` or a validated type of them (a type of `types/`, [data lesson](/learn/api-data/)). A segment of the route with no field of that name in the input is E362: `input 'Find' has no field for the path segment 'id'`, with the help `add a field named 'id' to the input, or rename the file`. The input of a `Get` or `Delete` comes from a query string, so it holds only scalars, validated types and `Vector`s of them; a struct field is E367:

```
pub struct Range:
    pub from: int = 0
    pub to: int = 10
end

pub struct Search:
    pub range: Range
end
```

```
error[E367]: field 'range' of a GET input cannot travel in a query string
  = help: a GET or DELETE input holds scalars, types of types/ and Vectors of them; send the rest in the body of a POST, PUT or PATCH
```

A query string fills the fields of `Search` of `routes/search.salam`, and a repeated key fills a `Vector`:

```
pub struct Search:
    pub q: str
    pub limit: int = 10
    pub tags: Vector<str> = Vector {}
end
```

```
curl -s 'localhost:8080/search?q=salam&limit=3&tags=a&tags=b'
{"q":"salam","limit":3,"tags":["a","b"]}

curl -s 'localhost:8080/search?q=salam'
{"q":"salam","limit":10,"tags":[]}

curl -s 'localhost:8080/search?limit=3'
{"error":{"status":422,"code":"validation_failed","lang":"en","message":"1 field is not valid","request_id":"8aeb0e9e-3","fields":[{"field":"q","code":"required","message":"Q is required"}]}}

curl -s 'localhost:8080/search?q=a&limit=many'
{"error":{"status":422,"code":"validation_failed", ... "fields":[{"field":"limit","code":"type","message":"Limit has the wrong type"}]}}
```

A field with a default is optional, and a field without one is required (`q` above). A query key the input does not have is ignored. A body is read the same way. `routes/tags/[id].salam` takes `id` from the path and `title` from the JSON body:

```
pub func Patch(req: Request): Title throw:
    args := try req.Input() as Rename
    ret Title { id = args.id, title = args.title }
end
```

```
curl -s -X PATCH localhost:8080/tags/3 -H 'Content-Type: application/json' -d '{"title":"News"}'
{"id":3,"title":"News"}

curl -s -X PATCH localhost:8080/tags/3 -H 'Content-Type: application/json' -d '{"id":4,"title":"News"}'
{"error":{"status":400,"code":"duplicate_key","lang":"en","message":"A field was sent in more than one place","request_id":"8aeb0e9e-6"}}

curl -s -X PATCH localhost:8080/tags/3 -H 'Content-Type: application/json' -d '{"title":"News","extra":1}'
{"error":{"status":422,"code":"validation_failed", ... "fields":[{"field":"extra","code":"unknown","message":"This field is not expected"}]}}

curl -s -i -X PATCH localhost:8080/tags/3 -H 'Content-Type: text/plain' -d 'x'
HTTP/1.1 415 Unsupported Media Type
```

A key sent in two places (the path and the body) is a 400, a key the input does not know is a 422 `unknown`, and a body type the server cannot read is 415. All field errors are collected, one message per field; the [errors lesson](/learn/api-errors/) shows them in full.

## Optional segments {#optional}

`([name])` makes a segment optional, as a file name or as a folder name, so it can sit in the middle of a path. The compiler registers one concrete route for each form, so matching stays a table lookup, and `salam routes` shows both as one row (`/news/:category?/:slug`). The file `routes/news/([category])/[slug].salam`:

```
pub func Get(req: Request): StoryEcho throw:
    args := try req.Input() as StoryRef
    ret StoryEcho { route = "/news/:category?/:slug", category = args.category, slug = args.slug }
end
```

with the input

```
pub struct StoryRef:
    pub category: str = ""
    pub slug: str
end
```

```
curl -s localhost:8080/news/tech/hello
{"route":"/news/:category?/:slug","category":"tech","slug":"hello"}

curl -s localhost:8080/news/hello
{"route":"/news/:category?/:slug","category":"","slug":"hello"}

curl -s localhost:8080/news/latest
{"route":"/news/latest","note":""}

curl -s -i localhost:8080/news/a/b/c
HTTP/1.1 404 Not Found
```

- With two segments present, `category` and `slug` are both filled. With one, it fills the required one (`slug`) and the optional field keeps its default, so give the optional field a default.
- A fixed file wins over a parameter: `routes/news/latest.salam` answers `/news/latest`.
- `routes/docs/([topic]).salam` shows the same with a file name: `/docs` gives `{"route":"/docs/:topic?","topic":""}` and `/docs/intro` gives `"topic":"intro"`.
- The generated documentation lists each form as its own path (`/news/{category}/{slug}` and `/news/{slug}`).
- Two optional segments that would match the same addresses are E368: with `routes/docs/([a])/([b]).salam` the address `/docs/x` could mean either, and the compiler says `optional segments make '/docs/:b' and '/docs/:a' match the same addresses`, with the help `keep one optional segment there, or make one of them required`.
- Only the form `([name])` exists. A file or folder named `[[name]]` is E284: `'routes/docs/[[topic]].salam' is not a valid route file name`.
- Parentheses and brackets are legal in file names on Windows, macOS and Linux, but a shell wants quotes: `salam new route 'news/([category])'`.

## The rest of the path {#rest}

`[...path]` matches the rest of the path, one segment or more, and fills the input field `path` without the leading `/`. `routes/files/[...path].salam` with the input `FileRef` (`pub path: str`):

```
curl -s localhost:8080/files/a/b/c.txt
{"route":"/files/*path","path":"a/b/c.txt"}

curl -s -i localhost:8080/files
HTTP/1.1 404 Not Found

curl -s -i localhost:8080/files/
HTTP/1.1 404 Not Found
```

There must be at least one segment, so `/files` is not found. `([...rest])` is the optional rest: the route also answers without it. In `routes/wiki/([...rest]).salam` with `pub rest: str = ""`:

```
curl -s localhost:8080/wiki
{"rest":""}

curl -s localhost:8080/wiki/a/b
{"rest":"a/b"}
```

The router matches the rest by text, so it is the right tool for a file server or a catch all. If the text names a file, use `api.FileIn` (below), which refuses a name that leaves its folder.

## The trailing slash {#slash}

```
[api]
trailing_slash = "ignore"
```

`"ignore"` (the default) answers `/users/` like `/users`, and also `/users/7/` like `/users/7`. `"redirect"` answers a slashed address with 308 to the address without it, and the query string is kept:

```
curl -i 'localhost:8080/big/?a=1&b=2'
HTTP/1.1 308 Permanent Redirect
Location: /big?a=1&b=2
```

## Files: public/ and file results {#public}

A folder named `public/` next to `main.salam` serves files as they are: a website, a single page app, images, a download. A GET or HEAD that no route takes is answered from the folder, at `/` and without the `[api] prefix`, so a route always wins over a file. The test project of this feature has:

```
public/index.html
public/app.svg
public/about/index.html
public/docs/index.html
public/private/plan.txt
routes/about.salam
routes/report.salam
routes/data/[...path].salam
```

```
salam routes
GET    /about         -        -> str                stamp
GET    /data/*path    DataFile -> api.FileResponse   stamp
GET    /report        -        -> api.FileResponse   stamp
GET    /*             -        -> public/            stamp
GET    /private/*     -        -> public/            stamp, key
GET    /docs/*        -        -> public/            -
```

```
curl -i localhost:8080/
HTTP/1.1 200 OK
Content-Type: text/html; charset=utf-8
Cache-Control: no-cache
ETag: "e-6b259984"
Accept-Ranges: bytes
X-Stamp: yes

<h1>home</h1>

curl -i localhost:8080/about
HTTP/1.1 200 OK
Content-Type: application/json
"the route"

curl -i localhost:8080/docs
HTTP/1.1 308 Permanent Redirect
Location: /docs/

curl -i localhost:8080/none.txt
HTTP/1.1 404 Not Found
Content-Type: application/json
```

- A folder answers with its `index.html` and is never listed; without the last slash it redirects with 308. `/about` is the route above, because a route wins over the file `public/about/index.html`.
- The type comes from the file name, and an `ETag` (with `[api] etag`) answers `If-None-Match` with 304. One `Range` is answered with 206 and `Content-Range: bytes 0-4/774`. `Cache-Control: no-cache` makes a browser ask again and get the 304; an `After` middleware can set a longer life.
- `salam build` writes `.br`, `.zst` and `.gz` copies next to each text file (HTML, CSS, JavaScript, JSON, SVG, fonts and the like, 256 bytes or more) and only when the copy is smaller; a copy newer than its file is not written again. The server sends the copy that `Accept-Encoding` prefers, with `Content-Encoding` and `Vary: Accept-Encoding`, and the type of the original: for `app.svg` (774 bytes) the Brotli copy is 129 bytes. These copies are written into your `public/` folder, so decide whether your version control keeps them.
- Names that start with `.`, `\` or `:`, a path above the folder (`/../salam.toml`, `/%2e%2e/salam.toml`), a doubled slash and links that leave the folder are all 404.
- The files go through `[middleware]` like routes. In the project above, `"*" = ["stamp"]` adds a header to every file, `"/private" = ["key"]` guards a folder (`/private/plan.txt` is 401 without the key and 200 with it) and `"/docs" = ["-stamp"]` removes a name. A key that cannot be followed for files, or that matches no route or file, is E374.
- The server looks for `public/` in its working directory, then next to its executable. When neither has it, it prints `salam: no public folder in ... or next to the program in ...; its files are not served` at start and goes on.
- `salam test` mounts `public/` too: `api.Call("GET", "/docs/index.html", "", "en")` finds the file.

A handler can also send a file. `api.File(path)` reads one file, `api.FileIn(folder, name)` reads `name` inside `folder` and refuses a name that leaves it; both throw when the file is missing, and the result type is `api.FileResponse`. Setting `name` makes the browser download it:

```
pub func Get(_req: Request): api.FileResponse throw:
    mut f := try api.File("data/report.csv")
    f.name = "report.csv"
    ret f
end
```

```
curl -i localhost:8080/report
HTTP/1.1 200 OK
Content-Type: text/csv; charset=utf-8
Content-Disposition: attachment; filename="report.csv"; filename*=UTF-8''report.csv

curl -i localhost:8080/data/report.csv
HTTP/1.1 200 OK
Content-Type: text/csv; charset=utf-8
```

The second route is `routes/data/[...path].salam`, which returns `try api.FileIn("data", args.path)`. A name such as `../salam.toml` or a file that is not there is 404.

## Errors the compiler reports for routes {#diagnostics}

`salam check` finds them before the server runs. `salam explain E360` gives a wrong and a right example for each.

| Code | Message                                                                                                                                                 | Fix                                                                                                 |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------- |
| E360 | `'routes/ping.salam' has no handler; add pub func Get, Post, Put, Patch or Delete` (in `rpc/`: `has no method; add a pub func that takes req: Request`) | Name a func `Get`, `Post`, `Put`, `Patch` or `Delete`; move helper files to `lib/` or `services/`   |
| E361 | `a handler takes one parameter, req: Request`                                                                                                           | Write `pub func Get(req: Request)`; `_req` if unused                                                |
| E362 | `input 'Find' has no field for the path segment 'id'`, or `path field 'id' must be int or str`                                                          | Add a field named like the segment; give it an `int`, `str` or validated type                       |
| E363 | `'Thing' cannot be a result; return a type of outputs/`                                                                                                 | Return an output, a `Vector` or `api.Page` of one, `str`, `int`, `bool` or nothing                  |
| E364 | `'GET /news' is answered by both 'routes/news.salam' and 'routes/news/index.salam'`                                                                     | Keep one handler for the method and path; a fixed name wins over a `[param]`, two `[param]`s do not |
| E366 | `req.Auth() as T needs a Guard in this chain that returns T`                                                                                            | Wire a middleware whose `Guard` returns `T` before it in `[middleware]`                             |
| E367 | `field 'range' of a GET input cannot travel in a query string`                                                                                          | Use scalars and `Vector`s, or take the data in a `Post`, `Put` or `Patch` body                      |
| E368 | `optional segments make '/docs/:b' and '/docs/:a' match the same addresses`                                                                             | Keep one optional segment there                                                                     |
| E372 | `req.Input() reads a type of inputs/; 'Thing' is not one`                                                                                               | Declare the struct in `inputs/`, one input per call                                                 |
| E284 | `'routes/docs/[[topic]].salam' is not a valid route file name`                                                                                          | Use letters, digits, `-` and `_`, or `[id]`, `[...rest]` and `([id])`                               |

A real run of E364 on two files that both answer `GET /news`:

```
error[E364]: 'GET /news' is answered by both 'routes/news.salam' and 'routes/news/index.salam'
  = help: keep one handler for this method and path; a fixed name wins over a [param], two [params] do not
```

## Summary {#summary}

| You want              | Write                                                                                                               |
| --------------------- | ------------------------------------------------------------------------------------------------------------------- |
| An address            | A file under `routes/`; `index.salam` is its folder; `[api] prefix` goes in front                                   |
| A method              | `pub func Get`, `Post`, `Put`, `Patch`, `Delete` with `(req: Request)`                                              |
| A parameter           | `[id].salam` and an input field named `id` (`int`, `str` or a validated type)                                       |
| An optional segment   | `([name])`, with a default on the input field                                                                       |
| The rest of the path  | `[...path]` (one segment or more), `([...rest])` (zero or more)                                                     |
| Query and body        | The same input struct: query for `Get` and `Delete`, body for `Post`, `Put` and `Patch`; a key in two places is 400 |
| A status              | `req.SetStatus(201)`; no result is 204                                                                              |
| HEAD, OPTIONS, 405    | Automatic, from the methods the file defines; `Allow` lists them                                                    |
| A slash rule          | `[api] trailing_slash = "ignore"` or `"redirect"`                                                                   |
| Static files          | A `public/` folder; routes win; guard it with `[middleware]`                                                        |
| A file from a handler | `api.File` or `api.FileIn`, result `api.FileResponse`                                                               |
| Your own answer       | `req.Raw()`, then write it and return nothing                                                                       |

Next: [inputs, outputs and types](/learn/api-data/), which says what a field may hold and how a result is written.
