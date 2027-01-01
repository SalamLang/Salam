---
title: Drag, touch, scroll and window
part: Web pages
summary: Drag and drop between lists, pointer and touch events, scroll and window events, and the load, error and abort events of images
seo_title: Drag and drop, pointer, touch and scroll events in Salam pages | Salam course
description: Drag and drop with drag start, drag over and drop, sortable lists and boards, pointer events with pointer capture, touch events and touch action, scroll and scroll end, scroll position and window size in state, and the load, error and abort events of images, with a tested example for each.
keywords:
lead: A page often has to follow something that moves: a card carried across the screen, a finger on a phone, the scroll bar, the size of the window. This lesson covers the 27 events for that, shows each idea in a page you can run, and explains which of them you need and which you can leave out.
---

## Events that move {#model}

An event attribute takes a function. You can give it the name of a function declared above the `page:` block, or a short lambda such as `(): said = "hi" end`. A function that needs the event itself takes one parameter of type `ui.Event`, with `import gui.ui` at the top of the file, and reads its fields: `e.x` and `e.y` for the position in the window, `e.local_x` and `e.local_y` for the position inside the element, `e.target` for the id of the element. What the handler changes is a variable, and the page shows the variable. [The lesson on mouse events](/learn/layout/events/mouse/) explains the model in full. Here you will use it for things that change all the time: where the finger is, what is being dragged, how far the page has scrolled.

## Drag and drop {#drag-drop}

Drag and drop needs three parts. The element you pick up has `draggable = true`. Its `drag start` handler writes what is being carried into a variable. And the place you drop on has a `drop` handler, which reads that variable and changes the page. An element with a `drop` handler accepts drops by itself, so there is nothing else to switch on.

In the example the variable `carried` holds the name of what was picked up. The `drop` handler only sets `landed` to true. The rest is in the page: while `landed` is false the parcel is drawn above the zone, and when it is true the zone draws it inside itself, with the text from `carried`.

{{example.web-drag-basic}}

> [!NOTE]
> If you drop the parcel anywhere else, no `drop` runs, no variable changes and the parcel stays where it was. You do not have to undo anything.

## Feedback while dragging {#drag-feedback}

Four more events tell you what is going on. `drag` fires on the dragged element again and again, `drag end` fires once when the drag is over, and `drag enter` and `drag leave` fire on the places the item passes. A drop zone usually uses the last two to add and remove a highlight: a variable that the handlers set, and an `if` in the zone that draws the highlight while it is true. The log line is a variable too.

How do you know in `drag end` whether the item was dropped on the zone? `drop` always runs before `drag end`. So `drag start` sets `landed` to false, the `drop` of the zone sets it to true, and `drag end` reads it. If the user let go somewhere else or pressed Escape, it is still false.

{{example.web-drag-feedback}}

## Moving items between lists {#drag-lists}

A board with columns is the same recipe with a list. The names of the tasks are in `tasks`, and `places` holds the column each task is in. Every column goes through the tasks with `each` and draws only the ones whose place is its own `key`. `drag start` keeps the number of the card in `held`, and the `drop` of a column writes its own `key` into `places[held]`. That one line moves the card: the old column no longer draws it and the new one does. The handler is on the column, so it also works when the drop lands on a card inside the column. The column is a component, which keeps the page short.

{{example.web-drag-board}}

Sorting inside one list needs a decision: before or after the row you dropped on? Each row is 40 pixels high, and `e.local_y` is the height of the pointer inside the row, so a value under 20 means the upper half and the place before the row. Then `land` moves the row through the list: it swaps it with its neighbour until it is in its place. The rows are drawn from the list, so they follow. `key = step` tells the page which row is which when the order changes.

{{example.web-drag-sort}}

## Pointer events {#pointer}

A mouse, a pen and a finger are all pointers, and pointer events cover them with one set of names: `pointer down`, `pointer move` and `pointer up`. New code uses these and leaves `mouse down` and `touch start` to old pages, because one handler then works on every device. When several fingers are down, each one sends its own events, and `e.pointer` is the number that tells them apart.

The example drags a ball by hand, without `draggable`. The place of the ball is in two variables, `ball_x` and `ball_y`, and the ball has `left = ball_x` and `top = ball_y`. On `pointer down` the handler remembers how far the pointer is from that place. On each `pointer move` it subtracts that distance from the pointer's position, and the ball follows. The important call is `e.Capture()`: it sends all later events of this pointer to the ball, even when the pointer runs ahead of it or leaves it. The events `pointer capture start` and `pointer capture end` report when that begins and ends. The `touch action = "none"` property keeps a finger from scrolling the page instead.

