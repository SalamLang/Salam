---
title: Layout: row, column, grid and stack
part: Web pages
summary: Placing children with layout, gap, align, justify, grow, wrap, grid columns and stack
seo_title: Salam page language layout: row, column, grid, stack and flow | Salam course
description: Lay out children in the Salam page language with layout = row, column, grid, stack or flow, plus gap, align, justify, wrap, grow, columns and spans. One layout model for web and native apps.
keywords:
lead: One property decides how an element places its children: `layout`. It has five values, and a few more properties tune them. The same description runs in a browser and in a native window.
---

## The five layouts {#layout}

- `column`: children from top to bottom. This is the default.
- `row`: children along the text direction. In Persian it runs from right to left.
- `grid`: children in rows and columns that you define.
- `stack`: all children in the same place, later ones on top.
- `flow`: children like words in a paragraph. Text elements use it.

## Gap, align and justify {#gap}

`gap` is the space between children (one value, or row gap then column gap). `align` works across the direction of the layout (`start`, `center`, `end`, `stretch`, `baseline`) and `justify` along it (`start`, `center`, `end`, `between`, `around`, `evenly`).

{{example.dsl-layout}}

## Sharing the free space {#grow}

A child with `grow = 1` takes a share of the space the others leave. `grow = 2` takes twice the share. `shrink` and `basis` tune the start size, and `align self` overrides `align` for one child.

{{example.dsl-grow}}

## Grid {#grid}

`columns` and `rows` list the tracks: a length, a share such as `1fr`, or `auto`. A child can use `column`, `row`, `column span` and `row span`.

{{example.dsl-grid}}

## Stack and wrap {#stack}

A `stack` centres its children with `align` and `justify`. `wrap = true` lets a row or a column start a new line when it is full, and `reverse = true` reverses the order.

{{example.dsl-stack}}

{{example.dsl-flow}}

## Packing to the end {#end}

`end` is a value like any other word: `justify = "end"` packs the children at the end of the main axis, `align = "end"` at the end of the cross axis, and `text align = "end"` aligns text to the end of the line, which is the right edge in English and the left edge in Persian.

{{example.dsl-align-end}}

## Taking an element out of the flow {#position}

`position = "absolute"` with `top`, `start`, `end` or `bottom` places a child against its parent, and `layer` orders overlapping elements.

> [!NOTE]
> Next: [fluid layouts](/learn/layout/style/responsive/).
