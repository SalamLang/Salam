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

Pressing a key sends `key down`. If you keep it pressed the browser sends `key down` again and again, with a property `repeat` set to true on the repeats. Letting go sends `key up`. An older third event, `key press`, fires only for keys that produce a character and is deprecated, so write new code with `key down` and `key up` and leave `key press` to old pages.

Key events go to the element that has focus: a text field the user clicked, a button reached with Tab, or an element with `tab index = 0`. They then bubble up to its ancestors, as clicks do, so a handler on a wrapper box hears the keys typed into everything inside it. You cannot put a handler on the page itself, so a shortcut works only while the focus is somewhere inside the element that carries the handler.

A handler that wants the event is a named function with one `i64` parameter, exactly as in the lesson on [mouse events](/learn/layout/events/mouse/). `dom.EventKey(e)` returns the key as text. Other properties are read from the event with `dom.GetStr` and `dom.GetBool`. The example shows the two most useful: `code` and `repeat`. Click the field and press different keys, hold one down, and watch the lines change.

{{example.web-keys-echo}}

`key` is what the key means right now: `a`, `A` with Shift held, `Enter`, `Escape`, `Tab`, `Backspace`, a space is the one-character string `" "`, and the arrows are `ArrowUp`, `ArrowDown`, `ArrowLeft` and `ArrowRight`. `code` is which physical key it is, such as `KeyA`, whatever the keyboard layout. Use `key` when the character matters and `code` when the position matters, as in games. Modifiers are the booleans `shiftKey`, `ctrlKey`, `altKey` and `metaKey` (Command on a Mac), read with `dom.GetBool(e, "ctrlKey")`.

> [!NOTE]
> With a Persian or any other non-Latin layout, `key` for the key labelled S is a Persian letter, not `s`, so `Ctrl+S` written as `key == "s"` never matches. For shortcuts compare `code` (`KeyS`), which does not change with the layout.

## Enter, Escape, arrows and shortcuts {#actions}

Most uses of key events are a small table: this key does that. The first one is a task list. Enter adds the text of the field as a new item, made with `dom.Create`, and empties the field. Escape only empties it. The handler checks that the field is not empty before it adds an item, with `dom.GetValue(field).len() > 0`.

{{example.web-keys-enter}}

The second moves a ball with the arrow keys. The box has `tab index = 0`, which makes it reachable with Tab and lets it have focus, so it receives the key events. Without that attribute a box never gets them. The handler ignores every other key by returning early, and for arrows it calls `dom.PreventDefault(e)`, because the browser would otherwise scroll the page. The position lives in two `mut` variables and is written into `left` and `top` through `dom.SetStyle`.

{{example.web-keys-arrows}}

The third reads modifier keys. A wrapper box around a text area listens to `key down` for everything typed inside. When Ctrl (or Command) is held and the key is S, the handler prevents the default, which would open the browser's own save dialog, and runs its own action. Always prevent the default of a shortcut you take over, and never take over one the user depends on, such as Ctrl+C or Ctrl+W.

{{example.web-keys-shortcut}}

## Focus and blur {#focus}

An element has focus when it is the one that receives the keys. `focus` runs when an element gains focus, by a click, by Tab or from a script, and `blur` when it loses it. Together they are the natural place for a hint that appears next to the field being filled, and for checking a field when the user leaves it. The first example does both: the hint changes with the field, and leaving the name field empty paints it red.

{{example.web-keys-focus}}

`focus` and `blur` do not bubble, so a handler on a wrapper never hears them from the fields inside. Their two siblings `focus in` and `focus out` do bubble, so one handler on a form section or a card can follow the focus of everything in it. They are also the way to style a whole group by what is inside it. The page language can do that too, with a `focus within:` block (see the lesson on states), and where it can you should use it.

{{example.web-keys-focusin}}

The group has one handler for each event. `focus in` sets the variable `active`, an `if` inside the box draws the blue border while it is true, and `focus out` clears it. When you press Tab from one field to the next, `focus out` and `focus in` arrive one right after the other, before the browser draws anything, so the border does not flash. Inside a `focus out` handler, `event.relatedTarget` is the element that will receive the focus next, if you ever need to tell leaving the group from moving inside it.

## Typing in a field: input, change and before input {#typing}

