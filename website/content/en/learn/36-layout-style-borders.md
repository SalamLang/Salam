---
title: Borders, radius and shadows
part: Web pages
summary: Borders, rounded corners, outlines and shadows in the page language
seo_title: Salam page language: borders, radius, outline and shadow | Salam course
description: Draw borders, rounded corners, outlines and shadows in the Salam page language with border, radius, outline and shadow, including one side only, per corner radius and layered shadows. Works on web and native.
keywords:
lead: A border is part of the box and takes space. An outline and a shadow do not. This lesson shows each with the same three-part form: width, style, colour.
---

## Border {#border}

`border` takes width, style and colour in any order: `border = 2, solid, "#3366aa"`. The styles are `solid`, `dashed`, `dotted`, `double` and `none`. One side has its own property (`border bottom`, `border start`), and the parts have theirs (`border width`, `border style`, `border color`).

## Radius and outline {#radius}

`radius` takes one to four lengths for the corners, or one corner such as `radius top start`. `outline` is written like a border but is drawn outside the box and takes no space; `outline offset` moves it away.

{{example.dsl-borders}}

## Shadows {#shadow}

`shadow` takes x, y, blur, spread and colour, and the word `inset` for an inner shadow. Square brackets group one shadow when you list several.

{{example.dsl-shadow}}

> [!NOTE]
> Next: [layout](/learn/layout/style/layout/).
