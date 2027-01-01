# Salam apps on Android

The page you write for the web and the desktop (`salam run page.salam --ui=native`)
runs unchanged on Android. The window layer draws the same pixels and the
phone only shows them and sends touch, keyboard and lifecycle events.

## Older Android versions

`--min-sdk N` takes any level from 14 (Android 4.0) up. Below 24 the APK also
gets a v1 (JAR) signature; below 18 that signature uses SHA-1 and an RSA key,
so the first such build makes `~/.salam/android/debug-rsa.pem` (about a
minute). With `--native` the program is linked against C library stubs for the
lowest level you ask for, so a function that did not exist yet on that Android
version is reported at build time instead of crashing the app on the phone;
levels 14 to 20 use the Android 4.0 set (`compiler/mobile/android`).

Where those stubs come from, first match wins:

1. `SALAM_ANDROID_SYSROOT`, when it is set.
2. A staged folder next to the compiler: `mobile/android-sysroot` in a
   release, `compiler/mobile/android-sysroot` in a source checkout, or the
   cache folder `~/.cache/salam/android-sysroot`.
3. With the NDK installed and none of those present, the build script makes
   the Android 4.0 stubs from the NDK once, into that cache folder (under a
   minute), so no setting is needed.

Without any of them, `salam build` warns that it links against the NDK stubs,
which start at level 21.

Limits:

- The 64-bit ABIs only exist from level 21, so they are built for 21 or
  higher whatever `--min-sdk` says.
- x86 is built natively at every level: its code is position independent,
  so the library has no text relocations, which Android refuses when
  `--target-sdk` is 23 or more.
- Before Android 5.0 the keyboard height is not reported to the page, because
  the host window does not resize.

SQLite works at every level and with no NDK: the staged folder carries it,
compiled once per ABI for the lowest level that ABI runs on (14 for
armeabi-v7a and x86, 21 for the 64-bit ABIs), with no text relocations and
checked against the C library of that level. The one call it needs that
Android 4.0 lacks, `mmap64`, is a small member of the 32-bit archives that
calls the older `mmap`. The x86 C code (SQLite and the host) is compiled with
`-mstackrealign` below level 24, as the NDK does, because older Android does
not keep the stack 16-byte aligned and SSE code would crash on a real CPU. SQLite is the only standard package with C
sources that runs on Android; the others link desktop system libraries.

Checked on emulators for Android 4.0.4 (API 15, x86) and 5.0 (API 21,
x86_64). On ARM, CI runs about 250 programs per ABI and loads the SQLite
page's library with the C library and dynamic linker of the official system
images: Android 7.0 for arm64-v8a, on an ARM processor, and Android 4.0.4 for
armeabi-v7a, under qemu. That covers the native backend, the built-in linker
and the C library calls. It does not start the Java side or draw anything, and
no ARM phone before 7.0 was tried.

## Build and run

You need a Salam release folder and nothing else: no Android Studio, SDK, NDK,
JDK or Gradle. The Java side of the app is compiled when Salam is released, the
folder `mobile/android-sysroot` holds the C library stubs, start files, compiler
runtime, prebuilt host objects and SQLite (about 10 MB), and Salam compiles,
links, packages and signs the app itself. This works the same on Linux, macOS and
Windows (`salam.exe build --platform=android app.salam -o out`), in folders with
spaces or Persian letters too. Without `adb`, copy `app.apk` to the
phone and open it to install it.

With an NDK installed, the program goes through C and the NDK's clang unless
you ask for `--native` or `--llvm`. With no NDK the native backend is picked by
itself. The NDK is taken from `ANDROID_NDK_HOME`, or from the `ndk` folder of
the SDK in `ANDROID_HOME`, `ANDROID_SDK_ROOT` or the folder Android Studio uses.

A source checkout has no `android-sysroot`.
`tools/bash/stage-android-sysroot.sh OUT [NDK]` makes it from an NDK, and
`SALAM_ANDROID_SYSROOT` names such a folder; it downloads SQLite once from
sqlite.org, and `--no-sqlite` leaves SQLite out.

`--llvm` needs the in-process LLVM of a release compiler, or a `clang` on the
`PATH` that reads the LLVM IR Salam writes (`clang-22` is tried first). It
only compiles the IR to an object, so it needs no Android files of its own.

A debug key is made on the first build and kept in `~/.salam/android`. Keep it:
a phone only updates an app that is signed with the same key. `--key KEY.pem
--cert CERT.pem` sign with your own key (RSA or P-256, not encrypted). Such a
pair is made with:

```
salam build --platform=android -- --new-key mykey --name "My Name"
```

which writes `mykey/key.pem` and `mykey/cert.pem`. Keep both safe and private, and
never publish `key.pem`.

`--aab` makes the App Bundle that Google Play asks for, also without Java or the
SDK. Google Play only takes a signed bundle, so give it your key:

```
salam build --platform=android app.salam -o out -- --aab --key mykey/key.pem --cert mykey/cert.pem
```

