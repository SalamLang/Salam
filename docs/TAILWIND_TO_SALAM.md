# Tailwind to Salam style map

This page is for people who know Tailwind CSS, and for AI coding assistants
that do. It maps the common Tailwind utilities to the Salam style properties that do
the same job, with the Persian name of the property next to it.

Salam does not use classes. A style is a `name = value` attribute written
inside the element it styles. The property names come from the Salam style
standard (`std/gui/style/table.salam`, design in `docs/design/UI_DSL.md`),
and the same names work on the web target and in the native toolkit
(`std/gui`). The web build turns them into CSS for you.

Every Salam value on this page was built with the compiler on `main`, and the
CSS shown is what the web build writes.

## Rules of thumb

- Tailwind's spacing step is 0.25rem, which is 4px with the default theme
  and a 16px root font size (assumed on this page). A bare number in Salam
  is pixels, so `p-4` is `padding = 16` and `gap-3` is `gap = 12`. To keep
  Tailwind's `rem` scaling, write `rem`: `padding = 1rem`.
- Every box is already a flex column (`flex flex-col`) and already
  `position: relative`. Write `layout = "row"` for Tailwind's `flex`.
- `px-4 py-2` is one attribute: `padding = 8, 16` (vertical, then
  horizontal), or `padding x = 16` and `padding y = 8`.
- A unitless `line height` multiplies the font size. Tailwind's `text-*`
  line heights are lengths, so write them with `px`: `line height = 20px`.
- Tailwind palette names (`blue-500`) are not Salam colours. Write the
  value. The hex values on this page are the Tailwind v3 palette
  (`"#3b82f6"`); v4 defines its palette in oklch, which Salam takes unquoted
  (`oklch(0.623, 0.214, 259.815)` for v4 `blue-500`). `/50` opacity is a
  two-digit alpha: `"#3b82f680"`.
- `hover:`, `focus:` and the other variants are prefixes
  (`hover background = ...`) or blocks (`hover: ... end`).
- `md:` and `dark:` are style `if` blocks: `if page.width >= 768:` and
  `if page.dark:`. The web build turns them into `@media` rules.
- A class chosen by a condition is a style `if` block with that condition.
- Never write CSS. There is no utility class, no `style:` element and no
  raw CSS string. A CSS name that is not in the standard (`display`,
  `box shadow`, `border radius`) builds for the web with warning W171 and
  fails on native with E170.

## Base styles: what differs from Tailwind's preflight

Salam's reset (`style.BaseCss()` in `std/gui/style/css.salam`, emitted by
`lo_base_css` in `compiler/sal_layout/layout_api.salam`) is not preflight.
These are the defaults a Tailwind user trips over:

| Default                                                                      | Salam                                                                                                                                    | Tailwind preflight                    |
| ---------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------- |
| boxes (`box`, `section`, `list`, `form`, ...)                                | `display: flex`, `flex-direction: column`, `align-items: stretch`, `justify-content: flex-start`                                         | `display: block`                      |
| position                                                                     | every box is `position: relative`                                                                                                        | `static`                              |
| bidi                                                                         | `unicode-bidi: plaintext` on every element, so each paragraph takes its direction from its own first strong letter                       | inherited direction                   |
| text elements (`heading`, `paragraph`, `span`, `link`, `label`, `code`, ...) | `flow` layout: `flow-root`, children inline                                                                                              | `block` or `inline`                   |
| headings                                                                     | top and bottom margin `0.5em`, weight 700, line height 1.25, sizes `2em`, `1.5em`, `1.25em`, `1em`, `0.875em`, `0.75em` for sizes 1 to 6 | margin 0, inherited size and weight   |
| paragraphs                                                                   | top and bottom margin `0.5em`                                                                                                            | margin 0                              |
| `button`                                                                     | a centred row, padding `4px 12px`, background `#f0f0f0`, 1px `#8f8f9d` border, radius 4, pointer cursor, not selectable                  | no background, no border, no padding  |
| `input`, `textarea`                                                          | width `12em` (`20em` by `5em` for `textarea`), padding `4px 8px`, 1px `#8f8f9d` border, radius 4                                         | no border                             |
| `link`                                                                       | colour `#1a73e8`, underlined                                                                                                             | inherited colour, no underline        |
| page                                                                         | `sans-serif` 16px, line height 1.5, colour `#000000`, white background, `min-height: 100vh`                                              | `line-height: 1.5`, system font stack |
| focus                                                                        | `:focus-visible` gets a 2px outline in the `accent` colour, offset 2px                                                                   | browser default                       |
| sizing, margins, borders                                                     | `box-sizing: border-box`, margin and padding 0, border `0 solid currentColor`                                                            | the same                              |
| background                                                                   | `background-repeat: no-repeat`                                                                                                           | `repeat`                              |

So a heading or paragraph that sits flush in Tailwind needs `margin = 0` in
Salam, and a Tailwind button needs `border = 0` (or its own border) and its
own padding and background.

These defaults sit in zero specificity `:where()` rules, so any value you
write wins. A Tailwind button that relied on preflight for a bare look
needs the reset written out:

```salam
page:
    button:
        content = "Plain"
        background = "transparent"
        border = 0
        padding = 0
        radius = 0
        justify = "start"
    end
end
```

## Layout model

| Tailwind                                                     | Salam                                         | Persian            |
| ------------------------------------------------------------ | --------------------------------------------- | ------------------ |
| `flex` (a row)                                               | `layout = "row"`                              | `چیدمان = "ردیف"`  |
| `flex flex-col`                                              | nothing (the default), or `layout = "column"` | `چیدمان = "ستون"`  |
| `grid`                                                       | `layout = "grid"`                             | `چیدمان = "شبکه"`  |
| `grid` with children stacked in one cell (`[grid-area:1/1]`) | `layout = "stack"`                            | `چیدمان = "پشته"`  |
| `block` with inline children, text runs                      | `layout = "flow"` (`flow` ignores `gap`)      | `چیدمان = "جریان"` |
| `flex-row-reverse`, `flex-col-reverse`                       | `reverse = true`                              | `معکوس`            |
| `flex-wrap`                                                  | `wrap = true`                                 | `پیچش`             |
| `hidden`                                                     | `visible = false` (`display: none`)           | `نمایان`           |
| `dir="rtl"` on the root                                      | `dir = "rtl"` on `page:`                      | `جهت`              |
| `[direction:rtl]` on one box                                 | `direction = "rtl"`                           | `جهت متن`          |