A text field has several events for the same act, and the difference is the moment. `input` fires after every change to the value: a typed letter, a deletion, a paste, a drop, an undo. `change` fires when the user is finished: when Enter is pressed in a one line field, or when the field loses focus after its value was changed. `before input` fires first, before the value changes, and its handler may call `preventDefault` to refuse the edit. Type into the field below and press Enter, then type some more and click away, and compare the two counters.

{{example.web-keys-input}}

A handler for `input` is what live features are made of. A character counter shows how much is left. Setting `maxlength` on the text area makes the browser stop typing at the limit, and the counter only has to show the length. It turns red near the end.

{{example.web-keys-counter}}

A search box filters a list on every keystroke. The handler reads the field, makes it lower case and goes through the items found by `dom.QueryAll`: a matching item gets `display` set to an empty string, which puts back its normal look, and the others get `none`. Empty text matches everything, so clearing the box brings all items back with no extra code.

{{example.web-keys-filter}}

The loop uses `dom.CountOf` for the number of items and `dom.ItemAt` for each one. `QueryAll` returns the elements that exist at that moment, so call it inside the handler, as here, and not once at the start, if items may be added later.

## Selecting text {#selecting}

Three events report selection. `select` fires on a text field when the user selects some of its text, and not for a plain caret move. `selection change` fires whenever the selection or the caret in the field changes, which is also when the caret moves. `select start` fires when a new selection begins in any element, even one that is not editable, and a handler can call `preventDefault` to forbid the selection. The positions are the properties `selectionStart` and `selectionEnd` of the field, read with `dom.GetNum`.

{{example.web-keys-select}}

Select with the mouse, or hold Shift and use the arrow keys. The lines under the text area show a count of characters and the caret position, and the yellow paragraph reports that a selection began in it. Support for `selection change` on a text field is newer than for the other two. A browser may send it only to the document, so test it in the browsers you care about.

## Submitting, resetting and form data {#submit}

A form sends `submit` when the user presses a submit button, or presses Enter in a field, and the browser's own checks have passed. Left alone, the browser then sends the fields to the server and loads the answer. A page that handles the form itself calls `dom.PreventDefault(e)` first and then reads the fields with `dom.GetValue`. Put the handler on the form, not on the button, because Enter in a field submits without clicking the button. The `reset` event fires when a reset button is pressed or the form is reset by script, just before the fields go back to their starting values.

{{example.web-keys-submit}}

> [!NOTE]
> Give your fields and buttons ids that differ from the names of your functions. Inside a form, the browser looks up a name among the form's fields and buttons first, so a button with `id = "send"` hides a function called `send` and the handler reports "is not a function".

The third form event is `form data`. It fires every time the browser builds the list of fields of a form, which a submit does, and so does a script that writes `new FormData(form)`. A handler gets `event.formData` and may add or change entries before they are used. The example adds a hidden field when the button builds the data.

{{example.web-keys-formdata}}

The button uses a short JavaScript string, because the `dom` helpers have no way to write `new`. The handler is a normal Salam function: `dom.GetProp(e, "formData")` gives the FormData object and `dom.CallS2` calls its `append` method with a name and a value.

## Checking fields: invalid {#validation}

HTML can check fields without a line of script: `required`, `type = "email"`, `min`, `max`, `pattern` and `maxlength` all take part. When the browser checks a field and it fails, the field gets an `invalid` event. A check runs when the form is submitted, and also when a script calls `checkValidity()` or `reportValidity()` on the form or on a field. The second one also shows the browser's bubble with the message. `invalid` does not bubble, so the handler goes on the field itself.

The handler below replaces the browser's message with its own by calling `setCustomValidity` on the field. It looks at the field's `validity` object to tell an empty field from a wrong one. The message stays on the field until you remove it, so another handler, on `input`, sets it back to an empty string every time the user types. If you forget that, the field stays invalid forever, even after the user fixes it.

{{example.web-keys-validate}}

> [!NOTE]
> Checks in the browser are help for the user, not protection. Anybody can send a request with any values, so the server must check everything again.

## Copy, cut and paste {#clipboard}

The three clipboard events fire when the user copies, cuts or pastes by keyboard or menu. They fire on the element that has the selection or the focus, and they bubble. `copy` and `cut` run before the browser does its part, so a handler can call `preventDefault` and put its own text on the clipboard with `clipboardData.setData`. `paste` gives the pasted content in `event.clipboardData`, and `getData("text")` is the plain text. A handler may prevent the default and insert a cleaned up version instead. A page cannot read the clipboard at any other time without the user's permission, and that is intended.

