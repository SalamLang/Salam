---
title: Forms
part: Web pages
summary: Forms and every form control: labels, all the input types, validation, text areas, checkboxes, radio buttons, lists, buttons, output, progress and meters, files, and handling a submit in code
seo_title: HTML forms in Salam: inputs, labels, validation, buttons and lists | Salam course
description: Building forms in Salam's page language: form, label, every input type (text, email, number, date, color, range, file, checkbox, radio and the Jalali date), validation attributes, text area, select, option group, data list, field set, buttons, output, progress and meter, with a live example for each and a reference of every attribute.
keywords:
lead: A form is how a page listens. This lesson covers every form element and every input type, the attributes that make the browser check what was typed, and how to read the values in your own code. Each idea has a live example, and the examples that react to the visitor really work in the preview.
---

## The form and the submit {#form}

A `form` holds controls and knows where to send them. `action` is the address that receives the data and `method` is how it travels: `get` puts the data into the address and suits searches, `post` puts it into the body of the request and is the right choice for everything that changes something or is private. When the form has a file input, add `enctype = "multipart/form-data"`. The other form attributes are in the reference below: `autocomplete`, `novalidate`, `target`, `rel`, `accept charset` and `name`.

A real send would leave the page, and the previews in this lesson must stay on it. So the example gives the form a `submit` handler, a function that runs when the form is about to be sent. The browser runs its checks first. If a field does not pass, it shows its message at the first bad one and your function is not called. When all of them pass, the function receives the event as `e: ui.Event` from the package `gui.ui`, and `e.Prevent()` stops the default action, which is sending the form.

You do not have to fetch the values. `bind = name` ties a field to a variable in both directions: the variable always holds what is in the box, and giving the variable a new text changes the box. By the time the form is sent, `name` and `mail` are already filled in.

{{example.web-forms-signup}}

Leave the fields empty and press Join: the browser shows its message and nothing else happens, because the handler was not called. Write something that is not an address in the Email field and it refuses again. Only a complete form reaches the handler, which is why you can trust the values inside it, at least as far as the browser checks go.

> [!NOTE]
> Browser checks are for the visitor's comfort, not for security. Anyone can send a request without your page. Whatever your server receives has to be checked on the server again.

## Labels {#labels}

Every control needs a `label`. Connect them in one of two ways. Give the control an `id` and write the same id in `for` of the label, as the sign up example does: Salam checks at compile time that an element with that id exists, so a typo cannot silently break the link. Or put the control inside the label, as the pizza example further down does, and no `for` is needed. Either way a click on the label text focuses the control or ticks the checkbox, and a screen reader reads the label when the control gets the focus.

The `placeholder` attribute is not a label. It is a hint in the empty box, it vanishes when the visitor types and many people find the grey text hard to read. Use it for an example of the format, and keep the label.

## Input types {#types}

`input` is one element with many faces. Its `type` decides the face, the keyboard a phone shows, and what the browser checks. Without a type it is a text box. The table lists every type that Salam names, with its Persian name, which you use in Persian files.

| Type          | Persian    | What the visitor gets                                                           | What the browser checks                                                         |
| ------------- | ---------- | ------------------------------------------------------------------------------- | ------------------------------------------------------------------------------- |
| `text`        | متن        | A one line box.                                                                 | Only `minlength`, `maxlength` and `pattern`.                                    |
| `password`    | گذرواژه    | A box that hides the characters.                                                | The same as text. Set `autocomplete` to `current-password` or `new-password`.   |
| `email`       | ایمیل      | A box and a phone keyboard with the @ key.                                      | The value looks like `name@host`. With `multiple` it is a comma separated list. |
| `number`      | عدد        | A box with up and down arrows and a number keyboard.                            | It is a number, within `min` and `max`, on the `step` grid.                     |
| `tel`         | تلفن       | A box and the phone keypad.                                                     | Nothing, because numbers differ so much. Add a `pattern`.                       |
| `url`         | نشانی      | A box and a keyboard with slash and dot.                                        | A full address with a scheme, such as `https://`.                               |
| `search`      | جستجو      | A box, often with a clear button and a search key on the keyboard.              | Nothing.                                                                        |
| `checkbox`    | تیک        | A square that is on or off.                                                     | With `required` it has to be ticked. Sent only when ticked.                     |
| `radio`       | رادیویی    | A round dot. Controls with the same `name` form a group of which one is chosen. | With `required` one of the group must be chosen.                                |
| `submit`      | ارسال      | A button that sends the form. `value` is its label.                             | Runs the checks of all the other fields.                                        |
| `button`      | دکمه       | A button that does nothing until you give it a `click` handler.                 | Nothing.                                                                        |
| `reset`       | بازنشانی   | A button that puts every field back to its starting value.                      | Nothing.                                                                        |
| `date`        | تاریخ      | A calendar picker. The value is written `2026-10-26`.                           | A real date, within `min` and `max`.                                            |
| `time`        | زمان       | A time picker. The value is written `14:30`.                                    | A real time, within `min` and `max`.                                            |
| `color`       | رنگ ورودی  | A colour picker. The value is written `#ff8800`.                                | Nothing. It always has a colour.                                                |
| `range`       | بازه       | A slider between `min` and `max`.                                               | Nothing. It always has a value.                                                 |
| `file`        | پرونده     | A button that opens the file chooser. `accept` and `multiple` shape it.         | With `required` a file must be chosen.                                          |
| `hidden`      | پنهان      | Nothing. It sends a value the visitor does not see.                             | Nothing. Do not trust the value: the visitor can change it.                     |
| `textarea`    | ناحیه متن  | A multi line box. It makes a `<textarea>`; see the section on longer text.      | The attributes of a input: type = "textarea" `rows`, `cols`, `wrap`.            |
| `jalali date` | تاریخ شمسی | A box that writes Persian digits and slashes by itself.                         | A real Jalali date. See the section on it below.                                |

Other HTML types, such as `datetime-local`, `month`, `week` and `image`, are not in Salam's list but you can write them as quoted strings, for example `type = "month"`. The `image` type is a submit button drawn as a picture, and it uses `url` for the picture, `alt` for its text and `width` and `height`.

{{example.web-forms-types}}

The form above is a grid with two columns, set with `layout = "grid"` and `columns`, so that every label stands to the left of its control. `gap` is the space between rows and columns. Open it on a phone and each control brings its own keyboard.

## Letting the browser check {#validation}