This key is the upload key of Google Play; Google signs the apps it hands out with
the app signing key that you set up in the Play Console. Without `--key` the
bundle is written unsigned, and the build says so.

Gradle is still used for `--keystore`, and with
`--gradle`. It needs the Android SDK and a JDK 21. When `JAVA_HOME` is not set
the build looks for a JDK 21 from the system, Homebrew or Android Studio before
trying `java` on the `PATH`. A source checkout, and a package built from source
(Homebrew, the AUR `salamlang` package), also uses Gradle until
`tools/bash/build-android-dex.sh` (which needs that JDK) has compiled the Java
side once. The build says so when it falls back to Gradle.

```
salam run --platform=android app.salam -o out
```

In a project folder, `salam build --platform=android` builds the
same app into `build/android` and `salam run --platform=android` also installs
and starts it, with the default options. Given a source file and `-o`, they
take the options below after `--`, for example
`salam build --platform=android app.salam -o out -- --abi x86_64`.

A release archive carries the build files next to `std/`; from a source
checkout the compiler finds them too. Set `SALAM_MOBILE_ROOT` to point at
another folder. The build itself is the Salam program in `compiler/mobile/tool`;
the compiler builds it once and keeps it in the user cache, so the first app
takes a few seconds longer. `tools/bash/build-android-app.sh` runs the same
program with the same options.

This builds `out/app.apk` for arm64, installs it on the connected phone or
emulator and starts it. Other options:

| option | meaning |
| --- | --- |
| `--abi arm64-v8a,x86_64` | ABIs to build, or `all` for arm64-v8a, armeabi-v7a and x86_64 (release builds default to all three, debug builds to arm64-v8a) |
| `--split` | one APK per ABI, `out/app-arm64-v8a.apk` and so on, instead of one APK with every ABI |
| `--size` | build for size: `-Oz`, identical code folding, symbols stripped |
| `--no-strip` | keep the symbols in the library |
| `--id ir.example.app` | application id |
| `--name "My App"` | label under the icon |
| `--icon icon.png` | one square PNG (1024 px is best), scaled by Salam to every size: adaptive icon with a themed (monochrome) layer plus legacy mipmaps |
| `--icon-bg "#2A6DF4"` | background colour of the adaptive icon (default white) |
| `--splash-color "#101820"` | launch screen colour (default white, black in the dark theme) |
| `--splash-icon logo.png` | launch screen icon (default: `--icon`) |
| `--release --key key.pem --cert cert.pem` | release APK signed with your key |
| `--release --keystore my.jks --keystore-pass P --key-alias A` | release APK signed with a Java keystore (Gradle) |
| `--keep` | keep the build files: `out/project` (the Android project) and `out/work` (generated C and object files). Without it, and without `--no-apk` or Gradle, only the APK or bundle is left |
| `--gradle` | build with Gradle instead of the Salam packager |
| `--aab --key key.pem --cert cert.pem` | signed App Bundle for Google Play, `out/app.aab` |
| `--new-key DIR` | only make a new `key.pem` and `cert.pem` in `DIR`; `--name` is the name in the certificate |
| `--native` | build the program's code with Salam's native backend and built-in linker; the C host and the stubs come from the NDK or from `mobile/android-sysroot` (arm64-v8a, armeabi-v7a, x86_64 and x86) |
| `--llvm` | like `--native`, but the program's code comes from the LLVM backend; the built-in linker still links it |

Ready made apps that use the camera, files, biometrics, permissions and device
details are in [examples/mobile](../examples/mobile/README.md).

## Size

The build prints the size of each library and of the APK. For the counter example
(`tests/en/ui/counter.salam`, release build), packaged by Salam (not Gradle) and
measured with the NDK 30.0.16248370, sizes in bytes:

| arm64-v8a build | libsalamapp.so | APK |
| --- | --- | --- |
| `-O2`, symbols kept (`--no-strip`) | 1,595,000 | 866,980 |
| `-O2`, stripped (release default) | 1,364,136 | 812,604 |
| `--size` (`-Oz`, `--icf=all`, stripped) | 1,010,376 | 654,016 |

`--size` makes this APK about 20 percent smaller than the default. With `--abi all`,
`--size` and `--split` the APKs are 654,016 (arm64-v8a), 665,482 (armeabi-v7a) and
635,493 (x86_64) bytes. Build with `--keep`
to see what a library was built for:
`file out/project/app/src/main/jniLibs/x86_64/libsalamapp.so`.

What an app does not use stays out of it. The library exports only its JNI
functions, so the linker drops device code the program never calls. The Java side
comes ready made in four sets, and the build takes the smallest one that has every
class the library names:

| set | device features | compressed bytes |
| --- | --- | --- |
| `core` | none of the optional ones | 83,540 |
| `phone` | camera, location, secure storage, sign-in, links to other apps, vibration, device state | 107,149 |
| `play` | sound, vibration, sensors, gamepads, Bluetooth | 110,515 |
| all | every feature, also for an app that mixes the sets above | 186,846 |

