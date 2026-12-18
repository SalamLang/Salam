---
title: Drag, touch, scroll and window
part: Web pages
summary: Drag and drop between lists, pointer and touch events, scroll and window events, and the load, error and abort events of images
seo_title: Drag and drop, pointer, touch and scroll events in Salam pages | Salam course
description: Drag and drop with drag start, drag over and drop, sortable lists and boards, pointer events with pointer capture, touch events and touch action, scroll and scroll end, window resize and the load, error and abort events of images, with a tested example for each.
keywords:
lead: A page often has to follow something that moves: a card carried across the screen, a finger on a phone, the scroll bar, the size of the window. This lesson covers the 27 events for that, shows each idea in a page you can run, and explains the traps that make drag and drop fail on the first try.
---

## Events that move {#model}

An event attribute takes a function. You can give it the name of a function declared above the `page:` block, a short lambda such as `(): dom.SetText(dom.ById("out"), "hi") end`, or a plain JavaScript string. A function that needs the event itself takes one parameter, `e: i64`, and passes it to the helpers of [the dom package](/std/dom/): `dom.EventX(e)`, `dom.PreventDefault(e)`, `dom.GetProp(e, "dataTransfer")` and so on. [The lesson on mouse events](/learn/layout/events/mouse/) explains the model in full. Here you will use it for events that carry more data than a click: where the finger is, what is being dragged, how far the page has scrolled.

## Drag and drop {#drag-drop}

HTML has its own drag and drop, and it needs three parts. The element you pick up has `draggable = true` and a `drag start` handler that puts something in `dataTransfer`, the small package the browser carries during the drag. The place you drop on has a `drag over` handler that calls `dom.PreventDefault`, because the browser refuses every drop unless it is told that this place accepts one. And that place has a `drop` handler that takes the package out again.

In the example the package is the text `parcel`, set with `dom.CallS2(dt, "setData", ...)`. On drop, `getData` gives it back and the handler uses it to find the element and move it into the zone. `dom.GetProp(e, "dataTransfer")` returns the package as an object, and `dom.CallS1` and `dom.CallS2` call its methods with one or two strings.

{{example.web-drag-basic}}

> [!NOTE]
> The most common reason a drop does nothing is a missing `drag over` handler. The second most common is a missing `setData` in `drag start`: Firefox does not start a drag at all without it. Write both, even when you do not need the data.

## Feedback while dragging {#drag-feedback}

Four more events tell you what is going on. `drag` fires on the dragged element again and again, `drag end` fires once when the drag is over, and `drag enter` and `drag leave` fire on the places the item passes. A drop zone usually uses the last two to add and remove a highlight: a variable that the handlers set, and an `if` in the zone that draws the highlight while it is true. The log line is a variable too.

The example also reads `dataTransfer.dropEffect` in `drag end`. It is `none` when the item was dropped on a place that did not accept it, so you can tell a successful drop from a cancelled one. Other values (`copy`, `move`) depend on the browser, so only compare with `none`.

{{example.web-drag-feedback}}

## Moving items between lists {#drag-lists}

A board with columns is the same recipe with one change: the handlers are shared. `drag start` stores the id of the card in the package, and every column's `drop` reads the id, finds the card with `dom.ById` and appends it to the column that received the drop. `dom.GetProp(e, "currentTarget")` is the element the handler is attached to, so one function serves all columns even when the drop lands on a card inside the column. Each card and column here is a component, which keeps the page short.

{{example.web-drag-board}}

Sorting inside one list needs a decision: before or after the row you dropped on? The example compares the pointer's height with the middle of that row, taken from `getBoundingClientRect`, and then puts the rows back in order with `dom.Append`, which moves an element that is already in the page.

{{example.web-drag-sort}}

## Pointer events {#pointer}

A mouse, a pen and a finger are all pointers, and pointer events cover them with one set of names: `pointer down`, `pointer move` and `pointer up`. New code uses these and leaves `mouse down` and `touch start` to old pages, because one handler then works on every device. `event.pointerType` tells which device it was.

The example drags a ball by hand, without HTML drag and drop. On `pointer down` it remembers where the pointer and the ball were. On each `pointer move` it adds the distance travelled to the ball's position with `dom.SetStyle`. The important call is `setPointerCapture`: it tells the browser to send all later events of this pointer to the ball, even when the pointer runs ahead of it or leaves it. The events `pointer capture start` and `pointer capture end` report when that begins and ends. The `touch action = "none"` property keeps a finger from scrolling the page instead.