Most of the checking comes from attributes on the control. `required` forbids an empty value. `minlength` and `maxlength` bound the number of characters, and `pattern` takes a regular expression that the whole value must match. For numbers and dates, `min`, `max` and `step` set the range and the grid of allowed values. `size` only changes how wide a text box looks, and does not check anything. `readonly` keeps a value from being edited but still sends it, while `disabled` also keeps it from being sent. `autofocus` puts the cursor in a field when the page opens, `multiple` allows several files or addresses, and `autocomplete` tells the browser what the field holds so that it can offer the saved value.

Besides the message that the browser shows, you can write your own while the visitor is still typing. An `input` handler runs on every keystroke, and when it has one text parameter, as in `(v: str)`, it receives what is in the field now. In the example it passes that text to a function that returns the message: first for an empty value, then for a name that is too short or has other characters, and for an age outside the range. The result goes into the variable that the paragraph under the field shows.

{{example.web-forms-validate}}

The red border is `invalid border`. A style property with `invalid` in front of it applies as long as the value does not pass the browser's checks. That starts when the page opens, so an empty required field is red before the visitor has done anything. For a calmer form, set a variable to true in the `blur` handler of the field and choose the `border color` from that variable.

> [!NOTE]
> The attributes and your own function are two separate checks. The attributes decide whether the form may be sent, and the function only chooses the text. Keep the same limits in both, or the visitor reads "Looks good" on a field that the browser refuses.

## Longer text {#text}

For text that may take several lines use an `input` with `type = "textarea"`. It has `rows` and `cols` for its starting size, `maxlength` and `minlength` for the length, and `wrap`: with `soft` long lines only wrap on the screen, with `hard` the line breaks are also put into the text that is sent, which needs `cols`. The text between the tags in HTML is the starting text, and in Salam it is `content`. The old `text area` element still works for one more release and reports a warning that tells you to write the `input` instead.

A counter that tells the visitor how many characters are left is a small kindness when you set a limit. In the example `bind` keeps the text in a variable, and the line under the box is calculated from it, so it follows every keystroke. `str.CodePoints(bio).Len()` counts characters. `bio.Len()` counts bytes, which is the same for English letters but not for Persian text, where a letter takes two.

{{example.web-forms-textarea}}

## Checkboxes, radio buttons and groups {#choices}

A `checkbox` is a yes or no. Several checkboxes with the same `name` are sent as a list of the ticked ones. A `radio` is one choice out of a set: all radio buttons that share a `name` belong together and the browser keeps one of them ticked. `value` is the text that is sent when the control is chosen, and `checked` chooses it from the start. In code, `bind` on a checkbox takes a variable that is true or false. For radio buttons keep the chosen value in one variable: each button has `checked = size == "large"` with its own value, and a `change` handler that stores the value it receives.

Wrap a related set in a `field set` with a `legend`. A sighted visitor sees a box with a title. A screen reader announces the legend as the question when the visitor enters the group, and then reads each option, which a bare row of radio buttons cannot do. In the example the line under the form is made from three variables, so it changes with every click.

{{example.web-forms-choices}}

A `field set` can also be switched off in one go: `disabled` on the set disables every control inside. In the next example the checkbox is bound to the variable `same`, and the second group has `disabled = same`. What was typed in it stays there.

{{example.web-forms-fieldset}}

## Choosing from a list {#lists}

`select` is a drop-down list, and `option` is each line of it. The visitor sees the text of the option, and the form sends its `value`, so give a short code that your server understands. `selected` picks the starting option and `disabled` greys one out: a first line that is disabled and selected makes a good prompt, such as Choose a city. `option group` puts a heading over several options and needs a `label`. `multiple` turns the list into a box where several lines can be chosen, and `size` says how many lines are visible. The `change` handler receives the `value` of the chosen option.

{{example.web-forms-select}}

When the visitor should also be allowed to type something that is not in your list, use a `data list`. It is a list of suggestions that has no look of its own. Give it an `id` and name it in the `list` attribute of a text input: the browser then offers the matching suggestions while the visitor types.

{{example.web-forms-datalist}}

## Buttons {#buttons}

A `button` has a `type`. A `submit` button sends the form, a `reset` button puts all fields back, and a `button` button does nothing until a script gives it something to do. Inside a form a button without a type is a submit button, which is how many forms get sent by accident: always write the type.

A submit button with a `name` and a `value` tells you which one was pressed, so one form can have Save and Delete. The buttons can also override the form for one press: `form action`, `form method`, `form enctype`, `form target` and `form novalidate` replace the form's own attribute. A Save draft button with `form novalidate` sends a half filled form. With `form = "id"` a button may stand outside the form it belongs to. In the example three buttons share one `click` handler, and `e.value` is the `value` of the button that was pressed. The `click` of a button runs before the `submit` of its form, so in a form with a `submit` handler you can store the value in a variable on the click and read it there. The reset button below the form belongs to it through `form = "note"`.

{{example.web-forms-buttons}}

Two more groups of attributes belong to buttons. `popover target` and `popover target action` show or hide an element that has the `popover` attribute, with no code. `command` and `commandfor` give a command such as `show-modal` to a `dialog`. Both are newer, so check the browsers your visitors use.

## Showing results {#feedback}

Three elements show values instead of asking for them. `output` holds a result, like the number beside a slider; its `for` lists the controls it is calculated from, and Salam checks the IDs. `progress` is a bar for how much of a job is done, with `value` out of `max`. `meter` shows a value on a known scale, and `low`, `high` and `optimum` tell the browser which part of the scale is good: the bar turns green, yellow or red.

{{example.web-forms-gauges}}

Drag the slider and all three change, because all of them show the same variable `level`. The `input` handler of the slider receives a text, and `v.ToInt()` turns it into a number. `progress` and `meter` look alike and mean different things. A task that is going to finish is a progress. A reading that goes up and down, such as battery charge, is a meter.

## Files {#files}

A `file` input opens the file chooser. `accept` filters what it offers, with MIME types such as `image/png`, wildcards such as `image/*` and extensions such as `.pdf`. It is a convenience: a visitor can still pick another file, so check the type on the server. `multiple` allows several files. A form that sends files must be a `post` form with `enctype = "multipart/form-data"`. In the `change` handler, `files.EventFiles()` from the package `device.files` is the list of chosen files, and each one has a `name`, a `mime` type and a `size` in bytes.

{{example.web-forms-file}}

## The Jalali date {#jalali}