A `row` follows the text direction: in a right to left page it runs from
right to left, like Tailwind's `flex` under `dir="rtl"`. `start` and `end`
are the logical sides everywhere in Salam (Tailwind's `ps-*`, `me-*`,
`start-*`). `direction = "rtl"` also sets `unicode-bidi: isolate` and flips
`start` and `end` for that subtree.

```salam
page:
    box:
        layout = "row"
        gap = 16
        align = "center"
        box: content = "Logo" end
        box: content = "Menu" grow = 1 end
        button: content = "Sign in" end
    end
end
```

## Spacing

| Tailwind                                      | Salam                                                                             | Persian                                           |
| --------------------------------------------- | --------------------------------------------------------------------------------- | ------------------------------------------------- |
| `p-4`                                         | `padding = 16`                                                                    | `فاصله`                                           |
| `px-4 py-2`                                   | `padding = 8, 16` or `padding x = 16` `padding y = 8`                             | `فاصله افقی`, `فاصله عمودی`                       |
| `pt-1 pe-2 pb-3 ps-4`                         | `padding = 4, 8, 12, 16` (top, end, bottom, start)                                | `فاصله`                                           |
| `pt-2`, `pb-2`                                | `padding top = 8`, `padding bottom = 8`                                           | `فاصله بالا`, `فاصله پایین`                       |
| `ps-2`, `pe-2`                                | `padding start = 8`, `padding end = 8`                                            | `فاصله ابتدا`, `فاصله انتها`                      |
| `pl-2`, `pr-2`                                | `padding left = 8`, `padding right = 8`                                           | `فاصله چپ`, `فاصله راست`                          |
| `m-4`, `mx-auto`                              | `margin = 16`, `margin x = "auto"`                                                | `فضا`, `فضا افقی`                                 |
| `my-2`                                        | `margin y = 8`                                                                    | `فضا عمودی`                                       |
| `mt-2`, `mb-2`, `ms-2`, `me-2`                | `margin top = 8`, `margin bottom = 8`, `margin start = 8`, `margin end = 8`       | `فضا بالا`, `فضا پایین`, `فضا ابتدا`, `فضا انتها` |
| `ml-2`, `mr-2`                                | `margin left = 8`, `margin right = 8`                                             | `فضا چپ`, `فضا راست`                              |
| `-mt-2`                                       | `margin top = -8`                                                                 | `فضا بالا`                                        |
| `gap-4`                                       | `gap = 16`                                                                        | `شکاف`                                            |
| `gap-x-4 gap-y-2`                             | `gap = 8, 16` (row gap, then column gap)                                          | `شکاف`                                            |
| `space-y-4` in a column, `space-x-4` in a row | `gap = 16` on the parent (it also spaces wrapped lines, which `space-*` does not) | `شکاف`                                            |

Padding and margin take one to four values in the order top, end, bottom,
start. `p-[3px]` is just `padding = 3`. Other units work too: `12px`,
`1.5em`, `2rem`, `50%`, `10vw`, `10vh`, `vmin`, `vmax`, and sums like
`100% - 20`.

## Sizing

