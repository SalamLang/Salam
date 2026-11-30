---
title: Native apps
part: Layout language
summary: Running a page as a desktop program with --ui=native, and what only the web build has
seo_title: Salam native apps: run a page with --ui=native | Salam course
description: Run a Salam page as a native desktop program with salam run --ui=native or salam build --ui=native: a hello window, how the same page language and style properties apply, what is web only (SEO, meta, head link, scripts) and how to keep one page for both targets.
keywords:
lead: A page can run in a native window instead of a browser. You write the same page language, with the same style properties, and Salam draws the window itself. This lesson starts with a hello window and then lists what only the web build has.
---

## A hello window {#hello}

Any page is a native program. Save this as `hello.salam`:

{{example.native-hello}}

```
salam run hello.salam --ui=native
salam build hello.salam --ui=native
```

`run` opens the window. `build` makes an executable that you can give to someone else; it needs no browser. The layout, the colours, the hover state and the text are the ones the web build would draw, because they come from the same [style vocabulary](/learn/layout/style/reference/).

## What is the same {#same}

- The tree of elements, `component`, `if` and `each`.
- Every style property: `layout`, `gap`, `align`, sizes, colours, `radius`, `shadow`, text properties and states such as `hover`.
- State declared with `name := value` and event handlers such as `click`. The window redraws only what a change touched.
- Persian and English source, and right to left text.

## What is web only {#web-only}

Things that only make sense in a browser are ignored or refused in a native window. `salam check page.salam --ui=native` lists them. Web metadata gives a warning and is skipped: SEO tags, `meta`, `head link`, `base`, `noscript`, `srcset`, `loading`, `rel`, `target`, `data` attributes, and form `action` and `method`. Elements that need a browser engine are errors: `script`, `iframe`, `embed`, `object`, `template`, `svg`, `math`, `contenteditable` and `popover`.

## One page for both {#both}

Wrap the web only part in `if SALAM_UI_WEB:`. The compiler folds it away in a native build. `SALAM_UI_NATIVE` is the opposite.

{{example.native-both}}

## Other desktop paths {#webview}

If you want a browser engine inside a window, [gui.webview](/std/gui/webview/) hosts HTML, CSS and JS. That is a different path from the native page language, which has no browser inside.

> [!NOTE]
> For browser output, see [Layout on the web](/learn/layout/web/). The next lessons cover each element and the style vocabulary.