Salam has an input type of its own for Persian dates, `jalali date` (in Persian files `تاریخ شمسی`). It is a text box that types Persian digits whatever keyboard the visitor has, adds the slashes, and tells the browser the date is invalid when the month or the day does not exist, which also respects leap years. Latin and Arabic digits that the visitor pastes are converted. The box shows the digits `۱۴۰۵/۰۸/۰۴`, and the `change` handler receives the same text. In the example `str.ToEnglishDigits` turns it into `1405/08/04`, which is easier to store and compare.

{{example.web-forms-jalali}}

> [!NOTE]
> The value that a real form send puts on the wire is the text as the box shows it, with Persian digits. Convert it on the server with `str.ToEnglishDigits`, as the example does in the page.

## Reference: every form element {#reference}

Each element is shown with an example, and the attributes that belong only to that element are listed under it. The attributes that every element has are in [the lesson on the head and global attributes](/learn/layout/page/head/), and the events, such as `submit`, `input` and `change`, are in [the lesson on keys and form events](/learn/layout/events/keys-forms/). The examples are checked by the compiler, so you can paste any of them into a `page:` block. Persian names work in any file, and the Persian lessons use them.

### `form` _(Persian: `فرم`; HTML: `<form>`)_ {#el-form}

A form collects what the visitor types or picks and sends it to an address. Inputs, buttons and the other form controls go inside it. A form can also run code instead of sending: write a `submit` handler that calls `e.Prevent()` and uses the variables bound to the fields, as the sign up example does. Forms cannot be nested.

```salam
form: action = "/search" method = "get"
    label: for = "q" content = "Search" end
    input: id = "q" name = "q" type = "search" end
    button: type = "submit" content = "Go" end
end
```

#### `name` {#at-form-name}

```ref
alt: نام
accepts: [string]
```

A name for the form, so that scripts and the browser can find it among the forms of the page. It is not sent to the server.

```salam
form: name = "login"
    input: name = "user" placeholder = "User" end
end
```

#### `target` {#at-form-target}

```ref
alt: هدف
accepts: [enum: target]
```

Where the answer of the server is shown: `same` (the current window, the default), `new` (a new window or tab), `parent` or `top` for pages inside frames. The HTML names `_self`, `_blank`, `_parent` and `_top` work too.

```salam
form: action = "/report" target = "new"
    button: type = "submit" content = "Open the report" end
end
```

#### `rel` {#at-form-rel}

```ref
alt: رابطه
accepts: [token (list)]
```

Says how the target page relates to this one, as a list of words separated by spaces. With `target = "new"` write `noopener`, so that the new page cannot reach back into yours.

```salam
form: action = "/pay" target = "new" rel = "noopener noreferrer"
    button: type = "submit" content = "Pay" end
end
```

#### `autocomplete` {#at-form-autocomplete}

```ref
alt: تکمیل خودکار
accepts: [string]
```

`on` lets the browser fill the fields from what it remembers, `off` asks it not to. The default is `on`. Each field can override the form with its own `autocomplete`.

```salam
form: autocomplete = "off"
    input: name = "code" placeholder = "One use code" end
end
```

#### `action` {#at-form-action}

```ref
alt: مقصد ارسال
accepts: [url]
```

The address that receives the data when the form is sent. Without it the form is sent to the address of the page itself.

```salam
form: action = "/subscribe" method = "post"
    input: type = "email" name = "mail" end
    button: type = "submit" content = "Subscribe" end
end
```

#### `method` {#at-form-method}

```ref
alt: روش
accepts: [enum: form_method]
```

How the data travels. `get` puts it in the address, which suits searches because the result can be bookmarked. `post` puts it in the body of the request, which is right for anything that changes data or is private. `dialog` sends nothing and just closes the dialog that holds the form.

```salam
form: action = "/login" method = "post"
    input: type = "password" name = "secret" end
    button: type = "submit" content = "Log in" end
end
```

#### `enctype` {#at-form-enctype}

```ref
alt: رمزگذاری
accepts: [enum: form_enctype]
```

How a `post` form packs its data. The default `application/x-www-form-urlencoded` is right for text. Choose `multipart/form-data` when the form has a file input, and `text/plain` only for debugging.

```salam
form: method = "post" enctype = "multipart/form-data"
    input: type = "file" name = "photo" end
    button: type = "submit" content = "Upload" end
end
```

#### `novalidate` {#at-form-novalidate}

```ref
alt: بدون اعتبارسنجی
accepts: [bool]
```

A boolean. When it is true the browser does not check `required`, `pattern` and the other rules when the form is sent. Use it when you validate in your own code.

```salam
form: novalidate = true
    input: name = "mail" type = "email" required = true end
    button: type = "submit" content = "Send anyway" end
end
```

#### `accept charset` {#at-form-accept-charset}

```ref
alt: نویسه‌گان پذیرفته
accepts: [charset]
```

The text encodings the server accepts, separated by spaces. The default is the encoding of the page, and since pages are UTF-8 you rarely need it.

```salam
form: accept charset = "UTF-8"
    input: name = "word" placeholder = "Any word" end
end
```

### `input` _(Persian: `ورودی`; HTML: `<input>`)_ {#el-input}

A single form control. Its `type` decides what it is: a text box, a checkbox, a colour picker, a button and so on, 20 kinds in all that Salam names (see the table in the lesson). It has no content and no children. Give it a `name`, because a control without a name is not sent, and a `label`, because a control without a label is a puzzle for a screen reader.

```salam
label: for = "city" content = "City" end
input: id = "city" name = "city" placeholder = "Oslo" end
```

Void element, it cannot have children

#### `width` {#at-input-width}

```ref
alt: عرض
accepts: [ulength]
```

The width in pixels. It only has an effect on `type = "image"`. For every other kind use the CSS `width`.

```salam
input: type = "image" url = "go.png" alt = "Go" width = 80 end
```

#### `height` {#at-input-height}

```ref
alt: ارتفاع
accepts: [ulength]
```

The height in pixels. Like `width` it only matters for `type = "image"`.

```salam
input: type = "image" url = "go.png" alt = "Go" height = 40 end
```

#### `type` {#at-input-type}

```ref
alt: نوع
accepts: [enum: input_type]
```

The kind of control. The names Salam knows are `text` (the default), `password`, `email`, `number`, `tel`, `url`, `search`, `checkbox`, `radio`, `submit`, `button`, `reset`, `date`, `time`, `color`, `range`, `file`, `hidden`, `textarea` and `jalali date`. Other HTML types, such as `datetime-local`, `month`, `week` and `image`, can be written as quoted strings.

