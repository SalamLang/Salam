---
title: Fluid layouts
part: Web pages
summary: Pages that adapt to the room they get: percent, fill, wrap, min and max sizes and grids that count their columns
seo_title: Salam page language: fluid layouts | Salam course
description: Build layouts that adapt to the available size in the Salam page language: percent widths, fill and fit, min and max sizes, wrapping rows and grids with repeat(fill, minmax(...)). Same on web and native.
keywords:
lead: A good page works in a narrow window and in a wide one. In the page language you get there with sizes that are relative and layouts that count how much fits, not with separate rules per screen.
---

## Relative sizes {#relative}

Percent, `fill`, `vw` and `vh` follow the room. `max width` keeps a column readable on a wide screen, and `margin = 0, "auto"` centres it.

## Let the row wrap {#count}

A row with `wrap = true` whose children have `grow = 1` and `min width = 140` puts as many cards on a line as fit, and shares the rest of the line between them. Resize the window and the cards rearrange themselves.

{{example.dsl-responsive}}

## Placing the lines {#wrap}

`align content` places the lines of a wrapped row.

## Keeping a shape {#shapes}

`aspect ratio = 1.5` keeps the proportions of a box while the width changes, and `image fit = "cover"` fills an image box without stretching.

## Reading the window with `page` {#env}

Inside a page or a component, `page` is the window the page is shown in. `page.width` and `page.height` are its size in pixels. `page.compact`, `page.regular` and `page.wide` are true below 600, from 600 to 1024 and above 1024 pixels. `page.landscape`, `page.portrait`, `page.dark`, `page.light`, `page.touch`, `page.mouse`, `page.reduced motion`, `page.high contrast`, `page.rtl` and `page.ltr` describe the device and the person's settings. They join with `and`, `or` and `not`, and with your own variables.

```salam
page:
    background = "white"
    if page.width >= 400 and page.height < 900:
        background = "honeydew"
    end
    nav:
        layout = "row"
        gap = 16
        if page.compact:
            layout = "column"
            gap = 4
        end
        if page.dark:
            color = "white"
        end
        link: url = "/" content = "Home" end
        link: url = "/about" content = "About" end
    end
    if page.width < 500:
        paragraph: content = "Turn the phone for more room." end
    end
end
```

An `if` can change style attributes, as on `nav`, or show and hide elements, as with the last paragraph. The page reads the window when it opens and again when the window is resized or a system setting changes, so the page follows. On the web a style `if` on the page, an element or a component that uses only `page` sizes and settings becomes a CSS `@media` rule, which applies before any script runs. In a native window the layout is computed again at the new size, so text keeps its size instead of being scaled with the window.

The same names are values anywhere in a page or a component: in text, as in `content = "Width " + page.width`, in a number such as `width = page.width / 4`, in a parameter of a component and in a handler. What shows the value is drawn again when the window changes. A page can only read them: writing to `page.width` is an error (E497).

Because `page` names the window, it cannot be a variable, parameter or loop name inside a page or a component (E253), and an unknown property such as `page.size` is reported as E254. The short words `compact`, `wide`, `dark`, `screen width` and the others still work in a style `if`.

## Other CSS at-rules {#at-rules}

Some at-rules have a typed form in the page language: `@media` is the `if page...` conditions above, `@keyframes` is `animation`, `@font-face` is `font`, `@page` is the `paper size` and `paper margin` settings of the page, and `@import` is a `head link` with `rel = "stylesheet"`. Seven more are written as elements:

- `supports` (`@supports`) holds style attributes for its parent that apply only when the browser knows a feature. `feature` is one of `grid`, `subgrid`, `container queries`, `has selector`, `backdrop filter`, `aspect ratio`, `sticky`, `color mix`, `oklch`, `scroll snap`, `anchor positioning`, `text wrap balance`, `dynamic viewport` and `view transitions`, and an unknown word is an error at build time. `negate = true` applies the attributes when the feature is missing.
- `cascade layer` (`@layer`) puts the style attributes of its parent in a named layer, and the page setting `layer order = "base, theme"` writes the order of the layers first in the style sheet. A later layer wins over an earlier one, and style attributes written on an element itself are in no layer, so they win over all layers. The built-in reset of the page is put in the first layer, `salam-base`, so any layer can override it.
- `scope style` (`@scope`) styles the elements inside its parent: `target` names the element to style and `limit` the element where the scope stops, both by their element name, such as `image` or `link`.
- `custom property` (`@property`), a child of `page`, registers a CSS custom property with `name`, `syntax` (`length`, `number`, `color`, `percentage` and others, or `any`), `inherits` and `initial value`.
- `font palette` (`@font-palette-values`), a child of `page`, names a colour palette of a colour font with `name`, `family`, `base palette` (`light`, `dark` or a number) and `override colors` (`"0 red, 1 #0000ff"`). Use it with the style property `font palette = "name"`.
- `counter style` (`@counter-style`), a child of `page`, defines a list marker with `name`, `system`, `symbols`, `additive symbols`, `first`, `extends`, `negative`, `prefix`, `suffix`, `range`, `pad`, `fallback` and `speak as`. Use it with the style property `list style = "name"`. The compiler checks that the symbols fit the system.
- `namespace` (`@namespace`), a child of `page`, declares an XML namespace with `prefix` and `uri`. The compiler writes it before every other rule, where CSS wants it.

```salam
page:
    layer order = "base, theme"
    custom property:
        name = "gap"
        syntax = "length"
        initial value = "0px"
    end
    box:
        background = "white"
        supports:
            feature = "container queries"
            padding = 16
        end
        cascade layer:
            name = "theme"
            color = "navy"
        end
        scope style:
            target = "image"
            opacity = 0.9
        end
        content = "hello"
    end
end
```

The other one, `@container`, has no typed form yet. Write them in a `style` element: the compiler adds its text to the page style sheet as it is, and the release build minifies it with the rest.

```salam
page:
    style:
        content = "@counter-style thumbs { system: cyclic; symbols: 'x'; suffix: ' '; } @container (width > 400px) { .c { gap: 4px; } }"
    end
    box:
        content = "hello"
    end
end
```

The text is not checked by the compiler, and it comes after the rules that the compiler writes, so an `@import` or `@namespace` there would be ignored by the browser; use `head link` for a style sheet. A `style` element is for the web only.

> [!NOTE]
> Next: [states and transitions](/learn/layout/style/motion/).
