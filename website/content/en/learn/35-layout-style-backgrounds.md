---
title: Colours and backgrounds
part: Web pages
summary: Backgrounds in the page language: colours, gradients, images, opacity, filters and transforms
seo_title: Salam page language: backgrounds, gradients and effects | Salam course
description: Paint elements in the Salam page language: background colours, linear and radial gradients, layered backgrounds, opacity, blur and colour filters, translate, rotate, scale and skew. The same code runs on web and native.
keywords:
lead: A background is a paint: a colour, a gradient or an image. This lesson shows the paints, how to layer them, and the effects that change how a whole element is drawn.
---

## Paints {#paint}

`background` takes a colour, and a hex colour with an alpha pair is partly transparent. The standard also has gradients and images as paints; see the [reference](/learn/layout/style/reference/#look).

{{example.dsl-background}}

## Images as background {#image}

`background size` is `cover`, `contain`, `auto` or a length. `background position` takes words such as `center` or lengths, and `background repeat` is true, false, `x` or `y`.

## Effects on the whole element {#effects}

`opacity` goes from 0 to 1. The filters `brightness`, `contrast`, `grayscale`, `saturate`, `sepia`, `invert` and `hue rotate` change how the element is drawn, and the same names with `backdrop` in front change what shows behind it. `translate`, `rotate`, `scale` and `skew` move and bend an element after layout, so neighbours do not move.

{{example.dsl-filters}}

> [!NOTE]
> Next: [borders, radius and shadows](/learn/layout/style/borders/).