A one-file page with no image also leaves out the image decoders.

## Version, identity and salam.toml

| option | Android | iOS |
| --- | --- | --- |
| `--version 1.2.0` | `versionName` | `CFBundleShortVersionString` |
| `--build 7` | `versionCode` | `CFBundleVersion` |
| `--min-sdk 26` / `--min-ios 16.0` | `minSdk` (24 by default, 14 or more: Android 4.0 and later) | `MinimumOSVersion` and the compile target (15.0 by default, 12.0 or more) |
| `--target-sdk 35` | `targetSdk` | |
| `--tv` (`tv = true` under `[android]`) | Android TV launcher entry, no touchscreen needed, the icon as banner | |
| `--orientation portrait\|landscape\|auto` | `screenOrientation` (landscape turns to either side) | supported orientations |
| `--category productivity` | `appCategory` (game, social, productivity, music, video, photo, news, maps) | `LSApplicationCategoryType` (also utilities, education, finance, health, lifestyle, travel, weather, business, entertainment, sports, books, food, reference) |

### TV remotes

On Android TV the arrows of the remote move the focus between the controls of a page and the
middle button presses the focused one. Left and right still move the cursor in a text field and
the thumb of a slider. When nothing lies in that direction, up and down scroll the page.

Options do not have to be repeated: a `salam.toml` next to the page (or `--config FILE`)
can hold them, and `salam init` writes the `[app]` table for a dsl project. The `[app]` table
holds every key the platforms share (`id`, `name`, `version`, `build`, `icon`, `orientation`,
`category`, `permissions`, ...) and is the same table the desktop bundle reads. The plain
`[android]` and `[ios]` tables hold the platform keys (`min_sdk`, `target_sdk`, `abi`,
`keystore`, `key_alias`, `min_ios`, `team`, `profile`, `sign_identity`) and override `[app]`.
`[app.mobile]`, `[app.android]` and `[app.ios]` from earlier releases still work. Keys are the
option names with underscores. The whole table of keys is in [PROJECT_FILE.md](PROJECT_FILE.md).

```toml
[app]
id = "ir.example.notes"
name = "Notes"
version = "1.2.0"
icon = "icon.png"

[app.mobile]
build = 7
orientation = "portrait"
splash_color = "#101820"
permissions = ["camera"]

[app.android]
min_sdk = 26
abi = "arm64-v8a,x86_64"

[app.ios]
min_ios = "16.0"
```

An option on the command line wins over the file, and the file wins over the built-in default.
`salam build --platform=android` passes extra script options after `--`, and they win too.
Passwords never go in the file: use `--keystore-pass` and `--key-pass`, or the environment
variables `SALAM_KEYSTORE_PASS` and `SALAM_KEY_PASS`. A key the scripts do not know, or a
password key, gives a warning. `--dry-run` prints the settings the build would use and exits
before it needs the SDK.
Paths in the file (`icon`, `splash_icon`, `fonts`, `assets`) are relative to the file.

Files such as images go in the APK with `--assets DIR` (`tools/bash/build-android-app.sh`).
They are copied to `$HOME/assets` when the app starts, and a page names one with
the `asset:` prefix: `image: url = "asset:logo.png"` for `DIR/logo.png` (folders
keep their names, `asset:icons/menu.png`). `--fonts DIR` does the same for `.ttf`,
`.otf` and `.ttc` files. A path to any other readable file works too. Images are
PNG, JPEG, GIF, BMP or WebP; SVG is not supported on the native UI, so convert it
to PNG (the run prints `ui: image NAME: SVG is not supported...` and the image
stays empty). An image that cannot be read draws a grey box when it has a size.

On both platforms the host remembers the page background it drew last and paints it behind
the next launch, so a dark page does not start with a white frame.

What the program prints goes to logcat: `adb logcat -s salam`.

To try touch on an emulator without a tap tool, start the activity with a
`salam-script` extra. It takes the same steps as the iOS `-salam-script`
(table below) and sends them through the same event queue as real touches,
after the first drawn frame. Coordinates are dp, like iOS points:

```
adb shell "am start -n app.example.app/ir.salamlang.host.SalamActivity --es salam-script 'wait 1000;tap 100,200;swipe 100,500,100,100'"
```

Quote the whole script for the device shell, since `;` ends a command there.

A touch the system takes away (a back gesture, a call, a system dialog) arrives
as `pointercancel`. An element with `touch action = "none"` gets every finger as
`pointerdown`, `pointermove`, `pointerup` and `pointercancel` instead of a
scroll, with the finger number in `ui.CurrentEvent().pointer` and the position
inside the element in `local_x` and `local_y`. Drop what was being dragged on
`pointercancel`, as no `pointerup` follows it.
Without the extra the host reads the system property `debug.salam.script`
(`adb shell setprop debug.salam.script 'tap 100,200'`, 91 characters at most)
and then the file `files/salam-script` in the app directory
(`adb shell run-as PKG sh -c 'cat > files/salam-script'`). The script runs once
per process. The parser is in `compiler/mobile/host/common/salam_host_common.c`.

