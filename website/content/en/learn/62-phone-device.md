---
part: Phone apps
title: Phone features: gui.device
summary: Share, haptics, permissions, notifications, location, photos, secure storage, links, screen control, contacts, Bluetooth and biometrics from one package
seo_title: Salam phone features: share, camera, location, notifications, biometrics | Salam course
description: The gui.device package gives one set of calls for Android, iOS and the desktop: share sheet, haptics and vibration, runtime permissions, local notifications, location, photo picker and camera, secure storage, device info, network, links, screen control, contacts, Bluetooth and fingerprint or face prompts.
keywords: gui.device, Salam share sheet, Salam location, Salam notifications, Salam biometrics, Salam Bluetooth, Salam secure storage
lead: Everything a phone can do that a web page cannot lives in one package, gui.device. The calls are the same on Android, iOS and the desktop, and a call returns false or an empty value when a system has no such feature, so one program runs everywhere.
---

## How the calls behave {#rules}

Import the package once:

```
import gui.device
```

and call `device.Something(...)`. Three rules cover the whole package:

- **Same names everywhere.** On a system without the feature, a call returns `false`, an empty string or an empty list. It never crashes. Ask first with the `Can...` calls where they exist (`device.CanShare()`, `device.CanVibrate()`).
- **The build declares what you use.** When you call `device.Vibrate`, the Android manifest gets `VIBRATE`; notifications add `POST_NOTIFICATIONS`; location, biometrics, Bluetooth and contacts add theirs, with the usage texts iOS needs. You can also declare them with `--permission`.
- **Answers that need the user arrive later.** A permission dialog, a photo picker or a Bluetooth scan finish after your call returns. Register `device.OnChange(...)` and read the state again inside it.

A page that does not import `gui.device` has none of this; a page that does still runs in a desktop window, where most calls return empty.

## Device information {#info}

`device.Platform()`, `Model()`, `OSName()`, `OSVersion()`, `Language()`, `Languages()`, `TimeZone()`, `ScreenDensity()`, `AppVersion()`, `BuildNumber()`, `IsDarkMode()`, `BatteryLevel()` (negative when unknown), `IsCharging()` and `Network()` (offline, Wi-Fi, cellular, ethernet or other, as `device.NetworkKind`). A change of connection runs `device.OnChange`.

{{example.phone-info}}

## Folders {#paths}

`device.DataDir()`, `CacheDir()`, `DocumentsDir()` and `TempDir()` are the app's own folders. They are empty on a desktop.

{{example.phone-paths}}

## Share, haptics and vibration {#share}

`device.Share(text, url)` opens the system share sheet. `device.Haptic(kind)` gives a tap, heavy, success or failure feedback with `device.HapticKind`; `device.Vibrate(ms)` buzzes for up to 5000 ms. Patterns with intensity and sharpness use `PlayPattern`, `PlayEffect` and `StopHaptics`, and `CanPlayPatterns()` and `HasHapticIntensity()` say what the phone can do.

{{example.phone-share}}

{{example.phone-haptic}}

## Permissions {#permissions}

`device.CheckPermission(p)` returns `device.PermissionState` (granted, denied, or not asked yet). `device.RequestPermission(p)` shows the system dialog. Both use `device.Permission` (camera, notifications and the other kinds). Declare the matching `--permission` when you build, and call `device.OnChange` to react when the dialog closes. `device.OpenSettings()` opens the settings page of the app for a user who has said no.

{{example.phone-permission}}

## Notifications {#notifications}

`device.ShowNotification`, `ScheduleNotification` and `CancelNotification` post local notifications. The build declares `POST_NOTIFICATIONS` for you; the user still has to allow them.

{{example.phone-notification}}

## Location {#location}

`device.RequestLocation()` asks for one position; `device.LocationStatus()` and `device.LastLocation()` read the answer. For a stream there are `CanWatchLocation`, `WatchLocation`, `StopWatch`, `IsWatching`, `WatchedLocation` and `OnLocation`, and for the compass `WatchHeading`, `Heading` and `OnHeading`. `DistanceBetween` and `BearingBetween` compute on two positions with no sensor at all.

For regions, `AddGeofence(id, center, radius)` and `OnGeofence` report when a watched position enters or leaves a circle, `IsInsideGeofence` answers for one of them, and `RemoveGeofence` and `ClearGeofences` take them away. Positions are only checked while the app is running and watching. `CheckGeofences(fix)` checks a position you supply yourself, for example one from `LastLocation` or a made-up one in a test.

{{example.phone-location}}

## Photos and camera {#photos}

`device.PickPhoto()` opens the system photo picker, `device.TakePhoto()` the camera app. `device.PhotoStatus()` says how it went, and `device.LastPhoto()` is the path of a JPEG copy in the cache folder.

{{example.phone-photo}}

## Secure storage {#secure}

`device.SecureSet(key, value)`, `SecureGet(key)` and `SecureDelete(key)` keep small secrets, such as a token, in the Android Keystore or the iOS Keychain. `IsSecureReady()` says whether the store can be used.

{{example.phone-secure}}

## Links {#links}

`device.LaunchURL()` is the link that started the app, `device.OnOpenURL(...)` runs with links that arrive while it is open, `device.CanOpenSettings()` and `device.OpenSettings()` open the system settings. Build with `--scheme NAME` or, for Android, `--link-host HOST`, or no link will reach the app.

{{example.phone-links}}

## Screen control {#screen}

`device.KeepAwake(on)`, `LockOrientation(o)`, `Immersive(on)`, `SetBarStyle(...)`, `SetBrightness(x)` and `Brightness()` change the screen at runtime. `--orientation` still sets how the app starts.

{{example.phone-screen}}

## Fingerprint and face {#auth}

`device.CanAuthenticate()`, `device.Authenticate(...)` and `device.AuthStatus()` show the biometric prompt (Android 10 and newer, and iOS). The build declares `USE_BIOMETRIC` and the Face ID text when you call it.

{{example.phone-auth}}

## Contacts {#contacts}

`device.Contacts()` reads names, phone numbers and email addresses once the user has allowed it.

{{example.phone-contacts}}

## Bluetooth {#bluetooth}

`device.BluetoothStatus()`, `ScanBluetooth()`, `StopBluetoothScan()`, `IsScanningBluetooth()` and `BluetoothDevices()` find Bluetooth Low Energy devices nearby. To connect to one, use the `device.ble` package.

{{example.phone-bluetooth}}

## Other device packages {#more}

More packages sit beside `gui.device` and follow the same rule of one name for every platform: `device.camera` (live camera frames), `device.files` (open and save through the system file picker), `device.gamepad`, `device.sensor` (accelerometer, gyroscope and others), `device.sound`, `device.speech` and `device.mediasession`. Their pages in the [standard library reference](/std/) list every call. The [example apps](/learn/phone-testing/#examples) use most of them.

> [!NOTE]
> Nothing here has been run on a real phone for every call yet. Emulators and simulators, and the CI jobs, cover the build and the main paths. If a call misbehaves on your phone, report the phone model and the system version.
