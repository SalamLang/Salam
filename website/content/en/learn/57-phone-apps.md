---
part: Phone apps
title: Phone apps
summary: How one Salam page becomes an Android and an iPhone app, what you need on each computer, and your first build
seo_title: Salam phone apps: build Android and iPhone apps from one page | Salam course
description: Build Android and iOS apps with Salam. One page runs on the web, on the desktop and on phones; salam build --platform=android makes a signed APK with no Android Studio, SDK, NDK or Java, and salam build --platform=ios makes an app and an ipa, also on Linux and Windows. What each computer can build, the first app, and where each detail is explained.
keywords: Salam Android app, Salam iOS app, build APK without Android Studio, build iPhone app on Windows, Salam mobile
lead: The page you write for the web and for a desktop window also runs on a phone. Salam compiles it, packages it and signs it itself, so a release folder of Salam is all you need on Linux, macOS and Windows. This lesson shows the whole picture and your first build; the next lessons explain every option.
---

## One page, four targets {#targets}

A page is a `page:` block. The same file builds a site, a desktop window and a phone app:

| Target          | Command                                            |
| --------------- | -------------------------------------------------- |
| Web             | `salam build page.salam --platform=web`            |
| Desktop window  | `salam run page.salam --ui=native`                 |
| Android         | `salam build --platform=android page.salam -o out` |
| iPhone and iPad | `salam build --platform=ios page.salam -o out`     |

The window layer draws the same pixels on all of them. The phone only shows them and sends back touch, keyboard and lifecycle events. So the [layout language](/learn/layout/web/), state, components and the standard library work on a phone as they do everywhere else. Device features such as the camera or the share sheet come from one package, `gui.device`, and have [their own lesson](/learn/phone-device/).

## A first app {#first}

Save this as `counter.salam`. It is a normal page with a component that keeps its own state:

{{example.phone-hello}}

Try it on your computer first, in a native window. It is the fastest way to work, and what you see is what the phone draws:

```
salam run counter.salam --ui=native
```

Then build the Android app:

```
salam build --platform=android counter.salam -o out
```

This writes `out/app.apk`. Copy it to a phone and open it to install, or run `adb install out/app.apk`. With a phone or an emulator connected, `salam run --platform=android counter.salam -o out` also installs and starts it.

For an iPhone or the simulator:

```
salam build --platform=ios counter.salam -o out
```

This writes `out/App.app`. Running it on a real iPhone needs signing, which is [its own lesson](/learn/phone-ios-signing/).

## What you need {#needs}

Salam compiles, links, packages and signs the app itself. The Java side of the Android app is compiled once, when Salam is released, and the files the build needs (C library stubs, start files, host objects, SQLite) travel in the release folder under `mobile/`. Nothing else is installed.

|                                             | Linux                                          | macOS              | Windows                                        |
| ------------------------------------------- | ---------------------------------------------- | ------------------ | ---------------------------------------------- |
| Android APK                                 | Salam only                                     | Salam only         | Salam only                                     |
| Android App Bundle (`.aab`) for Google Play | Salam only                                     | Salam only         | Salam only                                     |
| iOS app and `.ipa` for a phone              | Salam, plus your Apple certificate and profile | the same, or Xcode | Salam, plus your Apple certificate and profile |
| iOS simulator                               | not possible                                   | Xcode              | not possible                                   |
| App Store upload                            | no                                             | Xcode              | no                                             |

Not needed for Android: Android Studio, the Android SDK, the NDK, a JDK, Gradle. Not needed for iOS: a Mac, Xcode, clang (apart from the simulator and the App Store). If you have the Android NDK installed, Salam can use it; it never requires it.

> [!NOTE]
> An Apple account is needed for any real iPhone. Making a certificate on Apple's site needs the paid Apple Developer Program. The iOS lessons explain exactly what to download and where to put it.

## Where Salam gets its files {#files}

The files come from the release folder next to `std/`, from `mobile/android-sysroot` and `mobile/ios-pack`. Set `SALAM_MOBILE_ROOT` to point at another folder. The build itself is a Salam program in `compiler/mobile/tool`: the compiler builds it once, keeps it in the user cache, and so the very first app takes a few seconds longer. The shell scripts `tools/bash/build-android-app.sh` and `tools/bash/build-ios-app.sh` in a source checkout run the same program with the same options.

## Options come after two dashes {#options}

`salam build --platform=android` takes the page and `-o DIR` for itself. Everything that is specific to the phone goes after a lone `--`:

```
salam build --platform=android app.salam -o out -- --abi x86_64 --name "My App" --icon icon.png
```

The [settings lesson](/learn/phone-settings/) lists every option and shows how to keep them in `salam.toml` instead. `--dry-run` prints what a build would use and stops.

## The lessons in this part {#map}

- [Android](/learn/phone-android/): building, old Android versions, ABIs, size, signing keys, Google Play bundles and Gradle.
- [iOS](/learn/phone-ios/): building with and without Xcode, the simulator, old iOS versions.
- [iOS signing without a Mac](/learn/phone-ios-signing/): key, certificate, profile and the `.ipa`.
- [Settings](/learn/phone-settings/): every option, `salam.toml`, icons, splash screen, assets and fonts.
- [Device features](/learn/phone-device/): share, haptics, permissions, notifications, location, camera, files, secure storage and more.
- [The page on a phone](/learn/phone-page/): touch, keyboard, safe areas, back button, right to left, lifecycle.
- [Testing and limits](/learn/phone-testing/): logcat, scripted touch, crash files, the example apps and what is not available yet.