{{example.web-drag-pointer}}

Hand made dragging is the better choice when the item must follow the pointer exactly, as in a slider, a drawing tool or a game. HTML drag and drop is the better choice when something is carried to a drop target, and it comes with the browser's drag image and the keyboard escape for free.

## Entering and leaving {#pointer-states}

Four events tell where the pointer is. `pointer enter` and `pointer leave` fire once as the pointer comes and goes, and ignore the children of the element. `pointer over` and `pointer out` bubble, so they also fire when the pointer crosses between the element and a child. Pick enter and leave for hover effects. The fifth event, `pointer cancel`, means the browser took the pointer away, most often because a touch turned into a page scroll; end your gesture there.

{{example.web-drag-states}}

In the log, a mouse that moves from the outer box into the inner one gives `out:outer` and then `over:inner`, with no `enter` or `leave`, because it never left the outer box.

## Touch events {#touch}

Touch events came first, and they still exist: `touch start`, `touch move`, `touch end` and `touch cancel`. They give you every finger, which pointer events do one at a time. `dom.TouchX(e)` and `dom.TouchY(e)` read the position of the finger that changed, and `touches` counts all fingers on the screen, as the example shows. On `touch end` the finger is already gone from `touches`, so the last position comes from the changed finger.

The CSS property `touch action` belongs with these events. By default a finger that moves on the page may scroll or zoom it, and the browser then cancels your gesture. `touch action = "none"` on your element says that you handle it yourself. Use `pan-y` instead if the page may still scroll vertically.

{{example.web-drag-touch}}

## Scroll and scroll end {#scroll}

`scroll` fires on a scrollable element every time its position changes, and a single flick causes dozens of events. Read `scrollTop`, `scrollHeight` and `clientHeight` with `dom.GetNum`: the first is how far you are, and the last two give the room there is. The example turns that into a progress bar. `scroll end` fires once when the movement has come to rest, which is the moment to save a position or load a picture. The button sets `scrollTop` back to zero with `dom.SetNum`, and `scroll behavior = "smooth"` makes that an animation.

{{example.web-drag-scroll-bar}}

An endless list is a scroll handler that checks how much room is left and adds items when it gets small. This one adds five paragraphs with `dom.Create` and `dom.Append` whenever the reader is within 30 pixels of the end.

{{example.web-drag-scroll-more}}

> [!NOTE]
> Keep scroll handlers cheap, because they run very often. The example above does arithmetic and one style change. Work that is slow, such as a network request, belongs in `scroll end`, which runs once.

## The window, and images {#window}

Two events belong to the window and not to an element. `scroll` on the whole page and `resize` are fired at the window, and the page language cannot attach code to the window: the HTML attribute exists only on the `body` element, which a page does not write. The way out is to register them with `dom.OnWindow("scroll", ...)` and `dom.OnResize(...)`, and to run that registration from the `load` event of a one pixel image, which the browser fires as soon as the page is ready. The example shows the size of the window, and a progress bar for the whole page.

{{example.web-drag-window}}

The `load` event also does its normal job on images, and so do `error` and `abort`. `error` fires when the file cannot be loaded or decoded, and the handler can put a spare picture in its place with `dom.SetAttr`. `abort` fires when loading is stopped half way, for example because the page changed the source. In the example the second picture is not an image at all, so it fails and the page swaps it for a spare. Check that the spare differs from the current source, or a broken spare would start an endless loop.

{{example.web-drag-image}}

## Reference: every event of this lesson {#reference}

Each event is a global attribute, so it can go on any element, although some only make sense on certain ones. The examples are checked by the compiler. They use lambdas or short JavaScript strings; in a real page a function declared above the page is easier to read. Four events of this lesson end in _end_: `drag end`, `pointer capture end`, `touch end` and `scroll end`. In Persian their names start with `اتمام` and not `پایان`, because `پایان` on its own would end the element.

### Drag and drop {#ref-drag}

#### `drag start` {#ev-drag-start}

```ref
alt: شروع کشیدن
css: ondragstart
```

Fires on the element you start dragging, once, when the drag begins. Put the data you want to carry into `dataTransfer` here. The element must have `draggable = true` (images and links already are). Firefox only starts a drag if you call `setData` in this event.

