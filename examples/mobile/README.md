# Phone example apps

Small apps written in Salam that run on Android and iOS. Each one is a
single `page:` file next to a `salam.toml`; [backgammon](backgammon) has a few more.

| App                                       | What it shows                                                                                  | Permissions asked on Android                    |
| ----------------------------------------- | ---------------------------------------------------------------------------------------------- | ----------------------------------------------- |
| [gallery](gallery/main.salam)             | camera app, photo picker, saving photos, grid, share, delete                                   | none                                            |
| [files](files/main.salam)                 | folders and text files: create, edit, rename, delete                                           | none                                            |
| [device_info](device_info/main.salam)     | model, system, language, battery, network, clipboard, share, vibration, keeping the screen on  | network state, vibrate                          |
| [vault](vault/main.salam)                 | fingerprint or face prompt, encrypted storage                                                  | biometric                                       |
| [permissions](permissions/main.salam)     | asking for permissions, location, notifications, camera                                        | camera, microphone, location, notifications     |
| [contacts](contacts/main.salam)           | reading and searching the contact list, copy, share                                            | contacts                                        |
| [calendar](calendar/main.salam)           | events of the next seven days from the system calendar, adding and deleting one                | calendar                                        |
| [bluetooth](bluetooth/main.salam)         | Low Energy scan, connect, heart rate, a board running `hw.ble`                                 | Bluetooth, and location on Android 11 and older |
| [recorder](recorder/main.salam)           | microphone level meter, recording a wav file, playing it back, loopback with echo cancellation | microphone, audio settings                      |
| [camera](camera/main.salam)               | live camera frames: back and front camera, frame size and rate, torch, recording an MP4        | camera                                          |
| [midi](midi/main.salam)                   | MIDI devices: ports, notes of a keyboard played with a synth                                   | audio settings                                  |
| [webview](webview/main.salam)             | a web page inside the app: change its address, loaded and error messages, back button          | none                                            |
| [player](player/main.salam)               | a video in the page: play, pause, jump to the start, sound on and off, time, error message     | none                                            |
| [music](music/main.salam)                 | audio that goes on with the screen locked, lock screen and headset buttons                     | foreground service, wake lock                   |
| [gamepad](gamepad/main.salam)             | controllers: list, buttons, sticks, triggers and rumble                                        | vibrate                                         |
| [haptics](haptics/main.salam)             | predefined effects, repeated and one-off vibration patterns, what the device supports          | vibrate                                         |
| [scan](scan/main.salam)                   | live camera picture, reads a QR code or a barcode in it and shows the text                     | camera                                          |
| [documents](documents/main.salam)         | picking PDFs and pictures, editing a picture, saving to the gallery or as a file               | storage, only on Android 9 and older            |
| [share](share/main.salam)                 | receiving text, links and pictures from the share sheet, shortcuts of the app icon             | none                                            |
| [nfc](nfc/main.salam)                     | reading the links and texts of an NFC tag and writing one                                      | NFC, given without a question                   |
| [keystore](keystore/main.salam)           | a signing key in secure hardware: make, sign, delete, and where it is kept                     | biometric                                       |
| [transfer](transfer/main.salam)           | a download or upload that goes on in the background and after the app is closed, with cancel   | network state                                   |
| [login](login/main.salam)                 | a sign-in form that password managers can fill, and a code field for the code from an SMS      | none                                            |
| [speech](speech/main.salam)               | reading a text aloud, turning what you say into text, what speaking and listening are doing    | microphone                                      |
| [telephony](telephony/main.salam)         | SIM cards, a USSD code and its reply, call state, the dialer and messages                      | phone state and phone calls, send SMS           |
| [pages](pages/main.salam)                 | photographs sheets of paper, straightens each one and saves them as a multi-page PDF           | camera                                          |
| [cast](cast/main.salam)                   | plays a video on a DLNA TV or speaker: search, play, pause, seek and volume                    | none                                            |
| [widget](widget/main.salam)               | a counter shown in a home screen widget (Android only, built with Gradle)                      | none                                            |
| [track](track/main.salam)                 | live track on a map with speed, heading and distance                                           | location                                        |
| [map](map/main.salam)                     | a map with markers and a route, online tiles kept on the device, your position                 | location                                        |
| [system_events](system_events/main.salam) | log of sleep, power, heat, memory, display, drive, network and locale events                   | none                                            |
| [backgammon](backgammon/main.salam)       | a whole game: drawing, dragging, animation, a bot, sound, saving, two phones over Bluetooth    | Bluetooth, and location on Android 11 and older |

[plugin](plugin/app/main.salam) is different: a package with its own Java code
([plugin/battery](plugin/battery/battery.salam)) and an app that imports it, as a
template for [native plugins](../../docs/design/NATIVE_PLUGINS.md). It builds for
Android only and needs a JDK 21 and Gradle.

## Run one

You need a Salam release folder; Android needs nothing more. `salam run` also
needs `adb`; without it, build the APK, copy it to the phone and open it. See
[docs/MOBILE.md](../../docs/MOBILE.md).

```sh
cd examples/mobile/gallery
salam run --platform=android main.salam -o out
salam build --platform=ios main.salam -o out
```