```salam
input: type = "range" min = 0 max = 10 value = 5 end
```

#### `name` {#at-input-name}

```ref
alt: نام
accepts: [string]
```

The key under which the value is sent. Several radio buttons with the same name form one group, and the browser lets only one of them be checked. A control without a name is not sent at all.

```salam
input: name = "email" type = "email" end
```

#### `value` {#at-input-value}

```ref
alt: مقدار
accepts: [string]
```

The starting value of the field, and what is sent. For a checkbox or a radio button it is the text that is sent when the box is checked. For buttons it is the label.

```salam
input: name = "nick" value = "guest" end
```

#### `placeholder` {#at-input-placeholder}

```ref
alt: جانگهدار
accepts: [string]
```

A short hint shown inside an empty field and gone when the visitor starts typing. It is not a label: it disappears, it is often low in contrast, and not all screen readers read it. Use a `label` for the name and the placeholder for an example.

```salam
input: name = "phone" type = "tel" placeholder = "0912 345 6789" end
```

#### `required` {#at-input-required}

```ref
alt: الزامی
accepts: [bool]
```

A boolean. The form cannot be sent while the field is empty (or, for a checkbox, unchecked), and the browser says so. It also sets the `:required` state for CSS.

```salam
input: name = "name" required = true placeholder = "Required" end
```

#### `checked` {#at-input-checked}

```ref
alt: تیک خورده
accepts: [bool]
```

A boolean for checkboxes and radio buttons: whether the control starts checked. To follow it later in code, use `bind` on a checkbox and a `change` handler on a radio button.

```salam
input: type = "checkbox" name = "news" checked = true end
```

#### `disabled` {#at-input-disabled}

```ref
alt: غیرفعال
accepts: [bool]
```

A boolean. A disabled control cannot be focused or changed, is drawn greyed out and is not sent with the form. If you want a field that is only unchangeable but still sent, use `readonly`.

```salam
input: name = "plan" value = "Free" disabled = true end
```

#### `url` {#at-input-url}

```ref
alt: نشانی
accepts: [url]
```

The address of the picture of an `image` button. It is written `src` in HTML. Add `alt` too.

```salam
input: type = "image" url = "send.png" alt = "Send" end
```

#### `form` {#at-input-form}

```ref
alt: فرم
accepts: [idref]
```

The id of the form this control belongs to. It lets a control stand outside its form in the page, or be part of a form far away.

```salam
form: id = "signup" end
input: name = "mail" type = "email" form = "signup" end
```

#### `multiple` {#at-input-multiple}

```ref
alt: چندتایی
accepts: [bool]
```

A boolean for `file` and `email`: the visitor may choose several files, or write several addresses separated by commas.

```salam
input: type = "file" name = "docs" multiple = true end
```

#### `size` {#at-input-size}

```ref
alt: اندازه
accepts: [uint]
```

The visible width of a text box, counted in characters. It does not limit what can be typed (that is `maxlength`). For real layout use CSS `width`.

```salam
input: name = "zip" size = 6 placeholder = "12345" end
```

#### `autofocus` {#at-input-autofocus}

```ref
alt: تمرکز خودکار
accepts: [bool]
```

A boolean. The control gets the keyboard focus when the page opens. Use it on one field only, and only where the visitor expects it, such as a search page.

```salam
input: type = "search" name = "q" autofocus = true end
```

#### `autocomplete` {#at-input-autocomplete}

```ref
alt: تکمیل خودکار
accepts: [string]
```

Tells the browser what the field holds so it can fill it in. Use the standard words: `name`, `email`, `tel`, `username`, `current-password`, `new-password`, `one-time-code`, `postal-code`, or `off`. Password managers depend on these.

```salam
input: type = "password" name = "pw" autocomplete = "new-password" end
```

#### `maxlength` {#at-input-maxlength}

```ref
alt: بیشینه طول
accepts: [uint]
```

A whole number. The most characters the visitor can type. The browser stops them at that point, so tell them the limit in the label or a counter.

```salam
input: name = "tag" maxlength = 12 placeholder = "12 characters at most" end
```

#### `minlength` {#at-input-minlength}

```ref
alt: کمینه طول
accepts: [uint]
```

A whole number. The fewest characters that are accepted. A shorter value that the visitor typed makes the field invalid, and the form is not sent. An empty field is allowed unless it is also `required`.

```salam
input: name = "user" minlength = 3 placeholder = "3 characters or more" end
```

#### `readonly` {#at-input-readonly}

```ref
alt: فقط خواندنی
accepts: [bool]
```

A boolean. The visitor can select and copy the text but not change it, and it is still sent with the form. Compare `disabled`.

```salam
input: name = "id" value = "A-1042" readonly = true end
```

#### `dirname` {#at-input-dirname}

```ref
alt: نام جهت
accepts: [token]
```

The name of an extra field that carries the text direction (`ltr` or `rtl`) of what was typed. Useful when you store text in several languages. The usual name is the field name plus `.dir`.

```salam
input: name = "comment" dirname = "comment.dir" end
```

#### `accept` {#at-input-accept}

```ref
alt: پذیرش
accepts: [string (list)]
```

For `file`: the kinds of files the dialog offers, as a list of MIME types such as `image/png`, wildcards such as `image/*`, or extensions such as `.pdf`. It is a hint for the visitor, not a check, so verify files on the server.

```salam
input: type = "file" name = "doc" accept = "application/pdf, .docx" end
```

#### `form action` {#at-input-form-action}

```ref
alt: مقصد ارسال فرم
accepts: [url]
```

On a submit button or an image button: sends the form to a different address than the form's own `action`, only when this button is used.

```salam
form: action = "/save"
    input: type = "submit" value = "Save" end
    input: type = "submit" value = "Save and close" form action = "/save-close" end
end
```

#### `form method` {#at-input-form-method}

```ref
alt: روش فرم
accepts: [enum: form_method]
```

On a submit button: overrides the form's `method` for this button only, with `get`, `post` or `dialog`.

```salam
form: action = "/find" method = "post"
    input: type = "submit" value = "Search" form method = "get" end
end
```

#### `form enctype` {#at-input-form-enctype}

```ref
alt: رمزگذاری فرم
accepts: [enum: form_enctype]
```

On a submit button: overrides the form's `enctype` for this button only.

```salam
form: method = "post"
    input: type = "submit" value = "Upload" form enctype = "multipart/form-data" end
end
```

#### `form novalidate` {#at-input-form-novalidate}

