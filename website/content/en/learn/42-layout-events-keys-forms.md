---
title: Keyboard and forms
part: Web pages
summary: Keys, focus, typing, text selection, form submit, reset and validation, the clipboard, details, popovers and dialogs: the events of every part of a page that people type into
seo_title: Keyboard, focus, form and clipboard events in Salam | Salam course
description: How to react to the keyboard and to forms on a web page written in Salam: key down and key up, key and code, focus and blur, input and change, text selection, submit, reset, invalid, form data, copy, cut and paste, toggle, dialog cancel and close and before match, with a working example for each.
keywords:
lead: Mouse events start things. Keyboard and form events finish them: a search that filters as you type, a shortcut that saves, a message that says what is wrong with a field. This lesson goes through the events of keys, focus, text fields, forms, the clipboard and the elements that open and close, with an example you can try under each.
---

## Keys: down, up and press {#keys}

Pressing a key sends `key down`. If you keep it pressed the browser sends `key down` again and again, with the field `repeated` set to true on the repeats. Letting go sends `key up`. An older third event, `key press`, fires only for keys that produce a character and is deprecated, so write new code with `key down` and `key up` and leave `key press` to old pages.

Key events go to the element that has focus: a text field the user clicked, a button reached with Tab, or an element with `tab index = 0`. They then bubble up to its ancestors, as clicks do, so a handler on a wrapper box hears the keys typed into everything inside it. A handler written on `page:` itself hears every key of the page, whatever has the focus. Written on a box, it works only while the focus is somewhere inside that box.

A handler that wants the event takes a parameter of type `ui.Event`, exactly as in the lesson on [mouse events](/learn/layout/events/mouse/). `e.key` is the key as text. The example shows two more fields: `code` and `repeated`. Click the field and press different keys, hold one down, and watch the lines change.

{{example.web-keys-echo}}

`key` is what the key means right now: `a`, `A` with Shift held, `Enter`, `Escape`, `Tab`, `Backspace`, a space is the one-character string `" "`, and the arrows are `ArrowUp`, `ArrowDown`, `ArrowLeft` and `ArrowRight`. `code` is which physical key it is, such as `KeyA`, whatever the keyboard layout. Use `key` when the character matters and `code` when the position matters, as in games. Modifiers are the booleans `e.shift`, `e.ctrl`, `e.alt` and `e.meta` (Command on a Mac).

> [!NOTE]
> With a Persian or any other non-Latin layout, `key` for the key labelled S is a Persian letter, not `s`, so `Ctrl+S` written as `e.key == "s"` never matches. For shortcuts compare `e.code` (`KeyS`), which does not change with the layout. The shortcut example below does that. The on-screen keyboard of a phone may leave `code` empty, so do not make a shortcut the only way to do something.

## Enter, Escape, arrows and shortcuts {#actions}

Most uses of key events are a small table: this key does that. The first one is a task list. The field is tied to the variable `task` with `bind`, and the list is drawn from `tasks` with `each`. Enter adds `task` to `tasks`, so a new item appears, and makes `task` empty, which empties the field. Escape only empties it. The handler checks `task.Len() > 0` before it adds an item.

{{example.web-keys-enter}}

The second moves a ball with the arrow keys. The box has `tab index = 0`, which makes it reachable with Tab and lets it have focus, so it receives the key events. Without that attribute a box never gets them. The handler ignores every other key by returning early, and for arrows it calls `e.Prevent()`, because the browser would otherwise scroll the page. The position lives in two `mut` variables, and the ball has `left = x` and `top = y`, so it follows them.

{{example.web-keys-arrows}}

The third reads modifier keys. A wrapper box around a text area listens to `key down` for everything typed inside. When Ctrl (or Command) is held and the key is S, the handler prevents the default, which would open the browser's own save dialog, and runs its own action. Always prevent the default of a shortcut you take over, and never take over one the user depends on, such as Ctrl+C or Ctrl+W.

{{example.web-keys-shortcut}}

## Focus and blur {#focus}

An element has focus when it is the one that receives the keys. `focus` runs when an element gains focus, by a click, by Tab or from code, and `blur` when it loses it. Together they are the natural place for a hint that appears next to the field being filled, and for checking a field when the user leaves it. The first example does both: the hint changes with the field, and leaving the name field empty paints it red. Each handler only writes a variable, `hint` or `missing`, and the page shows it. To move the focus yourself, tie it to a variable with `focused = editing`: set `editing` to true and the field gets the focus.

