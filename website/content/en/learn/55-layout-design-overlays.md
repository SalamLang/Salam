---
title: Overlays and menus
part: Design system
summary: Tabs, accordion, collapsible, dialog, alert dialog, sheet, drawer, popover, tooltip, hover card, dropdown menu, context menu, menubar and navigation menu, each with live examples
seo_title: Overlay components in Salam: dialog, sheet, popover, menus and tabs | Salam course
description: The overlay components of Salam's page design system: tabs, accordion, collapsible, dialog, alert dialog, sheet in every side, drawer, popover, tooltip, hover card, dropdown menu, context menu, menubar and navigation menu, with attributes, values and live examples.
keywords:
lead: Some parts of a page appear only when asked: a dialog, a menu, a hint. This lesson shows every such component of the design system, with its elements, attributes, values and a live example you can click.
---

## Panels that stay on the page {#panels}

Overlays are drawn above the page or hide part of it until asked. Behaviour (keyboard, focus, ARIA, events) does not depend on the design: with `design = "none"` or no design at all they still work (only the look is missing). Every example below is live. Where something opens, press the button, hover or click as the text says.

### `tabs` _(Persian: `زبانه ها`)_ {#el-tabs}

Tabs show one panel at a time. The `tabs` root holds a `tab list` of `tab trigger` buttons and one `tab content` per trigger; the `value` of a trigger and its content must match, and `default value` picks the open one. The arrow keys (aware of right to left text), Home and End move and select. The example shows the default list, the `line` list variant and vertical tabs.

{{example.ds-overlay-tabs}}

| Element       | Attributes                     | Values or notes             |
| ------------- | ------------------------------ | --------------------------- |
| `tabs`        | `default value`, `orientation` | `horizontal`, `vertical`    |
| `tab list`    | `variant`                      | `default`, `line`           |
| `tab trigger` | `value`, `disabled`, `content` | the key and the label       |
| `tab content` | `value`                        | which trigger it belongs to |

### `accordion` _(Persian: `آکاردئون`)_ {#el-accordion}

An accordion is a stack of sections that open and close. Each `accordion item` holds an `accordion trigger` and an `accordion content`. With `type = "single"` opening one closes the others; `collapsible = true` lets the open one be closed again; `type = "multiple"` keeps several open. Put `open = true` on an item to start open. Opening and closing animate for 200 ms unless the visitor asked for reduced motion.

{{example.ds-overlay-accordion}}

| Element             | Attributes                             | Values or notes      |
| ------------------- | -------------------------------------- | -------------------- |
| `accordion`         | `type`, `collapsible`, `default value` | `single`, `multiple` |
| `accordion item`    | `value`, `open`                        | start open           |
| `accordion trigger` | `disabled`, `content`                  | the heading button   |
| `accordion content` | `content`                              | the hidden text      |

### `collapsible` _(Persian: `جمع شونده`)_ {#el-collapsible}

A collapsible is one section that shows and hides its content, like a single accordion item. Use `open = true` to start open.

{{example.ds-overlay-collapsible}}

| Element               | Attributes            | Values or notes   |
| --------------------- | --------------------- | ----------------- |
| `collapsible`         | `open`                | start open        |
| `collapsible trigger` | `disabled`, `content` | the toggle button |
| `collapsible content` | `content`             | the hidden part   |

## Dialogs, sheets and drawers {#dialogs}

### `dialog` _(Persian: `پنجره گفتگو`)_ {#el-dialog}

A dialog is a modal window over the page. It is a native `dialog` opened with `showModal`, so focus stays inside, the page behind is inert, Escape closes it and focus returns to the button. Give it an `id` and set `opens` to that id on a `button` or a `dialog trigger`. Close it with `closes = true` on a button, with a `dialog close` element, or with the corner X (turn that off with `show close = false`). A click outside the window also closes it; write `close outside = false` to turn that off so that only the buttons and Escape close it. `width` sets the size. Press the buttons in the example to open them. Inside, `dialog header` holds the `dialog title` and `dialog description`, and `dialog footer` holds the buttons; the example uses all four.

{{example.ds-overlay-dialog}}

| Element                                     | Attributes                                           | Values or notes                                                               |
| ------------------------------------------- | ---------------------------------------------------- | ----------------------------------------------------------------------------- |
| `dialog`                                    | `id`, `show close`, `close outside`, `width`, `open` | `true`, `false` for the X; `close outside` is `true` unless you write `false` |
| `dialog header, title, description, footer` | `content`                                            | the usual parts                                                               |
| `dialog trigger`                            | `opens`                                              | the id to open                                                                |
| `dialog close`                              | `variant`, `size`                                    | button values, default `outline`                                              |