```ref
alt: بدون اعتبارسنجی فرم
accepts: [bool]
```

On a submit button: skips the browser's checks when this button is used. The classic use is a Save draft button next to a Send button.

```salam
form:
    input: name = "title" required = true end
    input: type = "submit" value = "Save draft" form novalidate = true end
end
```

#### `form target` {#at-input-form-target}

```ref
alt: هدف فرم
accepts: [enum: target]
```

On a submit button: shows the answer in a different window than the form's `target` says, for this button only.

```salam
form: action = "/print"
    input: type = "submit" value = "Preview" form target = "new" end
end
```

#### `list` {#at-input-list}

```ref
alt: فهرست پیشنهادها
accepts: [idref]
```

The id of a `data list` whose options are offered as suggestions while the visitor types. The visitor may still type something else. Salam checks that the id exists.

```salam
input: name = "fruit" list = "fruits" end
data list: id = "fruits"
    option: value = "Apple" end
    option: value = "Plum" end
end
```

#### `max` {#at-input-max}

```ref
alt: بیشینه
accepts: [string]
```

The largest accepted value for `number`, `range`, `date` and `time`. For dates write it as text: `2026-12-31`.

```salam
input: type = "number" name = "qty" max = 10 end
```

#### `min` {#at-input-min}

```ref
alt: کمینه
accepts: [string]
```

The smallest accepted value for `number`, `range`, `date` and `time`.

```salam
input: type = "number" name = "age" min = 18 end
```

#### `pattern` {#at-input-pattern}

```ref
alt: الگو
accepts: [string]
```

A regular expression the whole value must match, for text, search, tel, url, email and password. Describe the rule in a `title` or next to the field, since the browser's own message is generic.

```salam
input: name = "zip" pattern = "[0-9]{5}" title = "Five digits" end
```

#### `step` {#at-input-step}

```ref
alt: گام
accepts: [string]
```

The step between valid numbers or times. The default for `number` is 1, so 2.5 is refused unless you write `step = "0.5"` or `step = "any"`. It is counted from `min`.

```salam
input: type = "number" name = "price" step = "0.5" min = 0 end
```

#### `popover target` {#at-input-popover-target}

```ref
alt: هدف واشو
accepts: [idref]
```

On a `button` type input: the id of an element that has the `popover` attribute. Pressing the button shows or hides it, with no script.

```salam
input: type = "button" value = "Tip" popover target = "tip" end
box: id = "tip" popover = "auto" content = "Drink water." end
```

#### `alpha` {#at-input-alpha}

```ref
alt: شفافیت رنگ
accepts: [bool]
```

A boolean for `color`: the colour picker may also choose transparency. Only newer browsers support it.

```salam
input: type = "color" name = "tint" alpha = true end
```

#### `colorspace` {#at-input-colorspace}

```ref
alt: فضای رنگ
accepts: [enum: color_space]
```

For `color`: the colour space of the value, either `limited-srgb` (the default) or `display-p3`, which has more vivid colours on wide gamut screens. Only newer browsers support it.

```salam
input: type = "color" name = "tint" colorspace = "display-p3" end
```

#### `popover target action` {#at-input-popover-target-action}

```ref
alt: کنش واشو
accepts: [enum: popover_action]
```

Together with `popover target`: what the button does to the popover. `toggle` (the default) shows or hides it, `show` only shows it and `hide` only hides it.

```salam
input: type = "button" value = "Close tip" popover target = "tip" popover target action = "hide" end
box: id = "tip" popover = "auto" content = "Drink water." end
```

#### `alt` {#at-input-alt}

```ref
alt: جایگزین
accepts: [string]
```

The text that stands for the picture of an `image` button when the picture is missing, and that screen readers read.

```salam
input: type = "image" url = "send.png" alt = "Send the form" end
```

#### `content` {#at-input-content}

```ref
alt: محتوا
accepts: [string]
```

Another way to write the starting text of the field: it becomes the `value`. Handy for a text typed straight into the page, and it is what a `textarea input` uses for its text.

```salam
input: name = "greeting" content = "Hello" end
```

### `input` with `type = "textarea"` _(Persian: `ورودی` with `نوع = "ناحیه متن"`; HTML: `<textarea>`)_ {#el-textarea-input}

A box for text with several lines: a comment, a message, an address. The text inside is its starting content, written as `content` or `value`. The visitor can drag the corner to resize it unless CSS `resize` says otherwise. Line breaks the visitor types are sent as they are. In a native window it is the multi-line editor. The old `text area` element (Persian `متن بلند`) is a deprecated spelling of the same thing and will be removed.

```salam
input: type = "textarea" name = "message" rows = 3 cols = 30 content = "Dear team," end
```

#### `name` {#at-text-area-name}

```ref
alt: نام
accepts: [string]
```

The key under which the text is sent.

```salam
input: type = "textarea" name = "bio" end
```

#### `form` {#at-text-area-form}

```ref
alt: فرم
accepts: [idref]
```

The id of the form this box belongs to, when it stands outside that form.

```salam
form: id = "post" end
input: type = "textarea" name = "body" form = "post" end
```

#### `required` {#at-text-area-required}

```ref
alt: الزامی
accepts: [bool]
```

A boolean. The form cannot be sent while the box is empty.

```salam
input: type = "textarea" name = "reason" required = true placeholder = "Why?" end
```

#### `disabled` {#at-text-area-disabled}

```ref
alt: غیرفعال
accepts: [bool]
```

A boolean. The box cannot be edited or focused and is not sent.

```salam
input: type = "textarea" name = "old" disabled = true content = "Archived text" end
```

#### `autofocus` {#at-text-area-autofocus}

```ref
alt: تمرکز خودکار
accepts: [bool]
```

A boolean. The box gets the keyboard focus when the page opens.

```salam
input: type = "textarea" name = "draft" autofocus = true end
```

#### `autocomplete` {#at-text-area-autocomplete}

```ref
alt: تکمیل خودکار
accepts: [string]
```

`on` or `off` (or a standard word such as `street-address`): whether the browser may suggest earlier text.

```salam
input: type = "textarea" name = "address" autocomplete = "street-address" end
```

#### `rows` {#at-text-area-rows}

```ref
alt: ردیف‌ها
accepts: [uint]
```

A whole number: how many lines of text are visible without scrolling. For exact sizes use CSS `height`.

```salam
input: type = "textarea" name = "note" rows = 6 end
```

#### `cols` {#at-text-area-cols}

