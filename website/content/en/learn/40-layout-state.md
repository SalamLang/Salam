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

## Pointer, selection and scrolling {#pointer}

`cursor` picks the pointer (`pointer`, `text`, `move`, `not allowed`), `interactive = false` makes an element ignore the pointer, `selectable` controls text selection, and `scrollbar` is `auto`, `thin` or `none`. `accent` colours checkboxes, radios and sliders.

## Two targets {#targets}

Build for the web with `salam build --platform=web` and run as a desktop program with `--ui=native`. The code above does not change. See [native apps](/learn/layout/native/).

> [!NOTE]
> Next: [events in the browser](/learn/layout/events/mouse/).