| Tailwind                  | Salam                                                                                                                   | Persian                     |
| ------------------------- | ----------------------------------------------------------------------------------------------------------------------- | --------------------------- |
| `w-10 h-10`, `size-10`    | `width = 40` `height = 40`                                                                                              | `عرض`, `ارتفاع`             |
| `w-1/2`                   | `width = 50%`                                                                                                           | `عرض`                       |
| `w-full`                  | `width = 100%` or `width = "fill"`                                                                                      | `عرض`                       |
| `w-screen`, `h-screen`    | `width = 100vw`, `height = 100vh`                                                                                       | `عرض`, `ارتفاع`             |
| `w-fit`, `w-min`, `w-max` | `width = "fit"`, `"min content"`, `"max content"`                                                                       | `عرض`                       |
| `w-[calc(100%-40px)]`     | `width = 100% - 40`                                                                                                     | `عرض`                       |
| `min-w-0`, `min-h-64`     | `min width = 0`, `min height = 256`                                                                                     | `کمینه عرض`, `کمینه ارتفاع` |
| `max-w-md`                | `max width = 448` (or `28rem`)                                                                                          | `بیشینه عرض`                |
| `max-h-96`                | `max height = 384`                                                                                                      | `بیشینه ارتفاع`             |
| `aspect-square`           | `aspect ratio = 1`                                                                                                      | `نسبت ابعاد`                |
| `aspect-video`            | `aspect ratio = 16 / 9`                                                                                                 | `نسبت ابعاد`                |
| `container mx-auto`       | `max width = 1280` `margin x = "auto"` (the `xl` cap; Tailwind's container steps at each breakpoint, see "Breakpoints") | `بیشینه عرض`, `فضا افقی`    |

`max-w-*` in pixels: `sm` 384, `md` 448, `lg` 512, `xl` 576, `2xl` 672,
`3xl` 768, `4xl` 896, `5xl` 1024, `6xl` 1152, `7xl` 1280.
`aspect ratio = 16 / 9` is folded at compile time and written as `1.7778`.

## Overflow, position and stacking

| Tailwind                                     | Salam                                                    | Persian                     |
| -------------------------------------------- | -------------------------------------------------------- | --------------------------- |
| `overflow-hidden`                            | `overflow = "hidden"`                                    | `سرریز`                     |
| `overflow-x-hidden overflow-y-auto`          | `overflow = "hidden", "auto"` (x, then y)                | `سرریز`                     |
| `overflow-x-auto`, `overflow-y-scroll`       | `overflow x = "auto"`, `overflow y = "scroll"`           | `سرریز افقی`, `سرریز عمودی` |
| `overflow-clip`, clip to the rounded corners | `clip = true`                                            | `برش`                       |
| `relative`                                   | nothing: every box is already relative                   |                             |
| `absolute`, `fixed`, `sticky`                | `position = "absolute"`, `"fixed"`, `"sticky"`           | `موقعیت`                    |
| `inset-0`                                    | `inset = 0`                                              | `فاصله از لبه`              |
| `top-0`, `bottom-4`                          | `top = 0`, `bottom = 16`                                 | `بالا`, `پایین`             |
| `start-0`                                    | `start = 0`                                              | `ابتدا`                     |
| `top-2 end-2`                                | `inset = 8, 8, "auto", "auto"` (top, end, bottom, start) | `فاصله از لبه`, `انتها`     |
| `left-0`, `right-0`                          | `left = 0`, `right = 0`                                  | `چپ`, `راست`                |
| `z-10`                                       | `layer = 10`                                             | `لایه`                      |

In English Salam the `end` property cannot be written on its own, because
the parser reads `end` as the end of the element, at the start of a line or
after another attribute. Set it through `inset` (four values: top, end,
bottom, start); only a state prefix works directly (`hover end = 8`). The
Persian `انتها` has no such problem.

```salam
page:
    box:
        height = 160
        background = "#e5e7eb"
        box:
            position = "absolute"
            inset = 8, 8, "auto", "auto"
            layer = 10
            padding = 4, 8
            radius = 9999
            background = "#ef4444"
            color = "white"
            font size = 12
            content = "New"
        end
    end
end
```

## Flex and grid

| Tailwind                                                  | Salam                                                             | Persian                              |
| --------------------------------------------------------- | ----------------------------------------------------------------- | ------------------------------------ |
| `items-start`, `-center`, `-end`, `-stretch`, `-baseline` | `align = "start"`, `"center"`, `"end"`, `"stretch"`, `"baseline"` | `تراز = "وسط"`                       |
| `justify-start`, `-center`, `-end`                        | `justify = "start"`, `"center"`, `"end"`                          | `چینش = "وسط"`                       |
| `justify-between`, `-around`, `-evenly`                   | `justify = "between"`, `"around"`, `"evenly"`                     | `چینش = "میان"`                      |
| `content-center`, `content-between`                       | `align content = "center"`, `"between"`                           | `محتوا تراز`                         |
| `self-center`, `self-auto`                                | `align self = "center"`, `"auto"`                                 | `خود تراز`                           |
| `justify-self-end`                                        | `justify self = "end"` (grid and stack)                           | `خود چینش`                           |
| `grow`, `grow-0`                                          | `grow = 1`, `grow = 0`                                            | `رشد`                                |
| `shrink-0`                                                | `shrink = 0`                                                      | `جمع‌شدن`                            |
| `basis-1/2`, `basis-64`                                   | `basis = 50%`, `basis = 256`                                      | `پایه`                               |
| `flex-1`                                                  | `grow = 1` `basis = 0`                                            | `رشد`, `پایه`                        |
| `flex-none`                                               | `grow = 0` `shrink = 0`                                           | `رشد`, `جمع‌شدن`                     |
| `order-2`, `order-first`                                  | `order = 2`, `order = -9999`                                      | `ترتیب نمایش`                        |
| `grid-cols-3`                                             | `columns = repeat(3, minmax(0, 1fr))`                             | `ستون‌ها`                            |
| `grid-cols-[200px_1fr]`                                   | `columns = 200, 1fr`                                              | `ستون‌ها`                            |
| `grid-cols-[repeat(auto-fill,minmax(200px,1fr))]`         | `columns = repeat(fill, minmax(200, 1fr))`                        | `ستون‌ها`                            |
| `grid-rows-3`                                             | `rows = repeat(3, minmax(0, 1fr))`                                | `ردیف‌ها`                            |
| `col-span-2`, `row-span-2`                                | `column span = 2`, `row span = 2`                                 | `گستره ستون`, `گستره ردیف`           |
| `col-start-2`, `row-start-1`                              | `column = 2`, `row = 1`                                           | `ستون`, `ردیف`                       |
| `grid-flow-col`, `grid-flow-dense`                        | `auto flow = "column"`, `"dense"`                                 | `جریان خودکار`                       |
| `auto-rows-fr`, `auto-cols-fr`                            | `auto rows = 1fr`, `auto columns = 1fr`                           | `ردیف‌های خودکار`, `ستون‌های خودکار` |

`align` is the cross axis (`align-items`) and `justify` the main axis
(`justify-content`). On a grid, `justify` is `justify-content` too; there is
no `justify-items`, so set `justify self` on the children. The default is
`align = "stretch"`, the same as Tailwind's flex default.

```salam
page:
    box:
        layout = "grid"
        columns = repeat(3, minmax(0, 1fr))
        gap = 16
        box: column span = 2 background = "#dbeafe" content = "Wide" end
        box: background = "#fef3c7" content = "One" end
        box: background = "#dcfce7" content = "Two" end
        box: column span = 2 background = "#fce7f3" content = "Wide again" end
    end
end
```

## Typography

| Tailwind    | Salam                                 |
| ----------- | ------------------------------------- |
| `text-xs`   | `font size = 12` `line height = 16px` |
| `text-sm`   | `font size = 14` `line height = 20px` |
| `text-base` | `font size = 16` `line height = 24px` |
| `text-lg`   | `font size = 18` `line height = 28px` |
| `text-xl`   | `font size = 20` `line height = 28px` |
| `text-2xl`  | `font size = 24` `line height = 32px` |
| `text-3xl`  | `font size = 30` `line height = 36px` |
| `text-4xl`  | `font size = 36` `line height = 40px` |
| `text-5xl`  | `font size = 48` `line height = 1`    |
| `text-6xl`  | `font size = 60` `line height = 1`    |

| Tailwind                                                           | Salam                                                                                                           | Persian                 |
| ------------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------------- | ----------------------- |
| `text-*`                                                           | `font size = ...`                                                                                               | `اندازه قلم`            |
| `leading-6`                                                        | `line height = 24px`                                                                                            | `ارتفاع خط`             |
| `leading-none`, `-tight`, `-snug`, `-normal`, `-relaxed`, `-loose` | `line height = 1`, `1.25`, `1.375`, `1.5`, `1.625`, `2`                                                         | `ارتفاع خط`             |
| `font-thin` to `font-black`                                        | `font weight = 100` to `900`, or `"thin"`, `"light"`, `"normal"`, `"medium"`, `"semibold"`, `"bold"`, `"black"` | `وزن قلم`               |
| `font-sans`, `font-serif`, `font-mono`                             | `font = "sans"`, `"serif"`, `"mono"` (also `"system"`)                                                          | `قلم`                   |
| `font-['Inter']`                                                   | `font = "Inter", "sans"`                                                                                        | `قلم`                   |
| `italic`, `not-italic`                                             | `italic = true`, `italic = false`                                                                               | `کج`                    |
| `tracking-wide`                                                    | `letter spacing = 0.025em`                                                                                      | `فاصله حروف`            |
| `tracking-tight`                                                   | `letter spacing = 0 - 0.025em` (see the note below)                                                             | `فاصله حروف`            |
| `text-left`, `-center`, `-right`, `-justify`, `-start`, `-end`     | `text align = "left"`, `"center"`, `"right"`, `"justify"`, `"start"`, `"end"`                                   | `تراز متن`              |
| `underline`, `overline`, `line-through`, `no-underline`            | `decoration = "underline"`, `"overline"`, `"strike"`, `"none"`                                                  | `تزیین متن`             |
| `decoration-red-500`                                               | `decoration color = "#ef4444"`                                                                                  | `رنگ تزیین متن`         |
| `decoration-dashed`, `decoration-wavy`                             | `decoration style = "dashed"`, `"wavy"`                                                                         | `سبک تزیین متن`         |
| `decoration-2`                                                     | `decoration thickness = 2`                                                                                      | `ضخامت تزیین متن`       |
| `uppercase`, `lowercase`, `capitalize`, `normal-case`              | `transform text = "upper"`, `"lower"`, `"capitalize"`, `"none"`                                                 | `دگرگونی متن`           |
| `whitespace-nowrap`, `text-nowrap`                                 | `wrap text = false`                                                                                             | `پیچش متن`              |
| `whitespace-pre-wrap`                                              | `white space = "keep"`                                                                                          | `فضای سفید`             |
| `whitespace-pre`                                                   | `white space = "keep"` `wrap text = false`                                                                      | `فضای سفید`, `پیچش متن` |
| `truncate`                                                         | `ellipsis = true` (one line, `overflow: hidden`, `nowrap`)                                                      | `سه‌نقطه`               |
| `line-clamp-3`                                                     | `max lines = 3`                                                                                                 | `بیشینه سطرها`          |
| `tabular-nums`                                                     | `font features = "tnum"`                                                                                        | `ویژگی‌های قلم`         |
| `[text-shadow:0_1px_2px_#0004]`                                    | `text shadow = 0, 1, 2, "#00000044"`                                                                            | `سایه متن`              |
| `indent-*`, `align-middle`, `break-words`                          | no equivalent yet                                                                                               |                         |

Note: a negative `em` value written directly, such as
`letter spacing = -0.025em`, loses its unit today and comes out as
`-0.025px`. Write `0 - 0.025em`, which gives `-0.025em`. Negative `px` and
`rem` values are not affected.

## Colours and opacity

| Tailwind                         | Salam                                             | Persian           |
| -------------------------------- | ------------------------------------------------- | ----------------- |
| `text-gray-700` (v3 palette)     | `color = "#374151"`                               | `رنگ`             |
| `bg-white`                       | `background = "white"`                            | `پس‌زمینه`        |
| `bg-black/50`                    | `background = "#00000080"`                        | `پس‌زمینه`        |
| `bg-transparent`, `text-current` | `background = "transparent"`, `color = "current"` | `پس‌زمینه`, `رنگ` |
| `bg-[rgb(0_0_0/0.5)]`            | `background = rgba(0, 0, 0, 0.5)`                 | `پس‌زمینه`        |
| v4 `oklch(...)` colours          | `color = oklch(0.623, 0.214, 259.815)` (unquoted) | `رنگ`             |
| `bg-white dark:bg-gray-900`      | `background = light dark(white, #111827)`         | `پس‌زمینه`        |
| `opacity-50`                     | `opacity = 0.5` or `opacity = 50%`                | `شفافیت`          |

A colour can be a quoted string (`"#3b82f6"`, `"white"`) or a bare literal
(`#3b82f6`, `white`). Salam also takes `rgb(...)`, `hsl(...)`, `hwb(...)`,
`lab(...)`, `lch(...)`, `oklab(...)`, `oklch(...)`, `mix(red, blue, 30%)` and
Persian colour names. A colour function must be written bare, not in quotes.

Tailwind's `/NN` opacity modifier is the last two hex digits:

| `/5` | `/10` | `/20` | `/25` | `/30` | `/40` | `/50` | `/60` | `/70` | `/75` | `/80` | `/90` | `/95` |
| ---- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ----- | ----- |
| `0d` | `1a`  | `33`  | `40`  | `4d`  | `66`  | `80`  | `99`  | `b3`  | `bf`  | `cc`  | `e6`  | `f2`  |

So `bg-blue-500/40` is `background = "#3b82f666"`.

### Gradients

| Tailwind                                                     | Salam                                                                     |
| ------------------------------------------------------------ | ------------------------------------------------------------------------- |
| `bg-gradient-to-r from-cyan-500 to-blue-500`                 | `background = linear("to right", "#06b6d4", "#3b82f6")`                   |
| `bg-gradient-to-br from-cyan-500 via-violet-500 to-blue-500` | `background = linear("to bottom right", "#06b6d4", "#8b5cf6", "#3b82f6")` |
| v4 `bg-linear-90`                                            | `background = linear(90, ...)` (an angle in degrees)                      |
| `bg-radial`                                                  | `background = radial(circle, ...)` or `radial(...)` (ellipse)             |
| `bg-conic`, `bg-conic-45`                                    | `background = conic(...)`, `conic(45, ...)`                               |
| `bg-[url(/a.png)]`                                           | `background = image("/a.png")`                                            |

`to right` must be in quotes, because `to` is a reserved word. For stop
positions (`from-10% to-90%`), write the whole value as one string:
`background = "linear(to right, #06b6d4 10%, #3b82f6 90%)"`.

### Background image

| Tailwind                                   | Salam                                                       | Persian           |
| ------------------------------------------ | ----------------------------------------------------------- | ----------------- |
| `bg-cover`, `bg-contain`                   | `background size = "cover"`, `"contain"`                    | `اندازه پس‌زمینه` |
| `bg-center`, `bg-top`                      | `background position = "center"`, `"top"`                   | `موقعیت پس‌زمینه` |
| `bg-repeat`, `bg-repeat-x`, `bg-no-repeat` | `background repeat = true`, `"x"`, `false` (the default)    | `تکرار پس‌زمینه`  |
| `object-cover`, `object-contain`           | `image fit = "cover"`, `"contain"` (on `image` and `video`) | `جاگیری تصویر`    |

## Borders, radius, rings and outlines

| Tailwind                                                                           | Salam                                                                       | Persian                                |
| ---------------------------------------------------------------------------------- | --------------------------------------------------------------------------- | -------------------------------------- |
| `border border-gray-200`                                                           | `border = 1, "solid", "#e5e7eb"`                                            | `کادر = ۱، "توپر"، "#e5e7eb"`          |
| `border` (v4, current colour)                                                      | `border = 1`                                                                | `کادر`                                 |
| `border-2 border-dashed`                                                           | `border = 2, "dashed", ...`                                                 | `کادر`                                 |
| `border-0`                                                                         | `border = 0`                                                                | `کادر`                                 |
| `border-t`, `border-b`                                                             | `border top = 1, "solid", ...`, `border bottom = ...`                       | `کادر بالا`, `کادر پایین`              |
| `border-s`, `border-e`                                                             | `border start = ...`, `border end = ...`                                    | `کادر ابتدا`, `کادر انتها`             |
| `border-l`, `border-r`                                                             | `border left = ...`, `border right = ...`                                   | `کادر چپ`, `کادر راست`                 |
| `border-t-0 border-b`                                                              | `border width = 0, 0, 1, 0` (top, end, bottom, start)                       | `ضخامت کادر`                           |
| `border-dotted`                                                                    | `border style = "dotted"`                                                   | `سبک کادر`                             |
| `border-blue-500` (a change only)                                                  | `border color = "#3b82f6"`                                                  | `رنگ کادر`                             |
| `rounded`, `rounded-md`, `rounded-lg`, `rounded-xl`, `rounded-2xl`, `rounded-full` | `radius = 4`, `6`, `8`, `12`, `16`, `9999`                                  | `گردی`                                 |
| `rounded-t-lg`                                                                     | `radius = 8, 8, 0, 0` (top start, top end, bottom end, bottom start)        | `گردی`                                 |
| `rounded-ss-lg`, `rounded-se-lg`                                                   | `radius top start = 8`, `radius top end = 8`                                | `گردی بالا ابتدا`, `گردی بالا انتها`   |
| `rounded-es-lg`, `rounded-ee-lg`                                                   | `radius bottom start = 8`, `radius bottom end = 8`                          | `گردی پایین ابتدا`, `گردی پایین انتها` |
| `ring-2 ring-blue-500`                                                             | `shadow = 0, 0, 0, 2, "#3b82f6"`                                            | `سایه`                                 |
| `ring-inset`                                                                       | `shadow = "inset", 0, 0, 0, 2, "#3b82f6"`                                   | `سایه`                                 |
| `ring-2 ring-offset-2`                                                             | `outline = 2, "solid", "#3b82f6"` `outline offset = 2`                      | `دورخط`, `فاصله دورخط`                 |
| `outline-none`                                                                     | `outline = "none"`                                                          | `دورخط`                                |
| `divide-y`                                                                         | no equivalent: give each row its own `border top` (see "No equivalent yet") |                                        |

Corner names are logical: `top start` is the top left corner in a left to
right page and the top right corner in a right to left one.

A ring is a shadow with spread and no blur. If the element also has a
shadow, put both in one list, each in `[ ]`.

## Shadows

Each shadow is x, y, blur, spread, colour, with an optional `"inset"`. More
than one shadow: put each in `[ ]`.

| Tailwind (v3)  | Salam                                                                | Persian |
| -------------- | -------------------------------------------------------------------- | ------- |
| `shadow-sm`    | `shadow = 0, 1, 2, 0, "#0000000d"`                                   | `سایه`  |
| `shadow`       | `shadow = [0, 1, 3, 0, "#0000001a"], [0, 1, 2, -1, "#0000001a"]`     | `سایه`  |
| `shadow-md`    | `shadow = [0, 4, 6, -1, "#0000001a"], [0, 2, 4, -2, "#0000001a"]`    | `سایه`  |
| `shadow-lg`    | `shadow = [0, 10, 15, -3, "#0000001a"], [0, 4, 6, -4, "#0000001a"]`  | `سایه`  |
| `shadow-xl`    | `shadow = [0, 20, 25, -5, "#0000001a"], [0, 8, 10, -6, "#0000001a"]` | `سایه`  |
| `shadow-2xl`   | `shadow = 0, 25, 50, -12, "#00000040"`                               | `سایه`  |
| `shadow-inner` | `shadow = "inset", 0, 2, 4, 0, "#0000000d"`                          | `سایه`  |
| `shadow-none`  | `shadow = "none"`                                                    | `سایه`  |

The web build writes `shadow = [0, 1, 3, 0, "#0000001a"], [0, 1, 2, -1, "#0000001a"]`
as `box-shadow:0 1px 3px 0 #0000001a,0 1px 2px -1px #0000001a`.

## Filters, backdrop filters and blending

| Tailwind                              | Salam                                                                             | Persian       |
| ------------------------------------- | --------------------------------------------------------------------------------- | ------------- |
| `blur-sm`, `blur`, `blur-lg`          | `blur = 4`, `8`, `16`                                                             | `تاری`        |
| `brightness-50`                       | `brightness = 0.5`                                                                | `روشنایی`     |
| `contrast-125`                        | `contrast = 1.25`                                                                 | `کنتراست`     |
| `grayscale`                           | `grayscale = 1`                                                                   | `خاکستری`     |
| `saturate-150`                        | `saturate = 1.5`                                                                  | `اشباع رنگ`   |
| `sepia`                               | `sepia = 1`                                                                       | `سپیا`        |
| `invert`                              | `invert = 1`                                                                      | `وارونگی`     |
| `hue-rotate-90`                       | `hue rotate = 90`                                                                 | `چرخش فام`    |
| `backdrop-blur-md`                    | `backdrop blur = 12`                                                              | `تاری پشت`    |
| `backdrop-brightness-50` and the rest | `backdrop brightness = 0.5`, and the same with `backdrop` in front of each filter | `روشنایی پشت` |
| `mix-blend-multiply`                  | `blend = "multiply"`                                                              | `آمیختگی`     |
| `drop-shadow-*`                       | no equivalent yet; use `shadow`                                                   |               |

The filters combine: `blur = 4` and `grayscale = 1` on the same element both
apply.

## Transforms

`translate`, `rotate`, `scale` and `skew` are separate properties. They apply
after layout, like Tailwind's.

| Tailwind                            | Salam                                  | Persian     |
| ----------------------------------- | -------------------------------------- | ----------- |
| `translate-x-4`                     | `translate = 16, 0`                    | `جابه‌جایی` |
| `-translate-y-1`                    | `translate = 0, -4`                    | `جابه‌جایی` |
| `-translate-x-1/2 -translate-y-1/2` | `translate = -50%, -50%`               | `جابه‌جایی` |
| `rotate-45`, `-rotate-6`            | `rotate = 45`, `rotate = -6` (degrees) | `چرخش`      |
| `scale-95`                          | `scale = 0.95`                         | `مقیاس`     |
| `scale-x-50`                        | `scale = 0.5, 1`                       | `مقیاس`     |
| `skew-x-6`                          | `skew = 6, 0`                          | `کجی`       |
| `origin-top-left`                   | `origin = "top", "left"`               | `مبدا`      |

## Transitions

| Tailwind               | Salam                                                                                              | Persian          |
| ---------------------- | -------------------------------------------------------------------------------------------------- | ---------------- |
| `transition-all`       | `transition = 150ms, "ease(0.4, 0, 0.2, 1)"`                                                       | `گذار`           |
| `transition-colors`    | the same, plus `transition properties = "color", "background", "border color", "decoration color"` | `ویژگی‌های گذار` |
| `transition-opacity`   | `transition properties = "opacity"`                                                                | `ویژگی‌های گذار` |
| `transition-shadow`    | `transition properties = "shadow"`                                                                 | `ویژگی‌های گذار` |
| `transition-transform` | `transition properties = "translate", "rotate", "scale", "skew"`                                   | `ویژگی‌های گذار` |
| `duration-300`         | `transition = 300ms, ...` (first value)                                                            | `گذار`           |
| `delay-150`            | `transition = 300ms, "ease in", 150ms` (third value)                                               | `گذار`           |
| `ease-linear`          | `"linear"`                                                                                         |                  |
| `ease-in`              | `"ease(0.4, 0, 1, 1)"`                                                                             |                  |
| `ease-out`             | `"ease(0, 0, 0.2, 1)"`                                                                             |                  |
| `ease-in-out`          | `"ease(0.4, 0, 0.2, 1)"`                                                                           |                  |
| `transition-none`      | `transition = "none"`                                                                              | `گذار`           |

`transition properties` takes Salam property names, not CSS names:
`"background"` (not `background-color`), `"border color"`, `"shadow"` (not
`box-shadow`), `"blur"` and `"backdrop blur"` (for `filter` and
`backdrop-filter`). Without it, every animatable property transitions, which
is Tailwind's `transition-all`. `transition = 300ms` alone uses CSS `ease`,
not Tailwind's curve, so give the curve when you want Tailwind's feel. The
keywords `"ease"`, `"ease in"`, `"ease out"` and `"ease in out"` are the CSS
curves, not Tailwind's. `ease(...)` may be written with or without quotes.
Salam also has `steps(n)` and `spring(stiffness, damping)`.

## Interactivity

| Tailwind                                          | Salam                                                  | Persian                          |
| ------------------------------------------------- | ------------------------------------------------------ | -------------------------------- |
| `cursor-pointer`, `cursor-not-allowed`            | `cursor = "pointer"`, `"not allowed"`                  | `نشانگر`                         |
| `pointer-events-none`                             | `interactive = false`                                  | `تعاملی`                         |
| `select-none`                                     | `selectable = false`                                   | `انتخاب‌پذیر`                    |
| `accent-violet-600`                               | `accent = "#7c3aed"`                                   | `رنگ تاکید`                      |
| `caret-pink-500`                                  | `caret = "#ec4899"`                                    | `رنگ نشانگر متن`                 |
| `touch-none`, `touch-pan-y`, `touch-manipulation` | `touch action = "none"`, `"pan y"`, `"manipulation"`   | `کنش لمس`                        |
| `scrollbar-thin` (plugin)                         | `scrollbar = "thin"`, `scrollbar color = thumb, track` | `نوار پیمایش`, `رنگ نوار پیمایش` |

`accent` also colours the default focus ring that the base styles draw on
`:focus-visible`, so `accent = "#7c3aed"` recolours the keyboard focus ring
of the element and its children.

## States

A Tailwind variant is a prefix on the attribute, or a block that holds
several attributes.

| Tailwind        | Salam prefix or block | Persian      | CSS it becomes  |
| --------------- | --------------------- | ------------ | --------------- |
| `hover:`        | `hover`               | `اشاره`      | `:hover`        |
| `focus:`        | `focus`               | `تمرکز`      | `:focus`        |
| `focus-within:` | `focus within`        | `تمرکز درون` | `:focus-within` |
| `active:`       | `active`              | `فشردن`      | `:active`       |
| `disabled:`     | `disabled`            | `غیرفعال`    | `:disabled`     |
| `checked:`      | `checked`             | `تیک‌خورده`  | `:checked`      |
| `invalid:`      | `invalid`             | `نامعتبر`    | `:invalid`      |
| `placeholder:`  | `placeholder`         | `جای‌نوشته`  | `::placeholder` |
| `selection:`    | `selection`           | `گزینش`      | `::selection`   |

```salam
page:
    input:
        id = "email"
        border = 1, "solid", "#d1d5db"
        placeholder color = "#9ca3af"
        focus outline = 2, "solid", "#3b82f6"
        invalid border color = "#ef4444"
    end
    button:
        content = "Send"
        background = "#2563eb"
        color = "white"
        hover background = "#1d4ed8"
        active scale = 0.95
        disabled:
            opacity = 0.5
            cursor = "not allowed"
        end
    end
end
```

A state block holds style attributes only (E230) and does not nest (E231).

### Conditional classes

`className={active ? "bg-blue-600 text-white" : "text-gray-700"}` is a style
`if` block. It sits after the base values it overrides. `else` and
`else cond:` work as for any `if`. An `if` whose body holds only style
attributes changes style; an `if` with elements in it adds or removes
elements. A body that mixes both is error E175.

```salam
component Tab(label: str, active: bool):
    button:
        content = label
        border = 0
        padding = 8, 16
        background = "transparent"
        if active:
            background = "#2563eb"
            color = "white"
        else:
            color = "#374151"
        end
    end
end

page:
    box:
        layout = "row"
        gap = 8
        Tab: label = "Home" active = true end
        Tab: label = "Settings" active = false end
    end
end
```

`first:`, `odd:` and `even:` use the index of an `each`:

```salam
component People:
    names := ["Ada", "Bob", "Cy"]
    list:
        each i, name in names:
            item:
                key = name
                content = name
                if i == 0:
                    font weight = 600
                end
                if i % 2 == 1:
                    background = "#f3f4f6"
                end
            end
        end
    end
end

page:
    People: end
end
```

## Breakpoints and environment conditions

A Tailwind breakpoint is a style `if` on `page.width`. Tailwind is mobile
first, so write the base value, then one `if` per breakpoint from small to
large; a later block wins.

| Tailwind                           | Salam                                         | CSS it becomes                                 |
| ---------------------------------- | --------------------------------------------- | ---------------------------------------------- |
| `sm:`                              | `if page.width >= 640:`                       | `@media (width >= 640px)`                      |
| `md:`                              | `if page.width >= 768:`                       | `@media (width >= 768px)`                      |
| `lg:`                              | `if page.width >= 1024:`                      | `@media (width >= 1024px)`                     |
| `xl:`                              | `if page.width >= 1280:`                      | `@media (width >= 1280px)`                     |
| `2xl:`                             | `if page.width >= 1536:`                      | `@media (width >= 1536px)`                     |
| `max-md:`                          | `if page.width < 768:`                        | `@media (width < 768px)`                       |
| `md:max-lg:`                       | `if page.width >= 768 and page.width < 1024:` | `@media (width >= 768px) and (width < 1024px)` |
| `dark:`                            | `if page.dark:`                               | `@media (prefers-color-scheme: dark)`          |
| (light only)                       | `if page.light:`                              | `@media (prefers-color-scheme: light)`         |
| `motion-reduce:`                   | `if page.reduced motion:`                     | `@media (prefers-reduced-motion: reduce)`      |
| `motion-safe:`                     | `if not page.reduced motion:`                 | `@media not (prefers-reduced-motion: reduce)`  |
| `contrast-more:`                   | `if page.high contrast:`                      | `@media (prefers-contrast: more)`              |
| `portrait:`, `landscape:`          | `if page.portrait:`, `if page.landscape:`     | `@media (orientation: ...)`                    |
| `pointer-coarse:`, `pointer-fine:` | `if page.touch:`, `if page.mouse:`            | `@media (pointer: coarse)`, `(pointer: fine)`  |
| `rtl:`, `ltr:`                     | `if page.rtl:`, `if page.ltr:`                | a script check, not `@media`                   |

`page` also has `page.height` and three named width classes:
`page.compact` (below 600), `page.regular` (600 to 1024) and `page.wide`
(above 1024). The full list is in `compiler/parser/parser_env.salam`, and the
Persian names are `صفحه.عرض`, `صفحه.ارتفاع`, `صفحه.تیره`, `صفحه.روشن`,
`صفحه.فشرده`, `صفحه.معمولی`, `صفحه.عریض`, `صفحه.لمسی`, `صفحه.ماوس`,
`صفحه.افقی`, `صفحه.عمودی`, `صفحه.حرکت کم`, `صفحه.کنتراست بالا`,
`صفحه.راست‌چین` and `صفحه.چپ‌چین`. Conditions join with `and`, `or` and
`not`. A condition that reads a variable or mixes in state runs in the page
script instead of `@media`, and so does every condition of a property that
has a `page.rtl` or `page.ltr` block in its chain.

```salam
page:
    box:
        padding = 16
        background = "white"
        color = "#111827"
        transition = 150ms, "ease(0.4, 0, 0.2, 1)"
        if page.width >= 768:
            padding = 24
        end
        if page.width >= 1024:
            padding = 32
        end
        if page.dark:
            background = "#111827"
            color = "white"
        end
        if page.reduced motion:
            transition = "none"
        end
        paragraph: content = "Resize me" end
    end
end
```

For one colour that changes with the scheme, `light dark(a, b)` is shorter:
`color = light dark(#111827, white)`.

## No equivalent yet

These Tailwind features have no Salam form on `main` today. Here is what to
write instead.

| Tailwind                                                                                     | Write instead                                                                                                                                |
| -------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| `group-hover:`, `peer-*:`                                                                    | state in a variable set by `mouse enter`/`mouse leave` or `focus` handlers, then a style `if`; or style the parent itself                    |
| `focus-visible:`                                                                             | `focus` (also shows on mouse focus), or rely on the base `:focus-visible` ring and colour it with `accent`                                   |
| `animate-spin`, `animate-pulse`, `@keyframes`                                                | a `transition` between two style values that a state variable switches                                                                       |
| `last:`, `nth-*:`                                                                            | an `if` on the `each` index                                                                                                                  |
| `aria-*:`, `data-*:`, `open:`                                                                | a style `if` on the state variable that sets the attribute                                                                                   |
| `before:`, `after:` (generated content)                                                      | a real child element                                                                                                                         |
| `divide-y`, `divide-x`                                                                       | a `border top` on each row, skipped for the first with `if i > 0:` around it                                                                 |
| `@container`, `@md:`                                                                         | `page.width` conditions                                                                                                                      |
| `print:`                                                                                     | nothing                                                                                                                                      |
| `static`                                                                                     | nothing: every box is `relative`, which only matters for absolutely placed children                                                          |
| `invisible` (keeps its space)                                                                | `opacity = 0` `interactive = false`, a visual approximation only: unlike `visibility: hidden`, a button inside can still be reached with Tab |
| `sr-only`                                                                                    | no equivalent                                                                                                                                |
| `float-*`, `clear-*`, `columns-*` (text columns), `table-*` layout                           | `row`, `grid` and the `table` elements                                                                                                       |
| `list-disc`, `list-none`                                                                     | the list elements' defaults                                                                                                                  |
| `align-middle`, `indent-*`, `break-words`, `hyphens-*`, `text-balance`, `underline-offset-*` | no equivalent                                                                                                                                |
| `object-[position]`, `bg-fixed`, `bg-clip-text`                                              | no equivalent                                                                                                                                |
| `drop-shadow-*`                                                                              | `shadow`                                                                                                                                     |
| `resize`, `appearance-none`, `will-change-*`, `scroll-smooth`, `snap-*`                      | no equivalent                                                                                                                                |
| `h-dvh`, `h-svh`, `w-[60ch]`, `min()`, `max()`, `clamp()`                                    | `100vh`, `em` and length sums (`100% - 20`); the units are `px`, `%`, `em`, `rem`, `vw`, `vh`, `vmin`, `vmax` and `fr`                       |
| arbitrary properties (`[mask-image:...]`)                                                    | no equivalent: Salam never takes raw CSS                                                                                                     |

`group-hover:` with a variable: the card sets `hot` and its heading reads it.

```salam
component Card(title: str):
    hot := false
    box:
        padding = 16
        border = 1, "solid", "#e5e7eb"
        mouse enter = (): hot = true end
        mouse leave = (): hot = false end
        heading:
            size = 3
            margin = 0
            content = title
            if hot:
                color = "#2563eb"
            end
        end
    end
end

page:
    Card: title = "Hover the card" end
end
```

Coming: keyframe animations and a `focus visible` state are being built on a
branch and are not on `main` yet. `container width` conditions and
group states (`in card hover`) are designed in
`docs/design/UI_STATES_THEMES.md` but not implemented.

## Web and native

The style standard is shared. Every property on this page is part of it, and
the standard's rule (`docs/design/UI_DSL.md`) is that a property is added
only when every target implements it: the web build writes CSS, and the
native toolkit (`std/gui/ui` with `std/gui/flow`) lays out and paints the
same values. The base defaults above come from the same per-element table
(`style.Default`) on both targets.

The differences:

- A name that is not in the standard (an old CSS name such as `display`,
  `flex wrap`, `box shadow`, `border radius` or `font family`) builds for
  the web with warning W171, which names the standard form when there is
  one, and is error E170 on native. Use the standard name.
- On native desktop, `page.touch`, `page.reduced motion` and
  `page.high contrast` are always false for now.
- On the web, environment conditions become `@media` rules when they can;
  `page.rtl`, `page.ltr` and conditions that read variables are checked by
  the page script. Native re-evaluates them when the window changes.
- Web metadata (`meta`, `head link` and the like) is ignored by native.

## Worked example: a button and a card

Tailwind:

```html
<button
  class="inline-flex items-center gap-2 rounded-lg bg-blue-600 px-4 py-2 text-sm font-semibold text-white shadow-sm transition-colors hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 disabled:opacity-50"
>
  Save
</button>

<div
  class="max-w-sm rounded-xl border border-gray-200 bg-white p-6 shadow-md md:p-8 dark:border-gray-700 dark:bg-gray-800"
>
  <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
    Card title
  </h3>
  <p class="mt-2 line-clamp-3 text-sm text-gray-600 dark:text-gray-300">
    A short description of the card.
  </p>
</div>
```

Salam:

```salam
page:
    button:
        content = "Save"
        gap = 8
        radius = 8
        border = 0
        background = "#2563eb"
        padding = 8, 16
        font size = 14
        line height = 20px
        font weight = 600
        color = "white"
        shadow = 0, 1, 2, 0, "#0000000d"
        transition = 150ms, "ease(0.4, 0, 0.2, 1)"
        transition properties = "color", "background", "border color", "decoration color"
        hover background = "#1d4ed8"
        focus:
            outline = 2, "solid", "#3b82f6"
            outline offset = 2
        end
        disabled:
            opacity = 0.5
        end
    end
    box:
        max width = 384
        radius = 12
        border = 1, "solid", "#e5e7eb"
        background = "white"
        padding = 24
        shadow = [0, 4, 6, -1, "#0000001a"], [0, 2, 4, -2, "#0000001a"]
        if page.width >= 768:
            padding = 32
        end
        if page.dark:
            border color = "#374151"
            background = "#1f2937"
        end
        heading:
            size = 3
            margin = 0
            font size = 18
            line height = 28px
            font weight = 600
            color = "#111827"
            if page.dark:
                color = "white"
            end
            content = "Card title"
        end
        paragraph:
            margin = 8, 0, 0, 0
            font size = 14
            line height = 20px
            color = "#4b5563"
            max lines = 3
            if page.dark:
                color = "#d1d5db"
            end
            content = "A short description of the card."
        end
    end
end
```

What changed:

- `inline-flex items-center` is gone: a `button` is already a centred row.
- `border = 0` and `margin = 0` undo Salam's defaults for `button` and
  `heading`, which preflight already removes.
- `focus:ring-2 focus:ring-offset-2` becomes an outline with an offset.
- `md:` and `dark:` are style `if` blocks, and the web build writes them as
  `@media (width >= 768px)` and `@media (prefers-color-scheme: dark)`.

The same button in Persian Salam. A Persian page uses Persian names for
elements, properties and keyword values; colours and numbers are written the
same way:

```salam
صفحه:
    دکمه:
        محتوا = "ذخیره"
        شکاف = ۸
        گردی = ۸
        کادر = ۰
        پس‌زمینه = "#2563eb"
        فاصله = ۸، ۱۶
        اندازه قلم = ۱۴
        ارتفاع خط = 20px
        وزن قلم = ۶۰۰
        رنگ = "white"
        گذار = 150ms، "ease(0.4, 0, 0.2, 1)"
        ویژگی‌های گذار = "رنگ"، "پس‌زمینه"، "رنگ کادر"
        اشاره پس‌زمینه = "#1d4ed8"
        غیرفعال:
            شفافیت = ۰.۵
        پایان
        اگر صفحه.عرض بزرگتربرابر ۷۶۸:
            فاصله = ۱۰، ۲۰
        پایان
    پایان
پایان
```

In a Persian file, comparisons are words: `بزرگتربرابر` for `>=` and
`کوچکتر` for `<`.

## See also

- `docs/design/UI_DSL.md`: the style standard, its value syntax and its
  vocabulary.
- `docs/design/UI_STATES_THEMES.md`: style `if` blocks, environment
  conditions, state blocks and themes.
- `std/gui/style/table.salam`: every property with its Persian name, value
  kind, keywords and default.
- `tests/en/page/style` and `tests/fa/page/style`: one small page per
  property, with the CSS it must produce.