## Screen readers

A native page builds one accessibility tree from its elements: a role and a name for every button, link, field, heading, image and list, their states (checked, expanded, disabled, focused), and only the open dialog while one is open. `ui.AccessDump()` returns that tree as text, so a test can check what a screen reader is told:

```text
window "Sign up"
  heading 1 "Create an account"
  textbox "Your name" required editable
  checkbox "I agree" unchecked clickable
  button "Send" disabled
```

Names come from `aria label`, `aria labelledby`, a `label`, `alt`, the content, `title` or `placeholder`. A password field only gives one dot per character.

On Android the app hands this tree to TalkBack, with touch exploration, click, text entry and slider steps. It is compiled and tested without a screen reader, so it has not been tried with TalkBack on a phone yet. There is no provider for iOS, Windows or macOS yet.

On Linux desktops the same tree is served to Orca and other AT-SPI clients. A page joins the accessibility bus when the desktop says that assistive technology is on (`org.a11y.Status`); `SALAM_A11Y=1` turns it on regardless and `SALAM_A11Y=0` keeps it off. Elements have their role, name, value and states, actions, text entry, sliders and announcements of live regions. Positions are relative to the window, not the screen. It is tested with the AT-SPI library that Orca uses, not yet by listening to Orca.

## Packages with Android code

A package of the project (or the project itself) can bring Java or Kotlin code:

```toml
[plugin.android]
dir = "android"
dependencies = ["com.google.code.gson:gson:2.11.0"]
```

The folder is laid out like an Android library without its build file:
`AndroidManifest.xml` (optional), `java/`, `kotlin/`, `res/`, `assets/`, and
for a vendor SDK that ships compiled files, `libs/*.jar`, `libs/*.aar` and
`jniLibs/<abi>/*.so`.
`import gui.plugin` calls a `public static String method(Activity, String)` of it:

```salam fragment
reply := try plugin.Call("ir.example.battery.Level", "read")
```

The code sends something later with
`ir.salamlang.plugin.SalamEvents.post(name, text)`, and the program receives it
with `plugin.On(name, hook)`. `examples/mobile/plugin` is a complete package and
app.

The build then goes through Gradle (a JDK 21 and the Android SDK) and merges the
manifests. There is no iOS half yet.
[design/NATIVE_PLUGINS.md](design/NATIVE_PLUGINS.md) has the details.

## Picture in picture

`device.pip` is one API for Android and the web. On Android it moves the whole
app into picture in picture (Android 8 or later): `pip.Enter()`, or `pip.EnterOnLeave(true)` to do it when the user leaves.
The manifest allows it only when the program uses the package.
A floating app is on screen, so the camera and media players keep going until
it is hidden, although `OnPause` handlers still run (`pip.IsActive()` is true
in them). A file picker or share sheet that the app opens does not count as the
user leaving. There is no iOS
half yet, and it has not been tried on a phone.

## Web view

The `web view` element (`نمایش وب`) is the same on the web and on Android. On
the web it is an `iframe`; on Android it is an `android.webkit.WebView` laid
over the element's box. The source of the page does not change.

```
web view:
    url = "https://www.salamlang.ir"
    width = 100%
    height = 70vh
    load = (): state = "Loaded" end
    error = (): state = "Could not load the page" end
end
```

It is 300 by 150 when no size is set. It follows the layout, scrolling and
clipping of the page, appears in `each` rows like any element, and is closed
when its element leaves the page. A new `url` loads into the same view, so its
history carries on, and Back goes back in that history before it reaches the
page router.

What `url` may be: `https://`, `http://` (Android refuses clear text traffic by
default, so most `http` addresses fail), `data:text/html`, `about:blank`, or a
file packaged with `--assets DIR` (`url = "help.html"` or `"asset:help.html"`).
`file:`, `content:`, `intent:` and `javascript:` are refused.

What a page inside it may do:

- Run its own JavaScript and keep storage, like in a frame. With `sandbox` set,
  scripts need `allow-scripts` and storage needs `allow-same-origin`; the other
  `sandbox` words and `allow` are not read, and camera, microphone and location
  are always refused.
- Nothing of the app: there is no JavaScript bridge, no file or content access,
  no mixed content and no third party cookies. App files are served only to the
  app's own pages.
- Open `mailto:`, `tel:`, `sms:` and `geo:` links in their apps, only after a
  touch. Other schemes are dropped. New windows, downloads and file upload
  buttons do nothing.

The view is a native one above the page, so it moves a frame after the page
while scrolling, and does not follow CSS transforms or rounded corners. A
dialog, an open list, or a positioned box with a background drawn over it cuts
it back or hides it. A drag that starts inside it scrolls the web page, not
yours.

On iOS and desktop there is no embedded browser yet: the element shows a
placeholder with the address, and pressing it opens an `http` or `https`
address in the system browser. The `INTERNET` permission is already part of
every Android app Salam builds. The Android view is compiled into the app
shell; it has not been run on a phone or an emulator yet.

