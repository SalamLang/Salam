---
title: Media, animation and other events
part: Web pages
summary: Audio and video events, a custom player, animation and transition events, slot changes, captions, canvas context loss and security policy violations
seo_title: Media, animation and transition events in Salam pages | Salam course
description: The events of audio and video from load start to ended, a custom player with time update and volume change, seeking and rate change, captions with cue change, animation and transition events, slot change, canvas context lost and restored, and security policy violation, with tested examples.
keywords:
lead: Sound, video, animations and transitions all report what they are doing through events, and so do a few special parts of the page: slots, canvases and the security policy. This lesson covers the 33 events for them, builds a small player, and says exactly when the browser fires the ones you cannot trigger by hand.
---

## Media elements and a sound to play {#media-intro}

The `audio` and `video` elements play a file and report what happens to it. Their attributes are `source` (the file), `controls` (the browser's own buttons), `preload` (how much to fetch before the user presses play: `none`, `metadata` or `auto`), `loop` and `muted`. Their events follow the life of the file: it starts loading, it knows its length, it can play, it plays, it ends. Event attributes work as in [the previous lesson](/learn/layout/events/drag-touch/): a function name, a short lambda, or a JavaScript string.

The examples of this lesson have no network, so they carry their own sound. `SOUND` is a small FLAC file written as a `data:` address: six short notes, three seconds together. It is the `source` of the audio element. The code does not look up the element. Whether it plays, where it is and how loud it is are variables of the page: `paused = stopped`, `play position = at` and `volume = loud` work in both directions, as the lesson on [state](/learn/layout/state/) explains. Writing the variable changes the element, and the variable follows when the user or the browser changes the element. Browsers only play sound after the user clicked something on the page, so the Play buttons are real clicks, not code that runs on load.

## The life of a media file {#lifecycle}

This page logs the events of loading and playing. Load adds the audio element to the page, and Play sets `stopped` to false. Press Load, then Play, and compare the log with the list below. The log is what Chrome produces; the order of neighbours such as `suspend` and `loaded data` can differ in other browsers.

{{example.web-mediaev-log}}

- `load start`: the browser begins to fetch the file.
- `suspend`: it stopped fetching on purpose. With `preload = "none"` it waits for the first play, and later it also stops when its buffer is full.
- `loaded metadata`: the length (and, for video, the size) is known. In the handler `e.duration` is the length in seconds.
- `loaded data`: the first moment can be shown.
- `can play`: enough data to start. `can play through`: enough to reach the end at the current speed.
- `play`: playing was requested. `playing`: it is really running. `pause` and `ended` close the story.

One thing deserves a name: `play` and `playing` are not the same. `play` fires the moment the button is pressed, even when no data has arrived. `playing` fires when sound or picture is moving, and again after every pause for buffering. A button that must show Pause should follow `playing` and `pause`, not the click.

> [!NOTE]
> Do not change the source of an element that is playing and expect the old sound to go on. A new source resets the element, and the browser fires `emptied` and starts the whole life cycle again.

## A small custom player {#player}

The browser's controls are fine, but a page often wants its own. The example has a button, a progress bar and a volume slider, and every part reacts to an event instead of to the click that caused it. `play` and `pause` change the label of the button, so it is right even when something else pauses the sound. `time update` fires about four times a second and moves the bar with the share `at * 100.0 / e.duration`. `volume change` writes the new volume next to the slider. The slider itself sets `loud` from its `input` event.

The button only turns `stopped` around. `paused = stopped` starts or pauses the sound, and at the end of the sound `stopped` becomes true by itself. `play position = at` keeps the seconds in `at`, which the line under the bar shows as a whole number, and `volume = loud` is a number from 0 to 1, so the handler of the slider divides its value by 100.

{{example.web-mediaev-player}}

## Seeking, speed and length {#seek-rate}

`seeking` fires when a jump to another time starts and `seeked` when it is finished. Writing the variable of `play position` causes both: the buttons of the example only set `at`. Dragging the slider of the browser controls does the same. `rate change` fires when the playback speed changes. Speed has no variable of its own, so the example shows the browser's controls: in Chrome open their menu with the three dots and choose another playback speed. `duration change` fires when the length becomes known or changes. `emptied` fires when the element is reset because it got another source; the example keeps one sound, so it does not appear there.

{{example.web-mediaev-seek}}

## Captions and cue change {#captions}

A `track` element inside an audio or video element holds captions in the WebVTT format, a plain text file with time ranges. Its `cue change` event fires whenever a caption begins or ends. The text of the current one is in `track.activeCues`: the example reads the list with `dom.GetProp`, checks its `length`, and shows the first cue's `text` in a heading. The track needs `default = true` (or a script that sets its mode) or no cues become active. The page language accepts only ordinary addresses for the file, so the example gives the track a placeholder name and sets the real `src`, a `data:` address, from code when Play is pressed. The function `clip` builds the sound of this example, a WAV file written as text.

{{example.web-mediaev-cues}}

## Animation events {#animation}

A CSS animation moves an element by itself, and four events tell what stage it is at. The page language writes one with `animation Name:` and `play = Name`, shown in the lesson on style and motion. In the example the animation `Roll` turns a square three times, and `play = Roll` is inside `if rolling:`, so the variable starts and stops it. `animation start` fires when it begins, `animation iteration` after the first and the second round, and `animation end` after the last. Press Stop while the square is turning and `animation cancel` fires instead of `animation end`.

The end handler sets `rolling` back to false, which lets the button start the animation again. That is the usual job of `animation end`. An animation that never ends (`repeat = forever`) never fires it.

{{example.web-mediaev-animation}}

## Transition events {#transition}

A transition is the smooth change of a property after it was set, and it has four events. `transition run` fires when the transition is created, before its delay. `transition start` fires when the delay is over and the value begins to move. `transition end` fires when it arrives. `transition cancel` fires when something interrupts it. All four carry `propertyName`, so a transition of two properties fires each event twice. The style grammar has no delay part, so the example has none: run and start arrive one after the other with nothing between them, and the second button flips the variable twice in quick succession to cut the transition off.

There is one trap that is not in your code. In our tests Chromium, the engine of Chrome and Edge, read `transition end` from an HTML attribute but not `transition run`, `transition start` or `transition cancel`; Firefox reads all four. Writing them as attributes compiles and works in Firefox, and silently does nothing in Chrome. The reliable way is `dom.OnEventE(element, "transitionrun", ...)`, which the example uses for those three, and it also shows the plain attribute for `transition end`. The attributes of all four also work in Chrome in a project whose `salam.toml` has `csp = "strict"`, because the handlers are then attached by a script (see [server rendering](/learn/layout/server-rendering/)).

{{example.web-mediaev-transition}}

## Slots and slot change {#slot}

A `template` with `shadow root mode = "open"` turns its parent into a shadow host: the content of the template becomes a separate little tree, and the original children of the host are shown wherever a `slot` is. `slot change` fires on the slot when the nodes that fill it change, so it is how a component notices that someone added a child. The example draws one paragraph for each member with `each`, and the handler counts how often the event fires. It fires once when the page is opened and the slot is filled for the first time, and then once for every new member. The members themselves are in the page's own state, so nothing has to ask the slot for them. Page styles do not reach inside a shadow tree, which is why the example puts the colours on the host.

{{example.web-mediaev-slot}}

## Security policy violations {#policy}

A Content Security Policy is a list of things a page promises not to do, set by a `meta` element with `http equiv = "Content-Security-Policy"` or by a header. When the page breaks its own promise the browser blocks the act and fires `security policy violation`, with the blocked address in `blockedURI` and the rule in `violatedDirective`. The example forbids style attributes. Setting one with `dom.SetAttr(el, "style", ...)` is blocked and reported on the element itself, while `dom.SetStyle` works because it changes the style object, not the attribute. Some violations, such as a blocked image, are reported on the document and not on the element.

{{example.web-mediaev-policy}}

## Events you cannot trigger here {#rare}

A few events need a network that fails or a graphics system that breaks, so no example can show them. This is when the browser fires them.

- `stalled`: it wants more data and none has come for a few seconds, for example on a slow mobile connection. It may recover on its own.
- `waiting`: playback stopped because the buffer ran dry. `playing` follows when data arrives again. Show a spinner between them.
- `progress`: the browser downloaded another chunk of a remote file. A short `data:` address does not produce it.
- `context lost` and `context restored`: a 2D canvas loses its memory when the graphics driver resets or the system switches graphics cards, and gets an empty drawing back when it recovers. Everything on it has to be drawn again in `context restored`. A page cannot cause it.

## Reference: every event of this lesson {#reference}

All of these are global attributes, but each one only fires on the elements named in its description. The examples are compiled by the checker, and one that reads the event needs `import gui.ui` at the top of the file; where an example needs a media file it uses an address that does not exist, so the event is described and not run. Three events of this lesson end in _end_ or _ended_: `ended`, `animation end` and `transition end`. In Persian their names start with `اتمام` and not `پایان`, because `پایان` on its own would end the element.

### Loading {#ref-load}

#### `load start` {#ev-load-start}

```ref
alt: شروع بارگذاری
css: onloadstart
```

Fires on an audio or video element when the browser starts to load its file, right after the element gets its `source`. It is the first event in the life of a media file.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" load start = (): said = "Loading started" end end
paragraph: content = said end
```

#### `progress` {#ev-progress}

```ref
alt: پیشرفت
css: onprogress
```

Fires every so often while the browser is downloading the file. Do not confuse it with `time update`, which is about playing.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" progress = (): said = "More data downloaded" end end
paragraph: content = said end
```

#### `suspend` {#ev-suspend}

```ref
alt: تعلیق
css: onsuspend
```

Fires when the browser stops downloading on purpose and without an error: the buffer is full, or `preload = "none"` says to wait for the user. It is not a problem; downloading starts again when needed.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" suspend = (): said = "Download paused" end end
paragraph: content = said end
```

#### `stalled` {#ev-stalled}

```ref
alt: متوقف شده
css: onstalled
```

Fires when the browser wants more data but none has come for some seconds, for example when the connection is bad. It may recover by itself. You cannot cause it without a slow network, so a page usually only shows a hint when it fires.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" stalled = (): said = "The data stopped coming" end end
paragraph: content = said end
```

#### `loaded metadata` {#ev-loaded-metadata}

```ref
alt: بارگذاری ابرداده
css: onloadedmetadata
```

Fires when the browser knows the duration and, for video, the size, but may not have any sound or picture yet. `e.duration` is the length in seconds.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" loaded metadata = (e: ui.Event): said = "It takes " + e.duration + " seconds" end end
paragraph: content = said end
```

#### `duration change` {#ev-duration-change}

```ref
alt: تغییر مدت
css: ondurationchange
```

Fires when the length changes: when metadata arrives (from not a number to a real length), when the source changes, and for streams whose length grows. `e.duration` is the new length, or 0 when it is not known.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" duration change = (): said = "The length changed" end end
paragraph: content = said end
```

#### `loaded data` {#ev-loaded-data}

```ref
alt: بارگذاری داده
css: onloadeddata
```

Fires when the first moment of the media can be shown, the first video frame or the first sound. It comes after `loaded metadata`.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" loaded data = (): said = "The first data arrived" end end
paragraph: content = said end
```

#### `can play` {#ev-can-play}

```ref
alt: قابل پخش
css: oncanplay
```

Fires when enough data has arrived to start playing from the current position, although more may have to be loaded while it plays. It is the moment to enable a Play button.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" can play = (): said = "Ready to play" end end
paragraph: content = said end
```

#### `can play through` {#ev-can-play-through}

```ref
alt: قابل پخش کامل
css: oncanplaythrough
```

Fires when the browser estimates that, at the current download speed, it can play to the end without stopping to buffer. For a short local file it comes right after `can play`.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" can play through = (): said = "Can play to the end" end end
paragraph: content = said end
```

#### `emptied` {#ev-emptied}

```ref
alt: خالی شدن
css: onemptied
```

Fires when the media is reset to its start, because the source changed after something had loaded. The old duration and position are gone.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" emptied = (): said = "The media was reset" end end
paragraph: content = said end
```

### Playing {#ref-play}

#### `play` {#ev-play}

```ref
alt: پخش
css: onplay
```

Fires when playback is asked for: the user pressed play or the code set the variable of `paused` to false. Data may not have arrived yet, so sound can start a moment later; `playing` says when it really does.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" play = (): said = "Play was requested" end end
paragraph: content = said end
```

#### `playing` {#ev-playing}

```ref
alt: در حال پخش
css: onplaying
```

Fires when playback is really running, after `play` and also after a pause for buffering ended (`waiting`). Use it, not `play`, for a button that shows Pause.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" playing = (): said = "It is playing" end end
paragraph: content = said end
```

#### `pause` {#ev-pause}

```ref
alt: مکث
css: onpause
```

Fires when playback is paused, by the user, by code that sets the variable of `paused` to true, or by the browser just before `ended`. A paused element keeps its position.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" pause = (): said = "Paused" end end
paragraph: content = said end
```

#### `ended` {#ev-ended}

```ref
alt: اتمام پخش
css: onended
```

Fires when playback reaches the end and the element does not `loop`. A `pause` event comes just before it. Use it to show a Play again button or start the next track.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" ended = (): said = "Playback finished" end end
paragraph: content = said end
```

#### `time update` {#ev-time-update}

```ref
alt: به‌روزرسانی زمان
css: ontimeupdate
```

Fires when the play position changes, about four times a second while playing and also after a jump. It is the event that moves a progress bar. The variable of `play position` already has the new time.

```salam
at := 0.0
said := "-"
audio: controls = true source = "/sounds/bell.mp3" play position = at time update = (): said = "Now at " + at + " seconds" end end
paragraph: content = said end
```

#### `seeking` {#ev-seeking}

```ref
alt: در حال جابجایی
css: onseeking
```

Fires when a jump to another time begins, because the user dragged the slider or the code wrote the variable of `play position`. The picture may not be there yet.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" seeking = (): said = "Seeking" end end
paragraph: content = said end
```

#### `seeked` {#ev-seeked}

```ref
alt: جابجا شده
css: onseeked
```

Fires when the jump has finished and the media can play from the new time. It is the partner of `seeking`.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" seeked = (): said = "The jump is done" end end
paragraph: content = said end
```

#### `waiting` {#ev-waiting}

```ref
alt: در انتظار
css: onwaiting
```

Fires when playback stops because the next data has not arrived, and will go on by itself when it does; `playing` follows. Show a spinner between the two.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" waiting = (): said = "Waiting for data" end end
paragraph: content = said end
```

#### `volume change` {#ev-volume-change}

```ref
alt: تغییر صدا
css: onvolumechange
```

Fires when `volume` or `muted` changes. The variable of `volume` has the new value, from 0 (silent) to 1 (full); use it for a slider or an icon.

```salam
loud := 1.0
said := "-"
audio: controls = true source = "/sounds/bell.mp3" volume = loud volume change = (): said = "The volume is " + loud end end
paragraph: content = said end
```

#### `rate change` {#ev-rate-change}

```ref
alt: تغییر سرعت
css: onratechange
```

Fires when the playback speed changes, for example in the menu of the browser's controls. 1 is normal speed, 0.5 half speed, 2 double speed.

```salam
said := "-"
audio: controls = true source = "/sounds/bell.mp3" rate change = (): said = "The speed changed" end end
paragraph: content = said end
```

#### `cue change` {#ev-cue-change}

```ref
alt: تغییر نشانه
css: oncuechange
```

Fires on a `track` element when the set of active cues changes: a caption starts or ends. Read `track.activeCues` to get the text. The track must be showing or hidden, which `default = true` on a captions track does.

```salam
said := "-"
audio: controls = true source = "/sounds/talk.mp3"
    track: kind = "captions" source = "/captions/talk.vtt" default = true cue change = (): said = "A caption changed" end end
end
paragraph: content = said end
```

### Animations and transitions {#ref-anim}

#### `animation start` {#ev-animation-start}

```ref
alt: شروع پویانمایی
css: onanimationstart
```

Fires on an element when a CSS animation starts, after any `animation-delay`. It does not fire when the animation has a duration of zero.

```salam
said := "-"
box: animation start = (): said = "The animation started" end content = "Spin" padding = 20 end
paragraph: content = said end
```

#### `animation iteration` {#ev-animation-iteration}

```ref
alt: تکرار پویانمایی
css: onanimationiteration
```

Fires at the end of each round of an animation that repeats, except the last one (that fires `animation end`). An animation that runs three times fires it twice.

```salam
said := "-"
box: animation iteration = (): said = "Another round" end content = "Spin" padding = 20 end
paragraph: content = said end
```

#### `animation end` {#ev-animation-end}

```ref
alt: اتمام پویانمایی
css: onanimationend
```

Fires when a CSS animation has finished all its rounds. An animation that repeats forever (`infinite`) never fires it. Use it to set back the variable that started the animation.

```salam
said := "-"
box: animation end = (): said = "The animation ended" end content = "Fade" padding = 20 end
paragraph: content = said end
```

#### `animation cancel` {#ev-animation-cancel}

```ref
alt: لغو پویانمایی
css: onanimationcancel
```

Fires when a running animation is cut short without finishing: its element is hidden with `visible = false`, removed from the page, or its `play` is taken away, as an `if` around `play` does. No `animation end` follows.

```salam
said := "-"
box: animation cancel = (): said = "The animation was cancelled" end content = "Spin" padding = 20 end
paragraph: content = said end
```

#### `transition run` {#ev-transition-run}

```ref
alt: اجرای گذار
css: ontransitionrun
```

Fires when a CSS transition is created, before its delay. In our tests Chromium (the engine of Chrome and Edge) did not read this one as an HTML attribute, while Firefox did. In a project whose `salam.toml` has `csp = "strict"` Chrome runs it too, because the handlers are then attached by a script (see [server rendering](/learn/layout/server-rendering/)).

```salam
said := "-"
box: transition = 400ms, "ease", 300ms hover scale = 1.2 transition run = (): said = "The transition was created" end content = "Hover me" padding = 20 end
paragraph: content = said end
```

#### `transition start` {#ev-transition-start}

```ref
alt: شروع گذار
css: ontransitionstart
```

Fires when the transition really begins to move, after its delay is over. Without a delay it comes right after `transition run`. In our tests Chromium (the engine of Chrome and Edge) did not read it as an HTML attribute, while Firefox did. In a project whose `salam.toml` has `csp = "strict"` Chrome runs it too, because the handlers are then attached by a script (see [server rendering](/learn/layout/server-rendering/)).

```salam
said := "-"
box: transition = 400ms, "ease", 300ms hover scale = 1.2 transition start = (): said = "The movement began" end content = "Hover me" padding = 20 end
paragraph: content = said end
```

#### `transition end` {#ev-transition-end}

```ref
alt: اتمام گذار
css: ontransitionend
```

Fires when a transition has finished moving, once for every property that changed. It does not fire if the transition was cut short (that is `transition cancel`). Browsers read it as an attribute everywhere.

```salam
said := "-"
box: transition = 400ms, "ease" hover scale = 1.2 transition end = (): said = "The transition ended" end content = "Hover me" padding = 20 end
paragraph: content = said end
```

#### `transition cancel` {#ev-transition-cancel}

```ref
alt: لغو گذار
css: ontransitioncancel
```

Fires when a transition is interrupted before it ends, for example the mouse leaves during a hover transition and the value starts to go back, or the element is hidden. In our tests Chromium (the engine of Chrome and Edge) did not read it as an HTML attribute, while Firefox did. In a project whose `salam.toml` has `csp = "strict"` Chrome runs it too, because the handlers are then attached by a script (see [server rendering](/learn/layout/server-rendering/)).

```salam
said := "-"
box: transition = 400ms, "ease", 300ms hover scale = 1.2 transition cancel = (): said = "The transition was interrupted" end content = "Hover me" padding = 20 end
paragraph: content = said end
```

### Slots, canvas and security {#ref-other}

#### `context lost` {#ev-context-lost}

```ref
alt: از دست رفتن زمینه
css: oncontextlost
```

Fires on a `canvas` when the browser loses the memory behind its 2D drawing context, for example after a graphics driver reset or when the GPU is switched. Everything drawn is gone. It cannot be provoked from a page; browsers fire it only when the graphics system really fails. (A WebGL canvas has its own `webglcontextlost`.)

```salam
said := "-"
canvas: id = "pad" width = 200 height = 100 context lost = (): said = "The drawing was lost" end end
paragraph: content = said end
```

#### `context restored` {#ev-context-restored}

```ref
alt: بازیابی زمینه
css: oncontextrestored
```

Fires on a `canvas` after a lost context became usable again, with an empty drawing. Draw everything again here. Like `context lost` it only happens when the graphics system recovers from a failure.

```salam
said := "-"
canvas: id = "pad" width = 200 height = 100 context restored = (): said = "Draw it again" end end
paragraph: content = said end
```

#### `security policy violation` {#ev-security-policy-violation}

```ref
alt: نقض سیاست امنیتی
css: onsecuritypolicyviolation
```

Fires when the page breaks its own Content Security Policy, the rules set by a `meta` element or a header, for example by writing a `style` attribute when `style-src-attr` forbids it. The event holds `blockedURI` and `violatedDirective`. It bubbles from the element to the document, but a blocked file such as an image is reported on the document only.

```salam
said := "-"
box: security policy violation = (): said = "The policy blocked something" end content = "Guarded by a policy" end
paragraph: content = said end
```

#### `slot change` {#ev-slot-change}

```ref
alt: تغییر شکاف
css: onslotchange
```

Fires on a `slot` element inside a shadow tree when the nodes that fill the slot change: one was added, removed or moved. The shadow tree comes from a `template` with `shadow root mode`.

```salam
said := "-"
box: id = "team"
    template: shadow root mode = "open"
        slot: slot change = (): said = "The slot content changed" end end
    end
end
paragraph: content = said end
```

## Try it yourself {#practice}

- Add a button to the player that skips 1 second ahead by writing `at = at + 1.0`; then add it to the seek example and see `seeking` and `seeked` in the log.
- Add a Mute button to the player: it sets `loud` to 0, and a second press brings back the old volume.
- Run the transition example with a transition of one property only, and compare the log with the two property version.
- Add a second slot with a name to the slot example, and add members to it with the `slot` attribute.
