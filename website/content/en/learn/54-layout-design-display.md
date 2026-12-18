---
title: Display components
part: Design system
summary: Cards, badges, alerts, separators, progress bars and meters, skeletons, spinners, avatars, aspect ratios, tables, typography, empty states, entries, breadcrumbs, pagination and scroll areas of the shadcn design
seo_title: Salam display components: card, badge, alert, table, avatar, pagination | Salam course
description: Every display component of Salam's shadcn design system: card, badge, alert, separator, progress, meter, skeleton, spinner, avatar, aspect ratio, table, typography, empty, entry, breadcrumb, pagination and scroll area, each with its parts, its variants and a live example.
keywords:
lead: These components show content and status: they do not take input. Each one is a page element that looks right with no styling of your own, once the page sets the shadcn design. Every example below is live, so you can see each variant as the visitor does.
---

All of these restyle only while the page (or the project file) sets `design = "shadcn"`; nothing is applied by default. Without it, or with `design = "none"`, they still produce the same structure and the same accessibility attributes, just without the look. All the styles sit in `:where()`, so any style you write yourself wins without a fight.

## Cards and badges {#cards}

### `card` _(Persian: `کارت`)_ {#el-card}

A framed block for a group of related content. It is made of parts: `card header` holds the `card title`, the `card description` and an optional `card action` that sits at the end of the header, then come `card content` and `card footer`. Every part is optional.

{{example.ds-display-card}}

Add `class = "border-b"` to the header, or `class = "border-t"` to the footer, for a divider line.

### `badge` _(Persian: `نشان`)_ {#el-badge}

A small label for a status, a count or a tag. With `url` it becomes a link and gets hover styles.

{{example.ds-display-badge-variants}}

| Attribute | Values                                                            |
| --------- | ----------------------------------------------------------------- |
| `variant` | `default`, `secondary`, `destructive`, `outline`, `ghost`, `link` |
| `url`     | Makes the badge a link.                                           |

## Messages and dividers {#messages}

### `alert` _(Persian: `هشدار`)_ {#el-alert}

A callout that draws attention to a message. It has `role="alert"`, so screen readers announce it. The parts are `alert title`, one line, and `alert description`, in a muted colour. A direct `svg` child of the alert becomes its icon.

{{example.ds-display-alert-variants}}

| Attribute | Values                   |
| --------- | ------------------------ |
| `variant` | `default`, `destructive` |

### `separator` _(Persian: `جداکننده`)_ {#el-separator}

A thin line that divides content. Use `orientation = "vertical"` between items of a row. The plain `line` element (HTML `hr`) gets the same look and keeps its margins.

{{example.ds-display-separator}}

| Attribute     | Values                             |
| ------------- | ---------------------------------- |
| `orientation` | `horizontal` (default), `vertical` |

## Progress and loading {#status}

### `progress` _(Persian: `پیشرفت`)_ {#el-progress}

A bar that shows how far a task has come. Give it `value` and `max`. Without a `value` the bar is indeterminate and plays an animation, which is right when you do not know how long it takes.

{{example.ds-display-progress}}

### `meter` _(Persian: `سنجه`)_ {#el-meter}

A gauge for a value inside a known range, such as disk use. It is not for progress. `low`, `high` and `optimum` split the range into zones, and the colour of the bar tells which zone the value is in. Here the best value is 100, so 90 is good, 50 is so so and 15 is bad.

{{example.ds-display-meter}}

| Attribute     | Meaning                                            |
| ------------- | -------------------------------------------------- |
| `value`       | The current value.                                 |
| `min`, `max`  | The range.                                         |
| `low`, `high` | Where the low and the high zones start.            |
| `optimum`     | The best value, which decides what counts as good. |

### `skeleton` _(Persian: `اسکلت`)_ {#el-skeleton}

A grey placeholder that pulses while the real content loads. Set its size with `width` and `height`, and shape it with `radius`, here a circle for an avatar.

{{example.ds-display-skeleton}}

### `spinner` _(Persian: `چرخنده`)_ {#el-spinner}

A small rotating icon for work in progress. It has `role="status"`, takes the colour of the text around it, and fits inside a `button`. Its `content` is the label for screen readers and defaults to "Loading".

{{example.ds-display-spinner}}

## Avatars and ratios {#media}

### `avatar` _(Persian: `آواتار`)_ {#el-avatar}

