---
part: Phone apps
title: App settings and salam.toml
summary: Every build option for Android and iOS, the salam.toml tables, icons, splash screen, assets, fonts, links and permissions
seo_title: Salam phone app options: salam.toml, icon, splash, permissions, version | Salam course
description: The complete list of phone build options for salam build --platform=android and ios, how to keep them in salam.toml with the app, android and ios tables, how icons and the launch screen are made, and how to bundle assets and fonts.
keywords: salam.toml mobile, Android icon, iOS icon, splash screen, permissions, min sdk, version code, bundle id
lead: A phone build has many options, and you should not have to type them every time. This lesson lists all of them, shows how salam.toml holds them, and covers icons, the launch screen, bundled files and fonts, permissions and links.
---

## The options {#options}

Options after `--` on the command line, or keys in `salam.toml` with underscores instead of dashes. A command line option wins over the file, and the file wins over the built-in default.

| Option                                                                                                                                                                                          | Meaning                                                                                                                                                                                                                   |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `--id ir.example.app`                                                                                                                                                                           | application id (Android) and bundle id (iOS)                                                                                                                                                                              |
| `--name "My App"`                                                                                                                                                                               | the label under the icon                                                                                                                                                                                                  |
| `--version 1.2.0`                                                                                                                                                                               | `versionName` on Android, `CFBundleShortVersionString` on iOS                                                                                                                                                             |
| `--build 7`                                                                                                                                                                                     | `versionCode` on Android, `CFBundleVersion` on iOS; raise it with every release                                                                                                                                           |
| `--icon icon.png`                                                                                                                                                                               | one square PNG, 1024 px is best                                                                                                                                                                                           |
| `--icon-bg "#2A6DF4"`                                                                                                                                                                           | background of the Android adaptive icon (white by default)                                                                                                                                                                |
| `--splash-color "#101820"`                                                                                                                                                                      | launch screen colour (white, and black in the dark theme, by default)                                                                                                                                                     |
| `--splash-icon logo.png`                                                                                                                                                                        | launch screen image (the icon by default)                                                                                                                                                                                 |
| `--orientation portrait`                                                                                                                                                                        | `portrait`, `landscape` or `auto`                                                                                                                                                                                         |
| `--category productivity`                                                                                                                                                                       | store category; Android: game, social, productivity, music, video, photo, news, maps; iOS also utilities, education, finance, health, lifestyle, travel, weather, business, entertainment, sports, books, food, reference |
| `--permission NAME`                                                                                                                                                                             | declare a permission: `camera`, `microphone`, `location`, `notifications`, `contacts`, `bluetooth`; repeat it for several                                                                                                 |
| `--scheme NAME`                                                                                                                                                                                 | a link scheme (`myapp://`) that opens the app, both platforms                                                                                                                                                             |
| `--link-host HOST`                                                                                                                                                                              | Android app links for `https://HOST`                                                                                                                                                                                      |
| `--assets DIR`, `--fonts DIR`                                                                                                                                                                   | Android: bundle files and fonts (see below)                                                                                                                                                                               |
| `--config FILE`                                                                                                                                                                                 | read another settings file                                                                                                                                                                                                |
| `--dry-run`                                                                                                                                                                                     | print the settings the build would use and stop; needs no SDK                                                                                                                                                             |
| `--release`, `--key`, `--cert`, `--aab`                                                                                                                                                         | Android: release build, signing key, Google Play bundle                                                                                                                                                                   |
| `--min-sdk N`, `--target-sdk N`, `--abi LIST`, `--split`, `--size`, `--no-strip`, `--native`, `--llvm`, `--gradle`, `--keystore`, `--key-alias`, `--no-apk`, `--keep`, `--run`, `--new-key DIR` | Android only; see [Android apps](/learn/phone-android/)                                                                                                                                                                   |
| `--device`, `--simulator`, `--ipa`, `--min-ios V`, `--team`, `--profile`, `--sign-identity`, `--chain`, `--key`, `--cert`, `--native`, `--linker`, `--sim-arch`, `--new-key DIR`                | iOS only; see the [iOS lessons](/learn/phone-ios/)                                                                                                                                                                        |

## salam.toml {#toml}

`salam init` writes the `[app]` table for a page project. The shared keys live in `[app]`, the same table the desktop bundle reads. The platform tables `[android]` and `[ios]` hold platform keys and override `[app]`:

```
[app]
id = "ir.example.notes"
name = "Notes"
version = "1.2.0"
build = 7
icon = "icon.png"
orientation = "portrait"
splash_color = "#101820"
permissions = ["camera"]

[android]
min_sdk = 26
abi = "arm64-v8a,x86_64"

[ios]
min_ios = "16.0"
```

Older files with `[app.mobile]`, `[app.android]` and `[app.ios]` still work. The keys of the platform tables are `min_sdk`, `target_sdk`, `abi`, `keystore`, `key_alias`, `min_ios`, `team`, `profile` and `sign_identity`. Paths in the file (`icon`, `splash_icon`, `fonts`, `assets`) are relative to the file. A key Salam does not know gives a warning. The complete key list is in `docs/PROJECT_FILE.md` in the repository.

Passwords never go in the file. Use `--keystore-pass` and `--key-pass`, or the environment variables `SALAM_KEYSTORE_PASS` and `SALAM_KEY_PASS`. A password key in the file gives a warning.

```
salam build --platform=android app.salam -o out -- --dry-run
```

prints every value the build would use, before you spend time on it.

## Icons and the launch screen {#icons}

Give one square PNG. Salam scales it to every size itself, with its own image code and no ImageMagick:

- Android: an adaptive icon with a themed (monochrome) layer, plus the legacy mipmaps. `--icon-bg` is the adaptive background.
- iOS with Xcode: an AppIcon asset catalog made by `actool`. Without Xcode: loose PNG files inside the app.
- Launch screen: `--splash-color` and `--splash-icon`. On iOS without Xcode it is the plain system background.

On both platforms the host remembers the page background it drew last and paints it behind the next launch, so a dark page does not start with a white frame.

## Bundling files and fonts {#assets}

These two options exist for Android builds. The iOS build does not take them yet.

`--assets DIR` puts the files of `DIR` into the app. They are copied to `$HOME/assets` when it starts, and a page names one with the `asset:` prefix:

```
image:
    url = "asset:logo.png"
end
```

Folders keep their names (`asset:icons/menu.png`). Images may be PNG, JPEG, GIF, BMP or WebP. SVG is not supported by the native UI: convert it to PNG (the run prints `ui: image NAME: SVG is not supported` and the image stays empty). An image that cannot be read draws a grey box when it has a size.

`--fonts DIR` does the same for `.ttf`, `.otf` and `.ttc` files. Without it the phone's system fonts are used, Persian included.

## Permissions {#permissions}

Declare what the app uses with `--permission camera` (or `microphone`, `location`, `notifications`, `contacts`, `bluetooth`) or `permissions = [...]` in the file. This gives the usage text that Android and iOS show in their permission dialog. Many are added for you when you call the matching function: `device.Vibrate` adds `VIBRATE`, notifications add `POST_NOTIFICATIONS`, `device.Network` adds `ACCESS_NETWORK_STATE`, the biometric prompt adds `USE_BIOMETRIC` and the Face ID text, location adds the location permissions. At runtime, ask with `device.RequestPermission`; see the [device lesson](/learn/phone-device/).

## Opening the app from a link {#links}

Build with `--scheme myapp` on either platform, or `--link-host example.com` on Android. Then `device.LaunchURL()` is the link that started the app, and `device.OnOpenURL` runs with links that arrive while it runs.