By default a click on the dark area outside a window closes it, for the dialog, the alert dialog, the sheet and the drawer. Write `close outside = false` on the window when only its buttons and Escape should close it, for example a form that must not be lost by a stray click. The first button below uses the default and the second turns it off.

{{example.ds-overlay-close-outside}}

### `alert dialog` _(Persian: `پنجره هشدار`)_ {#el-alert-dialog}

An alert dialog asks for a decision before something that cannot be undone. It has no corner X, and the visitor normally picks `alert dialog cancel` or `alert dialog action`. `size = "sm"` makes the small form. Open it with the buttons below. The question goes in `alert dialog header` as an `alert dialog title` and an `alert dialog description`, and the two choices go in `alert dialog footer`. It also closes on an outside click, like the other windows; write `close outside = false` when the visitor has to choose a button.

{{example.ds-overlay-alert-dialog}}

| Element                                                  | Attributes        | Values or notes                  |
| -------------------------------------------------------- | ----------------- | -------------------------------- |
| `alert dialog`                                           | `id`, `size`      | `default`, `sm`                  |
| `alert dialog header, title, description, footer, media` | `content`         | the usual parts                  |
| `alert dialog action`                                    | `variant`, `size` | button values                    |
| `alert dialog cancel`                                    | `variant`, `size` | button values, default `outline` |

### `sheet` _(Persian: `برگه کناری`)_ {#el-sheet}

A sheet is a dialog that slides in from an edge of the screen, for settings or a menu. `side` picks the edge: `top`, `right` (the default), `bottom` or `left`. It opens and closes like a dialog. The example has one button for each side; the left one has no corner X. Each sheet in the example is built from a `sheet header` with a `sheet title` and `sheet description`, and a `sheet footer` for the actions. A click outside closes it unless you write `close outside = false`.

{{example.ds-overlay-sheet}}

For a page that is read in both directions use `start` and `end` instead of `left` and `right`. `start` is the left edge in a left to right page and the right edge in a right to left page; `end` is the opposite one. Both the sheet and the drawer take them, and the slide animation and the drawer's drag to dismiss follow the direction too.

{{example.ds-overlay-sheet-logical}}

| Element                                    | Attributes                 | Values or notes                                  |
| ------------------------------------------ | -------------------------- | ------------------------------------------------ |
| `sheet`                                    | `side`, `show close`, `id` | `top`, `right`, `bottom`, `left`, `start`, `end` |
| `sheet header, title, description, footer` | `content`                  | the usual parts                                  |

### `drawer` _(Persian: `کشو`)_ {#el-drawer}

A drawer is a sheet made for touch: by default it rises from the bottom with a handle, and dragging it down dismisses it. `side` moves it to another edge. Its content uses the same `drawer header`, `drawer title`, `drawer description` and `drawer footer` as a sheet. A click outside closes it unless you write `close outside = false`.

{{example.ds-overlay-drawer}}

| Element                                     | Attributes   | Values or notes  |
| ------------------------------------------- | ------------ | ---------------- |
| `drawer`                                    | `side`, `id` | default `bottom` |
| `drawer header, title, description, footer` | `content`    | the usual parts  |

## Popovers and tooltips {#floating}

### `popover` _(Persian: `پنجره شناور`)_ {#el-popover}

A popover is a small panel next to its trigger, for a bit of extra content or a mini form. The root holds a `popover trigger` and a `popover content`. A trigger with no children draws an outline button from its `content`; put your own `button` inside to use another. On the content, `side`, `align` and `side offset` place it; it flips when there is no room. Escape or a click outside closes it. Press the buttons to open them. Inside the content, `popover header` groups a `popover title` and a `popover description`.

{{example.ds-overlay-popover}}

| Element                              | Attributes                     | Values or notes                                                         |
| ------------------------------------ | ------------------------------ | ----------------------------------------------------------------------- |
| `popover content`                    | `side`, `align`, `side offset` | side: `top`, `right`, `bottom`, `left`; align: `start`, `center`, `end` |
| `popover trigger`                    | `variant`, `size`, `content`   | button values                                                           |
| `popover header, title, description` | `content`                      | the usual parts                                                         |