`examples/mobile/webview` is a small app that uses it.

## Home screen widgets

A widget is declared in the project's `salam.toml` and filled by the program
with `gui.widget`:

```toml
[widget.today]
title = "Today"
description = "The next task"
size = "2x1"
```

```salam fragment
_shown := widget.Update("today", widget.Content { title = "3 tasks", progress = 0.4 })
```

Android only for now, built through Gradle.
[design/HOME_WIDGETS.md](design/HOME_WIDGETS.md) has the details.

## iOS

```
salam build --platform=ios app.salam -o out
xcrun simctl install booted out/App.app
xcrun simctl launch booted app.salam.app
```

`tools/bash/build-ios-app.sh` takes `--out`, `--device`, `--id`, `--name` and `--permission NAME`
(`camera`, `microphone`, `location`, `notifications`, `contacts`, `bluetooth`) for the usage description
the system shows in its permission dialog. The build adds
`NSLocationWhenInUseUsageDescription` when the program calls
`device.RequestLocation`. `device.SetBackgroundLocation` keeps a location watch going
in the background; only a program that calls it gets the foreground service and
its permissions on Android, or the `location` background mode and
`NSLocationAlwaysAndWhenInUseUsageDescription` on iOS. The camera and photo library descriptions when
it calls `device.PickPhoto` or `device.TakePhoto`. The default target is the
simulator; `--device` builds for a phone (see below). `--icon icon.png` (one square PNG, 1024 px is best) is compiled into an
AppIcon asset catalog with actool, or written as loose PNG files when actool is missing.
`--splash-color` and `--splash-icon` fill the `UILaunchScreen` dictionary through the same
catalog; without them the launch screen is the system background.

### Without a Mac

On Linux and Windows the same command needs nothing but a Salam release folder: no Xcode, no
Apple SDK and no clang.

```
salam build --platform=ios app.salam -o out -- --ipa
```

It builds for a phone (arm64, iOS 14 or newer) and writes `out/App.app` and `out/App.ipa`. The
release carries `mobile/ios-pack`: Salam's own iOS host, compiled once, and link stubs that list the
system functions the host and std call. It holds no file of Apple's. Salam's native backend compiles
the program, the built-in linker links it, and the app asks for the same permissions as with Xcode.
A system function that is missing from the stubs stops the build with its name. The list is
`compiler/mobile/ios/pack.syms`; `tools/bash/build-ios-pack.sh --refresh` writes it again on a Mac.

| | with Xcode | without Xcode |
| --- | --- | --- |
| phone app and `.ipa` | yes | yes |
| signing for a phone | `--team`, `--profile`, or as without Xcode | `--key`, `--cert`, `--profile` |
| simulator | yes | `--simulator` builds the arm64 app; running it needs a Mac |
| oldest iOS | 12.0 | 14.0 |
| icon | asset catalog | loose PNG files in the app |
| launch screen colour and image | yes | no, it is the system background |
| App Store | yes | no, Apple takes only apps built with its current Xcode |

### Signing without a Mac

An iPhone only runs an app signed with a certificate from Apple, so this part needs an account in
the paid Apple Developer Program: Apple's site gives certificates to its members only.

1. Make a key and a certificate request: `salam build --platform=ios -- --new-key keys --name "Your Name"`
   writes `keys/key.pem` and `keys/request.certSigningRequest`. Keep the key private.
2. On <https://developer.apple.com/account/resources>, upload the request under Certificates (iOS App
   Development for your own phones) and download the `.cer` file.
3. There, add the phone under Devices, add an App ID equal to your `--id`, and make a provisioning
   profile for that App ID, certificate and phone. Download the `.mobileprovision` file.
4. Build:

```
salam build --platform=ios app.salam -o out -- --ipa --id ir.example.notes \
    --key keys/key.pem --cert development.cer --profile notes.mobileprovision
```

Salam checks first that the key, the certificate, the profile and the bundle id belong together and
have not expired. Then it seals the files of the app and signs it. The signature also needs Apple's
intermediate certificate. Salam downloads it once from the address in your certificate
(`certs.apple.com`) and keeps it in the user cache; `--chain FILE.cer` gives it by hand.

To install the `.ipa`, use a tool such as `ideviceinstaller -i out/App.ipa` from libimobiledevice.

CI signs an app on Linux with a test certificate and checks it with Apple's `codesign`. An app signed
this way has not been tried on a real iPhone yet.

On a Mac without Xcode the build works the same way. With Xcode it uses Xcode; set
`SALAM_IOS_PACK` to an `ios-pack` folder to build without it. CI builds the smoke page on Linux and
on Windows and taps it on a simulator.

### Simulators on Intel Macs

A simulator build is for the processor of the Mac it runs on: arm64 on Apple
silicon, x86_64 on an Intel Mac. `--sim-arch arm64` or `--sim-arch x86_64`
picks one. Apple silicon runs the x86_64 app through Rosetta.

### Older iOS versions