{{example.web-drag-pointer}}

Hand made dragging is the better choice when the item must follow the pointer exactly, as in a slider, a drawing tool or a game. Drag and drop with `draggable` is the better choice when something is carried to a drop target, and it comes with the browser's drag image and the keyboard escape for free.

## Entering and leaving {#pointer-states}

Four events tell where the pointer is. `pointer enter` and `pointer leave` fire once as the pointer comes and goes, and ignore the children of the element. `pointer over` and `pointer out` bubble, so they also fire when the pointer crosses between the element and a child. Pick enter and leave for hover effects. The fifth event, `pointer cancel`, means the browser took the pointer away, most often because a touch turned into a page scroll; end your gesture there.

{{example.web-drag-states}}

In the log, a mouse that moves from the outer box into the inner one gives `out:outer` and then `over:inner`, with no `enter` or `leave`, because it never left the outer box. Both boxes use the same two functions for over and out, and `e.target` is the id of the box whose handler is running. `e.Stop()` keeps the events of the inner box from bubbling up, or the outer box would report them a second time.

## Touch events {#touch}

Touch events came first, and they still exist: `touch start`, `touch move`, `touch end` and `touch cancel`. They come only from fingers, not from a mouse. `e.x` and `e.y` are the position of the finger in the window, `e.local_x` and `e.local_y` its position inside the element, and `e.pointer` is a number that stays the same while that finger is down. On `touch end` the position is the last one the finger had. One touch event can stand for several fingers, and these fields then describe the first one that changed. To follow every finger use the pointer events, which send a separate event for each.

The CSS property `touch action` belongs with these events. By default a finger that moves on the page may scroll or zoom it, and the browser then cancels your gesture. `touch action = "none"` on your element says that you handle it yourself. Use `"pan y"` instead if the page may still scroll vertically.

{{example.web-drag-touch}}

## Scroll and scroll end {#scroll}

`scroll` fires on a scrollable element every time its position changes, and a single flick causes dozens of events. Most of the time you do not need the event, only the position, and for that there is `scroll top = at`. It works both ways: when the user scrolls, `at` becomes the number of pixels above the visible part, and when a handler writes `at`, the element scrolls there. The example turns it into a progress bar. The text is 600 pixels high and its window 150, so there are 450 pixels to scroll, and the bar is `at * 100 / 450` percent wide. `scroll end` fires once when the movement has come to rest, which is the moment to save a position or load a picture. The button sets `at` back to zero.

{{example.web-drag-scroll-bar}}

An endless list adds items when the reader gets near its end. You do not have to measure anything for this. An empty box after the last item has the event `view enter`, which runs when that box comes into view. Its handler adds five texts to the list `items`, and `each` draws a paragraph for every one. The new paragraphs push the box down and out of view, so the next time the reader reaches the end it runs again.

{{example.web-drag-scroll-more}}

> [!NOTE]
> What depends on the scroll position is worked out very often, so keep it small. The progress bar does one piece of arithmetic. Work that is slow, such as a network request, belongs in `scroll end` or `view enter`, which run once.

## The window, and images {#window}

The size of the window and the scroll position of the whole page are state too. `page.width` and `page.height` are the size in pixels, and whatever shows them is drawn again when the user resizes the window. Written on `page:` itself, `scroll top = at` ties a variable to the scroll position of the page. So you need no event here and nothing to register. The example shows the size of the window, and a progress bar for the whole page. Its content is always 600 pixels higher than the window, because its height is `page.height + 600`, so the bar is `at / 6` percent wide. If you do want the events, write `scroll` and `window resize` on `page:`.

{{example.web-drag-window}}

The image events tell how loading went. `load` fires when the file has arrived and can be shown. `error` fires when the file cannot be loaded or decoded, and the handler can put a spare picture in its place. `abort` fires when loading is stopped half way, for example because the page changed the source. In the example the source of the second image is the variable `picture`. It is not an image at all at first, so it fails, and the handler writes the spare into `picture`. Check that the spare differs from the current source, or a broken spare would start an endless loop.

{{example.web-drag-image}}

## Reference: every event of this lesson {#reference}

