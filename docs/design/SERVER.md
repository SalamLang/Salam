# Server rendering and server functions

Status: step 3 and the render part of step 6 are implemented (2026-11-22); the rest is proposed. Builds on `ROUTING.md` and the page language
(`UI_DSL.md`, `UI_BEHAVIOUR.md`).

## Goals

- Next.js style rendering: the server sends finished HTML for the requested
  route, the browser shows it at once, then JavaScript takes over (hydration).
- The front project stays a front project. It holds pages and a few
  `server func` declarations. The backend is a separate project, written in
  Salam or any language, and reached over HTTP. The front project does not
  contain a database, a file store or a business rule.
- One source, three outputs: static web (today, the default), server rendered
  web (`--ssr`), native (no server, same functions through a stub).

## Shape of a project

```
shop/
  front/                  this design
    main.salam
    pages/
      index.salam
      product/[id].salam
    components/           pub components shared by the pages
      card.salam
  api/                    any language, own repository if you like
```

## `server func`

A normal function with a marker (`server` is a contextual word before `func`,
like `go`, so it stays a legal name elsewhere; the Persian spelling is `سرور تابع`, and it
sits last among the modifiers: `pub server func`). It runs only on the front server. The page,
the browser bundle and the native app never contain its body.

```salam
server func GetProduct(id: int): Product:
    r := http.GetWith(env.Get("SHOP_API") + "/products/" + str.FromInt(id as i64), auth_headers())
    ret json.Decode(r.body) as Product
end
```

A failure (a transport error, a bad status, a body that does not decode) is a
`throw`. The caller handles it with `try`/`catch`; an uncaught throw during
server rendering gives a 500 page, and over the wire becomes `{"ok": false}`.

```salam
pub component ProductPage(id: int):
    p := GetProduct(id)
    heading: size = 1 content = p.name end
end
```

### Rules

- Top level only. Parameters and result are wire types: `int`, `float`, `bool`,
  `str`, structs and `Vector`s of wire types, optional (`T?`). No pointers,
  references or closures (E285). Enums are allowed. `HashMap` and arrays are
  not wire types yet. E287 is reported for a method, and for a `server func` in
  an included or imported file (declare them in the entry file, or in a file
  under `server/` of a page project, which joins the entry program; see
  `APP_SHAPE.md`); a nested function cannot be written at all. E288 counts overloads: the wire name is the function name.
- Callable from a component body or `load(...)`, a handler, and another
  `server func`. On the server a call is a direct call. In the browser and on
  native it is the generated stub (below). The call site looks the same.
- `env.Get(name)` is the existing `std/env` function. It is ordinary on the
  server and in native programs, but it does not exist in a browser bundle.
- A function that is reachable from browser code and uses a browser-missing
  name (`std/env`, a server func body, a server only import) is E286. Reachability is
  computed per output, so a helper shared by both sides is fine until it touches
  a server only name.
- `request()` returns the current request (method, path, headers, cookies, the
  client address) inside a `server func` and during server rendering. Use it to
  forward a session cookie or token to the backend.

### Keeping it a thin layer

The body is free, as decided, so the guard is a warning, not a ban. W280 is
raised when a `server func` imports or calls `db`, `fs`, `os`, `exec`, or the
`net.http` server types (`NewServer`, `Use`, routers), with the message "this
looks like backend code; call your API from here instead". Projects that really
want it set `allow_backend = true` in `salam.cfg`, found by walking up from the
source file (its directory and three parents). The check also covers the db
drivers (`sqlite`, `postgres`, `mysql`, `redis`), `process` and `router`, and
warns once per package per function.

Outbound calls use `std/net/http`. Defaults for a call made from a server func:
10 second timeout, response cap of 8 MB, redirects followed up to 5. All three
are arguments of `http.Do` options already; the server runtime only sets the
defaults.

## Wire protocol (browser and native)

`POST /_salam/fn/<Name>` with `Content-Type: application/json`.

```
request   {"args": {"id": 3}}
response  {"ok": true,  "value": {...}}
          {"ok": false, "error": "text"}
```

- Status is 200 for both `ok` outcomes, 400 for a body that does not decode or
  does not match the signature, 403 for a failed origin or token check, 404 for
  an unknown name, 500 when the function itself fails (the error text is
  generic unless the function returns an error value).
