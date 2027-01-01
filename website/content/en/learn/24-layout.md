---
title: Layout language: common for web and native
part: Layout language
summary: The shared Salam layout DSL for web and native apps: elements, attributes, styles, components, parameterized layouts, and simpler value syntax, plus where web and desktop differ
seo_title: Salam layout language for web and native apps | Salam course
description: Salam layout DSL for web and native UI: a tree of elements, attributes and styles, reusable components, parameterized layouts, and simpler values like 50% and unquoted #hex colors. Explains what is common and how web build (salam build --platform=web) differs from native UI (--ui=native).
keywords:
lead: Salam's layout DSL is a declarative language for building interfaces: the same structure can produce web output (HTML/CSS/JS) or run as a native UI app drawn by Salam. This lesson covers what is common; web-specific details are in [Layout on the web](/learn/layout/web/) and native desktop details in [Layout in native apps](/learn/layout/native/).
---

## What is shared {#common}

In both targets you describe the interface as a tree of elements. A `page:` block (or `صفحه:`) is the root, each element opens with its name and a colon and closes with `end` (`پایان`), and attributes/styles are written as `name = value`. Element text is usually its `content`, elements can nest, and the structure stays readable.

Top-level page settings such as `title`, `lang`, and `dir` belong to the page. English files default to left-to-right; Persian files default to right-to-left. You can set them explicitly when needed.

There is one official spelling for every name in the layout language, and in an English file it has spaces: `font size`, `word break`, `border radius`, `hover background`. Writing it with an underscore or a hyphen, as in `font_size`, is the error E235, and the message tells you the spelling to write. The rule covers spellings that write an official spaced name with `_` or `-` instead of the spaces (a spelling with no separator, such as `fontsize`, is not part of it), for attributes, elements and their state forms, in page and component blocks, in named pages, and in every branch of a style `if`. Names that officially carry a hyphen, such as `data-*` and `aria-*`, keep it. Names you make yourself, such as component names and parameters, are ordinary names and keep their underscores. Persian files keep their own spelling.

{{example.layout-page}}

## Simpler value syntax {#values}

In layout/style values you can now write many values in a shorter form: percentages like `50%` and `100%` without quotes, hex colors like `"#0f766e"` and words like `"solid"` in quotes, units such as `12px`/`1rem`/`200ms` in value contexts, and value lists/groups where supported. For example:

```salam
box:
    width = 50%
    max width = 480
    padding = 16, 24
    background = "#f8fafc"
    color = "#0f766e"
    border = 1, "solid", "#0f766e"
end
```

Bare numbers are typically treated as pixels for length-like properties. Strings (such as text `content`, URLs, or specific textual values) still use quotes.

## Elements, attributes, and styles {#elements}

Element and property names are readable (English and Persian aliases). Common elements include `box`/`div`, `paragraph`, `heading`, `link`, `image`, `list`/`item`, `form`, `input`, and `button`. Boolean attributes like `required = true` are meaningful, while `false` is usually omitted. CSS properties are written alongside elements as attributes.

{{example.layout-form}}

Style properties are plain attributes, and the standard vocabulary is the same on both targets:

{{example.layout-style}}

## Components and reuse {#components}

A `component` (`بخش`) is a reusable piece of UI with parameters, used like a custom element. `content: end` marks the slot where nested children are inserted. To share components across files, include them (e.g. `include = "parts.salam"`, path relative to the including file). A component is private to the file that defines it; write `pub component` (`همگانی بخش`) to let other files use it. Using a private component from another file is error E232. The English name of a `pub component` must be written in PascalCase (`MyCard`, not `my_card`); anything else is error E290, and Persian names are exempt. A component with no parameters is written without parentheses, `component Footer:`. Empty parentheses, `component Footer():`, are error E270. A component may use itself, directly or through another component, to draw a tree, nested comments or folders: put that use inside an `if` or an `each` over the data (E458 otherwise) and give the parameters types (E456). Each node keeps its own state; a recursive component takes no content, and passes a callback on unchanged, as in `pick = pick` (E457). It stops with an error message after 128 levels or 20000 uses, and works on the web and in server rendering, not yet in native windows (E455).

{{example.layout-component}}

The `include = "parts.salam"` line goes inside the `page:` block or a component body. At the top level of a file `include` is written without `=` and loads code, not components.

## Parameterized pages and dynamic structure {#params}

A layout/page can take parameters (e.g. `layout Card(name: str, score: int):`) and be rendered with runtime values. Inside parameterized layouts you can use conditions (`if`/`else`) and loops (`each`) to build dynamic UI. Parameter text is handled safely when inserted into the page.

Every row that an `each` renders needs a key: `key = i` or `key = item.id` (`کلید`), on the row element or on the component use, in every `if`/`else` branch, and in a nested loop for its own variable. A constant, `id` or `data-key` does not count; a missing key is error E292, and `salam check --fix` adds one.

A component can run code when it comes and goes. `mount = (): ... end` runs once, after the component is on the page and has its size: load data or start a timer there. `unmount = (): ... end` runs when it leaves, for example when an `if` turns false. `change = (query, page): ... end` runs at the start and again whenever one of the values it names is different. They are written directly in the body of the component, and `mount = start` with the name of a function works too. A hook may return a function with `ret`; it runs before the component leaves, or before the same `change` runs again, and is the place to stop what the hook started. Hooks work in web pages and in native apps, on phones too, but not in static pages.

{{example.layout-runtime}}

{{example.layout-inbox}}

## Two targets: web and native {#targets}

The same DSL can target different runtimes, with different outputs and capabilities:

- **Web:** build with `salam build --platform=web` to produce HTML/CSS/JS for browsers, with DOM/events and web/server integration. See [Layout on the web](/learn/layout/web/).
- **Native (desktop):** run/build with `salam run --ui=native` or `salam build --ui=native` to open a native window rendered by Salam's UI engine (no browser). See [Layout in native apps](/learn/layout/native/).

For desktop apps that host web UI inside a native window (WebView, like Tauri/Electron model), see [gui.webview](/std/gui/webview/); that is a different path from native DSL rendering.

## Compile-time checks {#check}

The compiler checks element/attribute names and many values and reports helpful errors. This catches mistakes early for both web and native targets. For parameterized pages and untrusted input, follow the safety/validation rules of the chosen runtime (especially web/server paths).

> [!NOTE]
> Continue with [Layout on the web](/learn/layout/web/) for build/serve/browser details, or [Layout in native apps](/learn/layout/native/) for `--ui=native` and desktop behavior. Later lessons cover elements, CSS, events, and complete web projects in depth.