The same file opens in a desktop window, which is handy while editing. Phone
features answer "not available" there.

```sh
salam run main.salam --ui=native
```

## Build for a desktop

All the apps also build as desktop programs for Linux, Windows and macOS:

```sh
salam build --ui=native main.salam --output=app
salam build --ui=native main.salam --target=x86_64-w64-windows-gnu --output=app.exe
salam build --ui=native main.salam --target=aarch64-apple-darwin --output=app-mac
```

Use `x86_64-apple-darwin` for an Intel Mac. The file manager works fully on a
desktop and keeps its files under the system temporary folder. The other apps
open, but photos, fingerprint, location, contacts, Bluetooth and device details
are only there on a phone. The camera app also shows a webcam's frames on Linux.

## Build for the web

Most of the apps also run in a browser from the same source file:

```sh
salam build --platform=web main.salam --output=index.html
```

| App           | In a browser                                                                                                     |
| ------------- | ---------------------------------------------------------------------------------------------------------------- |
| gallery       | Takes photos with the webcam or picks a file, then saves, shows and deletes them.                                |
| files         | Works as on a phone, on files kept in the browser.                                                               |
| calendar      | Builds, and says that there is no calendar.                                                                      |
| device_info   | Shows what the browser tells a page. The model is the browser name, and there is no app version.                 |
| permissions   | Camera, microphone, location and notifications use the browser's own prompts. There is no settings page to open. |
| track         | Follows the position the browser gives. A computer usually has no speed or compass.                              |
| map           | The browser loads the tiles itself, and the map shows the position with its own button.                          |
| camera        | Shows the live picture of a webcam or a phone camera. The torch needs a browser that offers it.                  |
| scan          | Reads a QR code or a barcode in the live picture, as on a phone.                                                 |
| documents     | Picks files and saves by download. Editing a picked picture and the gallery are only there on a phone.           |
| bluetooth     | Scanning opens the browser's device chooser. Needs Web Bluetooth (Chrome, Edge).                                 |
| nfc           | Works in Chrome on Android. Elsewhere it shows "This device has no NFC."                                         |
| keystore      | Makes software keys, kept in the browser. "Make a key in hardware" says that there is no such hardware.          |
| transfer      | Needs an installable build (`pwa = true`) in a Chromium browser; otherwise it says it is not supported.          |
| login         | Works as on a phone. The HTML `autocomplete` attribute is set, so the browser can fill the fields.               |
| vault         | Does not build. A page has no keychain and no fingerprint prompt of its own.                                     |
| contacts      | Does not build. A page cannot read the contact list.                                                             |
| share         | Builds. Shares arrive only in an installed app, and its shortcuts come from `salam.toml`.                        |
| telephony     | Opens the dialer and the message app. Everything else needs an Android phone.                                    |
| pages         | Works with a webcam as on a phone, and the PDF is kept in the page's own storage.                                |
| cast          | Casting is not available in a browser, and the app says so.                                                      |
| system_events | Logs what the browser tells: power, heat, displays, network and language.                                        |

`vault` and `contacts` stop with error E350, which names the call. To share a program
that uses one of those calls, put the call inside `if not defined(SALAM_JS):`.

Things that differ in a browser:

- Files live in the browser's `localStorage` for that site, about 5 MB in all.
  When it is full, writing fails the same way a full disk does. Photos are scaled
  down to at most 1280 pixels before they are saved.
- Every Salam page on the same site shares that storage.
- The camera, location and notifications need the page to be served over `https`
  or from `localhost`.
- A scheduled notification only arrives while the page stays open.
- `os.Open` and the `File` type are not available. Use the whole-file calls such
  as `fs.ReadText`, `fs.WriteText` and `fs.ReadAllBytes`.

## Discovery

`discovery` finds the server of `examples/lan-discovery` over mDNS: run
`server.salam` there on a computer on the same Wi-Fi, then press the button. It
has not been tried on a phone.

## Sign in with GitHub

`signin` opens GitHub in the system sign-in session (`device.authsession` with
`net.oauth`) and checks the redirect that comes back, on Android, iOS and the
desktop. Make an OAuth app on GitHub with the callback `salam-signin://callback`
for phones or `http://127.0.0.1/callback` for the desktop, and type its client
ID. The app stops at the code: GitHub wants the client secret to exchange it, so
that step belongs on your server. It has not been run against GitHub.

## Good to know

- The file manager works inside the app's own folders (data, documents and
  cache). Both systems let an app write there without asking. It does not browse
  the rest of the phone.
- The gallery shows the photos this app saved, not the whole photo library. The
  system picker and camera app hand over one photo at a time.
- The Bluetooth app scans; tap a device to connect. A heart rate sensor shows its
  beats per minute. A board running
  [ble_board.salam](../esp32c3/ble_board.salam) answers "Send hello" with the same
  text. Build that program for an ESP32-C3 through ESP-IDF, see
  [docs/FREESTANDING.md](../../docs/FREESTANDING.md). Neither has been tried with a
  real device.
- Android only shows the fingerprint or face prompt on Android 10 and newer.
- `main.script` and `main.out` next to each app are the headless UI test that CI
  runs.