- Same origin only: the server checks `Origin` or `Sec-Fetch-Site` and a
  per session token in `X-Salam-Token`. The rendered page embeds the token. There
  is no CORS.
- Native has no origin. It sends the token issued by `GET /_salam/session` and
  the setting `server = "https://front.example.com"` of the app names the
  server.
- Only functions marked `server func` are registered. The name list is
  generated at build time; nothing is looked up by string at runtime.

### Plain form posts

A form without JavaScript posts to `POST /_salam/form/<Name>` with
`Content-Type: application/x-www-form-urlencoded` or `multipart/form-data` (text
fields; a file never fills a parameter; any other type answers 415). A
form may also post to a literal path: `POST /contact` reaches the server func
`Contact` when no router route answers the POST (a page at that path keeps answering GET) (the name is the last segment of the path, so `POST /en/contact` works too, matched
exactly or, when that finds nothing, without regard to letter case and only if
one func fits). The fields become the arguments of the server func of that name, so its
parameters are `str` or `str?`. The answer is a page, as post/redirect/get: a
returned `str` that is a path on the site becomes a 303 `Location`, no result
goes back to the `Referer` page (or `/`), and `ssr.FormError(field, message)`
makes the answer a 422 page that lists the problems. There is no token (a plain
form cannot fetch one); the guard is stricter on origin instead: a
`Sec-Fetch-Site` other than `same-origin`, or an `Origin` (else `Referer`) that
does not match `Host`, answers 403. Requests with none of those headers are not
browsers and pass. When the `Referer` names a page of the site that holds the form (its `action` is the path that was posted), the 422 answer is that page rendered again: each problem follows its field in `<span class="field-error" role="alert">`, a problem for no field of the form is listed before `</form>`, the posted values go back into text inputs, textareas, checkboxes and radios (never password or file), and a field with a problem gets `aria-invalid="true"`. Its scripts are left out: the client would route on the posted path and render over the errors. The page is rendered under the posted path with the path and query of the `Referer`. With no such page the answer is the small list page. The chosen option of a `select` is put back too; a `multiple` select is left as the page wrote it, since a func gets one value per field.

A file sent with a multipart form is read inside the server func with `ssr.FormFile(field)`: `Found()`,
`filename` (folders removed), `content_type` (as sent, not checked), `size`, `Text()` and `Save(path)`. It
reads only the parts of the post being handled, so a JSON call to the same func finds nothing and a client
cannot name a file on the server. The file is gone when the func returns. The body limit is the one of
`ssr.SetMaxBody` (1 MiB by default, 413 above it). The form needs `enctype = "multipart/form-data"`.

## Server rendering

1. Match the path with `nav.Match` against the route table (`ROUTING.md`).
   Unknown path: `_404` with status 404.
2. Run the layout and route guards on the server. A route whose guard fails
   is skipped like an unknown path.
3. Render the layout chain and the page component to HTML with the same
   lowering the runtime layout (`page Name(params)`, `http.Html`) already uses.
   A `server func` call or a `load(...)` ready inside the render is awaited
   before the response (default budget 3 seconds per request; on timeout a
   `load(...)` renders its loading branch and the client continues; a direct
   `server func` call with no loading branch fails the render with a 504 page,
   so write calls that may be slow through `load`).
4. Write `<head>` (title, meta, CSS link), the body, the embedded state
   (`<script type="application/json" id="__salam">`: variable values and the
   call cache; every `<` is written as `\u003c` and `\u2028`, `\u2029` are escaped,
   so no value can close the tag) and the bundle script.

Render budget: after a render that called server funcs, the page answers 504
if the whole render took longer than `SALAM_RENDER_TIMEOUT_MS` milliseconds
(default 3000, `0` turns it off). The check runs when the render ends: a call
in progress is not interrupted, so a hung backend still holds its thread until
its own outbound timeout (10 seconds in `ssr.OutboundOptions`).

