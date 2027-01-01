---
title: State, timers and saved data
part: Web pages
summary: How the pieces of an interactive page fit: state in variables, reading what is typed, styles and attributes, lists, timers, storage, dialogs, components with handlers and how to debug
seo_title: Interactive pages in Salam: state, timers, lists and storage | Salam course
description: How to make a Salam web page interactive: keeping state in variables, reading fields with bind, styles and attributes that follow state, lists that grow and shrink, timeouts, intervals and frames, saved values, dialogs, components with handlers, organising the code and debugging, with working examples.
keywords:
lead: The last lessons showed single events. A real page puts them together: it remembers something, reacts to a click or a key, and then updates what the reader sees. This lesson teaches that loop with small complete pages: a counter, a todo list, tabs, a stopwatch and a quiz. The same code runs in a browser and as a native window.
---

## State lives in variables {#state}

An interactive page is a loop of three steps: something happens, the program changes what it remembers, and the page is drawn again from what the program remembers. What the program remembers is its _state_. In Salam the state of a page is a handful of variables at the top of the `page:` block. Handlers change them, and every part of the page that reads one follows by itself.

{{example.web-dom-counter}}

`count` is the only place that knows the number. The three buttons change it and do nothing else. The heading says what it shows, `"" + count`, and which colour it has, red below zero and dark otherwise, so the colour is right whichever button was pressed. When something looks wrong on screen you know where to look: either the variable is wrong or the line that reads it is.

When several functions need the same variable, write it above the page with `mut`, as the poll and the notes below do. The page follows those variables in the same way.

