---
title: Design system: toast, pickers, calendar, carousel and charts
part: Design system
summary: The rest of the design system components: toast, command palette, combobox, select box, calendar and date picker (with the Jalali calendar), carousel, resizable panels, sidebar and charts, each with a live example of every variant
seo_title: Toast, command, combobox, calendar, carousel, sidebar and charts in Salam | Salam course
description: Toast notifications, the command palette, combobox and select box, the calendar and date picker (Gregorian and Jalali), carousel, resizable panels, the sidebar and bar, line, area, pie and donut charts in Salam's page language, with a working example for each.
keywords:
lead: The page language ships with the shadcn look, and this lesson covers its larger components: the ones that pop up, pick a value, slide, resize or draw. All of them work without a line of JavaScript from you, the keyboard works as the reader expects, and every example below is live, so click and type in the previews.
---

## Toast {#feedback}

### `toaster` _(Persian: `اعلان ها`)_ {#el-toast}

A toast is a small message that appears in a corner, stays a few seconds and goes away by itself. Put one `toaster` on the page: it holds the toasts and brings their styles and script. Then give any `button` a `toast` attribute, and pressing it shows that message. `toast description` adds a second line and `toast variant` picks the colour and icon.

{{example.ds-extras-toast}}

A toast stops its timer while the pointer or the focus is on it, and the reader can swipe it sideways or use the close button to dismiss it.

| Where     | Attribute                           | Values                                                                                                    |
| --------- | ----------------------------------- | --------------------------------------------------------------------------------------------------------- |
| `toaster` | `placement` _جانمایی_               | `top left`, `top center`, `top right`, `bottom left`, `bottom center`, `bottom right` (default).          |
| `toaster` | `duration`, `limit`, `close button` | Milliseconds before it goes (4000), how many show at once (3), and whether each toast has a close button. |
| `button`  | `toast`, `toast description`        | The message and the second line.                                                                          |
| `button`  | `toast variant`                     | `default`, `success`, `error`, `warning`, `info`.                                                         |

From your own script the same thing is a function: `salamToast(title, {description, variant, duration, action, closeButton, id})`, with the shortcuts `salamToast.success`, `.error`, `.warning` and `.info`, and `salamToast.dismiss(id)` to close one early.

## Command, combobox and select {#pick}

### `command` _(Persian: `فرمان`)_ {#el-command}

A command palette is a search box with a list under it that filters as the reader types. Build it from `command input` _(`ورودی فرمان`)_, `command list` _(`فهرست فرمان`)_, `command group` _(`گروه فرمان`)_, with a `heading`, `command item` _(`گزینه فرمان`)_, `command shortcut` _(`میانبر فرمان`)_, `command separator` _(`جداکننده فرمان`)_ and `command empty` _(`خالی فرمان`)_, which shows when nothing matches. An item has a `value`, extra search words in `keywords`, and can be `disabled`. The arrow keys, Home and End move, Enter or a click activates, and the item fires a `ds-select` event whose `detail.value` is its value.

{{example.ds-extras-command}}

Type "date" and the Calendar item stays: its `keywords` match even though the visible text does not.

### `command dialog` _(Persian: `پنجره فرمان`)_ {#el-command-dialog}

The usual place for a palette is a modal. `command dialog` wraps a `command` in one. Open it from any button with `opens` and the dialog's `id`, or let the reader press a key: `hotkey = "k"` opens it with Ctrl or Cmd plus K.

{{example.ds-extras-command-dialog}}

### `combobox` _(Persian: `جعبه ترکیبی`)_ {#el-combobox}

A combobox is a field that opens a searchable list. Its items are `combobox item` _(`گزینه جعبه ترکیبی`)_ elements. The chosen item shows a check mark, and choosing it again clears the value. With a `name` the value travels in a hidden input, so a form sends it. The second box below is `clearable` and starts with a `value`.

{{example.ds-extras-combobox}}

| Attribute                                         | Meaning                                                                      |
| ------------------------------------------------- | ---------------------------------------------------------------------------- |
| `name`, `value`                                   | The form field name and the starting value.                                  |
| `placeholder`, `search placeholder`, `empty text` | Text of the closed box, of the search field and of the "nothing found" line. |
| `clearable`, `disabled`                           | Show a clear button; turn the control off.                                   |
| `ds-change`                                       | The event fired when the value changes.                                      |

### `select box` _(Persian: `جعبه انتخاب`)_ {#el-select-box}

A select box is a custom list box that replaces the browser's `select` where you want the look to match. It is made of a `select trigger` _(`دکمه جعبه انتخاب`)_ whose content is the placeholder, and a `select content` _(`محتوای جعبه انتخاب`)_ with `select item` _(`گزینه جعبه انتخاب`)_, `select group` _(`گروه جعبه انتخاب`)_ and `select separator` _(`جداکننده جعبه انتخاب`)_. The trigger's `size` is `default` or `sm`. The keyboard works: arrows, Home and End, Enter or Space, Escape, and typing the start of a word.