Memory: what the framework allocates for a request is freed with the request.
The std side (`net/ssr`, `net/internal/ssrpage`, `nav`, the token and hex
helpers in `crypto`) frees what it allocates. In the generated code the owner
of a string frees it. A server view builds its HTML with `ssrpage.PageAdd`
(grows the view text in place), `PageTake` (appends an escaped value and frees
it) and `PageJoin` (puts a finished row back after the text before it), and it
has no row cache. `__salam_ssr_fill` drops every superseded document and region
result, `__salam_ssr_view` drops the view text once it is spliced, and
`__salam_ssr_page` drops the decoded URL, the document and the default call
cache JSON after `PageRespond` (a user `__salam_ssr_render_end` keeps its own
result). The route state of the request (`path`, `query`) is freed by
`__salam_route_free` before the lock is released. Route parameters, query
values (`page.route.Param`, `page.route.Query`, the arguments of the route
component) and route titles go through `ssrpage.PageKeep`, which puts them on a
request scoped free list that `PageEnd` empties: they are valid for the request
only, so clone one that must outlive it. A function call endpoint frees the raw
argument text, and a `str` argument unless the server function keeps or returns
it. `ssrpage.PageDrop` frees a non empty string and ignores literals.
When a later argument is missing or has the wrong type, the request is
rejected and the arguments decoded before it are freed first, including the
empty strings the JSON decoder makes, a `str?` value and the elements of a
`Vector<str>`. Decoding a `Vector<str>` or a `HashMap<str, str>` also frees the
empty string of the element that failed, and in a map its key.

A component variable that holds a server function result
(`post := Article(slug) as Article`) is evaluated once per component instance
each time the component renders on the server, so the result is fetched and put
in the page state once however often the view reads it. In the browser the value
is kept for as long as the instance lives: the function is called again only when
one of its arguments or the page address changes, or after a server function has
been called from an event handler or a timer, which may have changed the data.
Unrelated state changes reuse the value, including the one that came with the
page. To fetch again on demand, pass a counter as an argument.

The style cache keeps at most 512 distinct runtime values (valid or not) and
is emptied when it is full.

Not freed:

- The data a server function builds and returns (the vectors in a result and
  the strings its own code creates), both during a render and over
  `POST /_salam/fn/<Name>`. A struct field may hold a literal, a shared value
  or a fresh string, and nothing tells them apart, so freeing it could free
  data that is still in use. A page that builds four rows with two short
  strings and a small vector each grows by about 400 bytes per request. Build
  such data once and return the stored value when memory has to stay flat.
- `std/gui/style` keeps some memory each time it parses a runtime style value
  that is not in the cache: about 80 bytes for a valid value and 600 bytes for
  an invalid one. A style value taken from request data therefore still grows
  memory with the number of distinct values seen.

`tools/bash/test-ssr-rss.sh` builds `tests/en/ssr/site` and
`tests/en/ssr/memory`, warms each server up, sends N more requests and fails
when the resident set grows by more than 1 MB; it is not part of the default
runner.

Incremental regeneration is out of the first version. For streaming see Streamed routes.

### Render cache

A route can keep its rendered page for a while (`net/ssr` `SetCache`, `public/_cache`). The file uses the layout of
`_headers`: a line that starts with `/` or `*` and has no colon opens a rule (`/shop/*`), and the indented lines
under it are `ttl: seconds` (at most 3600), `stale: seconds` and `tags: a, b`. A route with no rule, or `ttl: 0`, is never cached;
the cache is off when the file has no rule. `salam.toml` has no setting for it yet.

What is stored: the body of a GET answer with status 200. The key is the path, the query string, `Host` and
`Accept-Language`. Nothing is stored, and nothing is served from the cache, when the request has an `Authorization`
header. Nothing is stored when the render called `ssr.Request()` (cookies, headers and the session are only
reachable through it) or `ssr.NewToken()` (a form token must not be shared), when the answer set a cookie or a
`Location`, or when it is not 200 (a 404 page, a redirect, a render that failed). A page that reads the request is
therefore never given to another visitor, however the route is configured.

A cached answer carries a weak `ETag` of its body, `Cache-Control: public, max-age=0, s-maxage=ttl,
must-revalidate` and `X-Salam-Cache: miss|hit|stale`. `If-None-Match` gets a 304. After the render gate is taken the
cache is looked at once more, so visitors that queued for the same page render it once. `stale: n` means the old
page is sent at once for `n` more seconds after the TTL (`X-Salam-Cache: stale`) while one background thread renders
it again (stale while revalidate). One refresh runs at a time, it renders with only `Host` and `Accept-Language` (no
cookie, no session), and when the new render cannot be stored (not 200, or it read the request) the old page is
dropped.

