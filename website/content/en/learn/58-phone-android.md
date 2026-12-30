---
part: Phone apps
title: Android apps
summary: Building an APK or a Google Play bundle without Android Studio, the SDK, the NDK or Java, on Linux, macOS and Windows
seo_title: Salam Android apps: build an APK without Android Studio, SDK or NDK | Salam course
description: Build Android apps with salam build --platform=android: APK and AAB with no SDK, NDK, JDK or Gradle, on Linux, macOS and Windows; signing keys, ABIs, Android 4.0 and newer, app size, the native and LLVM backends, the NDK and Gradle paths.
keywords: Salam Android, build APK without Android Studio, APK on Windows without Java, AAB Google Play, Android 4.0 apps
lead: Salam writes the whole Android app itself: the native code, the manifest, the resources, the zip and the signature. This lesson covers the build, the keys, Google Play bundles, which Android versions and processors you can reach, and how to keep the app small.
---

## The build {#build}

```
salam build --platform=android app.salam -o out
```

writes `out/app.apk`, signed with a debug key. It runs the same on Linux, macOS and Windows (`salam.exe build --platform=android app.salam -o out`), also in folders whose names have spaces or Persian letters. Without `adb`, copy the file to the phone and open it.

```
salam run --platform=android app.salam -o out
```

builds, installs on the connected phone or emulator, and starts the app. In a project folder (one with a `salam.toml`), `salam build --platform=android` builds into `build/android` with the default options, and `salam run --platform=android` also installs and starts it.

What the build uses is found in this order:

- A folder named by `SALAM_ANDROID_SYSROOT`, if set.
- `mobile/android-sysroot` next to the compiler in a release, `compiler/mobile/android-sysroot` in a source checkout, or `~/.cache/salam/android-sysroot`.
- With the NDK installed and none of those present, the Android 4.0 stubs are made from the NDK once (under a minute) and cached.

The release folder carries about 10 MB for this: C library stubs, start files, the compiler runtime, prebuilt host objects, the Java side as `classes.dex`, and SQLite compiled for every ABI.

## Which compiler path {#backends}

| Flag                | The program's code comes from                                                    | Needs                                                                                                         |
| ------------------- | -------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| none, no NDK        | Salam's native backend, linked by the built-in linker                            | the release folder only                                                                                       |
| none, NDK installed | C compiled by the NDK's clang                                                    | the NDK                                                                                                       |
| `--native`          | Salam's native backend and built-in linker (arm64-v8a, armeabi-v7a, x86_64, x86) | release folder, or NDK                                                                                        |
| `--llvm`            | the LLVM backend, linked by the built-in linker                                  | the in-process LLVM of a release, or `clang` (clang-22 is tried first) on the `PATH`; only the IR is compiled |

The NDK is taken from `ANDROID_NDK_HOME`, or from the `ndk` folder of the SDK in `ANDROID_HOME`, `ANDROID_SDK_ROOT` or the place Android Studio uses. With no NDK the native backend is chosen for you, so you do not pass `--native` yourself.

## Signing keys {#keys}

A debug key is made on the first build and kept in `~/.salam/android`. Keep it: a phone only updates an app that is signed with the same key. For a key of your own:

```
salam build --platform=android -- --new-key mykey --name "My Name"
```

writes `mykey/key.pem` and `mykey/cert.pem` (RSA or P-256, not encrypted). Keep both private and never publish `key.pem`. Then sign with them:

```
salam build --platform=android app.salam -o out -- --release --key mykey/key.pem --cert mykey/cert.pem
```

A release build defaults to all three ABIs; a debug build to arm64-v8a. Passwords never go in `salam.toml`. A Java keystore also works (`--keystore my.jks --keystore-pass P --key-alias A`), but it goes through Gradle (see below), and the passwords can come from `SALAM_KEYSTORE_PASS` and `SALAM_KEY_PASS`.

## Google Play bundles {#aab}