```ref
alt: ستون‌ها
accepts: [uint]
```

A whole number: how many characters wide the box is. For exact sizes use CSS `width`, and `width = 100%` for a box that fills its parent.

```salam
input: type = "textarea" name = "note" cols = 50 end
```

#### `maxlength` {#at-text-area-maxlength}

```ref
alt: بیشینه طول
accepts: [uint]
```

A whole number: the most characters the visitor can type.

```salam
input: type = "textarea" name = "bio" maxlength = 200 end
```

#### `minlength` {#at-text-area-minlength}

```ref
alt: کمینه طول
accepts: [uint]
```

A whole number: the fewest characters accepted when the box is not empty.

```salam
input: type = "textarea" name = "review" minlength = 20 end
```

#### `placeholder` {#at-text-area-placeholder}

```ref
alt: جانگهدار
accepts: [string]
```

A hint shown while the box is empty. It does not replace a `label`.

```salam
input: type = "textarea" name = "msg" placeholder = "Write your message" end
```

#### `readonly` {#at-text-area-readonly}

```ref
alt: فقط خواندنی
accepts: [bool]
```

A boolean. The text can be selected but not changed, and it is still sent.

```salam
input: type = "textarea" name = "terms" readonly = true content = "Terms of use" end
```

#### `wrap` {#at-text-area-wrap}

```ref
alt: شکستن خط
accepts: [enum: wrap]
```

`soft` (the default) wraps long lines on the screen only. `hard` also puts real line breaks into the sent text at the edge of the box, and needs `cols`.

```salam
input: type = "textarea" name = "poem" cols = 30 wrap = "hard" end
```

#### `dirname` {#at-text-area-dirname}

```ref
alt: نام جهت
accepts: [token]
```

The name of an extra field that carries the text direction of what was typed, like the same attribute of `input`.

```salam
input: type = "textarea" name = "note" dirname = "note.dir" end
```

### `label` _(Persian: `برچسب`; HTML: `<label>`)_ {#el-label}

The caption of a form control. A click on the label focuses or toggles its control, which makes small checkboxes much easier to hit, and screen readers read it when the control is focused. Connect them with `for` (the id of the control) or by putting the control inside the label.

```salam
label: for = "mail" content = "Email" end
input: id = "mail" type = "email" end
```

#### `for` {#at-label-for}

```ref
alt: برای
accepts: [idref]
```

The id of the control this label names. Salam checks at compile time that an element with that id exists in the page, so a typo is an error instead of a silent loss.

```salam
label: for = "pw" content = "Password" end
input: id = "pw" type = "password" end
```

### `button` _(Persian: `دکمه`; HTML: `<button>`)_ {#el-button}

A button with any content: text, or an image next to text. Inside a form its default `type` is `submit`, which sends the form. For a button that only runs code, say `type = "button"` or the form is sent by accident.

```salam
button: type = "button" content = "Click me" end
```

#### `type` {#at-button-type}

```ref
alt: نوع
accepts: [enum: button_type]
```

`submit` sends the form, `reset` puts every field back to its starting value and `button` does nothing by itself. Without a type, a button in a form is a `submit` button.

```salam
button: type = "reset" content = "Clear the form" end
```

#### `name` {#at-button-name}

```ref
alt: نام
accepts: [string]
```

With `value`: the pair that is sent when this button was the one pressed. It lets a form with several submit buttons know which one the visitor used.

```salam
button: type = "submit" name = "action" value = "save" content = "Save" end
```

#### `value` {#at-button-value}

```ref
alt: مقدار
accepts: [string]
```

The value sent under the button's `name` when the button is pressed. In a `click` handler, `e.value` is this text.

```salam
button: type = "submit" name = "action" value = "delete" content = "Delete" end
```

#### `disabled` {#at-button-disabled}

```ref
alt: غیرفعال
accepts: [bool]
```

A boolean. The button cannot be pressed and is drawn greyed out. A common use is to keep Send disabled until the form is valid.

```salam
button: type = "submit" disabled = true content = "Send" end
```

#### `form` {#at-button-form}

```ref
alt: فرم
accepts: [idref]
```

The id of the form this button belongs to, so the button can stand outside the form, for instance in a toolbar.

```salam
form: id = "note" end
button: type = "submit" form = "note" content = "Save the note" end
```

#### `autofocus` {#at-button-autofocus}

```ref
alt: تمرکز خودکار
accepts: [bool]
```

A boolean. The button gets the keyboard focus when the page opens.

```salam
button: type = "button" autofocus = true content = "Start" end
```

#### `form action` {#at-button-form-action}

```ref
alt: مقصد ارسال فرم
accepts: [url]
```

On a submit button: sends the form to this address instead of the form's own `action`.

```salam
form: action = "/save"
    button: type = "submit" content = "Save" end
    button: type = "submit" form action = "/publish" content = "Publish" end
end
```

#### `form method` {#at-button-form-method}

```ref
alt: روش فرم
accepts: [enum: form_method]
```

On a submit button: sends the form with this method instead of the form's `method`.

```salam
form: action = "/item" method = "post"
    button: type = "submit" content = "Save" end
    button: type = "submit" form method = "get" content = "Preview" end
end
```

#### `form enctype` {#at-button-form-enctype}

```ref
alt: رمزگذاری فرم
accepts: [enum: form_enctype]
```

On a submit button: packs the data in this way instead of the form's `enctype`.

```salam
form: method = "post"
    button: type = "submit" form enctype = "multipart/form-data" content = "Send with files" end
end
```

#### `form novalidate` {#at-button-form-novalidate}

```ref
alt: بدون اعتبارسنجی فرم
accepts: [bool]
```

On a submit button: skips the browser's checks when this button is pressed, as in a Save draft button.

```salam
form:
    input: name = "title" required = true end
    button: type = "submit" form novalidate = true content = "Save draft" end
end
```

#### `form target` {#at-button-form-target}

```ref
alt: هدف فرم
accepts: [enum: target]
```

On a submit button: shows the answer in this window instead of the form's `target`.

```salam
form: action = "/preview"
    button: type = "submit" form target = "new" content = "Preview in a new tab" end
end
```

#### `popover target` {#at-button-popover-target}

```ref
alt: هدف واشو
accepts: [idref]
```

The id of an element with the `popover` attribute that this button shows or hides, with no script.

```salam
button: popover target = "menu" content = "Menu" end
box: id = "menu" popover = "auto" content = "Home, About, Contact" end
```

#### `popover target action` {#at-button-popover-target-action}