The cache keeps at most 512 pages and 32 MiB of text (`SALAM_SSR_CACHE_MB`, `ssr.SetCacheLimit`); the page that
expires first leaves when a new one does not fit. A page gets tags from
its rule (`tags:`) and from `ssr.CacheTag(name)` called while it renders (at most 64 bytes, no space or comma);
`ssr.CachePurgeTag(name)` and `POST /_salam/cache/purge?tag=name` drop every page with that tag.
A page that is still rendering when one of these purges it is sent to its visitor but not stored.
`ssr.CachePurge(prefix)` and `ssr.CacheClear()` drop pages, so a
server function can do it after a price changed. `POST /_salam/cache/purge?prefix=/shop/` does the same from outside
when `SALAM_SSR_PURGE_TOKEN` (16 characters or more) is set and `X-Salam-Purge` has the same text; without that
variable the route answers 403. Each worker process (`SALAM_SSR_WORKERS`) has its own cache. With more than one
worker the server writes every purge to a small private file in the temporary folder (`SALAM_SSR_PURGE_LOG`), which
each worker reads before it serves or stores a page, so a purge reaches all of them; the number it returns counts
only the pages of the process that made it. A render that reads state other than the request (a clock, a counter, a row that
changes) is served as it was for `ttl` seconds: that is what the setting is for.

### Streamed routes

A route listed in `public/_stream` (one pattern per line, `/slow/*`, same matching as `_headers`) sends the start of
its answer before the render. The file is off by default and is not served. The first chunk is `<!doctype html>`,
the charset and a `rel="preload"` link for the style sheet and the script of the page, so the browser fetches both
while the server functions of the page run. The second chunk is the page as it would be sent without streaming,
minus its doctype.

When nothing in the program can change the head during the render, the head and the layout up to the first server
region are sent as a chunk of their own before the render. That holds when no page sets its title, meta or status from
a server call or a local value (no head markers) and no standard style is rendered on the server (the style block
is added to the head after the render). The route title of a literal or of a route parameter is already known at that
point. A route with a prerendered no-state page, and the 404 page, are not flushed early. If the final head ever differs from
what was sent, the page is sent whole after it and the server logs `early head differs from the final page`.

In a route that flushes its head early, the page is then sent region by region, see Load regions below.

The status line and the headers leave before the render, so a streamed route has these limits:

- The status is always `200`. A page that sets another status gets `<meta name="robots" content="noindex">`. Metrics
  and the access log still record the status of the render.
- A redirect asked for during the render becomes `<meta http-equiv="refresh">`, not `Location`.
- A header or cookie set during the render is lost. Do not list such a route.
- The page is not compressed.
- A render over its budget sends the 504 page under status `200`. When a region of the page was already sent, the
  finished page is sent instead, since the reader has seen part of it and the render is over.

A request is answered without streaming when it is not an HTTP/1.1 `GET`, when the route has a render cache rule, or
under the development server. A proxy that buffers answers hides the gain; `X-Accel-Buffering: no` is sent for nginx.
Measured on one machine over loopback with a server function that sleeps one second, five requests each: time to
first byte 0.5 to 10 ms streamed, 1001 to 1008 ms not streamed; total time about 1.00 s for both; 880 bytes against
743.

#### Streaming and the render cache

A route that has a rule in `public/_cache` is never streamed, also when `public/_stream` lists it. Every
answer of such a route (miss, hit and stale) is sent whole, with its status, `ETag`, `Cache-Control` and
`X-Salam-Cache`, so tags and stale while revalidate work the same as for any cached route: a purge by tag or
prefix drops the page, the next request renders and sends it whole, and the refresh behind a stale answer has
no client to stream to. This is deliberate. A streamed answer sends its headers before the render, when the
server does not yet know the status, the `ETag`, or whether the render read the cookie or session and so must
not be stored, and streaming is only worth it for the slow render that a cached route mostly avoids. Use
`stale:` to hide a slow render of a cached page, and `_stream` for pages that cannot be cached.

#### Early head

The head and the layout are flushed early only when the head cannot change during the render. The compiler checks
this: a program where a page sets a title, meta or status from a server call or a local value, or where a standard
style is rendered on the server, never flushes early. After the render the server compares what it sent with the
finished page and, on a difference, sends the whole page after it and logs a warning. The condition is for the
whole program, not per route, so one dynamic title turns the early flush off everywhere.

#### Load regions

A streamed route that flushed its head, in a program that reads a server func while rendering, sends the page in
order, region by region. A region is a part of the page with its own state, for example a component that holds a
`load(...)`. Before the server renders a region it sends everything in front of it, so the text above a slow
`load` is on screen while the call runs, and the result of each earlier `load` arrives before the next call
starts. Nothing is reordered:

- A `load` gives its bytes to the browser as soon as it and everything before it are done. A slow call holds back
  what follows it, also a fast one. Put slow calls low on the page.
- Two `load` values in one component are one region and arrive together.
- The loading branch is not sent first. The server waits for the call and sends the ready page, as before.

The questions this answers:

- Status and headers: they leave before the render, so the status is `200` and no later header or cookie
  reaches the client. A route that can fail, redirect or set a cookie stays off `public/_stream`.
- Redirect: one asked for during the render follows the content already sent, as `<meta http-equiv="refresh">`.
- Failure: a server func used by `load` cannot `throw` (E309), so an error is part of its result and is drawn by
  the page. A render that runs past its budget still sends the finished page.
- Hydration: nothing changes. The late regions are ordinary HTML with the same region markers, the script and
  the state (with every call result) come at the end of the body, and the client takes over after that.
- A browser without JavaScript: it sees the same HTML, only earlier. No script moves content into place.
- Caching: a route with a render cache rule is rendered and sent whole.
- A slow reader: the server never waits for the reader while it renders. What the socket does not take is kept
  and sent after the render, so one slow connection does not hold up other renders.

### Metrics

`SALAM_SSR_METRICS=/metrics` in the environment of the generated server makes it answer that path with the
numbers of `net.metrics` in the Prometheus text format (`GET`; a path under `/_salam/` is ignored). The server
counts every request in `ssr_requests_total` (labels `method`, `kind` and `status`) and times it in
`ssr_request_duration_seconds` (label `kind`). `kind` is `page` for pages, files and 404 answers, `function`
for `/_salam/fn/<Name>` and `form` for `/_salam/form/<Name>`; a method outside the standard list is written
as `other`, so a client cannot grow the label set. Server code can register its own counters, gauges and
histograms with `net.metrics` and they appear in the same answer. `SALAM_SSR_METRICS_TOKEN` makes the path
need `Authorization: Bearer <token>`; without it the path is open, so keep it off a public listener (block it
in the reverse proxy). Metrics are off unless the variable is set. The same answer carries the process numbers
of `metrics.UpdateProcess()` (uptime, start time, resident memory, threads).

### Access log and trace context

`SALAM_SSR_ACCESS_LOG=1` makes the generated server write one `log` line per request it counts: method, path
(control bytes replaced), kind, status and time in milliseconds. When the request carries a valid W3C
`traceparent` header the line also has its trace id as `trace`.

While a request with a valid `traceparent` is handled, `net.http` keeps it for the thread that handles the
request, and every `http.Client` and `http.Do` call made on that thread sends a `traceparent` with the same
trace id, the same flags and a new span id. `http.ReverseProxy` does the same for the call it forwards. A
request without the header gets a trace only where the server starts one (`request_id` in an API project, the
access log of a page server), and that trace is sent on in the same way. A `traceparent` the caller puts in the
headers, or with `client.SetTraceParent(value)`, is sent instead of the automatic one.
`http.SetTracePropagation(false)` turns the automatic header off for the whole program, for example before
calls to a service that must not see trace IDs. Work handed to another thread (`go`, `pool`) has no current
trace; take `req.TraceParent()` or `ssr.TraceParent()` first and set it on the client.

`SetTraceParent` copies the value, returns false for a value that is not a `traceparent` (the header is then
left out) and removes the header for `""`. The header stays on the client until it is changed, so use one
client per request, not a shared one.

## Generated server

`salam build --platform=web --ssr` compiles the project twice. The first run is the web
build (shell HTML with `<!--salam:N--><!--/salam:N-->` regions, CSS, bundle)
into `dist/public`. The second run lowers the same page AST for a native
program: `ExpandPage`, `PrepareWebState`, `PrepareViews`, then
`PrepareServerPage` (`compiler/sal_layout/layout_ssr.salam`), then semantic
analysis and the normal code generator. The driver flag is `opt.ssr_server`.

Contract with the server func lowering (`feat/server-func-codegen`):

- The hook is `func __salam_register_server_funcs()`: top level, package
  main, no parameters, no result. The generated `main` calls it once before it
  listens. It registers every server func with `net/ssr` (`ssr.Register`).