{{example.web-keys-focus}}

`focus` and `blur` do not bubble, so a handler on a wrapper never hears them from the fields inside. Their two siblings `focus in` and `focus out` do bubble, so one handler on a form section or a card can follow the focus of everything in it. They are also the way to style a whole group by what is inside it. The page language can do that too, with a `focus within:` block (see the lesson on states), and where it can you should use it.

{{example.web-keys-focusin}}

The group has one handler for each event. `focus in` sets the variable `active`, an `if` inside the box draws the blue border while it is true, and `focus out` clears it. When you press Tab from one field to the next, `focus out` and `focus in` arrive one right after the other, before the browser draws anything, so the border does not flash.

## Typing in a field: input, change and before input {#typing}

A text field has several events for the same act, and the difference is the moment. `input` fires after every change to the value: a typed letter, a deletion, a paste, a drop, an undo. `change` fires when the user is finished: when Enter is pressed in a one line field, or when the field loses focus after its value was changed. `before input` fires first, before the value changes, and its handler may call `e.Prevent()` to refuse the edit. Type into the field below and press Enter, then type some more and click away, and compare the two counters.

{{example.web-keys-input}}

A field and a variable that always hold the same text are what live features are made of. `bind = message` ties them together: typing changes the variable, and changing the variable changes the field. You then need no `input` handler at all. A character counter shows `message.Len()` and turns red near the end. Setting `maxlength` on the text area makes the browser stop typing at the limit. `Len` counts bytes, so a Persian letter counts as two.

{{example.web-keys-counter}}

A search box filters a list on every keystroke. The box is tied to `query`, the names are in a list, and an `if` inside the `each` draws only the names that contain the text. `Lower()` on both sides makes capital letters not matter. Empty text is in every name, so clearing the box brings all items back with no extra code.

{{example.web-keys-filter}}

There is no code that hides and shows items. The page says which items belong to the list, and it is drawn again when `query` changes. An item added to the list later takes part without another line.

## Selecting text {#selecting}

Three events report selection. `select` fires on a text field when the user selects some of its text, and not for a plain caret move. `selection change` fires whenever the selection or the caret in the field changes, which is also when the caret moves. `select start` fires when a new selection begins in any element, even one that is not editable, and a handler can call `e.Prevent()` to forbid the selection. Where the selection is, you read from state: `selection start = first` and `selection end = last` keep two variables equal to the two ends, and writing them moves the selection.

{{example.web-keys-select}}

Select with the mouse, or hold Shift and use the arrow keys. The lines under the text area show the size of the selection and its two ends, counted in bytes, and the yellow paragraph reports that a selection began in it. With `selection start` and `selection end` you rarely need `selection change`, whose support on a text field is newer: some browsers send it only to the document.

## Submitting, resetting and form data {#submit}

A form sends `submit` when the user presses a submit button, or presses Enter in a field, and the browser's own checks have passed. Left alone, the browser then sends the fields to the server and loads the answer. A page that handles the form itself calls `e.Prevent()` first and then reads the variables its fields are tied to with `bind`. Put the handler on the form, not on the button, because Enter in a field submits without clicking the button. The `reset` event fires when a reset button is pressed just before the fields go back to their starting values, and its handler empties the variables.

{{example.web-keys-submit}}

The third form event is `form data`. It fires on the web every time the browser builds the list of fields of a form that it will send itself. You seldom need it. To send something the user did not type, put an input with `type = "hidden"` in the form and give it a value from a variable, as `source` here.

{{example.web-keys-formdata}}

The button asks the browser to build the list without sending the form, with a short piece of JavaScript, because there is no other reason to do that on its own. On a real page the submit button does it.

## Checking fields: invalid {#validation}

HTML can check fields without a line of script: `required`, `type = "email"`, `min`, `max`, `pattern` and `maxlength` all take part. When the browser checks a field and it fails, the field gets an `invalid` event. A check runs when the form is submitted, and a form with a wrong field is not submitted. The browser then shows a bubble with its own message. `invalid` does not bubble, so the handler goes on the field itself.

The handler below replaces the browser's message with the page's own. `e.Prevent()` keeps the bubble away, and the handler writes the message into `why`, which a paragraph shows. `e.value` is the text of the field, so an empty field and a wrong one get different messages. Another handler, on `input`, clears the message as soon as the user types. `submit` runs only when every field has passed, so it is where the page says that all is well.