`--min-ios VERSION` takes 12.0 or newer; 12.0 is the oldest iOS that current
Xcode builds for. Below 14.0 the launch screen is a small storyboard that
ibtool compiles from `--splash-color` and `--splash-icon` (the
`UILaunchScreen` dictionary only exists from iOS 14), and below 13.0 the app
leaves out the scene manifest and runs from its app delegate, which is how
iOS 12 starts every app. The host checks each newer call at runtime and
falls back on older systems: the photo picker becomes `UIImagePickerController`
before iOS 14, location and Bluetooth permission use the older status calls,
the default background is white or black before iOS 13, and hardware key codes
are not reported before iOS 13.4. The host is compiled with
`-Werror=unguarded-availability-new`, so an unchecked newer call stops the
build. The Arm simulator starts at iOS 14, so an arm64 simulator build always gets
14.0 as its compile target. CI builds the smoke page for iOS 12.0 and runs it on
the current simulator, which takes the app delegate path; no iOS 12 or 13
system was run.

### Running on a phone

`--native` compiles the program with Salam's native backend (`--emit-obj` for the iOS triple) and lets Xcode's clang build the host and link the app; the host's `main` is renamed so the program's own `main` becomes the thread entry. With `--linker builtin` as well, Salam's own Mach-O linker links the app instead of Xcode's ld: the program, the Objective-C host, clang's `libclang_rt` for `@available`, and the SDK's `.tbd` stubs for the frameworks, `libobjc` and `libSystem`, with `_salam_host_main` as the entry. Xcode's clang still compiles the host, and `codesign` still signs the bundle.

`--device` builds the arm64 slice against the iphoneos SDK, with no bitcode (Xcode no longer
accepts it). `vtool -show-build App.app/App` reports `platform IOS`. A phone only runs an app that
is signed with a certificate and a provisioning profile of yours, which the build cannot create:

1. Join the Apple Developer Program (or use a free personal team for your own phone) and
   register the phone. In Xcode, Settings, Accounts, add your Apple ID and create an
   Apple Development certificate. `security find-identity -v -p codesigning` lists it.
2. Create an App ID that equals your bundle id (`--id`) and a development provisioning profile
   for it and the phone, in the developer portal or by building any app with that id once in
   Xcode. Download the `.mobileprovision`.
3. Build and sign:

```
salam build --platform=ios app.salam -o out -- --device --id ir.example.notes \
    --team ABCDE12345 --profile notes.mobileprovision --sign-identity "Apple Development: Name (XXXXXXXXXX)"
xcrun devicectl device install app --device DEVICE_ID out/App.app
```

`--team` is the 10 character team id, `--profile` is embedded and its entitlements are used as
they are, and `--sign-identity` defaults to `Apple Development`. Without `--team` and `--profile`
a device build is signed ad hoc, which a phone refuses, and the script says so.

`--ipa` builds for a device and also writes `out/App.ipa` (the `Payload` folder in a ZIP). For
TestFlight and the App Store sign with a distribution certificate and an App Store profile, then
upload the `.ipa` with Transporter or `xcrun altool`.

The device calls (`gui.device`) work the same as on Android: share sheet,
haptics, permissions, local notifications, one shot location, photo picker and
camera. Composition text from keyboards such as Chinese or Japanese shows as
preedit, and the caret position goes to the keyboard. There are no bundled
fonts.

To try touch on the simulator without a tap tool, launch with
`-salam-script` (points, steps separated by `;`, run after the first frame):

```
xcrun simctl launch booted app.salam.app -salam-script "tap 100,200;swipe 100,500,100,100;pinch 200,400,2.0"
```

| step | meaning |
| --- | --- |
| `tap X,Y` | one tap |
| `long X,Y[,MS]` | press and hold (900 ms by default) |
| `swipe X1,Y1,X2,Y2[,MS]` | drag one finger (300 ms by default) |
| `pinch X,Y,SCALE[,MS]` | two fingers around the point, spreading to SCALE times the start distance |
| `type TEXT`, `mark TEXT`, `unmark`, `back` | text, composition text, commit it, delete backward |
| `wait MS` | pause |

`-salam-tap X,Y` still works for one tap.

