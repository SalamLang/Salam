# File routes: the pages folder is the route table

Status: implemented (2026-11-22). Replaced the `routes:` block of
`UI_BEHAVIOUR.md` section 7 and of #3757, #3791 and #3801.

## Why

The `routes:` block is a second small language inside the page language: a
table of quoted patterns, with guard and title settings on each
line. A folder already is a tree of paths, and every project has one. Making the
folder the table adds no syntax, keeps one place to look, and gives guards and
layouts a natural scope (a folder).

## The tree

```
main.salam
pages/
  index.salam                 /
  about.salam                 /about
  login.salam                 /login
  docs/
    index.salam               /docs
    [topic].salam             /docs/:topic
    archive/
      ([year]).salam          /docs/archive/:year?
  user/
    [id].salam                /user/:id
  admin/
    _layout.salam             wraps every page below /admin
    index.salam               /admin
    users.salam               /admin/users
  _404.salam                  *  (any other path)
```

| filename | pattern segment |
| --- | --- |
| `index.salam` | the folder itself |
| `name.salam` | `name` |
| `[id].salam` | `:id` |
| `([id]).salam` | `:id?` (optional, as `/docs/:topic?`; `[[id]]` is not a valid name) |
| `[...rest].salam` | trailing `*rest` (the component parameter `rest` receives the remaining path) |
| `_404.salam` | `*` fallback |
| `_layout.salam` | not a route; wraps the folder (see below) |

Segment names are ASCII letters, digits, `-` and `_`. A Persian URL uses the
`route` setting (below), the filename stays ASCII.

## A route file

A route file declares exactly one `pub component`. Its parameters are the path
parameters, typed from the component, as today (`str` and `int`, defaults make
a parameter optional).

```salam
pub component User(id: int):
    page.Guard(signed_in())
    title = "User " + id
    heading: size = 1 content = "User " + id end
    Link: to = "/" content = "Back" end
end
```

A guard is a call, `page.Guard(condition)` (Persian `صفحه.نگهبان(...)`), and
it must be the first line of the component body, above every setting, style and
element, never inside `if` or `each` (E268; `guard = x` is E268 too). The
condition is re-checked when its state changes, and a constant `true` or `false`
is folded at build time. The settings `title` and `route` follow it. A route
whose guard is false is skipped, so the next matching route
shows (usually `_404`). There is no `redirect` setting: code that wants to send
the visitor elsewhere calls `page.route.Redirect(path)`. One more is new: `route`,
a text that replaces the path derived from the filename (`route = "/کاربر/:id"`).

## Helper functions

A route file, a layout file and a component file can declare functions next to
their component. They are private to the file: its components, event handlers,
derived values, `title` and `page.Guard` can call them, and another file can
declare the same name without a clash. A standard package they use is imported
in the same file.

```salam
func describe(n: int): str:
    ret n == 1 ? "one item" : n + " items"
end

pub component Home:
    count := 0
    button:
        content = describe(count)
        click = (): count++ end
    end
end
```

Only functions and imports are taken from such a file. A type, constant or
global that more than one function needs goes in a package.

## Layouts

`_layout.salam` declares one `pub component` with an `Outlet`, or with several
in different elements or `if` branches (each shows the page with its own state). It wraps every
route file in its folder and below, nested from the outside in. Its `page.Guard`
applies to the whole subtree, so a section is protected once.

```salam
pub component AdminLayout:
    page.Guard(signed_in())
    nav: Link: to = "/admin/users" content = "Users" end end
    Outlet: end
end
```

## A new parameter is a new page

When only a path parameter changes (`/items/1` to `/items/2`, also an optional
one or `[...rest]`), the page is built again: its variables, the state of the
components in it and what was typed or opened start over, as on a first visit.
That is also true for Back and Forward. A change of the query or the fragment
alone keeps the page, and the layouts around it keep their state. State that
should outlive a parameter belongs in a layout or in a global.
A prerendered parameter page with no variables, components or lists holds no
state of its own and is updated in place.

