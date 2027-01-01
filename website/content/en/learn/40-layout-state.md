---
title: State, lists and components
part: Web pages
summary: Making a page react: state with :=, events, if and each, components, and other properties for the pointer and scrolling
seo_title: Salam page language: state, events, if, each and components | Salam course
description: Make Salam pages interactive: declare state with name := value, change it in click handlers, show parts with if, repeat parts with each, and package pages as components. The compiler works out what to redraw, on web and native.
keywords:
lead: A page can hold state. You declare a name with `:=`, change it in an event handler, and the parts of the page that read it are redrawn. You do not write any update code.
---

## State {#state}

`count := 0` in a page or a component declares state. Handlers such as `click = (): count++ end` change it. The compiler sees which elements read `count` and redraws only those, on the web and in a native window alike.

{{example.dsl-state}}

## If and each {#lists}

`if` shows a part only when its condition holds, and `each` repeats a part for every item of a list. Add an item and the list follows. Each row must have a `key`, built from the loop variable or its index, so that it keeps its identity when the list changes; a row without one is error E292.

{{example.dsl-each}}

## Events {#events}

An event is an attribute whose value is a function: `click`, `input`, `change`, `focus`, `blur` and more. Give a handler the name of a function or write it inline with `():` and `end`.

## Text input {#input}

A text field passes what the user typed to its `input` handler. Give the handler one parameter and write it into state: `input = (v: str): name = v end`. The paragraph below reads `name`, so it follows every key.

When the field should simply show a variable and write it back, say so once with `bind = name`. It means `value = name` plus that handler. On a field with `type = "checkbox"`, `bind` reads and writes a `bool` (`checked` and `change`). Setting the variable from code, for example clearing it after a button, updates the field too. The variable can be a name, a field such as `form.email` or an element such as `rows[i]`. Write the handler by hand when it must do more, such as checking the text before keeping it.

{{example.dsl-input}}

## Focus, view and playing as state {#element-state}

Some facts belong to an element: it has the focus, it is on the screen, it is playing. Give such a fact a variable and it works both ways, so you never look up the element. `focused = editing` puts the focus in the field when `editing` becomes true, and `editing` becomes false when the visitor leaves the field. `in view = total` scrolls the element into view, and follows what the visitor scrolls. On a `video` or `audio`, `paused = stopped` plays and pauses, and turns true by itself at the end.

A condition works too and goes one way only: `focused = current == i` moves the focus to the chosen row of a list. To run code when an element comes on the screen or leaves it, use the events `view enter` and `view leave`. The same lines work in a web page and in native apps.

{{example.dsl-element-state}}

## Scroll, selection and volume as state {#element-numbers}

Numbers of an element work the same way. `scroll top = place` holds how far a box is scrolled, in pixels; written on `page:` it is the scroll of the whole page. `scroll start` is the same sideways, counted from the side where the text starts. A number past the end stops at the end, and the variable then holds the real place, so `place = 100000` is a short way to say "go to the bottom".

On a text field, `selection start` and `selection end` hold the chosen part of the text, counted in bytes like `Len` and `Substr`, so `text.Substr(from, upto - from)` is the chosen text. When nothing is chosen both are the place of the caret. On a `video` or `audio`, `play position` holds the seconds and `volume` a number from 0 to 1; both need a variable with a decimal point, such as `volume_now := 1.0`.

{{example.dsl-element-numbers}}

## Open and closed as state {#element-open}

A `dialog`, `alert dialog`, `sheet`, `drawer` or `details` is open or closed, and that is state too: `open = asking`. Setting `asking` to `true` shows the question, and to `false` closes it. The Esc key, a click on the summary or any other way the visitor closes it makes the variable `false`. `open = count > 1` goes one way only, like any condition, and a fixed `open = true` only sets how it starts.

{{example.dsl-element-open}}

## Pointer, selection and scrolling {#pointer}

`cursor` picks the pointer (`pointer`, `text`, `move`, `not allowed`), `interactive = false` makes an element ignore the pointer, `selectable` controls text selection, and `scrollbar` is `auto`, `thin` or `none`. `accent` colours checkboxes, radios and sliders.

## Two targets {#targets}

Build for the web with `salam build --platform=web` and run as a desktop program with `--ui=native`. The code above does not change. See [native apps](/learn/layout/native/).

> [!NOTE]
> Next: [events in the browser](/learn/layout/events/mouse/).