{{example.ds-extras-select}}

Like the combobox, it keeps its value in a hidden input when it has a `name`, and fires `ds-change`.

## Calendar and date picker {#dates}

### `calendar` _(Persian: `تقویم`)_ {#el-calendar}

A month grid with previous and next buttons, today marked, and full keyboard support: arrows move by a day or a week, Home and End go to the ends of the week, PageUp and PageDown change the month, and Shift with them changes the year. Values are always written as ISO Gregorian dates, `2026-11-18`, whichever calendar is shown. A range is `from/to`, such as `2026-11-10/2026-11-16`.

{{example.ds-extras-calendar-modes}}

The first calendar picks one day, the second a range, and the third shows the limits: `min` and `max` grey out days outside, `week start` chooses the first column, `disabled days` lists weekday numbers to block (0 is Sunday, so `"0,6"` blocks the weekend) and `disabled dates` lists single days.

| Attribute                         | Values                                                                                                          |
| --------------------------------- | --------------------------------------------------------------------------------------------------------------- |
| `calendar` _تقویم_                | `gregorian` (default), `jalali`.                                                                                |
| `mode` _شیوه انتخاب_              | `single` (default), `range`, `multiple`.                                                                        |
| `value`, `min`, `max`             | ISO dates; for a range, `from/to`; for `multiple`, a comma list.                                                |
| `week start`                      | 0 to 6, Sunday is 0. The default is 6 (Saturday) for Jalali.                                                    |
| `disabled days`, `disabled dates` | Weekday numbers such as `"0,6"`; an ISO list.                                                                   |
| `ds-change`                       | Event with `detail.value`, or `detail.from` and `detail.to` for a range; `detail.dates` lists every picked day. |

With `mode = "multiple"` every click toggles a day, so a reader can pick any set of days; the value is the comma list in order, such as `2026-11-18,2026-11-20`. In a date picker the popover stays open while days are picked and the button shows how many are chosen.

{{example.ds-extras-calendar-multiple}}

### The Jalali calendar {#el-calendar-jalali}

Write `calendar = "jalali"` and the grid becomes the Persian calendar: months such as Aban, a year like 1405, a week that starts on Saturday and a right to left layout. On an English page the month and weekday names and the digits are English, as in the previews here, and on a Persian page the same calendar shows Persian names and digits. The conversion is plain arithmetic inside the page, the same rules as the `calendar` package of the standard library, so it does not depend on the browser having Persian calendar data and the month names are always the ones above. Only what the reader sees changes: the value you read and write stays an ISO Gregorian date, so the rest of your code never converts anything.

{{example.ds-extras-calendar-jalali}}

### `date picker` _(Persian: `انتخابگر تاریخ`)_ {#el-date-picker}

A date picker is a button that opens a calendar in a popover. It takes every attribute of the calendar, plus `name`, `placeholder` and `disabled`, and a hidden input holds the ISO value for a form. The three below are a single date, a range and a Jalali date with a starting value.

{{example.ds-extras-date-picker}}

## Carousel, resizable and sidebar {#layout}

### `carousel` _(Persian: `چرخ‌فلک`)_ {#el-carousel}

A carousel shows one slide at a time and scrolls between them with snapping. It is made of a `carousel content` _(`محتوای چرخ‌فلک`)_ that holds the slides, each a `carousel item` _(`اسلاید`)_, and optional `carousel previous` _(`قبلی چرخ‌فلک`)_ and `carousel next` _(`بعدی چرخ‌فلک`)_ buttons, which sit outside the slides and are disabled at the ends unless `loop` is on. The arrow keys, Home and End, and dragging with the mouse all work. `dots` adds the row of position dots.

{{example.ds-extras-carousel}}

A vertical carousel needs a fixed height on its content. This one also has `autoplay`, in milliseconds, which pauses while the pointer or focus is on it.

{{example.ds-extras-carousel-vertical}}

| Attribute             | Values                                                |
| --------------------- | ----------------------------------------------------- |
| `orientation` _راستا_ | `horizontal` (default), `vertical`.                   |
| `loop`, `dots`        | Wrap around at the ends; show the dots.               |
| `autoplay`            | Milliseconds between slides; unset means no autoplay. |

From script, `salamDsCarousel.go(el, index)` jumps to a slide.

### `resizable` _(Persian: `قابل تغییر`)_ {#el-resizable}

A resizable group lays out panels side by side (or one above the other) with draggable handles between them. The panels are `resizable panel` _(`بخش قابل تغییر`)_, the handles `resizable handle` _(`دستگیره قابل تغییر`)_. A panel's `size` is a percentage; panels without one share what is left, and `min size` and `max size` keep it in bounds. A handle moves with the mouse or with the arrow keys (5 percent a step), Home and End. `grip = true` draws the little grip. Groups nest, as the vertical one inside the right panel does here. Every change fires `ds-resize` with `detail.sizes`.

{{example.ds-extras-resizable}}