## What the compiler does

1. Finds `pages/` next to the entry file (`main.salam`). No folder, no routes,
   and `Outlet`, `Link`, `page.route.GoTo` keep their current meaning only when a folder
   exists.
2. Walks it in sorted order and builds the same `LoRoute` table that
   `compiler/sal_layout/layout_routes.salam` builds from the block today
   (pattern, component, guard, title, rank). Everything after that,
   matching with `nav.Match`, ranking with `nav.Rank`, history and hash modes,
   the native stack and prerender per static route, is unchanged.
3. Project wide settings that were `mode` and `base` inside the block move to
   the entry page: `page: mode = hash base = "/app" ... end`.

Two files that can match the same path with the same rank are E280. A route that
is fully shadowed by a more specific one (same match set) is reported as E280 too,
so every file in the tree is reachable.

## Trailing slashes

`trailing slash = true` in the entry page block (Persian `اسلش پایانی = درست`)
keeps addresses such as `/std/` and `/learn/loops/`. The server answers them
with 200 and redirects the slashless form to them, and links, `page.route.GoTo`,
`page.route.Redirect` and the browser history use them. A path whose last part
contains a dot, such as `/logo.svg`, never gets a slash. `page.route.path` and
the route patterns stay slashless. The default is `false`, which redirects a
trailing slash address to the slashless one. A page server (`web = "ssr"`) sends this redirect
as `301` in both directions, with the query kept in `Location`, so search engines keep one address;
a redirect that the page code asks for (`page.route.GoTo`, `Redirect`) stays `302`. Hash routes ignore
the setting.

## Response headers of a page server

A page server (`web = "ssr"`) reads `public/_headers` when it starts. Each line is `Name: value`; empty lines
and lines that start with `#` are skipped. These headers are added to every page, static file and 404
answer (HSTS, a Content-Security-Policy, `X-Frame-Options`, `Referrer-Policy` and so on). The file itself is
never served. `Server` and `X-Powered-By` name only `Salam`, without the version.

The `[web.headers]` table of `salam.toml` adds more, one `Name = "value"` per header, and `security = "strict"`
in `[web]` adds `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`,
`Referrer-Policy: strict-origin-when-cross-origin` and `Content-Security-Policy: frame-ancestors 'none'`.
The build writes them into `_headers` of the output next to the lines of `public/_headers`. A name that
`public/_headers` already has wins over the table, and a name in the table wins over the preset, so a project
can loosen one line of the preset.

### Headers for some paths

A line of `_headers` that starts with `/` or `*` and has no colon opens a route block. The indented
`Name: value` lines under it are sent only for paths that match it, after the headers for every path, so they win:

```
/admin/*
  X-Robots-Tag: noindex
*.woff2
  Access-Control-Allow-Origin: https://example.com
/app.js
  Cache-Control: public, max-age=60
```

`/prefix/*` matches a path that starts with the prefix, `*.ext` a path that ends with it, `/*` every path and
anything else one exact path. The block applies to pages, static files and 404 answers, and it also replaces the
`Cache-Control` and the `Access-Control-Allow-Origin` that the server picks for a static file. In `salam.toml` a
sub table of `[web.headers]` is such a block: `[web.headers."/admin/*"]` with `X-Robots-Tag = "noindex"`.

The value `none` keeps a header off. `Access-Control-Allow-Origin: none` removes the `*` that font files get,
and `Server: none` together with `X-Powered-By: none` leaves both name headers out of every answer, also the
fast path of files sent from a static folder (`http.DropTokens`, `ssr.TokensDropped`). In `salam.toml`:

| Setting in `[web]` | Writes |
| --- | --- |
| `server_header = false` | `Server: none` and `X-Powered-By: none` |
| `cors = "https://example.com"` (or `"*"`, `"none"`) | a block with `Access-Control-Allow-Origin` for `/assets/*`, `*.woff2`, `*.woff` and `*.ttf` |
| `long_cache = ["fonts", "/img/"]` | a block with `Cache-Control: public, max-age=31536000, immutable` per folder (`/fonts/*`, `/img/*`) |