```salam
box: draggable = true drag start = "event.dataTransfer.setData('text/plain', 'card')" content = "Drag me" end
```

#### `drag` {#ev-drag}

```ref
alt: کشیدن
css: ondrag
```

Fires on the dragged element again and again while the drag goes on, every few hundred milliseconds even if the mouse stands still. Use it for a live counter or a preview. For a drop target use `drag over` instead.

```salam
box: draggable = true drag = (): dom.SetText(dom.ById("out"), "Dragging...") end content = "Drag me" end
paragraph: id = "out" content = "-" end
```

#### `drag end` {#ev-drag-end}

```ref
alt: اتمام کشیدن
css: ondragend
```

Fires once on the dragged element when the drag is over, whether it was dropped or cancelled with Escape. Read `dataTransfer.dropEffect` here: `none` means nobody accepted the drop. Use it to clean up what `drag start` changed.

```salam
box: draggable = true drag end = (): dom.SetText(dom.ById("out"), "The drag is over") end content = "Drag me" end
paragraph: id = "out" content = "-" end
```

#### `drag enter` {#ev-drag-enter}

```ref
alt: ورود کشیدن
css: ondragenter
```

Fires on an element when something being dragged moves onto it. It also fires for the children of the element and bubbles, so a highlight that is removed in `drag leave` may flicker; a second check on `relatedTarget` or a counter solves that. To allow dropping, you still need `drag over`.

```salam
box: id = "zone" drag enter = (): dom.SetText(dom.ById("zone"), "Something arrived") end content = "Drop zone" padding = 30 end
```

#### `drag leave` {#ev-drag-leave}

```ref
alt: خروج کشیدن
css: ondragleave
```

Fires on an element when the dragged item leaves it, and also when it moves onto a child of the element. It fires after a drop is cancelled too. Pair it with `drag enter` to add and remove a highlight.

```salam
box: id = "zone" drag leave = (): dom.SetText(dom.ById("zone"), "Left the zone") end content = "Drop zone" padding = 30 end
```

#### `drag over` {#ev-drag-over}

```ref
alt: عبور کشیدن
css: ondragover
```

Fires on the element under the dragged item every few hundred milliseconds. The browser refuses a drop unless this event is cancelled, so every drop target needs a handler that calls `event.preventDefault()` (`dom.PreventDefault(e)` in a function). The short JavaScript string below does exactly that.

```salam
box: drag over = "event.preventDefault()" content = "Drop target" padding = 30 end
```

#### `drop` {#ev-drop}

```ref
alt: رها کردن
css: ondrop
```

Fires on the target when the user releases the dragged item over it, but only if `drag over` was cancelled on that target. Read what the item carries with `dataTransfer.getData`, and call `preventDefault` so the browser does not also open a dropped link or file.

```salam
box: id = "zone" drag over = "event.preventDefault()" drop = (): dom.SetText(dom.ById("zone"), "Dropped!") end content = "Drop here" padding = 30 end
```

### Pointer {#ref-pointer}

#### `pointer down` {#ev-pointer-down}

```ref
alt: فشردن اشاره‌گر
css: onpointerdown
```

Fires when a mouse button goes down, a pen touches the screen or a finger touches it, one event for all three. `pointerType` tells which one it was. It replaces `mouse down` and `touch start` in new code.

```salam
box: pointer down = (): dom.SetText(dom.ById("out"), "Pointer down") end content = "Touch here" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

#### `pointer up` {#ev-pointer-up}

```ref
alt: رها کردن اشاره‌گر
css: onpointerup
```

Fires when the button is released or the finger or pen lifts, on the element under the pointer (or on the element that captured it). It does not fire after `pointer cancel`.

```salam
box: pointer up = (): dom.SetText(dom.ById("out"), "Pointer up") end content = "Press and release" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

#### `pointer move` {#ev-pointer-move}

```ref
alt: حرکت اشاره‌گر
css: onpointermove
```

Fires whenever the pointer moves over the element, very often. Read the position with `dom.EventX` and `dom.EventY`. To follow a pointer that has left the element, capture it with `setPointerCapture` in `pointer down`.