- `PrepareServerPage` runs after `PrepareViews` and before `sm.Run`. It scans
  the main program's top level and appends an empty definition only when no
  function of that name exists. So the server func pass must add its function
  to the AST before semantic analysis (it may run before or after
  `PrepareServerPage`; if it adds one first, nothing is appended).
- The in-render hooks have the same rule and a no-op default:
  `func __salam_ssr_render_begin()` runs before the layout chain and route
  component of a request are rendered, and `func __salam_ssr_render_end(): str`
  runs after and returns the call cache as a JSON object text (`{}` by
  default); the server puts it into the `__salam` state script as `"calls"`.
  A `server func` call inside a component body runs in process between the two.
- Render calls are serialized by one mutex (route and view state are globals),
  so the hooks never run concurrently.
- The generated `main` reads `PORT` (default 8080, `0` picks a free port) and
  `HOST`, serves `dist/public` first (`ssr.SetStaticDir`), and renders every
  other GET through `ssr.SetRender`. It prints `listening on http://HOST:PORT`.
- Ownership: the generated functions free the strings they create (see
  Memory above). The mechanism is explicit `ssrpage.PageDrop` calls where one
  function owns a result, plus a request scoped free list (`ssrpage.PageKeep`,
  emptied by `PageEnd`) for values that flow into component arguments.
  Hooks written by the user are never freed by the generated code.

## Hydration

What was built (the smallest design that works):

- The scope is the region, not the element. Every reactive region is already
  wrapped in `<!--salam:N-->` and `<!--/salam:N-->` markers, and the markers are
  the same in the server HTML and in the client render, because both come from
  the same lowering. There are no per element `data-s` IDs: event handlers are
  inline (`onclick="__sl_ev_3()"`) and survive in the server HTML, and the
  client finds a region by its marker.
- The bundle reads `<script type="application/json" id="__salam">` when it
  starts (`window.__salam_state`, with `path`, `pattern`, `status`, `calls`) and
  sets a hydrating flag until the first mount of every region is done.
- Mounting a region renders its view from the state into a template and
  patches the nodes that are already there (`__salam_kids`), so matching
  server nodes are kept, not replaced. Test: no element is removed during
  hydration.
- Mismatch: while hydrating, a region whose server nodes differ from its fresh
  render (nested regions are compared empty, each is checked on its own turn)
  logs `salam: hydration mismatch in region N, it is rendered again from the
  state` through `console.warn` and the patch makes it equal. Nothing throws. A
  region the server left empty (a view that needs a value only the browser
  has) is simply filled on load without a warning; the first paint is the server
  HTML.
- `each` rows with per row state (a component with variables or event handlers
  inside `each`) are rendered by the server too: rows take their slots in render
  order, starting from zero on every request, which is the order the bundle
  uses on its first render.
- A style value that is only known when the page renders (it reads a parameter
  or a state, or sits in a style `if` on one) is rendered by the server with the
  same class name the bundle computes, `s` and a hash of the property, the state
  and the CSS text. The rules of one request are written into
  `<style data-salam="ssr">` at the end of `<head>`.
- Variable values are not serialized: views compute them from the route and the
  initial values again. A value that only a server func can give travels in
  the call cache.
- Component state starts when its component is entered, on the server and in the
  browser: the first render of a region runs its initialisers, so a page calls
  only the server funcs of the route it shows, and nothing runs when the server
  starts. A state variable whose initial value is not a constant is the zero
  value of its type until then.

Call cache for server funcs (the contract with the server func stubs):

- Key: `Name:HASH:N` where `HASH` is the 8 digit lower case hex FNV-1a (32 bit)
  of the UTF-8 bytes of the argument JSON text (`{"id":3}`, the same text the
  wire protocol sends) and `N` counts earlier calls with the same `Name:HASH`
  in this render, from 0. So two identical calls that returned different values
  replay in order.
- Server: `ssrpage.PageCallKey(name, argsJson)` gives the key (call it before
  `PageCallPut` for the same call), `ssrpage.PageCallPut(key, valueJson)` stores
  the result, and the default `__salam_ssr_render_end()` returns
  `ssrpage.PageCalls()`, a JSON object that is embedded as `calls`.
- Browser: `__salam_call_key(name, argsJson)` returns the next key (it counts
  occurrences from page load), and `__salam_call_cache_get(key)` returns the
  stored value once, or `undefined`. A stub that gets a value returns it at once
  and does not fetch. The hooks exist before the route is set and before any
  region is mounted, and the cache and the counters are cleared when hydration
  ends, so later calls always go to the network. Page level globals are
  initialised before the hooks: the server does not record their calls.