Each event is a global attribute, so it can go on any element, although some only make sense on certain ones. The examples are checked by the compiler. A snippet that reads the event needs `import gui.ui` at the top of the file. They use short lambdas; for longer code a function declared above the page is easier to read. Four events of this lesson end in _end_: `drag end`, `pointer capture end`, `touch end` and `scroll end`. In Persian their names start with `اتمام` and not `پایان`, because `پایان` on its own would end the element.

### Drag and drop {#ref-drag}

#### `drag start` {#ev-drag-start}

```ref
alt: شروع کشیدن
css: ondragstart
```

Fires on the element you start dragging, once, when the drag begins. Write what is being carried into a variable here, and read it in `drop`. The element must have `draggable = true` (images and links already are).

```salam
carried := "nothing"
box: draggable = true drag start = (): carried = "the card" end content = "Drag me" end
paragraph: content = "Carrying " + carried end
```

#### `drag` {#ev-drag}

```ref
alt: کشیدن
css: ondrag
```

Fires on the dragged element again and again while the drag goes on, every few hundred milliseconds even if the mouse stands still. Use it for a live counter or a preview. For a drop target use `drag over` instead.

```salam
said := "-"
box: draggable = true drag = (): said = "Dragging..." end content = "Drag me" end
paragraph: content = said end
```

#### `drag end` {#ev-drag-end}

```ref
alt: اتمام کشیدن
css: ondragend
```

Fires once on the dragged element when the drag is over, whether it was dropped or cancelled with Escape. It comes after `drop`, so a variable set there tells whether the item was accepted. Use it to clean up what `drag start` changed.

```salam
said := "-"
box: draggable = true drag end = (): said = "The drag is over" end content = "Drag me" end
paragraph: content = said end
```

#### `drag enter` {#ev-drag-enter}

```ref
alt: ورود کشیدن
css: ondragenter
```

Fires on an element when something being dragged moves onto it. It also fires for the children of the element and bubbles, so a highlight that is removed in `drag leave` may flicker; setting the highlight in `drag over` as well, as the board above does, solves that.

```salam
said := "Drop zone"
box: drag enter = (): said = "Something arrived" end content = said padding = 30 end
```

#### `drag leave` {#ev-drag-leave}

```ref
alt: خروج کشیدن
css: ondragleave
```

Fires on an element when the dragged item leaves it, and also when it moves onto a child of the element. It fires after a drop is cancelled too. Pair it with `drag enter` to add and remove a highlight.

```salam
said := "Drop zone"
box: drag leave = (): said = "Left the zone" end content = said padding = 30 end
```

#### `drag over` {#ev-drag-over}

```ref
alt: عبور کشیدن
css: ondragover
```

Fires on the element under the dragged item every few hundred milliseconds. Use it to show where the item would land. You do not need it to allow a drop: an element with a `drop` handler accepts drops by itself.

```salam
said := "Drag something over me"
box: drag over = (): said = "Let go to drop it here" end drop = (): said = "Dropped!" end content = said padding = 30 end
```

#### `drop` {#ev-drop}

```ref
alt: رها کردن
css: ondrop
```

Fires on the target when the user releases the dragged item over it. What is carried is in the variable that `drag start` wrote. `e.local_x` and `e.local_y` tell where in the target it landed. The browser does not open a link or a file dropped here.

```salam
said := "Drop here"
box: drop = (): said = "Dropped!" end content = said padding = 30 end
```

### Pointer {#ref-pointer}

#### `pointer down` {#ev-pointer-down}

```ref
alt: فشردن اشاره‌گر
css: onpointerdown
```

Fires when a mouse button goes down, a pen touches the screen or a finger touches it, one event for all three. `e.pointer` is the number of this pointer. It replaces `mouse down` and `touch start` in new code.

```salam
said := "-"
box: pointer down = (): said = "Pointer down" end content = "Touch here" padding = 30 touch action = "none" end
paragraph: content = said end
```

#### `pointer up` {#ev-pointer-up}

```ref
alt: رها کردن اشاره‌گر
css: onpointerup
```

Fires when the button is released or the finger or pen lifts, on the element under the pointer (or on the element that captured it). It does not fire after `pointer cancel`.

```salam
said := "-"
box: pointer up = (): said = "Pointer up" end content = "Press and release" padding = 30 touch action = "none" end
paragraph: content = said end
```

#### `pointer move` {#ev-pointer-move}

```ref
alt: حرکت اشاره‌گر
css: onpointermove
```