{{example.web-keys-validate}}

> [!NOTE]
> Checks in the browser are help for the user, not protection. Anybody can send a request with any values, so the server must check everything again.

## Copy, cut and paste {#clipboard}

The three clipboard events fire when the user copies, cuts or pastes by keyboard or menu. They fire on the element that has the selection or the focus, and they bubble. `copy` and `cut` run before the browser does its part, so a handler can call `e.Prevent()` to refuse. In `paste` the field `e.text` is the plain text that is about to be inserted. A handler may prevent the default and put a cleaned up version into the variable of the field instead. A page cannot read the clipboard at any other time without the user's permission, and that is intended.

{{example.web-keys-clipboard}}

The paste handler writes `e.text` into the variable `last`. Select all in the box with Ctrl+A, then copy, cut and paste, and watch the counters and the last line.

## Details, popovers, dialogs and find in page {#elements}

Some elements open and close by themselves, and they have events for it. `toggle` fires on a `details` element after it opens or closes, and on an element with the `popover` attribute after it is shown or hidden. `e.value` is the text `open` or `closed`. The event fires a moment after the change, not at the same time. `before toggle` fires first, can be cancelled, and exists for popovers (and, in newer browsers, for dialogs). For `details` you often need no event: `open = shown` keeps a variable equal to whether it is open, both ways. The example below does that, and under it shows the state a popover is about to have, before it changes, and the state it reached after.

{{example.web-keys-toggle}}

A `dialog` with `open = asking` is shown over the page when `asking` becomes true, and blocks everything behind it until it closes. When the user presses Escape the dialog sends `cancel`, which can be prevented to keep it open, and then it closes, sends `close` and makes `asking` false. A dialog closed by code, with `asking = false`, sends only `close`. What the user chose is a variable of yours: here the button sets `deleted`, and the `close` handler reads it.

{{example.web-keys-dialog}}

The last event is `before match`. An element with `hidden = "until-found"` is not drawn, but its text stays searchable. When the user finds it with the browser's find in page, or opens a link to its id, the browser shows it and sends `before match` just before. A handler can open the section around it, such as a closed accordion, so the match is visible. In the example, try Ctrl+F and look for pomegranate, or open the page with `#secret` at the end of its address. Not all browsers support it yet; in those the text simply stays hidden until a script shows it. Chrome does not run an inline `onbeforematch` attribute even though it fires the event, so this one event is registered from a `script` element with `addEventListener`, as the example does. The attribute `before match` is the spelling the standard defines, and where a browser honours it you can use it instead.

{{example.web-keys-match}}

## Reference: every keyboard and form event {#reference}

Each row gives the attribute, the HTML attribute it becomes and when it fires. The snippets are checked by the compiler. A snippet that reads the event needs `import gui.ui` at the top of the file. The snippet for `before match` uses a `script` element for the reason given in the last section.

#### `key down` {#ev-key-down}

```ref
alt: فشردن کلید
css: onkeydown
```

Runs when a key goes down on the focused element, and again for each repeat while the key is held (`e.repeated` is then true). `e.key` is the key, such as `a`, `Enter` or `ArrowUp`.

```salam
said := "-"
input: key down = (e: ui.Event): said = "Down: " + e.key end placeholder = "Press a key here" end
paragraph: content = said end
```

#### `key up` {#ev-key-up}

```ref
alt: رها کردن کلید
css: onkeyup
```

Runs when the key comes back up. There is exactly one `key up` for each press, however long the key was held.

```salam
said := "-"
input: key up = (): said = "A key came up" end placeholder = "Press and release a key" end
paragraph: content = said end
```

#### `key press` {#ev-key-press}

```ref
alt: فشار کلید
css: onkeypress
```

Deprecated. Fires after `key down` for keys that produce a character, and not for Escape or the arrows. Use `key down` in new code.

```salam
said := "-"
input: key press = (): said = "A character key was pressed" end placeholder = "Type a letter" end
paragraph: content = said end
```

#### `focus` {#ev-focus}

```ref
alt: فوکوس
css: onfocus
```

Runs when the element gains focus, by a click, the Tab key or code. It does not bubble; `focus in` is the bubbling version.

