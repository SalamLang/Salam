---
part: Phone apps
title: iPhone and iPad apps
summary: Building an iOS app with Xcode, or on Linux and Windows without it; the simulator, older iOS versions and the .ipa
seo_title: Salam iOS apps: build an iPhone app on Linux, Windows or Mac | Salam course
description: Build iPhone and iPad apps with salam build --platform=ios: with Xcode on a Mac, or with no Xcode, no Mac and no clang on Linux and Windows. Simulator builds, device builds, the ipa, iOS 12 and newer, Intel and Apple silicon simulators and what each way can and cannot do.
keywords: Salam iOS, build iPhone app on Windows, iOS app without Mac, ipa without Xcode, iOS simulator
lead: There are two ways to build an iOS app with Salam. With Xcode on a Mac it works the way you expect. Without Xcode, also on Linux and Windows, Salam links the app itself from files in its own release folder. This lesson compares them, then goes through the simulator, the device and old iOS versions.
---

## With Xcode {#xcode}

On a Mac that has Xcode:

```
salam build --platform=ios app.salam -o out
xcrun simctl install booted out/App.app
xcrun simctl launch booted app.salam.app
```

The default target is the simulator. `--id` sets the bundle id, `--name` the label, `--permission NAME` adds the usage text that the system shows in its permission dialog (`camera`, `microphone`, `location`, `notifications`, `contacts`, `bluetooth`). The build also adds the location text when the program calls `device.RequestLocation`, and the camera and photo texts when it calls `device.PickPhoto` or `device.TakePhoto`.

`--icon icon.png` (one square PNG, 1024 px is best) is compiled into an AppIcon asset catalog with `actool`, or written as loose PNG files when `actool` is missing. `--splash-color` and `--splash-icon` fill the launch screen; without them it is the system background.

## Without Xcode {#no-xcode}

On Linux, Windows, or a Mac without Xcode, the same command needs only a Salam release folder:

```
salam build --platform=ios app.salam -o out -- --ipa
```

It builds for a phone (arm64, iOS 14 or newer) and writes `out/App.app` and `out/App.ipa`. Salam's native backend compiles the program and the built-in Mach-O linker links it. The release carries `mobile/ios-pack` (about 1.6 MB): Salam's own iOS host, compiled once, and link stubs that list the system functions the host and the standard library call. It contains no file of Apple's. A system function that is missing from the stubs stops the build with its name.

On a Mac with Xcode you can still use this path by setting `SALAM_IOS_PACK` to an `ios-pack` folder.

|                                | With Xcode                                 | Without Xcode                                              |
| ------------------------------ | ------------------------------------------ | ---------------------------------------------------------- |
| Phone app and `.ipa`           | yes                                        | yes                                                        |
| Signing for a phone            | `--team`, `--profile`, or as without Xcode | `--key`, `--cert`, `--profile`                             |
| Simulator                      | yes                                        | `--simulator` builds the arm64 app; running it needs a Mac |
| Oldest iOS                     | 12.0                                       | 14.0                                                       |
| Icon                           | asset catalog                              | loose PNG files in the app                                 |
| Launch screen colour and image | yes                                        | no, it is the system background                            |
| App Store                      | yes                                        | no, Apple takes only apps built with its current Xcode     |

> [!NOTE]
> Apple's rules decide the last row. If you have no Mac, a hosted Mac runner (for example a GitHub Actions macOS job) can run the Xcode build for the App Store step.

## The simulator {#simulator}

The simulator exists only on macOS. A simulator build is for the processor of the Mac: arm64 on Apple silicon, x86_64 on an Intel Mac. `--sim-arch arm64` or `--sim-arch x86_64` picks one; Apple silicon runs the x86_64 app through Rosetta. The Arm simulator starts at iOS 14, so a simulator build for arm64 always compiles for 14.0.

## Running on a phone with Xcode {#device}

`--device` builds the arm64 app against the iphoneos SDK, with no bitcode. A phone only runs an app signed with a certificate and a provisioning profile of yours, which a build cannot create. With Xcode:

1. Join the Apple Developer Program (or use a free personal team for your own phone) and register the phone. In Xcode, Settings, Accounts, add your Apple ID and create an Apple Development certificate. `security find-identity -v -p codesigning` lists it.
2. Make an App ID equal to your bundle id and a development provisioning profile for it and the phone, in the developer portal, or by building any app with that id once in Xcode. Download the `.mobileprovision` file.
3. Build and install:

```
salam build --platform=ios app.salam -o out -- --device --id ir.example.notes \
    --team ABCDE12345 --profile notes.mobileprovision --sign-identity "Apple Development: Name (XXXXXXXXXX)"
xcrun devicectl device install app --device DEVICE_ID out/App.app
```

`--team` is the 10 character team id, `--profile` is embedded and its entitlements are used as they are, and `--sign-identity` defaults to `Apple Development`. Without `--team` and `--profile` a device build is signed ad hoc, which a phone refuses, and the build says so.

`--ipa` also writes `out/App.ipa`. For TestFlight and the App Store, sign with a distribution certificate and an App Store profile, then upload the `.ipa` with Transporter or `xcrun altool`.

To use Xcode's clang for the host while Salam compiles your code, add `--native`. With `--linker builtin` as well, Salam's own linker links the app instead of Xcode's `ld`; `codesign` still signs it.

## Older iOS versions {#versions}

`--min-ios VERSION` takes 12.0 or newer (15.0 by default). With Xcode:

- Below 14.0 the launch screen is a small storyboard that `ibtool` compiles from `--splash-color` and `--splash-icon`, since the `UILaunchScreen` dictionary only exists from iOS 14.
- Below 13.0 the app leaves out the scene manifest and runs from its app delegate, as iOS 12 starts every app.
- The host checks each newer call at runtime and falls back on older systems: the photo picker becomes `UIImagePickerController` before iOS 14, location and Bluetooth permission use the older status calls, the default background is white or black before iOS 13, and hardware key codes are not reported before iOS 13.4.
- The host is compiled with `-Werror=unguarded-availability-new`, so an unchecked newer call stops the Salam release build.

CI builds the smoke page for iOS 12.0 and runs it on the current simulator; no iOS 12 or 13 system was run. Without Xcode the lowest is 14.0.

## What was and was not tried {#tried}

CI builds apps on Linux and on Windows, signs them, checks them with Apple's `codesign`, and taps a simulator build to see it react. An app built and signed without a Mac has not yet been tried on a real iPhone, so the first one is yours to check. If it fails there, the error is useful to us.