> [!NOTE]
> A page program does not need a `main` and nothing calls one. If you add one, the compiler starts counting only what `main` calls, and your handlers are reported as unused functions (error E066). Put the work in handlers, and see [the storage section](#storage) for values that must be there when the page opens.

## Reading what the visitor types {#reading}

A field and a variable can be tied together with `bind`. With `bind = note` the variable always holds what is in the field, and when a handler changes the variable the field shows the new text. Everything else is worked out from that one variable. The character counter below shows the count and the share of the limit, and keeps the button off while the note is empty or too long.

{{example.web-dom-charcount}}

`used` is worked out from `note`, so nobody has to keep it up to date. It uses `str.CharCount(note)` and not `note.Len()`, because `Len` counts bytes: the Persian word `سلام` has 4 characters and 8 bytes.

A live filter is the same idea with a list. The rows are drawn from a vector and the search text, so the rows that match are the rows that exist. An `each` over the books, with an `if` inside it, lets through only the titles that contain the text, a small function counts them, and a message appears when the count is zero.

{{example.web-dom-filter}}

Text that a visitor typed is always shown as text. A name such as `<img src=x onerror=...>` appears with every character as it is and never becomes a program, because `content` does not read HTML:

```salam
page:
    name := ""
    input: bind = name placeholder = "Your name" end
    paragraph: content = name end
end
```

## State, styles and attributes {#look}

Styles and attributes read state in the same way as text does. For a look that is on or off, write the style in an `if` inside the element. The page says what each state looks like, the handler only says which state it is, and the two stay apart. The theme switch below holds one variable, `night`, and every colour on the page follows it.

{{example.web-dom-theme}}

For a value you work out while running, write it in the style itself: the bar of the character counter has `width = filled(used) + "%"`.

Attributes matter most for accessibility, because a screen reader reads `aria expanded` and ignores the style. Write the attribute from the same variable as the look. This accordion keeps both in step, because `open` shows or hides the panel and also sets `aria expanded`.

{{example.web-dom-accordion}}

The accordion is a component, and every fold keeps its own `open`. [The section on reuse](#reuse) comes back to that. The browser also has the `details` element for exactly this job, with no script at all (see [the lesson on page structure](/learn/layout/page/structure/)). The accordion is here because it shows state, styles and attributes working together.

`disabled` follows a variable too, and `bind` on a checkbox gives you a `bool`:

```salam
page:
    agreed := false
    input: id = "agree" type = "checkbox" bind = agreed end
    label: for = "agree" content = "I accept the rules" end
    button: disabled = (not agreed) content = "Join" end
end
```

Tabs put state and attributes together. One variable, `sel`, says which tab is chosen. Every tab gets a flag from it, styles itself with an `if` and sets `aria selected`, and one `if` chain shows the panel that goes with it.

{{example.web-dom-tabs}}

> [!NOTE]
> When two things have to change together, derive both from one variable, as the tabs and the panel do. If the tab buttons and the panels were updated in different places, sooner or later one of them would be forgotten.

## Lists that grow and shrink {#make}

A page often has to grow: a new row in a list, a new message. You do not make the element yourself: the list is a vector, `items.Push(text)` adds a task and the `each` over `items` draws its row, and taking the task out of the vector takes the row away. The todo list below does both.

{{example.web-dom-todo}}

Read the `submit` handler first. It checks the text, pushes it on `items` and clears the field, and that is all. The count is not a variable either: `total` is a function of `items`, so it can never disagree with the rows.

Each row is a small component with its own Done button. A row cannot change the list it is part of, so it tells the page with `emit("finish", ...)`, and the page handles that with the function `finish`. The function finds the task in `items` and removes it, and the row goes with it.

The form of the example matters too. The field and the button sit in a form with a `submit` handler, so the Enter key adds a task as well as the button, with no key handling written. The handler calls `e.Prevent()`, because otherwise the browser would send the form and reload the page.

## What an event tells you {#eventobj}

A handler that wants to know more takes the event: `click = (e: ui.Event): ... end`, with `import gui.ui` at the top. `e.x` and `e.y` are the position of the pointer, `e.key` is the key, `e.value` is what a field holds, `e.Prevent()` cancels what the browser would do next and `e.Stop()` stops the event reaching the elements above. Each has its lesson: [mouse events](/learn/layout/events/mouse/), [keyboard and forms](/learn/layout/events/keys-forms/), [drag, drop and touch](/learn/layout/events/drag-touch/) and [media and the rest](/learn/layout/events/media-more/).

A handler does not have to ask which of many elements was hit, because each element can be a component with its own state. The seat picker below has eight seats, each with its own `taken`, and a function that the page passes down so that every seat can say whether it was taken or given up. The page adds the answers up.

{{example.web-dom-seats}}

## Timers and frames {#timers}

Two functions run another one later. `ui.SetTimeout(fn, ms)` runs it once after that many milliseconds. `ui.SetInterval(fn, ms)` runs it again and again. Both return a number, and `ui.ClearTimeout(id)` and `ui.ClearInterval(id)` cancel the timer with that number. Keep the number in a top level variable declared `mut timer := 0 as i64`, because a timer you cannot cancel keeps running for as long as the page is open. What a timer changes is state like any other, and the page follows it.

The stopwatch starts an interval of 100 milliseconds when you press Start, adds one tenth of a second on every tick, and clears the interval when you press Stop. The toast does it with a timeout: it shows a message, and a second click first cancels the waiting timeout so that the message stays for a full two seconds from the last click.

{{example.web-dom-stopwatch}}

{{example.web-dom-toast}}

A browser does not promise that an interval is exact. It can run late, and a tab in the background runs it a lot less often. The stopwatch counts ticks, which is simple and good enough to show the idea. For a clock that must be right, remember the start with `time.MonoMillis()` from `import time` and show the difference on every tick.

For movement use `ui.OnFrame(fn)`. It runs the function just before every picture the screen shows and passes the milliseconds since the last one. This is smoother than an interval because it follows the screen. The ball below moves by the time that has passed, and not by a fixed step, so it takes the same time on a slow screen and on a fast one. When it arrives, `ui.StopFrames()` ends the loop, so a still page uses no processor time.

{{example.web-dom-slide}}

There is one such function at a time, and a new `ui.OnFrame` replaces it. That is enough for a game, where one function moves everything. The style lesson on [transitions and animations](/learn/layout/style/motion/) comes first, though: when a style can do the movement, let it.

## Remembering after the page closes {#storage}

Variables vanish when the page is closed. The package `store` keeps small values: `store.Set("note", text)` saves a string, `store.Get("note")` gives it back (an empty string when nothing is saved), and `store.SetInt` and `store.GetInt` do the same for whole numbers. On the web the values are in the browser's `localStorage`, in a native app in a file of its own folder. The data stays on the reader's device until it is cleared. Never store a password or anything private there, and never trust what you read back: it is only a convenience, and the visitor can change it.

Storage can be unavailable. A private window, a blocked setting or an embedded frame like the preview below can refuse it. `store.Set` then gives `false` and the page goes on. This note saves as you type and uses that answer to tell the reader when the browser would not keep it. On a real page, reload to see your note again.

{{example.web-dom-notes}}

There is no start-up code. `note` gets its first value from `store.Get("note")`, so the saved text is in the field when the page opens. `Forget it` saves an empty string, which is the same as nothing.

## Alerts and questions {#dialogs}

To ask something, put a `dialog` on the page and tie it to a variable with `open`. Setting the variable to `true` shows the window, dims the page behind it and keeps the keyboard inside. Setting it to `false` closes it, and when the reader closes it with Escape the variable becomes `false` by itself.

```salam
page:
    asking := false
    notes := "Three notes"
    paragraph: content = notes end
    button: click = (): asking = true end content = "Delete all" end
    dialog:
        open = asking
        paragraph: content = "Delete all notes?" end
        button:
            click = ():
                notes = "No notes"
                asking = false
            end
            content = "Delete"
        end
        button: click = (): asking = false end content = "Keep them" end
    end
end
```

The answer is whatever the buttons do. To ask for a text, put an `input` with `bind` in the window. For news that needs no answer, a message inside the page such as the toast above is kinder than a window, because the reader does not have to close it. [Page structure](/learn/layout/page/structure/) has more on the `dialog` element.

## Components, repeat and handlers {#reuse}

A `component` is a piece of page you can use more than once, and its handlers can use the component's parameters. In the poll below, the lambda in `Choice` calls `vote(name)` with the name its own copy was made with. `vote` changes two variables above the page, and each copy compares its name with `latest` to know whether it got the last vote.

{{example.web-dom-poll}}

To repeat a piece, `repeat = 8` makes eight identical copies, and `each` makes one for every item of a list or a range, with a `key` on every row.

## Components that remember: variables and state {#remember}

The poll above keeps its numbers above the page, where every copy sees them. A component can also keep a value of its own: a line `votes := 0` at the top of its body gives every copy its own `votes`. There is no keyword to learn. The compiler looks at how each variable is used and decides what it is:

- A variable that some code **changes** (an assignment, `++`, a method such as `push`, a handler, a callback) is kept by each copy: it starts from its value once, when the copy is made, and keeps what the handlers did to it.
- When the view also **shows** it (in an attribute, a text, an `if` or `each`, or a value passed to another component), it is _state_: after a handler changes it, the page redraws that copy by itself, its text, its attributes, and the `if` and `each` inside it. When nothing in the view reads it (a click counter only a handler looks at, a timer id), changing it redraws nothing.
- A variable that nothing changes, such as `label := "Votes for " + name`, is _derived_: it is worked out again every time the copy is drawn, so it always follows the parameters and the state it is made from.

Nothing else on the page is touched, so the button keeps the focus and text typed into an input of the same copy stays where it is.

{{example.web-dom-state}}

A variable that changes starts from its declaration, which can use the component's parameters (`count := start`) and needs a type you can see: a literal, a typed parameter, or `value as Type`, as in `items := Vector {} as Vector<str>`. The `page:` block can declare variables the same way, at its top, as the counter does. Inside the component, `if` and `each` may read the state, and every row of an `each` must have a `key` built from the loop variable or its index (`key = i` or `key = item.id`, error E292 without it), on the row element or on the component use, so the row keeps its element when the rows move. A component with state can sit inside `each`: every row gets its own copy of the state, which follows the row's `key` when rows move. The page itself may also read a `mut` variable: every element, `if` or `each` that reads one is drawn again after any handler that changes it. One limit on the web: the copies, and the parts that read a `mut` variable, are drawn by the page script, so they appear only with JavaScript on. The same page runs in a native window with `salam run page.salam --ui=native`, where that limit is gone.

## Components talking to each other {#talk}

A component often needs to tell the one around it that something happened. There are two ways, and both work on the web and in a native window.

The first is a **callback**: the parent passes a function as a parameter and the child calls it from a handler. The lambda is written in the parent, so it changes the parent's state, and the parent is drawn again. A child whose parent passed nothing simply skips the call.

```salam
component Counter(change):
    count := 0
    button: click = (): count++ change(count) end content = "+1" end
end

component Pair:
    sum := 0
    box:
        paragraph: content = "sum " + sum end
        Counter: change = (v: int): sum += v end end
    end
end

page:
    Pair: end
end
```

The second is an **event that bubbles**, for when the news should travel further than one level. The child writes `emit("added", price)`, and the place where the component is used handles it with `added = (p: int): ... end`. The event goes to the nearest handler, then to every level above it, up to an `added` line at the top of the page block. A handler that calls `stop()` keeps it from going further. Here every shelf counts what was added to it and the page adds up the price, while the free sample stops at its shelf:

{{example.web-dom-events}}

A handler takes the value as one typed parameter, or none when it does not need it. The compiler works out the route while it builds the page, so an event costs no more than calling the handlers yourself, and only the components whose state changed are drawn again. Put the statements of a longer handler on separate lines, as the sample does: on one line, `count = n stop()` would read `n stop` as one name.

## Putting it together: a quiz {#quiz}

Here is a bigger one with a little of everything. The state is three variables: which question is showing, the score, and which answer was picked (minus one while none was). The questions are not in the markup. One function returns the question and its answers as a single string, `Split("|")` cuts it into parts, and a small function turns the picked answer into a mark for each choice, which the choice turns into its colour with `if`. Adding a question means adding one line.

{{example.web-dom-quiz}}

Notice the guard in each choice: once an answer is picked, `picked` is no longer negative and further clicks do nothing, so nobody scores twice. Notice also that Next does nothing until an answer is chosen. Checks like these are state again, and they are cheaper than hiding and showing buttons.

The pattern for every page in this lesson is the same. Decide what the page must remember. Describe the page from that state. Make each handler change the state and nothing else.

## When it does not work {#debug}

- **Open the browser console** (F12, then Console). An error in a handler appears there with its line, and nothing appears on the page.
- **Print what you want to know.** `println "count is", count` in a handler writes to the console. It is the simplest way to see whether a handler runs at all and what the state is.
- **Nothing happens on click.** Check that there is no `main` in the file. A call written with parentheses, `click = more()`, is not a silent failure: the compiler rejects it with error E137, because the attribute wants the function itself.
- **The page changes, then changes back.** A form was sent. Call `e.Prevent()` in its `submit` handler.
- **Something on the page is out of date.** Look for a value that is kept twice. A count beside a list, or a label beside a flag, should be worked out from the one variable that knows.
- **Persian text is counted wrong.** `Len()` counts bytes. For what the reader sees use `str.CharCount` as above.

```salam
page:
    clicks := 0
    button:
        click = ():
            clicks++
            println "clicks:", clicks
        end
        content = "Click and watch the console"
    end
end
```

> [!NOTE]
> Everything the page does in the browser can be seen and changed by the reader. Check anything that matters, such as prices, rights and limits, again on the server. [The first lesson of this part](/learn/layout/) shows how a Salam program serves a page.

## Try it yourself {#practice}

- Make the todo list keep its tasks: join the texts with a line break and save them with `store.Set` when the list changes, and read them back with `store.Get` when the page opens, as the notes example does.
- Add a fourth question to the quiz, and under the final score a line that tells the reader how many answers were right in a row.
- Turn the stopwatch into a countdown: start from 30 seconds, stop at zero, and show a message when time is up.
- Make the accordion close the other panels when one opens, so only one is open at a time. Keep the name of the open one in the page and pass it to every fold.