### `tooltip` _(Persian: `راهنما`)_ {#el-tooltip}

A tooltip is a short hint that shows on hover and on keyboard focus, with a small arrow. `side` on the `tooltip content` picks the edge, and `delay` on the root waits that many milliseconds first (default 0). Hover the buttons in the example.

{{example.ds-overlay-tooltip}}

| Element           | Attributes                     | Values or notes  |
| ----------------- | ------------------------------ | ---------------- |
| `tooltip`         | `delay`                        | milliseconds     |
| `tooltip content` | `side`, `align`, `side offset` | like the popover |
| `tooltip trigger` | `variant`, `size`              | button values    |

### `hover card` _(Persian: `کارت شناور`)_ {#el-hover-card}

A hover card is a richer tooltip: it opens when the pointer rests on the trigger (after 700 ms, and closes after 300 ms) and may hold any content, such as a profile preview. Hover the link in the example.

{{example.ds-overlay-hover-card}}

| Element              | Attributes                     | Values or notes  |
| -------------------- | ------------------------------ | ---------------- |
| `hover card`         | `delay`                        | default 700 ms   |
| `hover card trigger` | `variant`, `size`              | button values    |
| `hover card content` | `side`, `align`, `side offset` | like the popover |

## Menus {#menus}

### `dropdown menu` _(Persian: `منوی کشویی`)_ {#el-dropdown-menu}

A dropdown menu opens a list of actions from a button. Inside `menu content` you can put `menu item` (with `variant = "destructive"`, `disabled` and a `menu shortcut`), `menu checkbox item`, a `menu radio group` of `menu radio item`, `menu label`, `menu group`, `menu separator` and a submenu made of `menu sub`, `menu sub trigger` and `menu sub content`. The keyboard works as in a desktop menu: arrows, Home, End, typing the first letters, Enter or Space to choose, Escape to close. Each choice fires `ds-select` with `detail.value` and `detail.checked`. Press the button to open it.

{{example.ds-overlay-dropdown-menu}}

| Element                             | Attributes                              | Values or notes          |
| ----------------------------------- | --------------------------------------- | ------------------------ |
| `menu item`                         | `variant`, `inset`, `disabled`, `value` | `default`, `destructive` |
| `menu checkbox item`                | `checked`, `inset`, `disabled`          | a toggle                 |
| `menu radio group, menu radio item` | `value`, `checked`, `disabled`          | one choice               |
| `menu content`                      | `side`, `align`, `side offset`          | like the popover         |

### `context menu` _(Persian: `منوی راست کلیک`)_ {#el-context-menu}

A context menu opens at the pointer on a right click (or long press) over its trigger area. The `context menu trigger` wraps whatever should react, and `context menu content` holds the same items as a dropdown menu. Right click the dashed box.

{{example.ds-overlay-context-menu}}

| Element                | Attributes                     | Values or notes                       |
| ---------------------- | ------------------------------ | ------------------------------------- |
| `context menu trigger` | (none)                         | the area that answers the right click |
| `context menu content` | `side`, `align`, `side offset` | same items as the dropdown menu       |

### `menubar` _(Persian: `نوار منو`)_ {#el-menubar}

A menubar is a row of menus like File, Edit and View in a desktop app. Each `menubar menu` holds a `menubar trigger` and a `menu content`. Once one is open, hovering another trigger switches to it, and Left and Right move between them. Click File in the example.

{{example.ds-overlay-menubar}}

| Element           | Attributes | Values or notes      |
| ----------------- | ---------- | -------------------- |
| `menubar`         | (none)     | the bar              |
| `menubar menu`    | (none)     | one menu of the bar  |
| `menubar trigger` | `content`  | the label on the bar |

### `navigation menu` _(Persian: `منوی ناوبری`)_ {#el-navigation-menu}

A navigation menu is the main menu of a site. `navigation menu list` holds `navigation menu item`s; an item has either a `navigation menu trigger` with a `navigation menu content` full of links, or a plain `navigation menu link` with `url` and `active` for the current page. It opens on hover or click and closes on Escape or a click outside. Hover Learn in the example.

{{example.ds-overlay-navigation-menu}}

| Element                            | Attributes      | Values or notes                       |
| ---------------------------------- | --------------- | ------------------------------------- |
| `navigation menu link`             | `url`, `active` | the current page gets `active = true` |
| `navigation menu trigger, content` | `content`       | the opening part                      |