`long_cache` is for folders whose files never change under one name; `/assets/` and names with a hash already
get that lifetime. A block written by hand in `public/_headers` or a sub table of `[web.headers]` comes later in
the file than these three and wins over them.

## Asset names of a page server

`salam build --platform=web --ssr` writes the script and the style sheet as `index.<hash>.js` and
`index.<hash>.css`, where the hash is ten hex digits of the file content, and the page shell points at them.
The server gives a file with a hash in the name a year of caching (`immutable`), so a rebuild with changed
code is a new address and nothing stale is served. Files of `public/` keep their names. The static, single file and
`spa` builds keep `index.js` and `index.css`. The lazy chunks of a split build (`--minify` with many route pages)
are named `index.r1.<hash>.js`, where the hash is the one the chunk registers itself with (eight hex digits, at
least one a digit), and the loader requests that name, so every chunk is cached for a year by the page server and
a changed chunk is a new address.

## sitemap.xml and robots.txt

`sitemap = "https://example.com"` in the `[web]` table of `salam.toml` makes the build of a page project
(`web = "ssr"` or `"static"` with history routes) write `sitemap.xml` from the pages it writes: the home
page when it is static, every static route and every path of a `prerender` list. A page with a `canonical`
is listed under that address, `alternate` values become `xhtml:link` alternates, and a page with
`robots = "noindex"` is left out. Guarded routes and parameter routes without a list are not known at build
time and are not listed (see `sitemap_paths` below). It also writes a `robots.txt` that allows everything and names the sitemap. A
`sitemap.xml` or `robots.txt` that is in `public/` (not written by salam) is never replaced. Hash routes
have no pages and get no sitemap.

`sitemap_lastmod` in the same table adds a `<lastmod>` to every entry: a date such as `"2026-12-01"` (a
full date time starting with the date is fine too) or `"build"` for the day of the build. Another value
gives a warning and no `lastmod`.

A route component can set its own date with `og updated time = "2026-11-05"` (the `og:updated_time`
meta tag). It replaces the `sitemap_lastmod` value for that route, and for every prerendered path of it.
The value must be known at build time; a value that is not a date gives a warning.

`sitemap_paths = "PostPaths"` in the same table names a `server func` that takes nothing and returns
`Vector<str>`, the paths the build cannot know, such as `/post/hello` for `post/[slug]`. The build does not
run it. A page server (`web = "ssr"`) calls it each time it answers `/sitemap.xml` and adds one entry per
path after the entries the build wrote. A path starts with `/`, others are skipped, and a path already in
the file is not repeated. Non ASCII letters, spaces and markup characters are encoded. An added entry gets
the `sitemap_lastmod` value, but no `alternate` links and no check of the page's `robots`. The file has at
most 50000 entries. A function that is missing, throws or has another result type gives status 503, and
the server writes the reason to its error output. The name is the English one if the function has an
`@en` name. Like every server func it can also be called by the browser, so it returns only public
paths. A `sitemap.xml` in `public/` still wins, and a static build ignores the setting.

## Content-Security-Policy

By default a handler (`click = ...`) is written as an inline attribute such as `onclick="__sl_ev_1()"`, which a
policy without `'unsafe-inline'` blocks. `csp = "strict"` in the `[web]` table of `salam.toml` writes it as
`data-salam-on-click="__sl_ev_1()"` instead (the key of a table of handlers in the page script) and the script
runs it from one `document` listener per event type. The HTML then has no inline handler attribute, also
in server rendered pages and in parts the script renders later. Handlers of a component used more than once
keep their own state: the server adds `data-salam-at` with the instance numbers.

With `csp = "strict"` these headers are enough for a page that uses no inline script or style of its own:

```toml
[web.headers]
Content-Security-Policy = "default-src 'self'; script-src 'self'; style-src 'self'; frame-ancestors 'none'"
```

What the output needs, and the limits:

- `script-src 'self'` for `index.js` (`web = "ssr"` and `"static"` write it as a file). A build with
  `--inline` puts the script and the style in the HTML itself and needs a nonce or a hash: a strict policy
  does not fit it.
- `style-src 'self'` for `index.css`. The test page (a state value shown in a paragraph) needs nothing
  more; a `style` attribute written by hand in HTML is not covered.
- The state block `<script type="application/json" id="__salam">` is data, not code, and needs nothing.
- The offline page of a PWA still has one inline `onclick` (reload button) and is not covered.
- A handler written as a text (`click = "alert(1)"`) is run from the table too, so it needs no `unsafe-inline`
  either, but it still needs `script-src` to allow the script file.

## Diagnostics

| code | kind | message |
| --- | --- | --- |
| E280 | error | `two files give the same route: 'pages/a.salam' and 'pages/a/index.salam'` |
| E281 | error | `file 'pages/user/[id].salam' has no parameter 'id' in its component` |
| E282 | error | `route file 'pages/x.salam' must declare exactly one pub component` |
| E283 | error | `'_layout.salam' in 'pages/admin' has no Outlet` |
| E284 | error | `'pages/a b.salam' is not a valid route file name` |

The router codes E264 to E267 and E263 keep their meaning where a check still
applies (parameter types, optional defaults, unknown setting); E265 (`Outlet`
or `page.route.GoTo` without routes) now says "without a pages folder". They were
E256 to E259 until those numbers were found to belong to the ownership checks.

## Project components

Convention: `components/` holds the `pub` components of a page project,
`pages/` holds the routes, and everything else is included explicitly.

```
shop/
  main.salam
  pages/
    index.salam
    product/[id].salam
  components/
    card.salam
    shop/badge.salam
  ui/
    price_card.salam
  lib/
    format.salam
```

In a project (entry named `main.salam`) the compiler looks for a folder named
`components/` next to it. If it exists, every `.salam` file in it, in sorted
order and recursively, is read. Files without a component are ignored. Every
`pub component` of the others is imported without `include`; a component
without `pub` stays private to its file (E232). Hidden folders,
`node_modules`, `build`, `dist`, `out`, `target`, `vendor`, `tests`, `test`,
`__tests__`, folders with their own `main.salam`, `*_test.salam` and
`*.test.salam` files are not read. Folders nested deeper than 12 levels are
not followed and a folder reached twice through links is read once, which ends
symlink loops.

Without a `components/` folder nothing is imported by name. A file anywhere
else (`lib/`, `ui/`, next to `main.salam`) is used only through an explicit
include. For a component file it is a line inside the `page:` block or a
component body, with a path relative to that file:

```salam
page:
    include = "ui/price_card.salam"
    Outlet: end
end
```

Functions are loaded by a top-level `include "lib/format.salam"` (no `=`) in
`main.salam`. The file starts with `package format` (the filename), only its
`pub` names are visible, and a page or component calls them as
`format.Money(n)`. The `=` form does not share functions with the including file
(a component file keeps its own, see "Helper functions") and the top-level form
does not import components.

Using a component that lives outside `components/` without including it is the
usual unknown element error (E111), with the hint
`a pub component 'PriceCard' exists in the project outside components/; move it
to components/ or include it`. A name that the standard kit also has, such as
`Card`, resolves to the kit element instead. `pages/` is route files only.

The duplicate check is `E291`; it covers `components/`, `main.salam` and the
route files together, so a `pub component` in `pages/about.salam` and another
`About` in `components/` clash:
`two pub components are named 'Card': 'components/shop/card.salam' line 13 and 'components/ui/card.salam' line 13`.
A single file build, the playground and runtime layouts behave as before.

## Migration

The `routes:` block is gone: it is no longer parsed, so a program that still
writes it gets the ordinary syntax error. There is no warning release and no
migration tool; each route line becomes a file by hand: the pattern is the
filename, `title` moves into the component body, a guard becomes its first line `page.Guard(...)` (a `redirect`
becomes a `page.route.Redirect` call in code), and
`mode` and `base` move to the entry `page:` block. The tests, docs and learn
pages that used the block were converted to folders.

