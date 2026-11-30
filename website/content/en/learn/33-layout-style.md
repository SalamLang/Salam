---
title: Values, units and the box
part: Web pages
summary: Writing values in the page language: numbers, percent, units, comma lists, colours, and the box with padding, border, margin, size and overflow
seo_title: Salam page language: values, units, colours and the box | Salam course
description: Learn the value syntax of the Salam page language and the box model: bare numbers, percent, units, comma lists, colours, padding, margin, border, width, height, min and max, overflow, constants and components. Works on web and native.
keywords:
lead: Every element in a Salam page is a box, and you style it with properties written as `name = value`. The same properties work on the web and in a native window. This lesson shows how values are written and how the box is measured.
---

## Properties are attributes {#properties}

A style property is written like any attribute: `name = value` inside the element. Names may have spaces, such as `min width` or `font size`. A misspelled name or a value of the wrong kind is a compile error, and the message tells you what was expected. Every property of the language is listed in the [style vocabulary reference](/learn/layout/style/reference/).

## Numbers, percent and units {#values}

A bare number uses the natural unit of the property: pixels for lengths, milliseconds for times, degrees for angles. A percent is a share of the parent. Other units are written after the number: `em`, `rem`, `vw`, `vh`, `fr`, `ms`, `s`, `deg`. A comma continues one property, so `padding = 8, 16` is 8 above and below and 16 at the sides.

{{example.dsl-values}}

## Colours {#colors}

A colour is written in quotes: a name such as `"red"`, or a hex colour with 3, 4, 6 or 8 digits (`"#rgb"`, `"#rrggbb"`, `"#rrggbbaa"`), where the last pair is the transparency. The [reference](/learn/layout/style/reference/) lists the other colour forms of the standard.

{{example.dsl-colors}}

## The box {#box}

Every box has content, then `padding`, then a `border`, then `margin`. Sizes always include the padding and the border, so a box with `width = 320` is 320 wide whatever its padding. Padding and margin take one to four values (top, end, bottom, start) or a single side such as `padding top`, `margin x` and `padding y`. A margin can be `auto`.

{{example.dsl-box}}

## Sizes {#sizes}

`width` and `height` take a length, `auto`, `fill` (the whole parent) or `fit` (just the content). `min width`, `max width` and the height versions limit them, and `aspect ratio` derives one side from the other.

{{example.dsl-sizes}}

## Content that does not fit {#overflow}

`overflow` is `visible`, `hidden`, `scroll` or `auto`, with `overflow x` and `overflow y` for one direction. `clip = true` cuts children at the rounded corners. `visible = false` removes an element from the layout.

{{example.dsl-overflow}}

## Components {#reuse}

A `component` packages a piece of page with parameters, and `content: end` marks where its children go.

{{example.dsl-components}}

> [!NOTE]
> Next: [text and fonts](/learn/layout/style/text/).
