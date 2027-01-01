---
title: Mouse events
part: Web pages
summary: Making a page react to the mouse: handlers, click, double click, other buttons, the context menu, pointer position, drawing, enter and leave, bubbling and the wheel
seo_title: Mouse events in Salam: click, double click, hover and wheel | Salam course
description: How to react to the mouse on a web page written in Salam: the three ways to write a handler, click, double click, aux click, context menu, mouse down, up and move, enter and leave against over and out, the wheel, bubbling and how to stop it, with a working example for each.
keywords:
lead: A page that only shows things is a document. A page that answers a click is a program. This lesson shows how to attach a Salam function to a mouse event, how to read where the pointer is, and how the twelve mouse events differ. Every example runs in the preview under it.
---

## Giving an element a handler {#forms}

A handler is a function the browser calls when something happens to an element. In Salam you attach it with an attribute named after the event: `click = ...` on a `button` says what to do when the button is clicked. Events with two words have a space, as everywhere in the page language: `double click`, `mouse move`, `context menu`. The value of the attribute can be written in three ways.

{{example.web-mouse-forms}}

Here is what each form is for.

- **A named function** declared above the `page:` block. Use it when the code is longer than a line or when two elements share it. The function may have no parameters, as `named` has, or one parameter of type `ui.Event`, as `with_event` has. That parameter is the event, and what happened is in its fields: `e.x` and `e.y` for the pointer position in the window, `e.local_x` and `e.local_y` for the position inside the element, `e.button` for the mouse button. `e.Prevent()` and `e.Stop()` change what happens next. `ui.Event` needs `import gui.ui` at the top of the file.
- **A lambda** written inline as `(): ... end`. It is the shortest form for one or two statements, and it can take the event too: `(e: ui.Event): x = e.x end`.

A handler is ordinary Salam code. It can call your own functions and the packages of the standard library, such as `math` and `rand`. The same page also builds as a desktop or phone app with `--ui=native`, and the handlers stay the same.

What a handler changes is state: a variable of the page, written `count := 0` inside `page:`, or a `mut` variable above the page when several functions use it. The elements that show the variable follow by themselves. You do not look up an element and change it; you change the variable, and the page is drawn from it.

## Click: counting and switching {#click}

`click` fires when the user presses and releases the primary mouse button on the element, and also when a keyboard user presses Enter or Space on a focused button, so it is the right event for anything that acts like a button. Use it on a real `button` element and not on a `box`: a button can be reached with the Tab key, a box cannot.

The counter below keeps its number in `count`. Each handler is a lambda that changes the variable, and the heading shows it with `content = "" + count`. The state is in one place and the drawing in another, and that is the habit worth learning first.

{{example.web-mouse-counter}}

The second example keeps its state in a variable, `lit`. The click flips it, and an `if` inside the box and inside the bulb says what the lit state looks like, so the page does the drawing and the handler only flips the variable. The `transition` property makes the change fade instead of jump.

{{example.web-mouse-toggle}}

## Double-click, other buttons and the context menu {#kinds}

`double click` fires after two quick clicks on the same element. The browser still sends the two ordinary `click` events first, so a handler on `click` runs twice before the double-click arrives. Do not put two different actions on `click` and `double click` of the same element. `aux click` is the click of every button except the main one. The field `e.button` tells which: 0 is the main button, 1 the middle one, 2 the right one, and 3 and 4 are the back and forward buttons of some mice. `context menu` fires when the user asks for the context menu, which is a right click, the menu key or Shift and F10. Calling `e.Prevent()` stops the browser's own menu.

{{example.web-mouse-buttons}}

The example reads the button number with `e.button`. The log holds the last seven events, and `white space = "keep"` keeps each `\n` in the text into a new line. `selectable = false` stops a double-click from selecting the words of the box.

That is enough to build your own menu. On `context menu` the handler prevents the default, notes where the pointer is and sets `menu_open`. The menu is a box with `visible = menu_open`. Any click on the area closes it again, and each item closes it as well.

{{example.web-mouse-menu}}

The menu box has `position = "fixed"`, which places it relative to the window, so `left = menu_x` and `top = menu_y` can take the pointer position `e.x` and `e.y` as it is. Those two are measured from the top left corner of the window, which is the same corner a fixed box uses.

> [!NOTE]
> Use a custom context menu only where it adds something, as in an editor or a file list. A right click that does nothing useful, or hides the ordinary menu with its spell check and copy, annoys people. Keep every action of the menu reachable in another way too, because touch screens and keyboards do not right click.

## Pressing, releasing and moving {#position}

`mouse down` fires the moment a button goes down, `mouse up` when it comes up, and `click` is what the browser makes of a down and an up on the same element. `mouse move` fires again and again while the pointer moves, many times a second, so keep its handler short.

`e.x` and `e.y` are measured from the window. Most of the time you want the position measured from some box, such as a drawing area, and that is `e.local_x` and `e.local_y`: the distance from the left and top edge of the element that has the handler. The first example shows the position inside the green box and moves a dot with it. The dot has `interactive = false`, so it never gets in the way of the pointer.

{{example.web-mouse-coords}}