```ref
alt: کنش واشو
accepts: [enum: popover_action]
```

With `popover target`: `toggle` (the default), `show` or `hide`.

```salam
button: popover target = "menu" popover target action = "show" content = "Open the menu" end
box: id = "menu" popover = "auto" content = "Home, About, Contact" end
```

#### `command` {#at-button-command}

```ref
alt: فرمان
accepts: [string]
```

A command the button gives to the element named by `commandfor`, with no script: for example `show-modal` and `close` for a `dialog`. A newer feature, so check browser support before relying on it.

```salam
button: command = "show-modal" commandfor = "box" content = "Open" end
dialog: id = "box" content = "Hello" end
```

#### `commandfor` {#at-button-commandfor}

```ref
alt: هدف فرمان
accepts: [idref]
```

The id of the element that receives the `command`. Salam checks that the id exists.

```salam
button: command = "close" commandfor = "box" content = "Close" end
dialog: id = "box" open = true content = "Hello" end
```

### `select` _(Persian: `انتخاب`; HTML: `<select>`)_ {#el-select}

A drop-down list: the visitor picks one of the options, or several with `multiple`. The value that is sent is the `value` of the chosen option, or its text when it has none. Use it for four or more choices; for two or three, radio buttons show the options without a click.

```salam
select: name = "fruit"
    option: value = "apple" content = "Apple" end
    option: value = "pear" content = "Pear" end
end
```

#### `name` {#at-select-name}

```ref
alt: نام
accepts: [string]
```

The key under which the chosen value is sent.

```salam
select: name = "size"
    option: value = "s" content = "Small" end
end
```

#### `form` {#at-select-form}

```ref
alt: فرم
accepts: [idref]
```

The id of the form the list belongs to, when it stands outside that form.

```salam
form: id = "order" end
select: name = "size" form = "order"
    option: value = "s" content = "Small" end
end
```

#### `multiple` {#at-select-multiple}

```ref
alt: چندتایی
accepts: [bool]
```

A boolean. The list becomes a box that shows several options at once, and the visitor can select more than one with Ctrl or Shift (or by tapping, on a phone).

```salam
select: name = "toppings" multiple = true size = 3
    option: value = "cheese" content = "Cheese" end
    option: value = "olives" content = "Olives" end
    option: value = "corn" content = "Corn" end
end
```

#### `required` {#at-select-required}

```ref
alt: الزامی
accepts: [bool]
```

A boolean. The form cannot be sent until an option with a non-empty `value` is chosen, so make the first option a prompt with `value = ""`.

```salam
select: name = "country" required = true
    option: value = "" content = "Choose a country" end
    option: value = "no" content = "Norway" end
end
```

#### `disabled` {#at-select-disabled}

```ref
alt: غیرفعال
accepts: [bool]
```

A boolean. The whole list is greyed out, cannot be changed and is not sent.

```salam
select: name = "plan" disabled = true
    option: content = "Free" end
end
```

#### `size` {#at-select-size}

```ref
alt: اندازه
accepts: [uint]
```

A whole number: how many options show at once. Anything above 1 turns the drop-down into a scrolling box.

```salam
select: name = "day" size = 4
    option: content = "Mon" end
    option: content = "Tue" end
    option: content = "Wed" end
    option: content = "Thu" end
    option: content = "Fri" end
end
```

#### `autofocus` {#at-select-autofocus}

```ref
alt: تمرکز خودکار
accepts: [bool]
```

A boolean. The list gets the keyboard focus when the page opens.

```salam
select: name = "lang" autofocus = true
    option: content = "English" end
end
```

#### `autocomplete` {#at-select-autocomplete}

```ref
alt: تکمیل خودکار
accepts: [string]
```

A standard word such as `country` or `off`: lets the browser pick the option from what it knows about the visitor.

```salam
select: name = "country" autocomplete = "country"
    option: value = "no" content = "Norway" end
end
```

### `option` _(Persian: `گزینه`; HTML: `<option>`)_ {#el-option}

One choice in a `select`, an `option group` or a `data list`. Its text is what the visitor sees, and its `value` is what is sent. In a `data list` the `value` is the suggestion.

```salam
select: name = "fruit"
    option: value = "apple" content = "Apple" end
end
```

Only inside: `select`, `option group`, `data list`

#### `value` {#at-option-value}

```ref
alt: مقدار
accepts: [string]
```

The text that is sent when this option is chosen. Without it the text of the option is sent. Give a short code, not a translated sentence, so that your server does not depend on the page language.

```salam
select: name = "lang"
    option: value = "fa" content = "Persian" end
end
```

#### `label` {#at-option-label}

```ref
alt: برچسب
accepts: [string]
```

A shorter text to show instead of the text inside the option. It is rarely needed. In a `data list` it is the explanation shown next to the suggestion.

```salam
select: name = "unit"
    option: value = "km" label = "km" content = "kilometres" end
end
```

#### `disabled` {#at-option-disabled}

```ref
alt: غیرفعال
accepts: [bool]
```

A boolean. The option is shown greyed out and cannot be chosen. Good for a prompt line like Choose a city, or for something sold out.

```salam
select: name = "city"
    option: value = "" content = "Choose a city" disabled = true selected = true end
    option: value = "oslo" content = "Oslo" end
end
```

#### `selected` {#at-option-selected}

```ref
alt: انتخاب‌شده
accepts: [bool]
```

A boolean. The option is the chosen one when the page opens. Without it the first option is chosen.

```salam
select: name = "size"
    option: value = "s" content = "Small" end
    option: value = "m" content = "Medium" selected = true end
end
```

### `option group` _(Persian: `گروه گزینه`; HTML: `<optgroup>`)_ {#el-option-group}

A named group of options inside a `select`. The visitor sees the name as a bold line that cannot be chosen. It must have a `label`, and the compiler stops without one.

```salam
select: name = "city"
    option group: label = "Europe"
        option: value = "oslo" content = "Oslo" end
        option: value = "rome" content = "Rome" end
    end
end
```

Required: `label` · Only inside: `select`

#### `label` {#at-option-group-label}

```ref
alt: برچسب
accepts: [string]
```

The name of the group, shown above its options. It is required.

```salam
select: name = "city"
    option group: label = "Asia"
        option: value = "tokyo" content = "Tokyo" end
    end
end
```

#### `disabled` {#at-option-group-disabled}

```ref
alt: غیرفعال
accepts: [bool]
```

A boolean. Every option of the group is greyed out and cannot be chosen.

