---
title: Mouse events
part: Web pages
summary: Making a page react to the mouse: handlers, click, double click, other buttons, the context menu, pointer position, drawing, enter and leave, bubbling and the wheel
seo_title: Mouse events in Salam: click, double click, hover and wheel | Salam course
description: How to react to the mouse on a web page written in Salam: the four ways to write a handler, click, double click, aux click, context menu, mouse down, up and move, enter and leave against over and out, the wheel, the event target and stopping bubbling, with a working example for each.
keywords:
lead: A page that only shows things is a document. A page that answers a click is a program. This lesson shows how to attach a Salam function to a mouse event, how to read where the pointer is, and how the twelve mouse events differ. Every example runs in the preview under it.
---

## Giving an element a handler {#forms}

A handler is a function the browser calls when something happens to an element. In Salam you attach it with an attribute named after the event: `click = ...` on a `button` says what to do when the button is clicked. Events with two words have a space, as everywhere in the page language: `double click`, `mouse move`, `context menu`. The value of the attribute can be written in four ways.

{{example.web-mouse-forms}}

Here is what each form is for.

- **A named function** declared above the `page:` block. Use it when the code is longer than a line or when two elements share it. The function may have no parameters, as `named` has, or one parameter of type `i64`, as `with_event` has. That parameter receives the event, and you hand it to the helpers that read it: `dom.EventX(e)` and `dom.EventY(e)` for the pointer position, `dom.EventTarget(e)` for the element that was hit, `dom.PreventDefault(e)` and `dom.StopPropagation(e)` to change what the browser does next.
- **A lambda** written inline as `(): ... end`. It is the shortest form for one or two statements. In a page attribute a lambda takes no parameters, so it cannot see the event. When you need the event, use a named function.
- **A JavaScript string** such as `"this.textContent = 'hi'"`. It is copied into the HTML as it is, so inside it `this` is the element and `event` is the event. Use it only for tiny things the Salam helpers do not cover.

The functions you write in Salam are compiled to JavaScript and placed in one script at the end of the page. A browser finds the function named in `onclick="named()"` by looking it up on `window`, so the compiler also stores every handler there. You never write this yourself, but it explains why a handler must be a plain function of the page and not, say, a method.

State, for example a counter, lives in a top level `mut` variable above the page. The handler changes it and then writes the new value into the page with `dom.SetText`. The compiler checks your work: `dom.ById("x")` must name an id that exists in the same page (error E138), and an event must name a function that exists (error E137).

> [!NOTE]
> **Do not name a handler like a built-in.** The browser looks a name in an attribute up on the element, then on its form, then on the document, and only then on the window. A function called `clear`, `open`, `close`, `write`, `reset`, `submit`, `focus`, `click` or `name` loses to the built-in of that name, and nothing seems to happen. Some names are worse than useless: the window has read-only properties such as `closed`, `status`, `top` and `length`, and a handler with one of those names makes the whole page script stop with an error, so none of your handlers work. Choose names such as `clear_board` or `open_menu`.

> [!NOTE]
> A page script only knows the `dom` helpers and your own code. Helpers that do more than pass one call on, such as `dom.RandomInt`, and other packages such as `math` are not part of it. `dom.Random()` gives a number from 0 up to 1, so `(dom.Random() * 85.0) as i64` is a whole number from 0 to 84.

## Click: counting and switching {#click}

`click` fires when the user presses and releases the primary mouse button on the element, and also when a keyboard user presses Enter or Space on a focused button, so it is the right event for anything that acts like a button. Use it on a real `button` element and not on a `box`: a button can be reached with the Tab key, a box cannot.

The counter below keeps its number in `count`. Each handler is a lambda that changes the variable and calls `show`, a small function that copies the number into the heading. The two parts, the state and the code that draws it, stay separate, and that is the habit worth learning first.

{{example.web-mouse-counter}}

The second example keeps its state in a variable, `lit`. The click flips it, and an `if` inside the box and inside the bulb says what the lit state looks like, so the page does the drawing and the handler only flips the variable. The `transition` property makes the change fade instead of jump.

{{example.web-mouse-toggle}}

## Double-click, other buttons and the context menu {#kinds}