```salam
said := "-"
input: focus = (): said = "The field has focus" end placeholder = "Click or Tab into me" end
paragraph: content = said end
```

#### `blur` {#ev-blur}

```ref
alt: از دست رفتن فوکوس
css: onblur
```

Runs when the element loses focus. A good moment to check what the user typed. It does not bubble.

```salam
said := "-"
input: blur = (): said = "The field lost focus" end placeholder = "Click in, then click away" end
paragraph: content = said end
```

#### `focus in` {#ev-focus-in}

```ref
alt: ورود فوکوس
css: onfocusin
```

Like `focus`, but it bubbles, so one handler on a group hears the focus of every field inside.

```salam
said := "-"
box: focus in = (): said = "Focus is inside the group" end input: placeholder = "First" end input: placeholder = "Second" end end
paragraph: content = said end
```

#### `focus out` {#ev-focus-out}

```ref
alt: خروج فوکوس
css: onfocusout
```

Like `blur`, but it bubbles. When the focus moves inside the group, `focus in` follows at once.

```salam
said := "-"
box: focus out = (): said = "Focus left a field of the group" end input: placeholder = "First" end input: placeholder = "Second" end end
paragraph: content = said end
```

#### `input` {#ev-input}

```ref
alt: ورودی
css: oninput
```

Runs after every change to the value of a field: typing, deleting, pasting, dropping, undoing. The right event for live features such as counters and filters.

```salam
said := "-"
input: input = (e: ui.Event): said = "You typed " + e.value.Len() + " bytes" end placeholder = "Type here" end
paragraph: content = said end
```

#### `before input` {#ev-before-input}

```ref
alt: پیش از ورودی
css: onbeforeinput
```

Runs before the value changes and can be cancelled, which refuses the edit. `e.text` holds the text about to be inserted.

```salam
input: before input = (e: ui.Event): if e.text == " ": e.Prevent() end end placeholder = "No spaces allowed" end
```

#### `change` {#ev-change}

```ref
alt: تغییر
css: onchange
```

Runs when the user has finished a change: Enter in a one line field, or the field losing focus after its value changed. For checkboxes, radio buttons and lists it runs at once.

```salam
said := "-"
input: change = (): said = "The value was committed" end placeholder = "Type, then click away" end
paragraph: content = said end
```

#### `select` {#ev-select}

```ref
alt: انتخاب
css: onselect
```

Runs on a text field when the user selects some of its text. `selection start` and `selection end` hold the range.

```salam
said := "-"
input: select = (): said = "Some text was selected" end value = "Select part of this text" end
paragraph: content = said end
```

#### `selection change` {#ev-selection-change}

```ref
alt: تغییر انتخاب
css: onselectionchange
```

Runs when the selection or the caret changes in a text field. Support on the field itself is newer; some browsers send it only to the document.

```salam
said := "-"
input: type = "textarea" selection change = (): said = "The caret moved" end content = "Click inside this text" end
paragraph: content = said end
```

#### `select start` {#ev-select-start}

```ref
alt: شروع انتخاب
css: onselectstart
```

Runs when the user starts a new selection, in any element, editable or not. It can be cancelled to forbid selecting.

```salam
said := "-"
paragraph: select start = (): said = "A selection began" end content = "Select some of this text." end
paragraph: content = said end
```

#### `submit` {#ev-submit}

```ref
alt: ارسال
css: onsubmit
```

Runs when a form is submitted by its submit button or by Enter in a field, after the browser's checks passed. Call `e.Prevent()` to stop the browser from sending the form and loading a new page.

```salam
said := "-"
name := "Sara"
form: submit = (e: ui.Event): e.Prevent() said = "Sent: " + name end input: bind = name end button: content = "Send" end end
paragraph: content = said end
```

#### `reset` {#ev-reset}

```ref
alt: بازنشانی
css: onreset
```

Runs when the form is reset by a reset button, just before the fields go back to their starting values. It can be cancelled.

```salam
said := "-"
form: reset = (): said = "The form was reset" end input: value = "Change me" end button: type = "reset" content = "Reset" end end
paragraph: content = said end
```

#### `invalid` {#ev-invalid}

```ref
alt: نامعتبر
css: oninvalid
```

Runs on a field that fails the browser's checks (`required`, `type = "email"`, `pattern`, ...) when the form is submitted. `e.Prevent()` keeps the browser's bubble away. It does not bubble, so it goes on the field.

