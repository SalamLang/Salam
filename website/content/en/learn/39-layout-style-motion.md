---
title: States and transitions
part: Web pages
summary: Styles for hover, focus, active and disabled, and smooth changes with transition
seo_title: Salam page language: states and transitions | Salam course
description: Change a style when the pointer is over an element or it has focus, is pressed or disabled, using state prefixes like hover background, and make the change smooth with transition. Works on web and native.
keywords:
lead: An element can look different when the pointer is over it, when it has focus, when it is pressed or when it is turned off. In the page language you put the name of the state in front of the property.
---

## State prefixes {#states}

`hover background = "#1d4ed8"` applies only while the pointer is over the element. The states are `hover`, `focus`, `focus within`, `active`, `disabled`, `checked`, `invalid`, `placeholder` and `selection`. Any style property can carry one.

{{example.dsl-hover}}

## State blocks {#state-blocks}

When one state changes several properties, write the state name with a colon and put the properties inside. `hover:` followed by `background = "navy"` and `padding = 12` means exactly `hover background = "navy"` and `hover padding = 12`. Every state works as a block name, also `focus within:`. A state block holds style properties only, no child elements, and state blocks do not nest.

{{example.dsl-state-blocks}}

## Group and peer states {#group-peer}

To style a child when its parent is hovered, write `group = true` on the parent and put `group` in front of the state on the child: `group hover scale = 1.1`, `group focus visible opacity = 1`, or a block such as `group hover:`. The rule is `.marker:hover .child`, where the marker is a class the compiler adds to the parent, so two uses of one component never share it. A sibling that comes after an element with `peer = true` can write `peer checked background = "#4ecde2"` or `peer focus visible outline = 2, "solid", "#4ecde2"`, which becomes `.marker:checked ~ .sibling`. The value must be fixed text, not a variable or a condition.

## Smooth changes {#transition}

`transition = 300ms, "ease out"` makes every animatable property take 300 milliseconds to change. `transition properties = "background", "scale"` limits it to some. Easing is `linear`, `ease`, `ease in`, `ease out` or `ease in out`. The reference marks which properties animate.

{{example.dsl-transition}}

## State blocks {#blocks}

When several properties change in the same state, write the state once as a block: `hover:`, `focus:`, `active:`, `focus within:` and the other states of the list above open a block that holds style properties only and closes with `end`. A block is the same as putting the state in front of each property.

{{example.dsl-hover-block}}

## Style that depends on state {#if-style}

An `if` inside an element, holding only style properties, applies them while its condition is true. The page reads the state, so the style follows it. `else cond:` and `else` work too, and a state block may sit inside. A number property needs a base value before the `if` (for example `opacity = 1`).

{{example.dsl-if-style}}

> [!NOTE]
> Next: [state, lists and components](/learn/layout/state/).
