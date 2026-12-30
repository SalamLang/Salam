---
part: Phone apps
title: The page on a phone
summary: Touch, long press and pinch, text selection, the keyboard, safe areas, the back button, right to left text, dialogs and lifecycle hooks
seo_title: Salam on phones: touch, keyboard, safe area, back button, RTL | Salam course
description: How a Salam page behaves on Android and iOS: tap, long press, scroll and pinch, text selection handles, keyboard types and the return key, safe areas, the back button and the router, right to left Persian pages, modal dialogs, pause and resume hooks, dark mode and what the standard library offers on a phone.
keywords: Salam touch events, pinch, safe_area, keyboard inputmode, enterkeyhint, back button, Persian RTL mobile, ui.OnPause
lead: A phone sends touches instead of mouse clicks, shows a keyboard, covers part of the screen with bars, has a back button and pauses your app when the user leaves. This lesson lists what the same page does in each case and which attributes you can set.
---

## Touch {#touch}

Tap, long press and drag scroll (with fling) work without any code. `click` runs on a tap. Media queries and `page.touch` let you size things for fingers.

- **Text selection.** A long press or a double tap in a text input selects the word and shows two drag handles and a floating bar with Cut, Copy, Paste and Select all, drawn by the page, in Persian on a right to left input. Dragging a handle extends the selection; a tap on the selected text shows or hides the bar; Paste uses the system clipboard. A password input has no Cut or Copy.
- **Pinch.** A second finger starts a pinch and cancels the tap, the long press and the drag of the first. Elements get `pinch` while the fingers move and `pinchend` when one lifts, both bubbling from the element under the middle of the fingers. `ui.CurrentEvent().scale` is the finger distance divided by the distance at the start (above 1 spreading, below 1 pinching in), and `x`, `y` are the middle:

```
box:
    pinch = (): zoom = ui.CurrentEvent().scale end
end
```

Rotate and three finger gestures do not exist yet.

## The keyboard {#keyboard}

Set the input's attributes and the phone shows the right keyboard:

| Attribute                                     | Values                                                                                                                                                                           |
| --------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `type`                                        | `email`, `url`, `tel`, `number`, `password`, `search`                                                                                                                            |
| `inputmode`                                   | `text`, `numeric`, `decimal`, `tel`, `email`, `url`, `search`, `none` (no keyboard)                                                                                              |
| `enterkeyhint`                                | `enter`, `done`, `go`, `next`, `previous`, `search`, `send`                                                                                                                      |
| `autocapitalize`, `autocorrect`, `spellcheck` | as on the web                                                                                                                                                                    |
| `autocomplete`                                | `username`, `password`, `new-password`, `one-time-code`, `email`, `tel`, `name`, `cc-number`, `cc-exp`, `cc-exp-month`, `cc-exp-year`, `cc-csc`, `postal-code`, `street-address` |

They pick the Android `inputType` and `imeOptions` and the iOS keyboard type, return key, capitalization, correction, secure entry and content type. `autocomplete` sets the iOS content type (iOS gets none for the card expiry and security code values). On Android 8 and newer every input with such a value takes part in Autofill, so a password manager can fill a username and a password together; a `password` or `new-password` value is only offered on a `type = "password"` input with no `inputmode`, which stays masked. `one-time-code` lets the keyboard offer a code from an SMS where the phone supports it, with no permission. Call `ui.AutofillCommit()` once a sign-in or sign-up has succeeded, and Android may offer to save what was typed. It does nothing elsewhere.

A code from an SMS needs nothing from the app but `autocomplete = "one-time-code"`: the keyboard or the autofill service may offer it, and the user taps to accept. There is no promise, so keep the field easy to type into. Put the code near the start of the message with the word "code" next to it. Android's SMS Retriever and User Consent APIs read a message without that tap, but they are part of Google Play services, which Salam does not include. The 11 character app hash at the end of a message belongs to the Retriever only, so it does nothing for a Salam app. For a web page, end the message with a line such as `@example.com #123456` to tie the code to that site.

Enter in a single line input runs its hint: `next` and `previous` move the focus, `done` closes the keyboard, anything else submits the form. A textarea keeps Enter for a new line.

The focused input scrolls into view above the keyboard, also near the bottom, in a textarea (the caret line follows as you type) or inside nested scrollers. A tap on something that is not an input closes the keyboard, and so does a scroll drag that starts outside the input; `ui.KeyboardDismiss(on_tap, on_drag)` turns either off. Back closes the keyboard before it goes to the router, and a keyboard hidden by the system drops the focus. Composition text from keyboards such as Chinese or Japanese shows as preedit, and the caret position goes to the keyboard.

## Safe areas {#safe-area}

The page root keeps away from the status bar, the navigation bar and the keyboard. By default these insets are padding of the page, so they scroll away with the content. The `safe_area` property (Persian `ناحیه امن`) changes that:

| Value     | Meaning                                                                                                                     |
| --------- | --------------------------------------------------------------------------------------------------------------------------- |
| `padding` | the default: insets are padding, content scrolls under the bars                                                             |
| `fixed`   | the scrolling content is clipped at the insets and stops at the bars and the keyboard, the page background still fills them |
| `none`    | ignore the insets, like `viewport-fit=cover` on the web                                                                     |

```
page:
    safe_area = "fixed"
end
```

## Back, dialogs and the router {#back}

The back button (Android) goes to the page router first and closes the app at the root. A `dialog` with `open` is a modal: centered, over a dimmed backdrop, with the page behind it blocked. The back button, Escape and a tap outside close it (`closedby = "none"` ignores the tap) and fire `close`, so bind the state:

```
dialog:
    open = shown
    close = (): shown = false end
end
```

## Right to left {#rtl}

A page is right to left when its `lang` is Persian, Arabic, Hebrew, Urdu and the like, when its source is written in Persian, or when the page has `dir = "rtl"`. The default reaches headings, paragraphs and input placeholders alike. `dir` on any element (`ltr`, `rtl`, `auto`) or the `direction` property changes that element and its children; only `auto` looks at the text and takes the first strong letter. The renderer is the same as on desktop, so a Persian page looks the same on every platform. System fonts are used, and they include Persian.

## Lifecycle and appearance {#lifecycle}

Pause, resume and low memory hooks (`ui.OnPause` and friends) tell the page when the user leaves, returns or when the system needs memory. Rotation and dark mode reach the page too: `device.IsDarkMode()` reads the setting and `device.OnChange` runs when it changes. Save what matters in `OnPause`, since the system may end a paused app without notice.

## The standard library on a phone {#std}

Files, threads, timers, sqlite, DNS, http and https, the clipboard and opening links work. SQLite is the only package with C sources that runs on Android; packages that link desktop system libraries do not. For the phone's own features see [Phone features](/learn/phone-device/).
