---
part: Phone apps
title: Testing, debugging and limits
summary: Logcat, scripted touch for the emulator and the simulator, crash files, the example apps and what phone apps cannot do yet
seo_title: Salam phone apps: logcat, salam-script, crash.txt, example apps, limits | Salam course
description: How to see what a Salam phone app prints, tap and swipe it from a script on an Android emulator or an iOS simulator, read crash files, run the thirteen example apps, and what is not available yet on phones.
keywords: Salam logcat, salam-script, simctl, crash.txt, phone example apps, Android emulator Salam
lead: You find problems fastest when you can see the output, drive the screen from a script and read a crash. This lesson shows each, lists the thirteen example apps, and says plainly what phone apps cannot do yet.
---

## See the output {#output}

What your program prints goes to the system log. On Android: `adb logcat -s salam`. On an iOS simulator, read the output with `xcrun simctl launch --console-pty booted ID`; a plain `--console` pipe buffers it.

Work in a desktop window as long as you can (`salam run page.salam --ui=native`): it is quick, and phone features simply answer "not available" there.

## Check a build before you run it {#dry-run}

```
salam build --platform=android app.salam -o out -- --dry-run
```

prints the settings the build would use and stops, before it needs anything else.

## Touch by script {#script}

On an emulator without a tap tool, drive the app with a `salam-script`. Steps are separated by `;`, and run after the first drawn frame. Coordinates are dp on Android and points on iOS.

| Step                                       | Meaning                                                                   |
| ------------------------------------------ | ------------------------------------------------------------------------- |
| `tap X,Y`                                  | one tap                                                                   |
| `long X,Y[,MS]`                            | press and hold (900 ms by default)                                        |
| `swipe X1,Y1,X2,Y2[,MS]`                   | drag one finger (300 ms by default)                                       |
| `pinch X,Y,SCALE[,MS]`                     | two fingers around the point, spreading to SCALE times the start distance |
| `type TEXT`, `mark TEXT`, `unmark`, `back` | text, composition text, commit it, delete backward                        |
| `wait MS`                                  | pause                                                                     |

On Android, start the activity with the script as an extra. Quote it for the device shell, because `;` ends a command there:

```
adb shell "am start -n app.example.app/ir.salamlang.host.SalamActivity --es salam-script 'wait 1000;tap 100,200;swipe 100,500,100,100'"
```

Without the extra, the host reads the system property `debug.salam.script` (91 characters at most, set with `adb shell setprop`) and then the file `files/salam-script` in the app folder. The script runs once per process.

On the iOS simulator:

```
xcrun simctl launch booted app.salam.app -salam-script "tap 100,200;swipe 100,500,100,100;pinch 200,400,2.0"
```

`-salam-tap X,Y` still works for one tap. The script starts 1.5 s after the first frame, so on a slow machine put a `wait` first (`wait 3000;tap 100,200`). It sends touches to the app view only: system dialogs (the notification prompt, the photo picker) cannot be tapped with it, and `xcrun simctl privacy` can grant location and photos but not notifications.

## Crashes {#crashes}

A panic or a fatal signal (SIGSEGV, SIGABRT and the like) writes the panic message, the signal and a backtrace of the crashing thread to logcat (tag `salam`) or NSLog, and to `crash.txt` in the app's files folder (`Documents` on iOS). The next launch shows the text in a dialog, logs it and moves the file to `crash.last.txt`. On iOS a frame shows the nearest exported symbol, so a private function appears under a neighbour, and SIGTERM flushes the output and exits. On Android a debug build without `--size`, or any build with `--no-strip`, names every function; a stripped build prints addresses only. Build it with `--keep` and keep `out/work/arm64-v8a/libsalamapp.so`, which has the symbols, for every version you publish: `llvm-symbolizer --obj=out/work/arm64-v8a/libsalamapp.so 0x1234` from the NDK names an address.

## The example apps {#examples}

Thirteen small apps in `examples/mobile`, each a single `page:` file next to a `salam.toml`:

| App         | What it shows                                                                                  |
| ----------- | ---------------------------------------------------------------------------------------------- |
| gallery     | camera app, photo picker, saving photos, grid, share, delete                                   |
| files       | folders and text files: create, edit, rename, delete                                           |
| device_info | model, system, language, battery, network, clipboard, share, vibration, keeping the screen on  |
| vault       | fingerprint or face prompt, encrypted storage                                                  |
| permissions | asking for permissions, location, notifications, camera                                        |
| contacts    | reading and searching the contact list, copy, share                                            |
| bluetooth   | Bluetooth state, scanning for Low Energy devices, paired devices                               |
| recorder    | microphone level meter, recording a wav file, playing it back, loopback with echo cancellation |
| camera      | live camera frames: back and front camera, frame size and rate, torch                          |
| player      | a video in the page: play, pause, jump to the start, sound, time, error message                |
| gamepad     | controllers: list, buttons, sticks, triggers and rumble                                        |
| scan        | live camera picture, reads a QR code or a barcode and shows the text                           |
| documents   | picking PDFs and pictures, editing a picture, saving to the gallery or as a file               |

Run one:

```
cd examples/mobile/gallery
salam run --platform=android main.salam -o out
salam build --platform=ios main.salam -o out
salam run main.salam --ui=native
```

They also build for the desktop (`salam build --ui=native main.salam --output=app`, with `--target=x86_64-w64-windows-gnu` or `--target=aarch64-apple-darwin` for another system) and four of them (gallery, files, device_info, permissions) for the web with `--platform=web`. vault, contacts and bluetooth do not build for the web: a page has no keychain, contact list or Bluetooth of its own, and the build stops with error E350 naming the call. To share one program, put such a call inside `if not defined(SALAM_JS):`.

The file manager works inside the app's own folders only; the gallery shows the photos this app saved; the Bluetooth app finds devices but does not connect. `main.script` and `main.out` next to each app are the headless UI test that CI runs.

## What is not available yet {#limits}

- Rotate and three finger gestures.
- Bundled fonts and `--assets` on iOS (Android has both); the phone's system fonts are used.
- `salam run` on the phone itself: build on a computer, then install.
- A real iPhone has not yet run an app that was built and signed without a Mac.
- App Store uploads, and iOS 12 or 13, without Xcode.
- The iOS simulator off a Mac.
- Android: ARM phones older than Android 7.0 were not tried; the build and the C library calls are checked on emulators and system images.

## How the project checks this {#ci}

Two workflows in the repository, `app-native-android-build.yml` and `app-native-ios-build.yml`, build and run small apps. The Android one builds the smoke page for x86_64 and with the native backend, with no NDK, with LLVM, for Android 4.0 and 5.0, builds an App Bundle with Salam only, and runs it on an emulator; it also runs programs on ARM. The iOS one builds the pack on a macOS runner, builds apps on a Linux runner and a Windows runner with Salam only, then signs and runs them on a macOS runner. The release workflow, `compiler-release.yml`, builds `classes.dex`, the Android sysroot and the iOS pack once and puts them in every bundle (Windows, Linux and macOS), so a downloaded release can build a phone app as soon as it is unpacked.