```salam
said := "-"
form: input: required = true invalid = (e: ui.Event): e.Prevent() said = "This field is required" end placeholder = "Required" end button: content = "Check" end end
paragraph: content = said end
```

#### `form data` {#ev-form-data}

```ref
alt: داده فرم
css: onformdata
```

Runs on a form each time the browser builds its field list, as it does when it sends the form itself. Only on the web.

```salam
said := "-"
form: id = "f" form data = (): said = "The form data was built" end input: name = "q" value = "x" end button: type = "button" click = "new FormData(document.getElementById('f'))" content = "Build" end end
paragraph: content = said end
```

#### `copy` {#ev-copy}

```ref
alt: رونوشت
css: oncopy
```

Runs when the user copies. `e.Prevent()` leaves the clipboard as it was.

```salam
said := "-"
input: copy = (): said = "Copied" end value = "Select me and press Ctrl+C" end
paragraph: content = said end
```

#### `cut` {#ev-cut}

```ref
alt: برش
css: oncut
```

Runs when the user cuts the selection, before the text is removed.

```salam
said := "-"
input: cut = (): said = "Cut" end value = "Select me and press Ctrl+X" end
paragraph: content = said end
```

#### `paste` {#ev-paste}

```ref
alt: چسباندن
css: onpaste
```

Runs when the user pastes, before the text is inserted. `e.text` is the pasted text.

```salam
said := "-"
input: paste = (e: ui.Event): said = "Pasted: " + e.text end placeholder = "Press Ctrl+V here" end
paragraph: content = said end
```

#### `toggle` {#ev-toggle}

```ref
alt: تغییر حالت
css: ontoggle
```

Runs after a `details` element opens or closes, and after a popover is shown or hidden (`e.value` is `open` or `closed`). It fires a moment after the change.

```salam
said := "-"
details: toggle = (e: ui.Event): said = "Now " + e.value end summary: content = "More" end paragraph: content = "Hidden text" end end
paragraph: content = said end
```

#### `before toggle` {#ev-before-toggle}

```ref
alt: پیش از تغییر حالت
css: onbeforetoggle
```

Runs just before a popover (and, in newer browsers, a dialog) opens or closes, and can be cancelled. `e.value` is the state about to start.

```salam
said := "-"
button: popover target = "tip" content = "Show" end
box: id = "tip" popover = "auto" before toggle = (e: ui.Event): said = "About to be " + e.value end content = "A popover" end
paragraph: content = said end
```

#### `cancel` {#ev-cancel}

```ref
alt: انصراف
css: oncancel
```

Runs on a `dialog` when the user asks to close it with Escape. It can be cancelled to keep the dialog open. A dialog closed by code does not send it.

```salam
said := "-"
asking := false
button: click = (): asking = true end content = "Open" end
dialog: open = asking cancel = (): said = "Escape was pressed" end paragraph: content = "Press Escape" end end
paragraph: content = said end
```

#### `close` {#ev-close}

```ref
alt: بسته شدن
css: onclose
```

Runs on a `dialog` after it has closed, by Escape or because the variable of `open` became false.

```salam
said := "-"
asking := false
button: click = (): asking = true end content = "Open" end
dialog: open = asking close = (): said = "The dialog closed" end button: click = (): asking = false end content = "Close" end end
paragraph: content = said end
```

#### `before match` {#ev-before-match}

```ref
alt: پیش از تطبیق
css: onbeforematch
```

Runs on an element with `hidden = "until-found"` just before the browser reveals it because find in page or a link to its id matched. A handler can open the section around it. Chrome fires the event but ignores the inline attribute, so register it from a `script` element with `addEventListener('beforematch', ...)`.

```salam
paragraph: id = "out" content = "Find the word below with Ctrl+F." end
box: id = "s" hidden = "until-found" content = "Hidden word: pomegranate" end
script: content = "document.getElementById('s').addEventListener('beforematch', function () { document.getElementById('out').textContent = 'Found it'; });" end
```

## Try it yourself {#practice}

- Make the task list refuse an empty task and show a red message under the field instead. Clear the message the next time the user types.
- Let the ball in the arrow example move with the keys W, A, S and D as well, using `e.code` so that it works on every layout.
- Add to the search box a line that says how many items match. Count them in a function that takes `query`.
- Write a sign up form that needs two passwords. Show a message while they differ, and turn the send button off with `disabled`.