Fires whenever the pointer moves over the element, very often. The position is in `e.x` and `e.y`, or in `e.local_x` and `e.local_y` inside the element. To follow a pointer that has left the element, call `e.Capture()` in `pointer down`.

```salam
said := "-"
box: pointer move = (): said = "Moving" end content = "Move over me" padding = 30 touch action = "none" end
paragraph: content = said end
```

#### `pointer enter` {#ev-pointer-enter}

```ref
alt: ورود اشاره‌گر
css: onpointerenter
```

Fires once when the pointer moves onto the element or onto one of its children. It does not bubble, and moving between the element and its children does not fire it again, which makes it the right event for hover effects. Touch fires it at the start of a touch.

```salam
said := "-"
box: pointer enter = (): said = "Entered" end content = "Hover me" padding = 30 touch action = "none" end
paragraph: content = said end
```

#### `pointer leave` {#ev-pointer-leave}

```ref
alt: خروج اشاره‌گر
css: onpointerleave
```

Fires once when the pointer leaves the element and all of its children. It does not bubble. It is the partner of `pointer enter`. After a touch ends it fires too.

```salam
said := "-"
box: pointer leave = (): said = "Left" end content = "Hover me" padding = 30 touch action = "none" end
paragraph: content = said end
```

#### `pointer over` {#ev-pointer-over}

```ref
alt: عبور اشاره‌گر
css: onpointerover
```

Fires when the pointer moves onto the element or onto a child. Unlike `pointer enter` it bubbles and fires again each time the pointer crosses into a child, so give the child its own handler when you want to know which one it is.

```salam
said := "-"
box: pointer over = (): said = "Over" end content = "Hover me" padding = 30 touch action = "none" end
paragraph: content = said end
```

#### `pointer out` {#ev-pointer-out}

```ref
alt: بیرون رفتن اشاره‌گر
css: onpointerout
```

Fires when the pointer leaves the element or moves onto a child of it. It bubbles. It is the partner of `pointer over`.

```salam
said := "-"
box: pointer out = (): said = "Out" end content = "Hover me" padding = 30 touch action = "none" end
paragraph: content = said end
```

#### `pointer cancel` {#ev-pointer-cancel}

```ref
alt: لغو اشاره‌گر
css: onpointercancel
```

Fires when the browser takes the pointer away from you, most often because a touch turned into a scroll or a zoom. No `pointer up` follows, so end your gesture here. The CSS property `touch action` tells the browser which touches you handle yourself.

```salam
said := "-"
box: pointer cancel = (): said = "Cancelled" end content = "Touch and drag away" padding = 30 touch action = "none" end
paragraph: content = said end
```

#### `pointer capture start` {#ev-pointer-capture-start}

```ref
alt: شروع ضبط اشاره‌گر
css: ongotpointercapture
```

Fires on the element after it captured the pointer with `e.Capture()` (HTML name `ongotpointercapture`). From then on all pointer events of that pointer go to this element, even when the pointer is far outside it. That is what makes a drag by hand reliable.

```salam
said := "-"
box: pointer down = (e: ui.Event): e.Capture() end pointer capture start = (): said = "Captured" end content = "Press here" padding = 30 touch action = "none" end
paragraph: content = said end
```

#### `pointer capture end` {#ev-pointer-capture-end}

```ref
alt: اتمام ضبط اشاره‌گر
css: onlostpointercapture
```

Fires on the element when it loses the pointer capture (HTML name `onlostpointercapture`): after `pointer up` or `pointer cancel`. Clean up the drag here.

```salam
said := "-"
box: pointer down = (e: ui.Event): e.Capture() end pointer capture end = (): said = "Released" end content = "Press here" padding = 30 touch action = "none" end
paragraph: content = said end
```

### Touch {#ref-touch}

#### `touch start` {#ev-touch-start}

```ref
alt: شروع لمس
css: ontouchstart
```

Fires when a finger touches the element. `e.x` and `e.y` are its position, and `e.pointer` is the number of the finger. For one handler that also works with a mouse prefer `pointer down`.

```salam
said := "-"
box: touch start = (): said = "A finger touched" end content = "Touch here" padding = 30 touch action = "none" end
paragraph: content = said end
```

#### `touch move` {#ev-touch-move}

```ref
alt: حرکت لمس
css: ontouchmove
```

Fires over and over while a finger that started on this element moves. A page scrolls with such moves unless you set `touch action = "none"` on the element, so set it when you want to handle the gesture yourself.