The next example draws. The state is a variable that says whether the button is down and two lists of numbers, the x and y of every dot. `mouse down` sets the variable and adds the first dot, `mouse move` adds one while it is set, and `mouse up` clears it. `mouse leave` clears it too, because a button released outside the box would never reach the box. The dots are an `each` over the lists, and every dot is a small round box with `position = "absolute"` and its own `left` and `top`.

{{example.web-mouse-draw}}

This draws dots, so a fast stroke leaves gaps. For a smooth line use a `canvas` with `draw`, and see [gui.ui](/std/gui/ui/). The pattern of down, move and up is the same for dragging an element by hand, and the next lessons build on it.

## Enter and leave, over and out {#enter}

Four events tell you that the pointer has come or gone, and two pairs behave differently. `mouse enter` and `mouse leave` fire only for the element they are set on: when the pointer first comes into the element, and when it goes out of it altogether. Moving between the element and its children does not count. `mouse over` and `mouse out` also fire for the children, because they bubble up from them: moving from the outer box onto the inner one sends an `out` for the outer box and an `over` that rises from the inner one. Try both below and watch the counters. The left box says `enter 1, leave 0` while you are over it or its inner square, and the right box counts every step.

{{example.web-mouse-enter}}

Most of the time you want enter and leave: a menu that opens while the pointer is over it, a tooltip, a highlight. Use over and out when you really want to know about each child, for example to light up the exact cell of a table the pointer touches.

Here is a tooltip that follows the pointer. `mouse enter` shows it with the right text, `mouse move` moves it, and `mouse leave` hides it. It sits 14 and 18 pixels away from the pointer, because a tooltip under the pointer would take the pointer's events and flicker. Its `interactive = false` prevents the same problem.

{{example.web-mouse-tooltip}}

## The target and bubbling {#bubbling}

When you click the word inside a button inside a box, the event first goes to the word, and then it bubbles: it is offered to the button, then to the box, then upwards to the page. Every element on the way that has a `click` handler runs it, the innermost first. Call `e.Stop()` and the event goes no further.

{{example.web-mouse-bubble}}

The plain button has a handler, and so has the outer box. A click on the button runs both, first the button's and then the box's, and the sentence shows the order. A click on the text runs only the one of the box. The stopping button ends the event with `e.Stop()`, so the box never hears from it. Do not stop an event without a reason: other code that listens higher up, such as a menu that wants to close on any click, stops working for that element.

> [!NOTE]
> Most events bubble. A few do not, and `mouse enter` and `mouse leave` are the ones from this lesson. This is why they count differently from `over` and `out` above.

## The wheel {#wheel}

`wheel` fires when the wheel turns, or two fingers slide on a touchpad. The field `e.delta_y` is negative when the user scrolls up, away from themselves, and positive when they scroll down. By default the wheel scrolls the page. A handler that calls `e.Prevent()` cancels that, which is what you want in a map or an image viewer and what you should not do on a normal page. Most browsers treat wheel handlers on the window, document and body as passive and ignore the cancel there, so put the handler on an element, as the example does.

{{example.web-mouse-wheel}}

The handler multiplies or divides the zoom by 1.1 on each step, and `math.ClampF` keeps it between 0.5 and 3. The card takes it with `scale = zoom`. The box that is scaled is inside a stage with `overflow = "hidden"`, so what grows beyond the stage is cut off and the page does not move.

## Putting it together: a click game {#game}

This game uses what you have seen. The red square has a handler for `click` that counts a hit and moves the square to a random place. The yellow field around it also has a `click` handler that counts a miss. A click on the square would bubble to the field and count as a miss as well, so the square's handler first calls `e.Stop()`. The place comes from `rand` and is set in percent, so the game works at any width.

{{example.web-mouse-game}}

## When a style is the better tool {#style-hover}

Before you write `mouse over` and `mouse out` to change how something looks, remember that a style can do it alone. A style with the prefix `hover` applies while the pointer is over the element, and the browser takes it away again, with no code that can forget a case. The two buttons below look the same. The first uses `hover background` and states each colour once. The second needs a variable and two handlers for the same thing.

{{example.web-mouse-hover}}

Use a mouse event when something must happen, such as a number that changes, a box that appears, a request that is sent. Use a style when the page only has to look different. The style lessons come back to `hover`, `focus` and `active` in detail.

> [!NOTE]
> Touch screens have no pointer to hover with. A tooltip or a menu that appears only on hover is out of reach for a phone, so also offer a click or a tap.

## Reference: every mouse event {#reference}

Each row gives the attribute, the name of the HTML attribute it becomes and when the event fires. The snippets are checked by the compiler. A snippet that reads the event needs `import gui.ui` at the top of the file.

#### `click` {#ev-click}

```ref
alt: کلیک
css: onclick
```

Runs when the primary button is pressed and released on the element, or when a keyboard user activates a focused button with Enter or Space. It is the event for anything that acts like a button.

```salam
said := "-"
button: click = (): said = "Clicked" end content = "Click me" end
paragraph: content = said end
```

#### `double click` {#ev-double-click}

```ref
alt: دو کلیک
css: ondblclick
```