The script starts 1.5 s after the first frame, so on a slow or busy machine put
a `wait` first (`wait 3000;tap 100,200`). It sends touches to the app view
only: system dialogs (the notification permission prompt, the photo picker) can
not be tapped with it, and `xcrun simctl privacy` can grant location and photos
but not notifications. Read a page's `println` output with `xcrun simctl launch
--console-pty`; a plain `--console` pipe buffers it. The CI job builds the
compiler from the checkout (a release compiler may predate the iOS target),
builds `compiler/mobile/host/ios/smoke.salam` and taps it with `-salam-script` on a
simulator.

## Crashes

A panic or a fatal signal (SIGSEGV, SIGABRT and the like) writes the panic
message, the signal and a backtrace of the crashing thread to logcat (tag
`salam`) or NSLog, and to `crash.txt` in the app files folder (`Documents` on
iOS). The next launch shows the text in a dialog, logs it and moves the file to
`crash.last.txt`. On iOS a frame shows the nearest exported symbol, so a private
function appears under a neighbour, and SIGTERM flushes the output and exits.

On Android a debug build without `--size`, or any build with `--no-strip`, names
every function. A stripped build prints addresses only. Build it with `--keep`
and the library with its symbols stays in `out/work/<abi>/libsalamapp.so`; look
an address up with the NDK's
`llvm-symbolizer --obj=out/work/arm64-v8a/libsalamapp.so 0x1234`. Keep that file
for every version you publish: another build has other addresses.

## Memory, processor and frames

The usual Android tools see a Salam app like any other native app. The library of the app is
`libsalamapp.so`, and `ID` is the package name given with `--id`.

- Memory: `adb shell dumpsys meminfo ID`. Canvases, images and Salam values are under `Native Heap`.
- Processor: a debug build (without `--release`) can be sampled with `simpleperf` from the NDK,
  for example `simpleperf record --app ID -g --duration 10`.
- Time of a frame: read `time.MonoMillis()` at the start and the end of your drawing function. At
  60 frames per second a frame has about 16 ms.

## What works

- Layout, text (Persian included, system fonts), colors, scrolling with fling,
  media queries and `page.touch`.
- Touch: tap, long press, drag scroll. Long press or a double tap in a text
  input selects the word and shows two drag handles and a floating bar with
  Cut, Copy, Paste and Select all (drawn by the page, in Persian on a right to
  left input). Dragging a handle extends the selection, a tap on the selected
  text shows or hides the bar, and Paste uses the system clipboard. A password
  input has no Cut or Copy. In a headless script `selui` prints the selection
  state, `seltap copy|cut|paste|all` presses a bar button and `selhandle
  start|end X Y` drags a handle.
- Pinch: a second finger starts a pinch and cancels the tap, long press and
  drag of the first. Elements get `pinch` while the fingers move and
  `pinchend` when one lifts; both bubble from the element under the middle of
  the fingers. `ui.CurrentEvent().scale` is the finger distance divided by the
  distance at the start (above 1 spreading, below 1 pinching in) and `x`, `y`
  are the middle. In a headless script, `pinch #id 2` spreads two fingers.

  ```
  box:
      pinch = (): zoom = ui.CurrentEvent().scale end
  end
  ```

- Right to left: a page is right to left when its `lang` is Persian, Arabic,
  Hebrew, Urdu and the like, when its source is written in Persian, or when
  the page has `dir = "rtl"`. The default reaches headings, paragraphs and
  input placeholders alike. `dir` on any element (`ltr`, `rtl`, `auto`) or
  the `direction` property changes that element and its children; only
  `auto` looks at the text, taking the first strong letter. The same
  renderer draws this on Android and iOS as on desktop.
- `dialog` with `open` is a modal: centered, over a dimmed backdrop, with
  the page behind it blocked. The back button, Escape and a tap outside close it
  (`closedby = "none"` ignores the tap) and fire `close`, so bind the state:
  `dialog: open = shown close = (): shown = false end end`.
- The keyboard matches the input. `type` (`email`, `url`, `tel`, `number`,
  `password`, `search`), `inputmode` (`text`, `numeric`, `decimal`, `tel`,
  `email`, `url`, `search`, `none`), `enterkeyhint` (`enter`, `done`, `go`,
  `next`, `previous`, `search`, `send`), `autocapitalize`, `autocorrect`,
  `spellcheck` and `autocomplete` (`username`, `password`, `new-password`,
  `one-time-code`, `email`, `tel`, `name`, `cc-number`, `cc-exp`,
  `cc-exp-month`, `cc-exp-year`, `cc-csc`, `postal-code`, `street-address`) pick the Android `inputType` and
  `imeOptions` and the iOS keyboard type, return key, capitalization,
  correction, secure entry and content type. `inputmode = none` shows no
  keyboard. Enter in a single line input runs the hint: `next` and `previous`
  move the focus, `done` closes the keyboard, anything else submits the form.
  A textarea keeps Enter for a new line. `autocomplete` sets the iOS content
  type (iOS gets none for the card expiry and security code values). On Android 8 and newer it also gives the focused input an Autofill
  hint (one input at a time); `password` and `new-password` are only offered
  on a `type = "password"` input with no `inputmode`. `one-time-code` lets the keyboard offer a
  code from an SMS where the phone supports it, with no permission. Android
  shows no "save password" prompt yet.
- The focused input scrolls into view above the keyboard, also when it sits
  near the bottom, in a textarea (the caret line follows while you type new
  lines) or inside nested scrollers. A tap on something that is not an input
  closes the keyboard, and so does a scroll drag that starts outside the
  input; `ui.KeyboardDismiss(on_tap, on_drag)` turns either off. Back closes the
  keyboard before it goes to the router, and a keyboard hidden by the system
  drops the focus.