{{example.web-keys-clipboard}}

The paste handler passes the string to the page without touching it: `dom.CallS1` returns it as a JavaScript value, and `dom.SetProp` sets the `textContent` of the span with it. Select all in the box with Ctrl+A, then copy, cut and paste, and watch the counters and the last line.

## Details, popovers, dialogs and find in page {#elements}

Some elements open and close by themselves, and they have events for it. `toggle` fires on a `details` element after it opens or closes, and on an element with the `popover` attribute after it is shown or hidden. A popover event carries `newState`, which is the text `open` or `closed`. The event fires a moment after the change, not at the same time. `before toggle` fires first, can be cancelled, and exists for popovers (and, in newer browsers, for dialogs). The example below shows the state that is about to start, `newState`, before the popover changes, and the state it reached after.

{{example.web-keys-toggle}}

A `dialog` opened with `showModal()` is shown over the page and blocks everything behind it until it closes. `dom.Call0(dialog, "showModal")` opens it. When the user presses Escape the dialog sends `cancel`, which can be prevented to keep it open, and then it closes and sends `close`. A dialog closed by code, with `dom.CallS1(dialog, "close", "deleted")`, sends only `close`, and the text you passed is its `returnValue`.

{{example.web-keys-dialog}}

The last event is `before match`. An element with `hidden = "until-found"` is not drawn, but its text stays searchable. When the user finds it with the browser's find in page, or opens a link to its id, the browser shows it and sends `before match` just before. A handler can open the section around it, such as a closed accordion, so the match is visible. In the example, try Ctrl+F and look for pomegranate, or open the page with `#secret` at the end of its address. Not all browsers support it yet; in those the text simply stays hidden until a script shows it. Chrome does not run an inline `onbeforematch` attribute even though it fires the event, so this one event is registered from a `script` element with `addEventListener`, as the example does. The attribute `before match` is the spelling the standard defines, and where a browser honours it you can use it instead.

{{example.web-keys-match}}

## Reference: every keyboard and form event {#reference}

Each row gives the attribute, the HTML attribute it becomes and when it fires. The snippets are checked by the compiler. Events that need the event object itself use a JavaScript string in these small snippets. The snippet for `before match` uses a `script` element for the reason given in the last section.

#### `key down` {#ev-key-down}

```ref
alt: فشردن کلید
css: onkeydown
```

Runs when a key goes down on the focused element, and again for each repeat while the key is held (`repeat` is then true). `dom.EventKey(e)` is the key, such as `a`, `Enter` or `ArrowUp`.

```salam
input: key down = (): dom.SetText(dom.ById("out"), "A key went down") end placeholder = "Press a key here" end
paragraph: id = "out" content = "-" end
```

#### `key up` {#ev-key-up}

```ref
alt: رها کردن کلید
css: onkeyup
```

Runs when the key comes back up. There is exactly one `key up` for each press, however long the key was held.

```salam
input: key up = (): dom.SetText(dom.ById("out"), "A key came up") end placeholder = "Press and release a key" end
paragraph: id = "out" content = "-" end
```

#### `key press` {#ev-key-press}

```ref
alt: فشار کلید
css: onkeypress
```

Deprecated. Fires after `key down` for keys that produce a character, and not for Escape or the arrows. Use `key down` in new code.

```salam
input: key press = (): dom.SetText(dom.ById("out"), "A character key was pressed") end placeholder = "Type a letter" end
paragraph: id = "out" content = "-" end
```

#### `focus` {#ev-focus}

```ref
alt: فوکوس
css: onfocus
```

Runs when the element gains focus, by a click, the Tab key or a script. It does not bubble; `focus in` is the bubbling version.

```salam
input: focus = (): dom.SetText(dom.ById("out"), "The field has focus") end placeholder = "Click or Tab into me" end
paragraph: id = "out" content = "-" end
```

#### `blur` {#ev-blur}

```ref
alt: از دست رفتن فوکوس
css: onblur
```

Runs when the element loses focus. A good moment to check what the user typed. It does not bubble.