```salam
box: pointer move = (): dom.SetText(dom.ById("out"), "Moving") end content = "Move over me" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

#### `pointer enter` {#ev-pointer-enter}

```ref
alt: ورود اشاره‌گر
css: onpointerenter
```

Fires once when the pointer moves onto the element or onto one of its children. It does not bubble, and moving between the element and its children does not fire it again, which makes it the right event for hover effects. Touch fires it at the start of a touch.

```salam
box: pointer enter = (): dom.SetText(dom.ById("out"), "Entered") end content = "Hover me" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

#### `pointer leave` {#ev-pointer-leave}

```ref
alt: خروج اشاره‌گر
css: onpointerleave
```

Fires once when the pointer leaves the element and all of its children. It does not bubble. It is the partner of `pointer enter`. After a touch ends it fires too.

```salam
box: pointer leave = (): dom.SetText(dom.ById("out"), "Left") end content = "Hover me" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

#### `pointer over` {#ev-pointer-over}

```ref
alt: عبور اشاره‌گر
css: onpointerover
```

Fires when the pointer moves onto the element or onto a child. Unlike `pointer enter` it bubbles and fires again each time the pointer crosses into a child, so `event.target` tells which element it is over.

```salam
box: pointer over = (): dom.SetText(dom.ById("out"), "Over") end content = "Hover me" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

#### `pointer out` {#ev-pointer-out}

```ref
alt: بیرون رفتن اشاره‌گر
css: onpointerout
```

Fires when the pointer leaves the element or moves onto a child of it. It bubbles. It is the partner of `pointer over`.

```salam
box: pointer out = (): dom.SetText(dom.ById("out"), "Out") end content = "Hover me" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

#### `pointer cancel` {#ev-pointer-cancel}

```ref
alt: لغو اشاره‌گر
css: onpointercancel
```

Fires when the browser takes the pointer away from you, most often because a touch turned into a scroll or a zoom. No `pointer up` follows, so end your gesture here. The CSS property `touch action` tells the browser which touches you handle yourself.

```salam
box: pointer cancel = (): dom.SetText(dom.ById("out"), "Cancelled") end content = "Touch and drag away" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

#### `pointer capture start` {#ev-pointer-capture-start}

```ref
alt: شروع ضبط اشاره‌گر
css: ongotpointercapture
```

Fires on the element after it captured the pointer with `setPointerCapture` (HTML name `ongotpointercapture`). From then on all pointer events of that pointer go to this element, even when the pointer is far outside it. That is what makes a drag by hand reliable.

```salam
box: pointer down = "event.target.setPointerCapture(event.pointerId)" pointer capture start = (): dom.SetText(dom.ById("out"), "Captured") end content = "Press here" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

#### `pointer capture end` {#ev-pointer-capture-end}

```ref
alt: اتمام ضبط اشاره‌گر
css: onlostpointercapture
```

Fires on the element when it loses the pointer capture (HTML name `onlostpointercapture`): after `pointer up` or `pointer cancel`, or when you call `releasePointerCapture`. Clean up the drag here.

```salam
box: pointer down = "event.target.setPointerCapture(event.pointerId)" pointer capture end = (): dom.SetText(dom.ById("out"), "Released") end content = "Press here" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

### Touch {#ref-touch}

#### `touch start` {#ev-touch-start}

```ref
alt: شروع لمس
css: ontouchstart
```

Fires when a finger touches the element. `dom.TouchX` and `dom.TouchY` read the position of the touch that changed, and `touches` lists all fingers on the screen. For one handler that also works with a mouse prefer `pointer down`.

```salam
box: touch start = (): dom.SetText(dom.ById("out"), "A finger touched") end content = "Touch here" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

#### `touch move` {#ev-touch-move}

```ref
alt: حرکت لمس
css: ontouchmove
```

Fires over and over while a finger that started on this element moves. A page scrolls with such moves unless you set `touch action = "none"` on the element, so set it when you want to handle the gesture yourself.

```salam
box: touch move = (): dom.SetText(dom.ById("out"), "The finger is moving") end content = "Slide here" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

#### `touch end` {#ev-touch-end}

```ref
alt: اتمام لمس
css: ontouchend
```

Fires when a finger lifts from the screen. The finger is no longer in `touches`; its last position is in `changedTouches`, which is what `dom.TouchX` reads.

