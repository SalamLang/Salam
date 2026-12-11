# One shape for every Salam app

Status: proposed 2026-12-11. Builds on `UI_DSL.md`, `ROUTING.md` and
`SERVER.md`; where this file and those disagree, this file wins for project
layout, render modes and data loading.

## Goal

A Salam app is written one way. Whether it is served as static files, as a
single page app, rendered on a server, or built as a desktop, Android or iOS
app is a setting in `salam.toml`, never a change to the source.

The compiler, not a style guide, keeps the code tidy: it knows where each kind
of code lives, it has one way to load data, and it warns when a page grows into
one large block instead of being built from components.

The test for the whole design:

> `salam init --web=spa`, change `web = "spa"` to `web = "ssr"` or
> `web = "static"` in `salam.toml`, run `salam build`. It succeeds with no
> source edit, and so does the way back.

`tests/en/cli/init_modes` runs that test. The three `salam init` outputs, in
English and in Persian, differ only in `salam.toml`.

## Where things were (2026-12-11)

| | page | spa | ssr |
| --- | --- | --- | --- |
| starter | one file, component and page together | `main.salam`, `pages/`, `components/` | `main.salam` with the header markup and a server func, `pages/` |
| router | none | `mode = "hash"` in the source | history only, `--ssr` refuses hash |
| data | none | a server func is E289 | server func called in a component |
| browser call | none | synchronous request | synchronous request after hydration |

Already built and kept as they are:

- File routes, `_layout`, `Outlet`, guards, prerender (`ROUTING.md`).
- `server func`, the wire protocol, stubs for web and native, E285 to E289,
  W280 (`SERVER.md`).
- The SSR call cache: results of server funcs called while rendering travel
  in the `__salam` state block, and the browser replays them during
  hydration instead of fetching again.
- The bound variable: `post := Article(slug)` in a component is fetched again
  only when an argument or the address changes.
- `on mount`, `on unmount`, `on change` (`component_hooks.salam`).

## 1. Project layout

```
salam.toml        web mode, router, base, server address, lint limits
main.salam        the app shell: page: settings, chrome around Outlet
pages/            one route per file ([id], [[opt]], [...rest], _layout, _404)
components/       one pub component per file, file name = component name
server/           server funcs and the types they return, one topic per file
stores/           state shared by several components, and the funcs that change it
lib/              plain helpers, included as packages where they are used
public/           files copied as they are
```

`server/` and `stores/` are new. Like `components/`, they are found by the
compiler when the entry file is `main.salam`; no `include` is written for them.
Their declarations become part of the entry program:

- `server func`, structs, enums, consts and `pub` funcs and globals keep their
  names, so pages and components call `Forecast(city)` and read `cart`
  directly.
- A func or global without `pub` is private to its file, the same rule as a
  helper func in a component file.

So a `server func` in `server/weather.salam` is in the entry program, and E287
("declare it in the entry file") does not apply to it. E287 stays for files
brought in with `include` or `import`.

### What may go where

Placement is checked in project mode (entry `main.salam`). The first release
reports warnings; the next minor release makes them errors.

| file | holds | moves elsewhere |
| --- | --- | --- |
| `main.salam` | `page:` with settings, chrome around `Outlet`, includes, imports | `server func` to `server/` (W307), a component to `components/` (W308) |
| `pages/x.salam` | one pub route component and its route settings | `server func` to `server/` (W307), a private helper component to `components/` (W310), a mutable global to `stores/` (W311) |
| `components/x.salam` | one pub component named after the file, private helpers | `server func` (W307), a second pub component or a name that does not match the file (W309), a mutable global (W311) |
| `server/x.salam` | server funcs, their types, private helpers | a component or `page:` (E307) |
| `stores/x.salam` | globals and the funcs that change them | a component or `page:` (E307), a `server func` (W307) |

Filename and component name: `components/site_header.salam` holds
`SiteHeader`; subfolders are free (`components/form/field.salam` holds
`Field`). The name check applies to English names; a Persian component name
is not compared with its filename.

A single file program (`salam build page.salam`) has no folders and gets only
the size rules of section 4.

## 2. Render mode is a setting

```toml
[project]
type = "dsl"
web = "spa"          # static | spa | ssr

[web]
router = "history"   # history | hash
base = "/"
server = ""          # address of the front server when the build has none
```

| `web` | output | server funcs |
| --- | --- | --- |
| `static` | HTML per route, bundle, assets | run once at build time for each prerendered route; the results are in the page. A call that needs a live server (from a handler, or on a route with parameters and no `prerender`) is E289 unless `[web] server` is set |
| `spa` | one shell page, bundle, assets, and `server` when the project has a server func | called from the browser; the generated server answers `/_salam/fn` and serves the shell for every route, no rendering |
| `ssr` | `server` and `public/` | run during the render; the call cache carries the results to the browser |

- `page` is the old name of `static`. It is still read, with a note that says
  to write `static`.
- `--ssr` on the command line overrides the setting for one build.
- `router` and `base` in `salam.toml` are the same settings as `mode` and
  `base` in `page:`. Both places are read; when both are set and differ, it is
  an error naming both. `hash` with `web = "ssr"` is an error in `salam.toml`
  (E310), not a surprise at build time.
- Native, Android and iOS builds ignore `web`. Server funcs call `[web] server`
  (or `SALAM_SERVER`).

## 3. Loading data

One way, the same for every output:

```salam
// server/weather.salam
pub struct Report:
    pub city: str = ""
    pub temp: int = 0
end

server func Forecast(city: str): Report:
    ...
end
```

```salam
// components/weather_card.salam
pub component WeatherCard(city: str):
    data := load(Forecast(city))
    if data.loading:
        Spinner: end
    end
    if data.error != "":
        Notice:
            text = data.error
        end
    end
    if data.ready:
        paragraph:
            content = data.value.city + " " + data.value.temp
        end
    end
end
```

`load(F(args))` (Persian `بارگذاری`) takes one direct call of a server func
and gives a `Load<T>`:

| field | meaning |
| --- | --- |
| `loading` | the call is on its way |
| `ready` | `value` holds the answer |
| `error` | the error text, empty when there is none |
| `value` | the answer, the zero value of `T` until `ready` |

| output | what happens |
| --- | --- |
| ssr | awaited during the render (budget of `SERVER.md`); the result is in the call cache, so the first paint is `ready` and the browser does not fetch |
| static | resolved at build time for prerendered routes, same as ssr |
| spa and web after hydration | asynchronous request; the region shows `loading`, then `ready` or `error` |
| native | the stub call through `ssrclient`, then `ready` or `error` |

A new argument value starts a new call; an answer to an older call that
arrives late is dropped. Leaving the component drops a pending answer.

Rules:

- E308: the argument of `load` must be a direct call of a server func.
- W319: a server func called directly in a component body or a handler, not
  through `load`. A direct call blocks the page while it waits. Server code
  (another server func) calls server funcs directly.
- `load` is the only reading form. Changing data from a handler is an ordinary
  call to a server func for now; it moves to an asynchronous form in the same
  release that makes W319 an error.

Why the argument form and not the `load(() : T: F(x) end)` lambda of R9: the
compiler already treats `x := F(args)` as a bound value that is fetched again
when its arguments change (`li_server_type`, `salamWsStale`). `load(F(args))`
is that same value made asynchronous and given a loading and an error state.
It needs no lambda, and it keeps one way to fetch: arbitrary code in a lambda
would be a second, unchecked way.

## 4. Size and shape

Warnings, with limits in `salam.toml`:

```toml
[lint]
max_elements = 40
max_depth = 6
max_handler = 8
max_props = 8
```

| code | rule |
| --- | --- |
| W313 | a component or route has more than `max_elements` elements |
| W314 | elements nested deeper than `max_depth` |
| W315 | the same element subtree of 6 or more nodes appears twice in one file |
| W316 | an event handler lambda has more than `max_handler` statements |
| W317 | a component has more than `max_props` parameters |
| W318 | a route component of more than 15 elements uses no component |

The counts are structural (elements, statements), so formatting and comments
do not change them. A limit can be raised in `salam.toml`, not turned off.

## 5. Portability

`salam check` on a project checks it for every mode, not only the one in
`salam.toml`, so changing the mode never shows a new error:

- E286: browser code uses a server only name (built).
- E289: a server func needs a live server in a static build (narrowed as in
  section 2).
- E310: `router = "hash"` with `web = "ssr"`.
- W320: a browser only call (`dom`, `web.browser`, timers) runs while a
  component is created, outside `on mount`, a handler or a timer; it fails
  during a server render.

## 6. Tools

- `salam init --web=static|spa|ssr`: one set of files, `salam.toml` is the only
  difference. `--web=page` still works and writes `static`.
- `salam new page blog/[slug]`, `salam new component SiteHeader`,
  `salam new server Weather`, `salam new store Cart`: write the file in the
  right folder with a starter body, in the project's language.
- `salam fix --structure`: moves server funcs to `server/`, components out of
  `main.salam` and `pages/` into `components/`, mutable globals into
  `stores/`.
- The language server offers "Extract component" on a selected element.

## Diagnostics

| code | kind | message |
| --- | --- | --- |
| E307 | error | `'%s' holds server or state code only; move '%s' to components/ or pages/` |
| E308 | error | `load needs a direct call of a server func, like load(Forecast(city))` |
| E310 | error | `router = "hash" cannot be used with web = "ssr"` |
| W307 | warning | `server func '%s' belongs in server/` |
| W308 | warning | `component '%s' belongs in components/` |
| W309 | warning | `'%s' should hold one pub component named after the file` |
| W310 | warning | `helper component '%s' of a route belongs in components/` |
| W311 | warning | `shared state '%s' belongs in stores/` |
| W313 to W318 | warning | section 4 |
| W319 | warning | `server func '%s' is called directly; use load(...)` |
| W320 | warning | `'%s' needs a browser; call it in 'on mount' or a handler` |

Each message has a Persian text in `compiler/i18n.salam` and an error fixture in
`tests/en/page/errors/` with its Persian twin.

## Order of work

| batch | content |
| --- | --- |
| 1 | `web = static`, `[web]` table, `server/` and `stores/` folders, placement warnings W307 to W311 and E307, `salam new`, one starter for every mode |
| 2 | `load` (web asynchronous path, ssr and static through the call cache, native), E308, W319 |
| 3 | static builds run server funcs at build time; spa builds ship the functions only server |
| 4 | size rules W313 to W318, `[lint]`, portability W320, E310 |
| 5 | `salam fix --structure`, "Extract component" in the language server |
| 6 | the site app moves to this layout; the warnings become errors in the next minor release |

The site builds with the repository's own `./salam`, so it can move as soon
as a batch is merged.