```salam
input: blur = (): dom.SetText(dom.ById("out"), "The field lost focus") end placeholder = "Click in, then click away" end
paragraph: id = "out" content = "-" end
```

#### `focus in` {#ev-focus-in}

```ref
alt: ورود فوکوس
css: onfocusin
```

Like `focus`, but it bubbles, so one handler on a group hears the focus of every field inside.

```salam
box: focus in = (): dom.SetText(dom.ById("out"), "Focus is inside the group") end input: placeholder = "First" end input: placeholder = "Second" end end
paragraph: id = "out" content = "-" end
```

#### `focus out` {#ev-focus-out}

```ref
alt: خروج فوکوس
css: onfocusout
```

Like `blur`, but it bubbles. `event.relatedTarget` is the element receiving the focus next, which lets you tell leaving the group from moving inside it.

```salam
box: focus out = (): dom.SetText(dom.ById("out"), "Focus left a field of the group") end input: placeholder = "First" end input: placeholder = "Second" end end
paragraph: id = "out" content = "-" end
```

#### `input` {#ev-input}

```ref
alt: ورودی
css: oninput
```

Runs after every change to the value of a field: typing, deleting, pasting, dropping, undoing. The right event for live features such as counters and filters.

```salam
input: input = (): dom.SetText(dom.ById("out"), "You typed " + dom.GetValue(dom.ById("box")).len() + " characters") end id = "box" placeholder = "Type here" end
paragraph: id = "out" content = "-" end
```

#### `before input` {#ev-before-input}

```ref
alt: پیش از ورودی
css: onbeforeinput
```

Runs before the value changes and can be cancelled, which refuses the edit. `event.data` holds the text about to be inserted.

```salam
input: before input = "if (event.data === ' ') { event.preventDefault(); }" placeholder = "No spaces allowed" end
```

#### `change` {#ev-change}

```ref
alt: تغییر
css: onchange
```

Runs when the user has finished a change: Enter in a one line field, or the field losing focus after its value changed. For checkboxes, radio buttons and lists it runs at once.

```salam
input: change = (): dom.SetText(dom.ById("out"), "The value was committed") end placeholder = "Type, then click away" end
paragraph: id = "out" content = "-" end
```

#### `select` {#ev-select}

```ref
alt: انتخاب
css: onselect
```

Runs on a text field when the user selects some of its text. The range is in the properties `selectionStart` and `selectionEnd`.

```salam
input: select = (): dom.SetText(dom.ById("out"), "Some text was selected") end value = "Select part of this text" end
paragraph: id = "out" content = "-" end
```

#### `selection change` {#ev-selection-change}

```ref
alt: تغییر انتخاب
css: onselectionchange
```

Runs when the selection or the caret changes in a text field. Support on the field itself is newer; some browsers send it only to the document.

```salam
input: type = "textarea" selection change = (): dom.SetText(dom.ById("out"), "The caret moved") end content = "Click inside this text" end
paragraph: id = "out" content = "-" end
```

#### `select start` {#ev-select-start}

```ref
alt: شروع انتخاب
css: onselectstart
```

Runs when the user starts a new selection, in any element, editable or not. It can be cancelled to forbid selecting.

```salam
paragraph: select start = (): dom.SetText(dom.ById("out"), "A selection began") end content = "Select some of this text." end
paragraph: id = "out" content = "-" end
```

#### `submit` {#ev-submit}

```ref
alt: ارسال
css: onsubmit
```

Runs when a form is submitted by its submit button or by Enter in a field, after the browser's checks passed. Call `dom.PreventDefault(e)` to stop the browser from sending the form and loading a new page.

```salam
form: submit = "event.preventDefault(); document.getElementById('out').textContent = 'Sent: ' + this.elements.name.value" input: name = "name" value = "Sara" end button: content = "Send" end end
paragraph: id = "out" content = "-" end
```

#### `reset` {#ev-reset}

```ref
alt: بازنشانی
css: onreset
```

Runs when the form is reset, by a reset button or by `form.reset()`, just before the fields go back to their starting values. It can be cancelled.

```salam
form: reset = (): dom.SetText(dom.ById("out"), "The form was reset") end input: value = "Change me" end button: type = "reset" content = "Reset" end end
paragraph: id = "out" content = "-" end
```

#### `invalid` {#ev-invalid}

```ref
alt: نامعتبر
css: oninvalid
```