```salam
box: touch end = (): dom.SetText(dom.ById("out"), "The finger lifted") end content = "Touch here" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

#### `touch cancel` {#ev-touch-cancel}

```ref
alt: لغو لمس
css: ontouchcancel
```

Fires when the system interrupts a touch, for example a call arrives, the browser takes the gesture for scrolling, or too many fingers are down. Treat it like `touch end` without a result: drop what the gesture started.

```salam
box: touch cancel = (): dom.SetText(dom.ById("out"), "The touch was interrupted") end content = "Touch here" padding = 30 touch action = "none" end
paragraph: id = "out" content = "-" end
```

### Scroll, window and loading {#ref-window}

#### `abort` {#ev-abort}

```ref
alt: لغو
css: onabort
```

Fires on an image or a media element when loading is stopped before it finished and it was not an error, for example because the page changed the `src` while the first file was still arriving. A file that cannot be loaded fires `error` instead.

```salam
image: source = "/photos/large.jpg" alt = "A large photo" abort = (): dom.SetText(dom.ById("out"), "Loading was stopped") end end
paragraph: id = "out" content = "-" end
```

#### `error` {#ev-error}

```ref
alt: خطا
css: onerror
```

Fires on an image, script, media element or style link when its file cannot be loaded or decoded. The usual use is to swap in a spare picture. Set the new `src` only if it differs from the current one, or a broken spare makes an endless loop.

```salam
image: source = "/photos/missing.png" alt = "Logo" error = (): dom.SetText(dom.ById("out"), "The logo could not be loaded") end end
paragraph: id = "out" content = "-" end
```

#### `load` {#ev-load}

```ref
alt: بار شد
css: onload
```

Fires on an image, frame or similar element when its file has finished loading. It is also the way to run code at the start of a page: the page language cannot attach code to the whole window, but a tiny image that loads at once can, as this snippet does to listen to window resizes.

```salam
image: source = "data:image/gif;base64,R0lGODlhAQABAAAAACH5BAEKAAEALAAAAAABAAEAAAICTAEAOw==" alt = "" width = 1 height = 1 load = (): dom.OnResize((): dom.SetText(dom.ById("out"), "Width " + dom.WinWidth()) end) end end
paragraph: id = "out" content = "-" end
```

#### `window resize` {#ev-window-resize}

```ref
alt: تغییر اندازه پنجره
css: onresize
```

The browser fires `resize` only at the window, and HTML only lets you write it on the `body` element, which a page cannot reach. On an ordinary element this attribute never fires. To react to a window resize use `dom.OnResize` (registered from a `load` handler, as here) or, for layout changes, a media query.

```salam
image: source = "data:image/gif;base64,R0lGODlhAQABAAAAACH5BAEKAAEALAAAAAABAAEAAAICTAEAOw==" alt = "" width = 1 height = 1 load = (): dom.OnResize((): dom.SetText(dom.ById("size"), "" + dom.WinWidth()) end) end end
paragraph: id = "size" content = "-" end
```

#### `scroll` {#ev-scroll}

```ref
alt: پیمایش
css: onscroll
```

Fires on a scrollable element every time its scroll position changes, many times during one flick. Keep the handler small. It is the event for progress bars, a back-to-top button that appears late, and loading more items near the bottom.

```salam
box: height = 80 overflow y = "auto" scroll = (): dom.SetText(dom.ById("out"), "Scrolled") end
    paragraph: repeat = 10 content = "A line of text" end
end
paragraph: id = "out" content = "-" end
```

#### `scroll end` {#ev-scroll-end}

```ref
alt: اتمام پیمایش
css: onscrollend
```

Fires once when scrolling has come to rest, after the finger lifts and any momentum or smooth scrolling is over. It is newer than `scroll`, and Safari added it last, so check the browsers you must support. Use it for work that should wait until the movement stops, such as saving the position.

```salam
box: height = 80 overflow y = "auto" scroll end = (): dom.SetText(dom.ById("out"), "Scrolling stopped") end
    paragraph: repeat = 10 content = "A line of text" end
end
paragraph: id = "out" content = "-" end
```

## Try it yourself {#practice}

- Turn the sortable list into a todo list: a second list called Done, and a drop on it moves the row there and strikes the text through.
- Add a slider to the pointer example: a track and a handle that you drag only sideways, and a paragraph that shows the value from 0 to 100.
- Make a gallery of three images in which the second one has a wrong filename. Show a grey spare for it with the `error` event.
- Combine the scroll progress bar with `scroll end` so that the position of the text is saved in `dom.StoreSetInt` when the reader stops.