Runs after two quick clicks on the same element. The two ordinary `click` events come first, so a `click` handler on the same element runs twice before this one.

```salam
said := "-"
box: double click = (): said = "Double clicked" end content = "Double click here" padding = 20 background = "#e0f2fe" selectable = false end
paragraph: content = said end
```

#### `aux click` {#ev-aux-click}

```ref
alt: کلیک کمکی
css: onauxclick
```

Runs when a button other than the main one is clicked. The field `e.button` says which: 1 is the middle button and 2 the right one, and 3 and 4 are the back and forward buttons of some mice.

```salam
said := "-"
box: aux click = (): said = "Another button" end content = "Middle click here" padding = 20 background = "#fef3c7" end
paragraph: content = said end
```

#### `context menu` {#ev-context-menu}

```ref
alt: منوی زمینه
css: oncontextmenu
```

Runs when the user asks for the context menu: a right click, the menu key or Shift and F10. `e.Prevent()` stops the browser's own menu so the page can show its own.

```salam
said := "-"
box: context menu = (e: ui.Event): e.Prevent() said = "Your own menu goes here" end content = "Right click here" padding = 20 background = "#fce7f3" end
paragraph: content = said end
```

#### `mouse down` {#ev-mouse-down}

```ref
alt: فشردن ماوس
css: onmousedown
```

Runs the moment a mouse button goes down on the element, before the button is released. It is where dragging and drawing start.

```salam
said := "-"
box: mouse down = (): said = "Button is down" end mouse up = (): said = "Button is up" end content = "Press and hold" padding = 20 background = "#e0e7ff" selectable = false end
paragraph: content = said end
```

#### `mouse up` {#ev-mouse-up}

```ref
alt: رها کردن ماوس
css: onmouseup
```

Runs when a mouse button comes up over the element. A button released outside the element where it went down is reported to the element under the pointer, not to the first one.

```salam
said := "-"
box: mouse up = (): said = "Released here" end content = "Release the button over me" padding = 20 background = "#dcfce7" selectable = false end
paragraph: content = said end
```

#### `mouse move` {#ev-mouse-move}

```ref
alt: حرکت ماوس
css: onmousemove
```

Runs again and again while the pointer moves over the element, many times a second. Keep the handler short. The position is `e.x` and `e.y` from the window, or `e.local_x` and `e.local_y` from the element.

```salam
said := "-"
box: mouse move = (e: ui.Event): said = e.local_x + ", " + e.local_y end content = "Move over me" padding = 24 background = "#dcfce7" end
paragraph: content = said end
```

#### `mouse enter` {#ev-mouse-enter}

```ref
alt: ورود ماوس
css: onmouseenter
```

Runs once when the pointer comes into the element. It does not bubble and does not repeat when the pointer moves between the element and its children, which makes it the right choice for hover effects done in code.

```salam
said := "-"
box: mouse enter = (): said = "Entered" end content = "Point at me" padding = 20 background = "#e0f2fe" end
paragraph: content = said end
```

#### `mouse leave` {#ev-mouse-leave}

```ref
alt: خروج ماوس
css: onmouseleave
```

Runs once when the pointer leaves the element and all its children. It does not bubble.

```salam
said := "-"
box: mouse leave = (): said = "Left" end content = "Point at me, then move away" padding = 20 background = "#e0f2fe" end
paragraph: content = said end
```

#### `mouse over` {#ev-mouse-over}

```ref
alt: عبور ماوس
css: onmouseover
```

Runs when the pointer comes onto the element or onto one of its children. It bubbles, so a handler on a parent hears about every child.

```salam
said := "-"
box: mouse over = (): said = "Over" end content = "Point at me" padding = 20 background = "#fef3c7" end
paragraph: content = said end
```

#### `mouse out` {#ev-mouse-out}

```ref
alt: بیرون رفتن ماوس
css: onmouseout
```

Runs when the pointer goes off the element or off one of its children. It bubbles, and it also fires when the pointer moves from the element onto its own child.

```salam
said := "-"
box: mouse out = (): said = "Out" end content = "Point at me, then move away" padding = 20 background = "#fef3c7" end
paragraph: content = said end
```

#### `wheel` {#ev-wheel}

```ref
alt: چرخ ماوس
css: onwheel
```

Runs when the mouse wheel turns or two fingers slide on a touchpad. The field `e.delta_y` is negative when scrolling up and positive when scrolling down. `e.Prevent()` stops the page from scrolling.

```salam
said := "-"
box: wheel = (e: ui.Event): e.Prevent() said = e.delta_y < 0.0 ? "Up" : "Down" end content = "Turn the wheel here" padding = 24 background = "#ede9fe" end
paragraph: content = said end
```

## Try it yourself {#practice}

- Change the counter so that a double-click adds ten and a click adds one. Watch the counter on a double-click: what does it show? Why?
- Make the drawing board paint in a colour that depends on the button: left button purple, middle button green. Use `mouse down` and `e.button`.
- Add a "score" for the click game that counts how many hits in a row you made without a miss, and show it in the paragraph.
- Give the lamp example a second button and make both buttons control the same lamp with one named function.