## Targets

- **web**: unchanged from #3757: History API or hash mode, a page per static
  route, a fallback `index.html` for parameter routes. With SSR (`SERVER.md`)
  the server answers every route itself.
- **native**: the folder is compiled into the in binary table; `page.route.GoTo`,
  `page.route.Back` and `page.route.Redirect` use the screen stack. There is no folder at
  runtime.

## Constants in the page block

`lang`, `dir`, `base`, `title`, `description` and the other head settings of
the `page:` block take a constant as well as a literal: a `const` of the
program, a `pub const` of an included package (`site.HOME`), a `-dNAME=VALUE`
of the command line, and texts joined with `+`. One source then builds one site
per language:

```salam
page:
    lang = SITE_LANG
    dir = SITE_DIR
    Outlet: end
end
```

```sh
salam build --platform=web --ssr -dSITE_LANG="fa" -dSITE_DIR="rtl"
```

## Head settings of a route

A route file may set the head of its page, with the names the `page:` block
accepts (Persian names in the same way): `description`, `keywords`, `author`,
`robots`, `canonical`, `theme color`, `og title`, `og description`, `og image`,
`og image width`, `og image height`, `og image alt`, `og url`, `og type`,
`og site name`, `og locale`, `twitter card`, `twitter image alt`,
`twitter site` and `twitter creator`. `alternate` (Persian `زبان جایگزین`)
lists links to the same page in other languages, each item a language code, a
space and an address. A value, like `title`, may use the path parameters,
the values of the component and what a server func returned.

Settings of the `page:` block that belong to the whole page (`favicon`, `refresh`, `charset`, `viewport`, `theme key`, `paper size`, `paper margin`, `layer order` and `server`) have no effect in a route. The build reports each one it finds there as `W374` and says to set it in `main.salam`.

```salam
pub component Article(slug: str):
    post := LoadPost(slug) as Post
    title = post.title
    description = post.summary
    canonical = "https://example.com/article/" + slug
    og title = post.title
    og image = post.image
    alternate = [
        "fa https://example.com/fa/article/" + slug,
        "x-default https://example.com/article/" + slug
    ]
    heading: size = 1 content = post.title end
end
```

Each setting is drawn with the page as a hidden `span`, so it changes with the
values it uses. The generated server, both writers of pre-rendered pages and
the script in the browser copy it into the head. A route setting replaces the
same tag of the `page:` block. A route without it, or an empty value, shows the
tag of the `page:` block again, or none. `404.html` carries the tags of the
`page:` block until the script runs. A `_layout` takes none of these settings,
and a native app ignores them.

### An unknown path parameter

A path that matches no route is `_404`, with status 404 from the generated
server. A page can refuse a parameter with its guard, which may name the path
parameters and call a server func, as `title` may:

```salam
pub component Article(slug: str):
    page.Guard(Known(slug))
    title = TitleFor(slug)
    heading: size = 1 content = slug end
end
```

A refused path shows `_404` with status 404. In the browser the guard runs again
after changes to the page, and each run of a server func is a request, so keep
such a guard cheap. A guard in a `_layout` has no parameters.

A page that loads its data anyway can instead say that it found nothing with
`status` (Persian `کد وضعیت`) and draw its own text:

```salam
pub component Article(slug: str):
    post := LoadPost(slug) as Post
    status = post.found ? 200 : 404
    robots = post.found ? "index" : "noindex"
    heading: size = 1 content = post.found ? post.title : "Not found" end
end
```

The generated server answers with that status (200 to 299 or 400 to 599).
A static host cannot, so pre-rendered pages and client navigation ignore it.

## Static pages stay out of the script

A `--ssr` web build in history mode leaves the markup of a static route out of
the script. The first load script therefore does not grow with the text of the
pages. On client navigation the router fetches that route's `index.html`, takes
the content of the outlet and keeps it in memory, so going back and forward
fetches nothing. The build also writes `404.html`, which a static host serves
for every other path.