- The soft keyboard follows the focused input; the page root keeps away from
  the status bar, the navigation bar and the keyboard. By default the system
  insets are padding of the page, so they scroll away with the content and
  content slides under the status bar. `safe_area` (`ناحیه امن`) on the page
  changes that: `padding` is the default, `fixed` clips the scrolling content
  at the insets so it stops at the status bar, the navigation bar and the
  keyboard while the page background still fills them, and `none` ignores the
  insets, like `viewport-fit=cover` on the web.

  ```
  page:
      safe_area = "fixed"
  end
  ```

- Back goes to the page router first and closes the app at the root.
- Pause, resume and low memory hooks (`ui.OnPause` and friends), rotation, dark
  mode. In the browser `OnPause` and `OnResume` follow the visible state of the
  tab.
- Standard library: files, threads, timers, sqlite, DNS, http and https,
  clipboard and opening links.
- Device features through `gui.device` (same calls on every platform, false
  or empty where a system has no such feature): `device.Share(text, url)`
  opens the share sheet, `device.Haptic(kind)` and `device.Vibrate(ms)` give
  feedback (the build adds the `VIBRATE` permission only when you call
  `Vibrate`). The `device.soundfx` package plays the short sounds of a game,
  up to 32 at once with little delay. `device.CheckPermission` and `device.RequestPermission` handle
  runtime permissions; declare them with `--permission camera` (also
  `microphone`, `location`, `notifications`, `contacts`, `bluetooth`, or any Android
  name such as `android.permission.NFC`) when you build, and call
  `device.OnChange` to react when the dialog closes. `device.ShowNotification`,
  `device.ScheduleNotification` and `device.CancelNotification` post local
  notifications (the build declares `POST_NOTIFICATIONS` when you use them).
  `device.RequestLocation`, `device.LocationStatus` and `device.LastLocation`
  give a one shot position (the build declares the location permissions). `device.PickPhoto` and
  `device.TakePhoto` open the system photo picker and the camera app, then
  `device.LastPhoto` is the path of a JPEG copy in the cache directory.
  `device.DataDir`, `device.CacheDir`, `device.DocumentsDir` and
  `device.TempDir` give the app folders (empty on a desktop). `device.SecureSet`, `device.SecureGet` and
  `device.SecureDelete` keep small secrets in the Android Keystore or the iOS
  Keychain.
  `device.Model`, `device.OSName`, `device.OSVersion`, `device.Language`,
  `device.Languages`, `device.TimeZone`, `device.ScreenDensity`,
  `device.AppVersion`, `device.BuildNumber`, `device.IsDarkMode`,
  `device.BatteryLevel` and `device.IsCharging` describe the phone and the app.
  `device.Network` says offline, Wi-Fi, cellular, ethernet or other, and a
  change of connection runs `device.OnChange` (the Android build declares
  `ACCESS_NETWORK_STATE` when you call it).
  Build with `--scheme NAME` (both platforms) or `--link-host HOST` (Android
  app links) to let links open the app: `device.LaunchURL` is the link that
  started it, `device.OnOpenURL` runs with links that arrive while it runs, and
  `device.OpenSettings` opens the settings page of the app.
  `share_types = ["text/plain", "image/*"]` under `[app]` puts an Android app
  in the share sheet for these types (`text/plain` is also text and links), and
  `device.launcher` hands over what arrives. `launcher.SetShortcuts` sets the
  shortcuts of the icon (Android 7.1 and newer, and iOS), and
  `launcher.SetBadge` puts a number on it (iOS, with the notification
  permission).
  `launcher.RequestReview` asks for a store rating on Android through Play's
  in-app review, for apps that add the library: keep an `android/` folder next
  to `salam.toml` and name it there.

  ```toml
  [plugin.android]
  dependencies = ["com.google.android.play:review:2.0.2"]
  ```

  On iOS the same call shows the StoreKit prompt and needs no setup. Android
  apps without the library and every other platform have `launcher.HasReview`
  false. The store decides whether the dialog appears, and does not say if it
  did.
  `device.KeepAwake`, `device.LockOrientation`, `device.Immersive`,
  `device.SetBarStyle` and `device.SetBrightness` control the screen at run
  time (`--orientation` still sets the start).
  `device.Contacts` reads names, phone numbers and email addresses, and
  `device.BluetoothStatus`, `device.ScanBluetooth` and `device.BluetoothDevices`
  find Bluetooth Low Energy devices nearby; `device.ble` connects to them.
  `device.bleserver` turns the phone itself into a device others connect to, so
  two phones can talk without internet, and `device.rfcomm` opens Classic
  Bluetooth links on Android.
  The build declares what these need when you call them.
  `device.CanAuthenticate`, `device.Authenticate` and `device.AuthStatus` show
  the fingerprint or face prompt (Android 10 and newer, and iOS); the build
  declares `USE_BIOMETRIC` and the Face ID description when you call it.

## Not available yet

- Rotate and three finger gestures.
- Bundled fonts (the phone's system fonts are used).
- `salam run` on the phone itself; build with the script above.

The plan and the design are in `design/MOBILE.md`.
