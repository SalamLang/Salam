---
title: Layout on the web
part: Layout language
summary: Building web output from the layout DSL: salam build --platform=web, HTML/CSS/JS, browser events/DOM, parameterized rendering, and serving pages
seo_title: Salam layout on the web: build and serve | Salam course
description: Using Salam layout DSL for the web: compile pages to HTML/CSS/JS with salam build --platform=web, inline and multi-page builds, browser events and DOM, parameterized/runtime HTML rendering, and serving with Salam/net.http.
keywords:
lead: When targeting the web, Salam's layout DSL compiles to HTML, CSS, and (when needed) JavaScript. This lesson focuses on web-specific output and runtime behavior: building, browser/DOM interactivity, and serving pages.
---

## Building web output {#build}

`salam build page.salam --platform=web` produces `page.html` and `page.css`, plus `page.js` when scripts/events are present. Use `--inline` for a single self-contained HTML file. With a folder of pages (e.g. `salam build pages --platform=web`) each page gets its own HTML and they can share a common `style.css`. With no filename, the tool typically builds `main.salam` if present, otherwise layout pages in the folder.

Styles are extracted into generated classes/rules in the style sheet so HTML stays compact and reusable.

## Browser events and DOM {#events}

Event attributes such as `click`, `submit`, `input`, `change`, etc. become interactive behavior in the browser. Salam handlers attached to events are compiled into the page script for web builds. In handlers you can work with the DOM (e.g. `dom.ById`/`dom.Query`) as covered in the events lessons.

See [Mouse events](/learn/layout/events/mouse/) through [State, the DOM and timers](/learn/layout/events/dom/) for the full browser event/DOM model.

## Parameterized layouts and runtime rendering {#runtime}

Parameterized layouts can render HTML at runtime with request-specific data, which is useful for Salam web servers. Inserted parameter text is escaped for safety. For sensitive/structured values (URLs, colors, lengths, etc.) validate/parse them appropriately before use.

{{example.layout-runtime}}

{{example.layout-server}}

## Optional and null values {#optional}

A value written `null`, or a value of an optional type (`str?`, `int?`, `web.Url?`), leaves the attribute _not set_ instead of writing an empty one. On the web there is no HTML attribute, no style declaration and no text; when the value changes between empty and present the attribute is added and removed again. The word `"null"` in quotes is just text.

```salam
struct Work:
    pub title: str?
    pub note: str?
end

page Row(w: Work):
    link: url = "/x" title = w.note content = w.title end
end

page:
    paragraph: content = "Works" end
end
```

A map lookup such as `works().Get(id)` gives the zero value for a missing key, so it is not optional by itself: make the field `str?` to be able to say it is missing.

A _required_ attribute, such as `url` on `link` and `image`, cannot be null. A literal `null` or an optional value there is error E300. Give it a value with `.UnwrapOr(default)` or `.Unwrap()`, or use `.value` inside `if x.IsSome():`. Values of a plain type are not affected.

## Serving and web projects {#serve}

Built files can be hosted on any static web server, or served locally/production with [`salam serve`](/learn/serve/). Salam programs can also return rendered HTML using networking packages such as `net.http` and `net.router`.

{{example.layout-inbox}}

## Notes {#limits}

- Browser features (forms behavior, media APIs, scrolling, clipboard, storage, etc.) are web-environment specific.
- Interactive pages rely on the page script running in the browser.
- For browserless native windows, see [Layout in native apps](/learn/layout/native/).