```salam
said := "-"
box: touch move = (): said = "The finger is moving" end content = "Slide here" padding = 30 touch action = "none" end
paragraph: content = said end
```

#### `touch end` {#ev-touch-end}

```ref
alt: اتمام لمس
css: ontouchend
```

Fires when a finger lifts from the screen. `e.x` and `e.y` still give the last position of the finger.

```salam
said := "-"
box: touch end = (): said = "The finger lifted" end content = "Touch here" padding = 30 touch action = "none" end
paragraph: content = said end
```

#### `touch cancel` {#ev-touch-cancel}

```ref
alt: لغو لمس
css: ontouchcancel
```

Fires when the system interrupts a touch, for example a call arrives, the browser takes the gesture for scrolling, or too many fingers are down. Treat it like `touch end` without a result: drop what the gesture started.

```salam
said := "-"
box: touch cancel = (): said = "The touch was interrupted" end content = "Touch here" padding = 30 touch action = "none" end
paragraph: content = said end
```

### Scroll, window and loading {#ref-window}

#### `abort` {#ev-abort}

```ref
alt: لغو
css: onabort
```

Fires on an image or a media element when loading is stopped before it finished and it was not an error, for example because the page changed the source while the first file was still arriving. A file that cannot be loaded fires `error` instead.

```salam
said := "-"
image: source = "/photos/large.jpg" alt = "A large photo" abort = (): said = "Loading was stopped" end end
paragraph: content = said end
```

#### `error` {#ev-error}

```ref
alt: خطا
css: onerror
```

Fires on an image, script, media element or style link when its file cannot be loaded or decoded. The usual use is to swap in a spare picture. Keep the source in a variable and write the spare into it, but only if it differs from the current one, or a broken spare makes an endless loop.

```salam
said := "-"
image: source = "/photos/missing.png" alt = "Logo" error = (): said = "The logo could not be loaded" end end
paragraph: content = said end
```

#### `load` {#ev-load}

```ref
alt: بار شد
css: onload
```

Fires on an image, frame or similar element when its file has finished loading. Written on `page:`, it fires once when the page and its pictures have loaded.

```salam
said := "-"
image: source = "data:image/gif;base64,R0lGODlhAQABAAAAACH5BAEKAAEALAAAAAABAAEAAAICTAEAOw==" alt = "" width = 40 height = 40 load = (): said = "The picture has loaded" end end
paragraph: content = said end
```

#### `window resize` {#ev-window-resize}

```ref
alt: تغییر اندازه پنجره
css: onresize
```

Fires when the size of the window changes, many times while the user drags its edge. Write it on `page:`; on any other element it never fires. To show the size or to change the layout you do not need it: `page.width` and `page.height` follow the window, as in [the example above](#window). While the handler runs they may still hold the size before the change.

```salam
times := 0
window resize = (): times++ end
paragraph: content = "Resize events: " + times + ", width now: " + page.width end
```

#### `scroll` {#ev-scroll}

```ref
alt: پیمایش
css: onscroll
```

Fires on a scrollable element every time its scroll position changes, many times during one flick. Keep the handler small. For a progress bar or a back-to-top button that appears late, `scroll top = at` gives you the position without a handler. On `page:` it fires when the whole page scrolls.

```salam
said := "-"
box: height = 80 overflow y = "auto" scroll = (): said = "Scrolled" end
    paragraph: repeat = 10 content = "A line of text" end
end
paragraph: content = said end
```

#### `scroll end` {#ev-scroll-end}

```ref
alt: اتمام پیمایش
css: onscrollend
```

Fires once when scrolling has come to rest, after the finger lifts and any momentum or smooth scrolling is over. It is newer than `scroll`, and Safari added it last, so check the browsers you must support. Use it for work that should wait until the movement stops, such as saving the position.

```salam
said := "-"
box: height = 80 overflow y = "auto" scroll end = (): said = "Scrolling stopped" end
    paragraph: repeat = 10 content = "A line of text" end
end
paragraph: content = said end
```

## Try it yourself {#practice}

- Turn the sortable list into a todo list: a second list called Done, and a drop on it moves the row there and strikes the text through.
- Add a slider to the pointer example: a track and a handle that you drag only sideways, and a paragraph that shows the value from 0 to 100.
- Make a gallery of three images in which the second one has a wrong filename. Show a grey spare for it with the `error` event.
- Combine the scroll progress bar with `scroll end` so that the position of the text is saved with `store.SetInt` when the reader stops, and set it again with `store.GetInt` when the page opens.