- A difference between the cached and a fresh value is not an error: the next
  state change renders it.

Not built: serializing page variables and per element IDs.

## Build and run

| command | result |
| --- | --- |
| `salam build --platform=web` | static site, as today |
| `salam build --platform=web --ssr[=DIR] [project]` | `DIR/server` (a native executable made from the page AST lowered for the server: router, guards, renderers) and `DIR/public` (bundle, CSS, assets, prerendered pages for routes with no parameters and no guard); `DIR` defaults to `dist` |
| `salam serve --render [project] [--port=N] [--host=H]` | builds into a scratch directory, runs the server, rebuilds on save and swaps the server; the browser is not reloaded yet |

Writing the output folder. `--ssr=DIR` builds into `DIR.tmp` and swaps it in
whole with two renames, so a running server never reads half written files
(there is a short moment when `DIR` does not exist). A lock folder `DIR.lock`
holds the pid of the build; a second build on the same `DIR` stops at once with
a message naming that process, and a lock whose process is gone is taken over.

Modifier order: `server` is always the last modifier, `pub server func`. Other
orders, such as `server pub func`, are rejected with a message that says so, as
for every other modifier; they are not accepted silently.

`public/` of the project is copied into `DIR/public` first. The shell page (the
web build with empty `<!--salam:N--><!--/salam:N-->` regions) is written to the
hidden file `DIR/public/.shell.html`; the server fills the regions per request
and never serves that file. Prerendered `index.html` copies are in `DIR/public`
for CDNs, but the server renders every page itself (`ssr.PageInit` turns the
static index lookup off). A project with `mode = hash` or its own `main`
function is refused.

The static prerender fills the same regions as the server: regions nested
inside other regions (a stateful component in a layout, for example), rows with
per row state, and style values computed at render time, whose rules go into
the `<head>` of that route's `index.html`.

The generated server reads `PORT` (`0` picks a free port) and `HOST`, serves `dist/public` with
`ETag` and caching headers, and listens behind any reverse proxy. Backend
addresses and secrets come from the environment through `std/env`.

## Static output

The default build (no `--ssr`) has no server to answer `/_salam/fn/<Name>`. A
page that can reach a `server func` is then E289 `'F' needs --ssr`, unless the
entry page sets `server = "https://front.example.com"`, in which case the stub
posts there (the same setting native uses).

## Native

There is no rendering on native. A `server func` call becomes an HTTP call to the
front server named in the app settings, using the wire protocol above, so the
app and the site share one set of functions, and no secret is in the binary.

## Server function lowering

The compiler lowers a `server func F(args): T` three ways, chosen by the
output being built. The choice is made in `compiler/semantic/sema_server_gen.salam`
before function bodies are checked.

| output | what `F` becomes |
| --- | --- |
| server program (default, `--ssr` server) | `F` unchanged, plus a generated wrapper per function and `__salam_register_server_funcs()` |
| web (`salam build --platform=web` and `--platform=js`) | `F` keeps its signature; its body is replaced by a stub that posts to the server |
| native page (`ui_target` native) | same stub, using `net/ssrclient` (HTTP client) |

Server-side. For every server func the compiler adds, as ordinary checked
Salam code, `__salam_srv_<n>(c: i64)`: it reads the JSON `args` object with
`ssr.Args(c)`, decodes each parameter by name with `json.Unmarshal` (a missing
required key, a wrong type or an unknown enum member answers 400 through
`ssr.Reject`; a `T?` parameter may be absent), calls `F`, and answers
`ssr.Ok(c, json.Marshal(result))`. A function declared `throw` runs inside a
`try:`: an error becomes `ssr.Fail(c, "server function failed")` and the real
message is printed on the server only. A call to `F` from server code is an
ordinary in-process call.

The hook `func __salam_register_server_funcs()` registers every wrapper by wire
name with `ssr.Register`. The wire name is the English alias when `F` has one,
else its name. The function exists whenever the program has a server func and
is built as a server program. If a definition with that name is already
present (the `--ssr` generator adds an empty one), its body is replaced, so
there is one definition either way. The imports `net/ssr` and `encoding/json`
are added when the program does not import them. Wire types are the JSON
mapping of `std/encoding/json`: `int` and `float` are numbers, enums are their
member name, structs are objects, `Vector<T>` is an array.