`double click` fires after two quick clicks on the same element. The browser still sends the two ordinary `click` events first, so a handler on `click` runs twice before the double-click arrives. Do not put two different actions on `click` and `double click` of the same element. `aux click` is the click of every button except the main one. The event's `button` number tells which: 0 is the main button, 1 the middle one, 2 the right one, and 3 and 4 are the back and forward buttons of some mice. `context menu` fires when the user asks for the context menu, which is a right click, the menu key or Shift and F10. Calling `dom.PreventDefault(e)` stops the browser's own menu.

{{example.web-mouse-buttons}}

The example reads the button number with `dom.GetNum(e, "button")`, which reads any number property of the event object. The log holds the last seven events, and `white space = "keep"` keeps each `\n` in the text into a new line. `selectable = false` stops a double-click from selecting the words of the box.

That is enough to build your own menu. On `context menu` the handler prevents the default, moves a hidden box to the pointer and shows it. Any click on the area closes it again, and each item closes it as well.

{{example.web-mouse-menu}}

The menu box has `position = "fixed"`, which places it relative to the window, so `left` and `top` can be set straight from the pointer position `dom.EventX(e)` and `dom.EventY(e)`. Those two are measured from the top left corner of the window, which is the same corner a fixed box uses.

> [!NOTE]
> Use a custom context menu only where it adds something, as in an editor or a file list. A right click that does nothing useful, or hides the ordinary menu with its spell check and copy, annoys people. Keep every action of the menu reachable in another way too, because touch screens and keyboards do not right click.

## Pressing, releasing and moving {#position}

`mouse down` fires the moment a button goes down, `mouse up` when it comes up, and `click` is what the browser makes of a down and an up on the same element. `mouse move` fires again and again while the pointer moves, many times a second, so keep its handler short.

The position in the event is measured from the window. Most of the time you want it measured from some box, such as a drawing area. Ask the box where it is with `getBoundingClientRect` and subtract its `left` and `top`. In Salam that is `dom.Call0(box, "getBoundingClientRect")` for the rectangle and `dom.GetNum(rect, "left")` for each number. The first example shows the position inside the green box and moves a dot with it. The dot has `pointer events = "none"`, so it never gets in the way of the pointer.

{{example.web-mouse-coords}}

The next example draws. The state is a variable that says whether the button is down and two lists of numbers, the x and y of every dot. `mouse down` sets the variable and adds the first dot, `mouse move` adds one while it is set, and `mouse up` clears it. `mouse leave` clears it too, because a button released outside the box would never reach the box. The dots are an `each` over the lists, and every dot is a small round box with `position = "absolute"` and its own `left` and `top`.

{{example.web-mouse-draw}}

This draws dots, so a fast stroke leaves gaps. For a smooth line use a canvas, and see [web.canvas](/std/web/canvas/). The pattern of down, move and up is the same for dragging an element by hand, and the next lessons build on it.

## Enter and leave, over and out {#enter}

Four events tell you that the pointer has come or gone, and two pairs behave differently. `mouse enter` and `mouse leave` fire only for the element they are set on: when the pointer first comes into the element, and when it goes out of it altogether. Moving between the element and its children does not count. `mouse over` and `mouse out` also fire for the children, because they bubble up from them: moving from the outer box onto the inner one sends an `out` for the outer box and an `over` that rises from the inner one. Try both below and watch the counters. The left box says `enter 1, leave 0` while you are over it or its inner square, and the right box counts every step.

{{example.web-mouse-enter}}

Most of the time you want enter and leave: a menu that opens while the pointer is over it, a tooltip, a highlight. Use over and out when you really want to know about each child, for example to light up the exact cell of a table the pointer touches.

Here is a tooltip that follows the pointer. `mouse enter` shows it with the right text, `mouse move` moves it, and `mouse leave` hides it. It sits 14 and 18 pixels away from the pointer, because a tooltip under the pointer would take the pointer's events and flicker. Its `pointer events = "none"` prevents the same problem.

{{example.web-mouse-tooltip}}

## The target and bubbling {#bubbling}

When you click the word inside a button inside a box, the event first goes to the word, and then it bubbles: it is offered to the button, then to the box, then upwards to the page. Every element on the way that has a `click` handler runs it. Inside a handler, `dom.EventTarget(e)` is the element that was really hit, even when the handler is set on an ancestor. This lets one handler on a list serve a hundred items. Call `dom.StopPropagation(e)` and the event goes no further.

{{example.web-mouse-bubble}}