A round picture of a person. Put an `avatar image` and an `avatar fallback` inside. The fallback, usually initials, shows under the image and stays visible when the image is missing or fails to load, as in the fourth avatar. `size` is `sm`, `default` or `lg`, which are 24, 32 and 40 pixels. An `avatar badge` adds a status dot, `avatar group` overlaps several avatars, and `avatar group count` is the bubble that says how many more there are.

{{example.ds-display-avatar}}

### `aspect ratio` _(Persian: `نسبت تصویر`)_ {#el-aspect-ratio}

A box that keeps a fixed shape whatever its width. `ratio` is written as a string such as `"16/9"` or `"1/1"`. Images and videos inside it are cropped to fill it. The ratio is set inline, so it works with any design.

{{example.ds-display-aspect-ratio}}

## Tables and text {#data}

### `table` _(Persian: `جدول`)_ {#el-table}

The ordinary `table` with its `header`, `main`, `footer`, `row`, `column` and `caption` elements, now styled: light dividers, a hover tint on rows and a muted footer. A row with `selected = true` gets the muted background. The table is wrapped in a container that scrolls sideways when it is too wide for the screen, so nothing about how you write it changes.

{{example.ds-display-table}}

### `typography` _(Persian: `نگارش`)_ {#el-typography}

A container that gives the text inside the shadcn look: `heading` levels 1 to 4, `paragraph`, `block quote`, `list` and `code`. Four classes change a paragraph: `lead` for an introduction, `large`, `small` and `muted`. Pages that do not use `typography` keep the plain browser defaults.

{{example.ds-display-typography}}

## Empty states and entries {#empty}

### `empty` _(Persian: `خالی`)_ {#el-empty}

The screen to show when there is nothing to list yet. The parts are `empty header`, `empty media`, `empty title`, `empty description` and `empty content` for the call to action. `empty media` takes `variant = "icon"` for a small muted square that holds an icon or a letter.

{{example.ds-display-empty}}

### `entry` _(Persian: `مدخل`)_ {#el-entry}

A row with a picture, a title, a description and actions, for lists of people, files or settings. It is shadcn's Item. In Salam `item` already means a list item, so this one is called `entry`. Wrap several in an `entry group`. With `url` the whole entry is a link with a hover tint. The description is cut after two lines. Inside, `entry media` holds the picture, `entry content` the `entry title` and `entry description`, and `entry header` and `entry footer` add a row above or below.

{{example.ds-display-entry}}

| Element or attribute    | Values                                                                                                                  |
| ----------------------- | ----------------------------------------------------------------------------------------------------------------------- |
| `entry` `variant`       | `default`, `outline`, `muted`                                                                                           |
| `entry` `size`          | `default`, `sm`                                                                                                         |
| `entry media` `variant` | `default`, `icon`, `image`                                                                                              |
| Other parts             | `entry content`, `entry title`, `entry description`, `entry actions`, `entry header`, `entry footer`, `entry separator` |

## Navigation and scrolling {#navigation}

### `breadcrumb` _(Persian: `مسیر`)_ {#el-breadcrumb}

The trail that shows where the visitor is. Build it from `breadcrumb item` with a `link` inside, `breadcrumb separator`, `breadcrumb ellipsis` for hidden levels and, last, `breadcrumb page` for the current page, which is marked with `aria-current`. The separator is a chevron, mirrored in right to left pages, or the content you give it, like the slash above.

{{example.ds-display-breadcrumb}}

### `pagination` _(Persian: `صفحه بندی`)_ {#el-pagination}

Links to the pages of a long list. Use `pagination link` for a number, with `active = true` for the current one, `pagination previous` and `pagination next` at the ends, and `pagination ellipsis` for skipped numbers. The default labels are "Previous" and "Next", and `content` replaces them. The arrows turn around in right to left pages.

{{example.ds-display-pagination}}

### `scroll area` _(Persian: `ناحیه پیمایش`)_ {#el-scroll-area}

A box that scrolls inside the page, with thin rounded scrollbars. Give it a `height` or `width`, otherwise it grows with its content and has nothing to scroll.

{{example.ds-display-scroll-area}}

| Attribute     | Values                           |
| ------------- | -------------------------------- |
| `orientation` | `vertical`, `horizontal`, `both` |

## Practice {#practice}

- Build a pricing card with a badge in the `card action` and a button in the footer.
- Show a `skeleton` list of three rows, then think about what real content would replace it.
- Make a file list from an `entry group` with an icon, a title, a size and an open button in each entry.