### `sidebar` _(Persian: `پنل نوار کناری`)_ {#el-sidebar}

The word `sidebar` is already another name for `aside`, so the shadcn side panel is called `sidebar panel`. It lives in a `sidebar provider` _(`فراهم کننده نوار کناری`)_ with the main area in `sidebar inset` _(`محتوای اصلی نوار کناری`)_. Inside the panel you use `sidebar header` _(`سرایند نوار کناری`)_, `sidebar content` _(`محتوای نوار کناری`)_, `sidebar footer` _(`پاورقی نوار کناری`)_, `sidebar group` _(`گروه نوار کناری`)_ with `sidebar group label` and `sidebar group content`, `sidebar menu` _(`منوی نوار کناری`)_, `sidebar menu item` _(`آیتم منوی نوار کناری`)_, `sidebar menu button` _(`دکمه منوی نوار کناری`)_, `sidebar menu badge` _(`نشان منوی نوار کناری`)_ and `sidebar separator` _(`جداکننده نوار کناری`)_. `sidebar trigger` _(`دکمه نوار کناری`)_ is the toggle button, and Ctrl or Cmd plus B does the same.

{{example.ds-extras-sidebar}}

The preview needs a window wider than 768 pixels to show the panel. Below that width the panel becomes a sheet that slides over the page, opened by the trigger.

Three more parts finish the sidebar. `sidebar rail` _(`لبه نوار کناری`)_ is the thin strip on the panel edge that toggles it; put it directly inside the `sidebar panel`. `sidebar menu sub` _(`زیرمنوی نوار کناری`)_, `sidebar menu sub item` _(`آیتم زیرمنوی نوار کناری`)_ and `sidebar menu sub button` _(`دکمه زیرمنوی نوار کناری`)_ nest a list under a menu item: the item's own menu button gets a chevron and opens and closes the list. When an `icon` panel is collapsed, hovering or focusing a menu button shows a tooltip beside the icon.

{{example.ds-extras-sidebar-parts}}

| Element                   | Attribute               | Values                                                                                                                |
| ------------------------- | ----------------------- | --------------------------------------------------------------------------------------------------------------------- |
| `sidebar panel`           | `side`                  | `left` (default), `right`.                                                                                            |
| `sidebar panel`           | `variant`               | `sidebar` (default), `floating`, `inset`.                                                                             |
| `sidebar panel`           | `collapsible`           | `offcanvas`, `icon` (shrinks to icons), `none`.                                                                       |
| `sidebar provider`        | `collapsed`, `hotkey`   | Start collapsed; `"false"` turns the Ctrl or Cmd plus B key off. The state is in `data-state`, and `ds-change` fires. |
| `sidebar menu button`     | `active`, `url`         | Marks the current page; with `url` the button is a link.                                                              |
| `sidebar menu button`     | `variant`, `size`       | `default` or `outline`; `default`, `sm` or `lg`.                                                                      |
| `sidebar menu button`     | `tooltip`               | Text of the tooltip shown beside the icon when the `icon` panel is collapsed; without it the button text is used.     |
| `sidebar menu item`       | `open`                  | For an item that holds a `sidebar menu sub`: start it expanded.                                                       |
| `sidebar menu sub button` | `active`, `size`, `url` | Like the menu button; `size` is `sm` or `md` (default).                                                               |

## Charts {#charts}

### `chart` _(Persian: `نمودار`)_ {#el-chart}

A chart is drawn in the browser as SVG, redraws when the window resizes and shows a tooltip on hover. The data lives in the page: a `chart series` _(`سری نمودار`)_ is one data set with a `label` and an optional `tint` colour, and each `chart point` _(`نقطه نمودار`)_ has a `label` and a `value`. Points are matched to categories by position, and the first series names the categories. Without a `tint` the series take the theme colours `var(--chart-1)` to `var(--chart-5)` in order. The attribute `type` _(`نوع`)_ picks the kind.

| Attribute         | Meaning                                               |
| ----------------- | ----------------------------------------------------- |
| `type`            | `bar`, `line`, `area`, `pie`, `donut`.                |
| `chart height`    | Height in pixels, 250 by default.                     |
| `legend`, `label` | Show the legend; give the chart an accessible name.   |
| `grid`            | `"false"` hides the grid lines.                       |
| `stacked`         | Stack the series, for bar and area.                   |
| `center`          | The caption under the total in the middle of a donut. |

#### Bar {#chart-bar}

One group of bars per category, one bar per series.

{{example.ds-extras-chart-bar}}

#### Line and area {#chart-line}

The line chart plots one series. The area chart fills under the line; with `stacked` the second series sits on top of the first, and `grid = "false"` removes the grid lines.

{{example.ds-extras-chart-line}}

#### Pie and donut {#chart-pie}

Pie and donut charts use only the first series, and each point is a slice. A point can have its own `tint`, as the third slice does. The donut shows the total in the middle with the `center` text under it.

{{example.ds-extras-chart-pie}}