```salam
select: name = "city"
    option group: label = "Closed" disabled = true
        option: value = "x" content = "Atlantis" end
    end
end
```

### `data list` _(Persian: `فهرست پیشنهاد`; HTML: `<datalist>`)_ {#el-data-list}

A list of suggestions for a text input. Link it with the input's `list` attribute. Unlike `select` it does not force a choice: the visitor may type something that is not in the list. It is invisible by itself.

```salam
input: name = "browser" list = "browsers" end
data list: id = "browsers"
    option: value = "Firefox" end
    option: value = "Chrome" end
end
```

### `field set` _(Persian: `گروه فیلد`; HTML: `<fieldset>`)_ {#el-field-set}

Groups related controls in a box, such as the lines of an address or a set of radio buttons. A screen reader announces the `legend` when the visitor enters the group, which is how a bare list of radio buttons gets its question.

```salam
field set:
    legend: content = "Delivery" end
    label: input: type = "radio" name = "d" end span: content = " Home" end end
    label: input: type = "radio" name = "d" end span: content = " Office" end end
end
```

#### `name` {#at-field-set-name}

```ref
alt: نام
accepts: [string]
```

A name for the group, for scripts. It is not sent.

```salam
field set: name = "address"
    legend: content = "Address" end
    input: name = "street" end
end
```

#### `form` {#at-field-set-form}

```ref
alt: فرم
accepts: [idref]
```

The id of the form the group belongs to, when it stands outside that form. The group's controls are part of that form.

```salam
form: id = "f1" end
field set: form = "f1"
    legend: content = "Extra" end
    input: name = "extra" end
end
```

#### `disabled` {#at-field-set-disabled}

```ref
alt: غیرفعال
accepts: [bool]
```

A boolean. Every control inside is disabled at once, apart from those in the `legend`. Give it a variable to switch the group while the page is open, as the lesson example does.

```salam
field set: disabled = true
    legend: content = "Locked" end
    input: name = "locked" value = "Cannot change" end
end
```

### `legend` _(Persian: `عنوان گروه`; HTML: `<legend>`)_ {#el-legend}

The title of a `field set`. It must be the first child of the group and is drawn on its border.

```salam
field set:
    legend: content = "Payment" end
    input: name = "card" placeholder = "Card number" end
end
```

Only inside: `field set`

### `output` _(Persian: `خروجی`; HTML: `<output>`)_ {#el-output}

The result of a calculation or of the visitor's action, such as the value next to a slider. Screen readers announce changes in it politely. Put a variable in `content` and the text follows it.

```salam
input: id = "a" type = "number" value = 2 end
output: for = "a" content = "4" end
```

#### `name` {#at-output-name}

```ref
alt: نام
accepts: [string]
```

A name for the result, for scripts. An `output` is never sent with the form.

```salam
output: name = "total" content = "0" end
```

#### `form` {#at-output-form}

```ref
alt: فرم
accepts: [idref]
```

The id of the form this result belongs to, when it stands outside that form.

```salam
form: id = "calc" end
output: form = "calc" content = "0" end
```

#### `for` {#at-output-for}

```ref
alt: برای
accepts: [idref (list)]
```

The IDs of the controls that the result is calculated from, separated by spaces. It only documents the link for assistive technology. Salam checks that every id exists.

```salam
input: id = "w" type = "number" end
input: id = "h" type = "number" end
output: for = "w h" content = "0" end
```

### `progress` _(Persian: `پیشرفت`; HTML: `<progress>`)_ {#el-progress}

A bar for how far a task has got, such as an upload. Without `value` it shows an endless busy animation. For a measurement that is not progress, such as disk use, take `meter`. Put a text next to it as well, since the bar alone says little to a screen reader.

```salam
progress: value = 30 max = 100 end
```

#### `value` {#at-progress-value}

```ref
alt: مقدار
accepts: [float]
```

A number from 0 to `max`: how much is done. Leave it out for an unknown amount.

```salam
progress: value = 70 max = 100 end
```

#### `max` {#at-progress-max}

```ref
alt: بیشینه
accepts: [float]
```

The number that means finished. The default is 1, so a `value` of 0.3 is thirty percent.

```salam
progress: value = 3 max = 5 end
```

### `meter` _(Persian: `سنجه`; HTML: `<meter>`)_ {#el-meter}

A gauge for a value inside a known range: battery level, a score, how full a disk is. Browsers colour it green, yellow or red from `low`, `high` and `optimum`. It is not for progress: use `progress` for that.

```salam
meter: value = 6 min = 0 max = 10 low = 3 high = 8 optimum = 10 end
```

Required: `value`

#### `value` {#at-meter-value}

```ref
alt: مقدار
accepts: [float]
```

The current value. It must lie between `min` and `max`; otherwise the browser clips it. This is a required attribute.

```salam
meter: value = 0.6 end
```

#### `max` {#at-meter-max}

```ref
alt: بیشینه
accepts: [float]
```

The top of the range. The default is 1.

```salam
meter: value = 70 max = 100 end
```

#### `min` {#at-meter-min}

```ref
alt: کمینه
accepts: [float]
```

The bottom of the range. The default is 0.

```salam
meter: value = 15 min = -10 max = 40 end
```

#### `low` {#at-meter-low}

```ref
alt: حد پایین
accepts: [float]
```

The upper limit of the low part of the range. A value below it counts as low.

```salam
meter: value = 20 max = 100 low = 30 end
```

#### `high` {#at-meter-high}

```ref
alt: حد بالا
accepts: [float]
```

The lower limit of the high part of the range. A value above it counts as high.

```salam
meter: value = 90 max = 100 high = 80 end
```

#### `optimum` {#at-meter-optimum}

```ref
alt: بهینه
accepts: [float]
```

The best value. When it lies in the high part, high values are drawn green; when it lies in the low part, low values are. This is how disk use (low is good) and a score (high is good) look different.

```salam
meter: value = 90 max = 100 low = 30 high = 80 optimum = 0 end
```

## Try it yourself {#practice}

- Make a contact form with a name, an email, a topic in a `select` and a message in an `input` of type `textarea` with a character counter. Show the collected values in a paragraph when it is sent.
- In the validation example, add a Repeat password field and report an error until the two passwords are the same. Bind each field to its own variable and compare the two.
- Build a small order form with a number of items (`min = 1`), a delivery choice in radio buttons and a total shown in an `output`.
- Give the Jalali date field a `required` and see what the browser does when it is empty and when the date is 1405/13/40.