The outer box has one handler. It reads the target's id with `dom.GetAttr` and prints it. The plain button has no handler of its own and still reports to the box, and so does the text. The stopping button has a handler that stops the event, so the box never hears from it. Do not stop propagation without a reason: other code that listens higher up, such as a menu that wants to close on any click, stops working for that element.

> [!NOTE]
> Most events bubble. A few do not, and `mouse enter` and `mouse leave` are the ones from this lesson. This is why they count differently from `over` and `out` above.

## The wheel {#wheel}

`wheel` fires when the wheel turns, or two fingers slide on a touchpad. The event's `deltaY` is negative when the user scrolls up, away from themselves, and positive when they scroll down. By default the wheel scrolls the page. A handler that calls `dom.PreventDefault(e)` cancels that, which is what you want in a map or an image viewer and what you should not do on a normal page. Most browsers treat wheel handlers on the window, document and body as passive and ignore the cancel there, so put the handler on an element, as the example does.

{{example.web-mouse-wheel}}

The handler multiplies or divides the zoom by 1.1 on each step and keeps it between 0.5 and 3, with two plain `if` statements, because the page script has no `math`. The result is written into `transform` as `scale(...)`. The box that is scaled is inside a stage with `overflow = "hidden"`, so what grows beyond the stage is cut off and the page does not move.

## Putting it together: a click game {#game}

This game uses what you have seen. The red square has a handler for `click` that counts a hit and moves the square to a random place. The yellow field around it also has a `click` handler that counts a miss. A click on the square would bubble to the field and count as a miss as well, so the square's handler first calls `dom.StopPropagation(e)`. Positions are set in percent, so the game works at any width.

{{example.web-mouse-game}}

## When a style is the better tool {#style-hover}

Before you write `mouse over` and `mouse out` to change how something looks, remember that a style can do it alone. A style with the prefix `hover` applies while the pointer is over the element, and the browser takes it away again, with no code that can forget a case. The two buttons below look the same. The first uses `hover background` and states each colour once. The second needs two handlers, repeats the colours in the script, and does nothing when the script fails to load. A style also takes the hover look away by itself in every case, while a script has to remember each way the pointer can leave.

{{example.web-mouse-hover}}

Use a mouse event when something must happen, such as a number that changes, a box that appears, a request that is sent. Use a style when the page only has to look different. The style lessons come back to `hover`, `focus` and `active` in detail.

> [!NOTE]
> Touch screens have no pointer to hover with. A tooltip or a menu that appears only on hover is out of reach for a phone, so also offer a click or a tap.

## Reference: every mouse event {#reference}

Each row gives the attribute, the name of the HTML attribute it becomes and when the event fires. The snippets are checked by the compiler. Where a handler needs the event itself, the snippet uses a JavaScript string, because a pasted snippet has no named function to call; in your own code use a named function with an `i64` parameter, as in the examples above.

#### `click` {#ev-click}

```ref
alt: کلیک
css: onclick
```

Runs when the primary button is pressed and released on the element, or when a keyboard user activates a focused button with Enter or Space. It is the event for anything that acts like a button.

```salam
button: click = (): dom.SetText(dom.ById("out"), "Clicked") end content = "Click me" end
paragraph: id = "out" content = "-" end
```

#### `double click` {#ev-double-click}

```ref
alt: دو کلیک
css: ondblclick
```

Runs after two quick clicks on the same element. The two ordinary `click` events come first, so a `click` handler on the same element runs twice before this one.

```salam
box: double click = (): dom.SetText(dom.ById("out"), "Double clicked") end content = "Double click here" padding = 20 background = "#e0f2fe" selectable = false end
paragraph: id = "out" content = "-" end
```

#### `aux click` {#ev-aux-click}

```ref
alt: کلیک کمکی
css: onauxclick
```

Runs when a button other than the main one is clicked. The event property `button` says which: 1 is the middle button and 2 the right one, and 3 and 4 are the back and forward buttons of some mice.

```salam
box: aux click = (): dom.SetText(dom.ById("out"), "Another button") end content = "Middle click here" padding = 20 background = "#fef3c7" end
paragraph: id = "out" content = "-" end
```

#### `context menu` {#ev-context-menu}

```ref
alt: منوی زمینه
css: oncontextmenu
```

Runs when the user asks for the context menu: a right click, the menu key or Shift and F10. `dom.PreventDefault(e)` stops the browser's own menu so the page can show its own.