Runs on a field that fails the browser's checks (`required`, `type = "email"`, `pattern`, ...) when the form is submitted or when `checkValidity()` or `reportValidity()` is called. It does not bubble, so it goes on the field.

```salam
form: input: required = true invalid = (): dom.SetText(dom.ById("out"), "This field is required") end placeholder = "Required" end button: type = "button" click = "this.form.reportValidity()" content = "Check" end end
paragraph: id = "out" content = "-" end
```

#### `form data` {#ev-form-data}

```ref
alt: داده فرم
css: onformdata
```

Runs on a form each time the browser builds its field list: on a submit, and on `new FormData(form)`. `event.formData` may be changed before it is used.

```salam
form: id = "f" form data = (): dom.SetText(dom.ById("out"), "The form data was built") end input: name = "q" value = "x" end button: type = "button" click = "new FormData(document.getElementById('f'))" content = "Build" end end
paragraph: id = "out" content = "-" end
```

#### `copy` {#ev-copy}

```ref
alt: رونوشت
css: oncopy
```

Runs when the user copies. A handler may call `preventDefault` and set its own text on the clipboard with `clipboardData.setData`.

```salam
input: copy = (): dom.SetText(dom.ById("out"), "Copied") end value = "Select me and press Ctrl+C" end
paragraph: id = "out" content = "-" end
```

#### `cut` {#ev-cut}

```ref
alt: برش
css: oncut
```

Runs when the user cuts the selection, before the text is removed.

```salam
input: cut = (): dom.SetText(dom.ById("out"), "Cut") end value = "Select me and press Ctrl+X" end
paragraph: id = "out" content = "-" end
```

#### `paste` {#ev-paste}

```ref
alt: چسباندن
css: onpaste
```

Runs when the user pastes, before the text is inserted. `event.clipboardData.getData('text')` is the pasted text.

```salam
input: paste = (): dom.SetText(dom.ById("out"), "Pasted") end placeholder = "Press Ctrl+V here" end
paragraph: id = "out" content = "-" end
```

#### `toggle` {#ev-toggle}

```ref
alt: تغییر حالت
css: ontoggle
```

Runs after a `details` element opens or closes, and after a popover is shown or hidden (`newState` is `open` or `closed`). It fires a moment after the change.

```salam
details: toggle = (): dom.SetText(dom.ById("out"), "The details changed") end summary: content = "More" end paragraph: content = "Hidden text" end end
paragraph: id = "out" content = "-" end
```

#### `before toggle` {#ev-before-toggle}

```ref
alt: پیش از تغییر حالت
css: onbeforetoggle
```

Runs just before a popover (and, in newer browsers, a dialog) opens or closes, and can be cancelled. `event.newState` is the state about to start.

```salam
button: popover target = "tip" content = "Show" end
box: id = "tip" popover = "auto" before toggle = (): dom.SetText(dom.ById("out"), "About to change") end content = "A popover" end
paragraph: id = "out" content = "-" end
```

#### `cancel` {#ev-cancel}

```ref
alt: انصراف
css: oncancel
```

Runs on a `dialog` when the user asks to close it with Escape. It can be cancelled to keep the dialog open. A dialog closed by code does not send it.

```salam
button: click = "document.getElementById('d').showModal()" content = "Open" end
dialog: id = "d" cancel = (): dom.SetText(dom.ById("out"), "Escape was pressed") end paragraph: content = "Press Escape" end end
paragraph: id = "out" content = "-" end
```

#### `close` {#ev-close}

```ref
alt: بسته شدن
css: onclose
```

Runs on a `dialog` after it has closed, by Escape, by `close()` or by a form with `method = "dialog"`. Its `returnValue` is the text passed to `close()`.

```salam
button: click = "document.getElementById('d').showModal()" content = "Open" end
dialog: id = "d" close = (): dom.SetText(dom.ById("out"), "The dialog closed") end button: click = "this.parentNode.close('ok')" content = "Close" end end
paragraph: id = "out" content = "-" end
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
- Let the ball in the arrow example move with the keys W, A, S and D as well, using `code` so that it works on every layout.
- Add to the search box a line that says how many items match. Update it from the same handler.
- Write a sign up form that needs two passwords. On `input` in either field, compare them and use `setCustomValidity` so that the form cannot be sent while they differ.
