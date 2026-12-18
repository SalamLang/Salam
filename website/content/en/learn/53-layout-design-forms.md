---
title: Design: forms and buttons
part: Design system
summary: Button, theme toggle, input, text area, label, checkbox, radio group, switch, slider, select, field, input group, button group, toggle, toggle group, keyboard and one time code in the shadcn design
seo_title: shadcn form controls in Salam: button, input, switch, slider, select | Salam course
description: Every form control of Salam's design system with a live example: the button and its variants and sizes, theme toggle, input, text area, label, checkbox, radio group, switch, slider, select, field, input group, button group, toggle, toggle group, keyboard and input otp.
keywords:
lead: With `design = "shadcn"` on the page, forms get the shadcn look. This lesson shows every form control of that design: its name, what it is for, example code, and each variant and size with a live example. The examples really work in the preview.
---

## Buttons {#sec-buttons}

A page is a `page` block and gets this look when you write `design = "shadcn"` as its first line (or the project file sets it); without it the controls keep their behaviour with a minimal look. Variants and sizes are one word attributes, and their values are written in quotes.

### `button` _(Persian: `دکمه`)_ {#el-button}

A button runs code or sends a form. The `variant` attribute picks its look and `size` its size. Quote the value, as in `variant = "outline"`. A button with `disabled = true` is dimmed and ignores clicks.

{{example.ds-forms-button-variants}}

| Variant       | Persian   | Use for                                          |
| ------------- | --------- | ------------------------------------------------ |
| `default`     | _پیش فرض_ | The main action.                                 |
| `destructive` | _خطرناک_  | Deleting or other actions that cannot be undone. |
| `outline`     | _خط دور_  | A quieter action with a border.                  |
| `secondary`   | _ثانویه_  | A second choice next to the main one.            |
| `ghost`       | _شفاف_    | Toolbars and menus, no background until hover.   |
| `link`        | _پیوند_   | An action that looks like a link.                |

### `button sizes` _(Persian: `اندازه‌های دکمه`)_ {#el-button-sizes}

The sizes are `xs`, `sm`, the default, and `lg`. The icon sizes `icon xs`, `icon sm`, `icon` and `icon lg` make a square button for one symbol.

{{example.ds-forms-button-sizes}}

### `theme toggle` _(Persian: `تغییر پوسته`)_ {#el-theme-toggle}

A button that flips the page between light and dark and remembers the choice. It takes the same `variant` and `size` as a button. Press it in the preview to see the page change.

{{example.ds-forms-theme-toggle}}

## Text and choices {#sec-text}

### `input` _(Persian: `ورودی`)_ {#el-input-types}

A one line box. The `type` decides the keyboard and the checks, and the shadcn look is the same for all of them: `text`, `email`, `password`, `number`, `search`, `date` and the rest. `placeholder` is the grey hint, `disabled` dims the box, and the focus ring appears on keyboard focus. Checkbox, radio and range have their own looks, shown below.

{{example.ds-forms-input-types}}

### `text area` _(Persian: `ناحیه متن`)_ {#el-textarea}

A multi line box, written as an `input` with `type = "textarea"`. `rows` sets the starting height and the box grows with its content. The old element `text area` was removed and gives error E297; write the `input` form shown here.

{{example.ds-forms-textarea}}

### `label` _(Persian: `برچسب`)_ {#el-label}

The text that names a control. Give the control an `id` and write it in the `for` of the label: a click on the label then focuses the control. A label next to a disabled control is dimmed too.

{{example.ds-forms-label}}

### `checkbox` _(Persian: `تیک`)_ {#el-checkbox}

An `input` with `type = "checkbox"`. `checked = true` starts it ticked and `disabled` dims it. `indeterminate = true` shows the in-between dash for a "select all" box; the first click on it clears the state, and a page script can set or remove the `data-indeterminate` attribute to change it later. The box also gets `aria-checked="mixed"` for screen readers.

{{example.ds-forms-checkbox}}

{{example.ds-forms-checkbox-mixed}}

### `radio group` _(Persian: `گروه رادیویی`)_ {#el-radio-group}

Several `input` elements with `type = "radio"` and the same `name`, held in a `radio group`. The group gives them even spacing and the radiogroup role for screen readers. Only one of them can be chosen.

{{example.ds-forms-radio-group}}

### `select` _(Persian: `انتخاب`)_ {#el-select}

The native `select` with `option` children, drawn with a border and a chevron. Because it is the real control, the picker, the keyboard and the form value all work as in any browser. `control size = "sm"` makes it 32 pixels high instead of 36. (`size` is already the row count of an HTML select, so the look has its own name.)