Nothing in the source changes. A route is left out when all of these hold:

- its pattern has no parameter, and neither the page nor a layout above it has
  a `page.Guard`;
- the build could pre-render it, and its outlet is plain markup: the page and
  its `_layout` chain have no state, nothing computed while the page runs and nothing
  that is drawn again on its own.

Every other route, `_404` included, is drawn by the script as before. A page
with a handler and no state is left out too; its handlers stay in the script.
Keep changing parts of the frame in `main.salam`, outside `Outlet`.

The runtime checks the fetched content against a hash in the script. A page from
another deployment, a missing file or a failed request reloads the document at
that address, once. Builds without `--ssr` keep every route in the script.

Each such route still costs a few hundred bytes of script for its pattern,
title and hash.

## Pages that need no script

`static_pages = true` in the `[web]` table of `salam.toml` lets a `--ssr` build leave `index.js` and the
hydration state block (`<script type="application/json" id="__salam">`) out of a route that needs neither.
It is off by default, because every link of such a page is then a normal navigation: a full load of the next
page, with no client router, no kept scroll position and no page cache. The build writes the page without
the two tags into the route's `index.html`, and lists its pattern in `public/.noscript`. The generated server
answers a listed pattern with that file; every other request is drawn as before.

The build prints one line per route at the `info` log level, which is shown unless `--log-level` is higher, `static page /counter: ships script, <why>` or
`static page /about: no script`, so a route that still ships script is not a guess. The reason names the
check that failed (an event handler, state or server calls, a region drawn in the browser, a link to the page
inside such a region, a route drawn at runtime by the server, a path of a prerender list) or the whole-build check (a layout script, a
hook, hash routing, a PWA, a store).

The proof is a chain of checks, and any doubt keeps the script:

- the whole build: history routes, no PWA, no `<script` in the page or the head, no script of the design
  system or the theme (the generated layout script is empty), no hook (`mount`, window and key events), no
  `window.__salam_store`, and page code that does not reach the DOM through `salam_js`, `document.` or
  `innerHTML`;
- the route: its pattern has no parameter, neither it nor a layout has a `page.Guard`, and it is plain markup
  (the rule of the section above). Its pre-rendered page must have every region marked by `salam-page`, so a
  frame outside `Outlet` that has state, a computed text or anything drawn again on its own keeps the script
  of all routes;
- the final page: no `on...=` attribute (a handler, even one without state, is in the script), no `data-salam`
  or `data-key` attribute, no `contenteditable`, `javascript:`, `<template>` or `<iframe>`, and exactly one
  script tag (the bundle) next to at most one empty state block;
- the server: it also needs a 200 status and no server func call while drawing the page.

`_404`, the shell, parameter routes and `prerender` paths are never listed. The router marks the link of the
current page with `aria-current="page"` when the script runs; the build writes the same attribute into the
page for each link whose address is the route. A matching link inside a region would change the hash that
other pages check, so such a page keeps its script. The markers `<!--salam:N-->` and `<!--salam-page:...-->`
stay, because the client router of another page fetches this file and takes the content between them.

## Decisions

| # | decision |
| --- | --- |
| FR1 | the `pages/` folder is the table; no route syntax in source |
| FR2 | `[id]`, `([id])`, `[...rest]`, `index`, `_layout`, `_404` |
| FR3 | one `pub component` per route file; its parameters are the path parameters |
| FR4 | `page.Guard(...)` is the first line, `title` and `route` are settings; a layout's guard applies to its subtree; no `redirect` setting, code calls `page.route.Redirect` |
| FR5 | lowering reuses the existing route table, matcher and runtime |
| FR6 | the `routes:` block is removed outright |

## Implementation steps

1. Collect `pages/` into the route list in `layout_routes.salam`, E280 to E284 (done).
2. `route`, `title` as component settings, `page.Guard` as the first line, layouts nested (done).
3. Convert the tests and docs, remove the block (done).