```salam
box: context menu = "event.preventDefault(); this.textContent = 'Your own menu goes here'" content = "Right click here" padding = 20 background = "#fce7f3" end
```

#### `mouse down` {#ev-mouse-down}

```ref
alt: فشردن ماوس
css: onmousedown
```

Runs the moment a mouse button goes down on the element, before the button is released. It is where dragging and drawing start.

```salam
box: mouse down = (): dom.SetText(dom.ById("out"), "Button is down") end mouse up = (): dom.SetText(dom.ById("out"), "Button is up") end content = "Press and hold" padding = 20 background = "#e0e7ff" selectable = false end
paragraph: id = "out" content = "-" end
```

#### `mouse up` {#ev-mouse-up}

```ref
alt: رها کردن ماوس
css: onmouseup
```

Runs when a mouse button comes up over the element. A button released outside the element where it went down is reported to the element under the pointer, not to the first one.

```salam
box: mouse up = (): dom.SetText(dom.ById("out"), "Released here") end content = "Release the button over me" padding = 20 background = "#dcfce7" selectable = false end
paragraph: id = "out" content = "-" end
```

#### `mouse move` {#ev-mouse-move}

```ref
alt: حرکت ماوس
css: onmousemove
```

Runs again and again while the pointer moves over the element, many times a second. Keep the handler short. The position is `dom.EventX(e)` and `dom.EventY(e)`, measured from the window.

```salam
box: mouse move = "this.textContent = event.clientX + ', ' + event.clientY" content = "Move over me" padding = 24 background = "#dcfce7" end
```

#### `mouse enter` {#ev-mouse-enter}

```ref
alt: ورود ماوس
css: onmouseenter
```

Runs once when the pointer comes into the element. It does not bubble and does not repeat when the pointer moves between the element and its children, which makes it the right choice for hover effects done in script.

```salam
box: mouse enter = (): dom.SetText(dom.ById("out"), "Entered") end content = "Point at me" padding = 20 background = "#e0f2fe" end
paragraph: id = "out" content = "-" end
```

#### `mouse leave` {#ev-mouse-leave}

```ref
alt: خروج ماوس
css: onmouseleave
```

Runs once when the pointer leaves the element and all its children. It does not bubble.

```salam
box: mouse leave = (): dom.SetText(dom.ById("out"), "Left") end content = "Point at me, then move away" padding = 20 background = "#e0f2fe" end
paragraph: id = "out" content = "-" end
```

#### `mouse over` {#ev-mouse-over}

```ref
alt: عبور ماوس
css: onmouseover
```

Runs when the pointer comes onto the element or onto one of its children. It bubbles, so a handler on a parent hears about every child; use `dom.EventTarget(e)` to see which one.

```salam
box: mouse over = (): dom.SetText(dom.ById("out"), "Over") end content = "Point at me" padding = 20 background = "#fef3c7" end
paragraph: id = "out" content = "-" end
```

#### `mouse out` {#ev-mouse-out}

```ref
alt: بیرون رفتن ماوس
css: onmouseout
```

Runs when the pointer goes off the element or off one of its children. It bubbles, and it also fires when the pointer moves from the element onto its own child.

```salam
box: mouse out = (): dom.SetText(dom.ById("out"), "Out") end content = "Point at me, then move away" padding = 20 background = "#fef3c7" end
paragraph: id = "out" content = "-" end
```

#### `wheel` {#ev-wheel}

```ref
alt: چرخ ماوس
css: onwheel
```

Runs when the mouse wheel turns or two fingers slide on a touchpad. The event property `deltaY` is negative when scrolling up and positive when scrolling down. `dom.PreventDefault(e)` stops the page from scrolling.

```salam
box: wheel = "event.preventDefault(); this.textContent = event.deltaY < 0 ? 'Up' : 'Down'" content = "Turn the wheel here" padding = 24 background = "#ede9fe" end
```

## Try it yourself {#practice}

- Change the counter so that a double-click adds ten and a click adds one. Watch the counter on a double-click: what does it show? Why?
- Make the drawing board paint in a colour that depends on the button: left button purple, middle button green. Use `mouse down` and the `button` number.
- Add a "score" for the click game that counts how many hits in a row you made without a miss, and show it in the paragraph.
- Give the lamp example a second button and make both buttons control the same lamp with one named function.