{{example.ds-forms-select}}

{{example.ds-forms-select-small}}

### `aria invalid` _(Persian: `نامعتبر دسترسی‌پذیری`)_ {#el-invalid}

Set `aria invalid = "true"` on an input, text area, select, checkbox or radio to mark its value as wrong. Screen readers announce it and the control gets the red border and soft red ring. Drive it from your own checks; leave it out when the value is fine.

{{example.ds-forms-invalid}}

## Fields and groups {#sec-layout}

### `field` _(Persian: `فیلد`)_ {#el-field}

A label, a control, a description and an error laid out as one unit. `field set` and `legend` group fields, `field group` stacks them, and inside a `field` you can use `field label`, `field content`, `field title`, `field description`, `field error` and `field separator`.

{{example.ds-forms-field}}

| Element       | Attribute           | Values                                             |
| ------------- | ------------------- | -------------------------------------------------- |
| `field`       | `orientation`       | `vertical`, `horizontal`, `responsive`             |
| `field`       | `error`, `disabled` | true or false. The error state turns the text red. |
| `legend`      | `variant`           | `legend` or `label`                                |
| `field label` | `for`               | The id of the control.                             |

### `input group` _(Persian: `گروه ورودی`)_ {#el-input-group}

An input fused with text or buttons at its edges. Children are the `input`, `input group addon` and `input group text`, and a `button`. The `align` attribute of the addon picks its side.

{{example.ds-forms-input-group}}

| align          | Persian       | Where the addon goes          |
| -------------- | ------------- | ----------------------------- |
| `inline-start` | _ابتدای خط_   | Before the text, the default. |
| `inline-end`   | _انتهای خط_   | After the text.               |
| `block-start`  | _ابتدای بلوک_ | Above the input.              |
| `block-end`    | _انتهای بلوک_ | Below the input.              |

### `button group` _(Persian: `گروه دکمه`)_ {#el-button-group}

Buttons joined into one bar with shared borders. `orientation` is `horizontal` (default) or `vertical`. Inside you can also use `button group text` and `button group separator`.

{{example.ds-forms-button-group}}

## Toggles and small controls {#sec-toggles}

### `switch` _(Persian: `کلید`)_ {#el-switch}

An on and off control. It sends its `value` under its `name` when on, and fires the `change` event on every flip. Attributes: `checked`, `name`, `value`, `disabled` and `size` (`default` or `sm`).

{{example.ds-forms-switch}}

### `slider` _(Persian: `لغزنده`)_ {#el-slider}

An `input` with `type = "range"`, with `min`, `max` and `value`. The filled part of the track follows the value as you drag. `orientation = "vertical"` stands it up, with the smallest value at the bottom.

{{example.ds-forms-slider}}

### `range slider` _(Persian: `لغزنده بازه`)_ {#el-range-slider}

A slider with two thumbs for a lower and an upper value. `min`, `max` and `step` set the scale, `low` and `high` the starting values, and `orientation` is `horizontal` or `vertical`. The thumbs cannot cross. The element carries `data-low`, `data-high` and `data-value` (as `"20,70"`), fires `ds-change` with `detail.low` and `detail.high`, and with a `name` sends two form values, `name-min` and `name-max`.

{{example.ds-forms-slider-range}}

### `toggle` _(Persian: `تغییر وضعیت`)_ {#el-toggle}

A button that stays pressed. `pressed = true` starts it on, `variant` is `default` or `outline`, `size` is `default`, `sm` or `lg`. It sets `aria-pressed` and fires `change`.

{{example.ds-forms-toggle}}

### `toggle group` _(Persian: `گروه تغییر وضعیت`)_ {#el-toggle-group}

Several toggles that work together. With `type = "single"` (default) one can be on, with `"multiple"` any number. `variant` and `size` pass down to the toggles, `spacing` from 0 to 4 separates them, and the arrow keys, Home and End move between them. The first group below is single and outlined, the second is multiple.

{{example.ds-forms-toggle-group}}

### `keyboard` _(Persian: `صفحه کلید`)_ {#el-kbd}

A key cap, for showing a shortcut. `keyboard group` puts several caps side by side.

{{example.ds-forms-kbd}}

### `input otp` _(Persian: `کد یکبار مصرف`)_ {#el-input-otp}

A row of boxes for a one time code. `length` is the number of digits (6 by default) and `group size` the digits per group, with a dash between groups; 0 means no groups. Typing moves forward, backspace moves back and a paste fills all the boxes. It fires `change` on each digit and `complete` when all are filled, and `name` carries the whole code in a form.

{{example.ds-forms-input-otp}}