Client-side. The stub body builds `{"name": value, ...}` with `json.Marshal`,
calls `ssrweb.Call(name, args)` (web) or `ssrclient.Call(name, args)`
(native), and decodes the value. On failure a function declared `throw`
throws the server's error text; any other function returns the zero value.
The result of a `server func` call is therefore available at once: the web
stub uses a synchronous request, so a handler or a component body that calls
one blocks until the answer arrives. The `load(...)` form of R9 is not part of
the language yet; when it is, it wraps the same stub.

- Token (web): `ssrweb` reads `<script type="application/json" id="__salam">{"token": "..."}</script>`
  (the SSR build embeds it), then `<meta name="salam-token" content="...">`,
  then asks `GET /_salam/session`, and sends it as `X-Salam-Token`. A 403
  fetches a new token once and retries.
- Server address: the page setting `server = "https://front.example.com"`
  (Persian `سرور`) in the `page:` block. Web: written as
  `<meta name="salam-server">`; the stub posts to it, same origin when absent.
  Native: the page calls `ssrclient.SetServer(url)` at start; without the
  setting `SALAM_SERVER` from the environment is used.
- Not in the client output: the body, and any top level function or global that
  only server funcs use, are dropped from the web program after the checks
  (name based reachability from every non server definition). Native programs
  lose them through unreachable function removal, because the stub no longer
  mentions them.
- A page build writes a global of an imported package only when code that stays
  in the bundle reaches it, so a package that only a server func uses (such as
  `net/http` and the mutexes it creates) leaves nothing in the browser.
- Limits of the pruning: methods in `impl` blocks and struct methods are never
  dropped, even when only a server func uses them, and what they call stays
  too. They are also scanned for E286, so a method that uses `env` is an error
  whenever its type is declared in the page program. Move such code into a
  package the page does not import.
- Limit of the web stub: `ssrweb.Call` is a synchronous `XMLHttpRequest`. A
  call blocks the page until the answer arrives (browsers warn about it), and
  a slow backend freezes the UI. There is no async path yet, because `load(...)`
  (R9) is not in the language; when it is, it will wrap the same stub with a
  non blocking request. Keep server funcs fast, and avoid calling one per
  keystroke or per frame.
- E286: a definition that stays in the web program and uses a member of `env`
  or `ssr` (`env.Get`, `ssr.Request`) is an error naming that member.
- E289: a static web build (`salam build --platform=web` without a `server` setting)
  whose page, handlers or helpers mention a server func is an error. The
  `--ssr` build leaves the check off.

## Diagnostics

| code | kind | message |
| --- | --- | --- |
| E285 | error | `server func 'F' parameter 'x' has type 'T', which cannot cross the network` |
| E286 | error | `'F' runs in the browser but uses 'G', which only exists on the server` |
| E287 | error | `server func 'F' must be declared at the top level`, or `... in the entry file, not in an included or imported one` |
| E288 | error | `two server funcs are named 'F'` (after the Persian name is applied) |
| E289 | error | `server func 'F' is reachable from a static build; build with --ssr or set 'server'` |
| W280 | warning | `server func 'F' looks like backend code ('db'); call your API from here instead` |

## Decisions

| # | decision |
| --- | --- |
| SV1 | separate projects: the front has no data layer, only `server func` that call HTTP APIs |
| SV2 | `server func` is a normal function with a marker; W280 warns on backend looking code |
| SV3 | wire is JSON over POST `/_salam/fn/<Name>`, same origin plus a token |
| SV4 | `env` and server bodies never reach a client output (E286) |
| SV5 | SSR is opt in (`--ssr`); static stays the default |
| SV6 | hydration by stable site IDs and an embedded state and call cache; mismatch re-renders one scope |
| SV7 | native calls the front server through the same protocol |

## First implementation steps

1. `server func` parse and checks (E285, E287, E288), no output change yet.
2. Server-side runtime package `net/ssr`: registry, endpoints, token, `request()`, `env`.
3. `salam build --platform=web --ssr`: generated server, render per route, guards, 404 (done).
4. Stubs: JS stub and native stub; `load(...)` integration; E286, W280.
5. Hydration: embedded state, call cache keys, per scope warning (done).
6. `salam serve --render` with rebuild (done, no browser reload); docs and site pages (en and fa).