Google Play takes an App Bundle, not an APK. Salam writes it, also without Java:

```
salam build --platform=android app.salam -o out -- --aab --key mykey/key.pem --cert mykey/cert.pem
```

writes `out/app.aab`. The key is your **upload key**: Google signs the apps it hands out with the app signing key that you set up in the Play Console. Without `--key` the bundle is written unsigned, and the build says so. Give every release a higher `--build` number (the `versionCode`).

## ABIs {#abi}

An ABI is a processor family. `--abi arm64-v8a,x86_64` picks some; `--abi all` means arm64-v8a, armeabi-v7a and x86_64. By default one APK holds every ABI you ask for. `--split` writes one APK per ABI (`out/app-arm64-v8a.apk` and so on), which is smaller for each phone. x86 is also available with `--native`.

## Old and new Android versions {#versions}

`--min-sdk N` takes any level from 14 (Android 4.0) upwards. The default is 24. `--target-sdk N` sets the `targetSdk` (35, for example).

- Below level 24 the APK gets a second signature (v1, JAR) as old phones need. Below 18 that signature uses SHA-1 and an RSA key, so the first such build makes `~/.salam/android/debug-rsa.pem`, which takes about a minute.
- With `--native`, the program is linked against C library stubs for the lowest level you ask for. A function that did not exist on that Android version is reported while you build, not as a crash on the phone. Levels 14 to 20 use the Android 4.0 set.
- The 64-bit ABIs exist only from level 21, so they are built for 21 or higher whatever `--min-sdk` says.
- x86 is built so the library has no text relocations, which Android refuses when `--target-sdk` is 23 or more.
- Before Android 5.0 the keyboard height is not reported to the page, because the host window does not resize.
- SQLite works at every level, with no NDK. Other packages that link desktop system libraries do not run on Android.

It was checked on emulators for Android 4.0.4 (API 15, x86) and 5.0 (API 21, x86_64). On ARM, CI runs about 250 programs per ABI against the C library and linker of the official system images (Android 7.0 for arm64-v8a on an ARM processor, Android 4.0.4 for armeabi-v7a under qemu). That covers the native backend, the linker and the C library calls; it does not start the Java side. No ARM phone older than Android 7.0 was tried.

## Size {#size}

The build prints the size of each library and of the APK. `--size` builds for size (`-Oz`, identical code folding, symbols stripped). `--no-strip` keeps the symbols. For the counter page, release build, in bytes:

| arm64-v8a build                    | libsalamapp.so | APK     |
| ---------------------------------- | -------------- | ------- |
| `-O2`, symbols kept (`--no-strip`) | 1,755,744      | 917,572 |
| `-O2`, stripped (release default)  | 1,504,304      | 859,295 |
| `--size`                           | 1,324,560      | 770,529 |

`--size` makes this APK about 10 percent smaller. With `--abi all --size --split` the three APKs are 770,529 (arm64-v8a), 781,030 (armeabi-v7a) and 745,221 (x86_64). These were measured with the NDK 30.0.16248370 on one example; your app will differ. What an app does not use stays out of it: an app that uses the camera, Bluetooth or another device feature gets a larger Java part, and a page with images gets the image decoders.

## Gradle, when you want it {#gradle}

Salam's own packager is the default. Gradle is used only for `--gradle`, and for `--keystore`. It needs the Android SDK and a JDK 21. When `JAVA_HOME` is not set, the build looks for a JDK 21 from the system, Homebrew or Android Studio before trying `java` on the `PATH`. A source checkout, or a package built from source (Homebrew, the AUR `salamlang` package), also falls back to Gradle until `tools/bash/build-android-dex.sh` has compiled the Java side once; the build says so.

## Logs and crashes {#logs}

What the program prints goes to logcat: `adb logcat -s salam`. A panic or a fatal signal writes its message and a backtrace there, and to `crash.txt` in the app's files folder. The [testing lesson](/learn/phone-testing/) has the rest.
