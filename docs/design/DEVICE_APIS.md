# Device and hardware APIs

How a device feature (sensors, camera, microphone, NFC, ...) is laid out, so
every feature has the same shape on Android, iOS, web, Linux, Windows and
macOS, and so several features can be worked on at the same time without
touching the same lines.

`std/gui/device` is the model. New features follow it, but each one lives in
its own package and its own host files.

## The Salam package

One package per feature, under `std/device/<name>/` (imported as
`import device.<name>`). Small additions to an existing `gui/device` call
(for example a continuous location watch) go into `std/gui/device` instead.

```
std/device/<name>/
  <name>.salam   public API: types, @en/@fa names, docs; calls the _os_* functions
  mobile.salam   if SALAM_OS_ANDROID or defined(SALAM_OS_IOS): extern salam_host_<name>_*
  web.salam      if defined(SALAM_JS): extern salam_web_<name>_*
  linux.salam    if SALAM_OS_LINUX and not SALAM_OS_ANDROID: desktop backend (when there is one)
  windows.salam  if SALAM_OS_WINDOWS: desktop backend (when there is one)
  macos.salam    if SALAM_OS_MAC: desktop backend (when there is one)
  none.salam     every target no other file covers: unsupported
```

Rules:

- Every backend file defines the same private `_os_*` functions, inside one
  top-level `if`. The public file never tests the platform. The conditions of
  the backend files must cover every target exactly once, so the package
  checks with `--target` for Windows, macOS, Linux, Android, iOS, Wasm and JS.
- `IsSupported(): bool` in every package. Code checks it at runtime instead
  of getting a silent `false`.
- One shape for every call that waits on the OS or the user:
  `Request...()` starts it and returns `bool` (false: could not start),
  `...State()` returns an enum (`Idle`, `Waiting`, `Ready`, `Denied`,
  `Failed`, plus what the feature needs), and a getter returns the last
  result.
- One shape for streams (sensors, camera, microphone, location watch):
  `Start(...)`, `Stop()`, `IsRunning()`, `Last()` for the newest value, and
  `On...(hook)` for a callback. Hosts batch values and post one event per UI
  frame at most, never one per sample.
- Callbacks run on the UI thread. The package registers itself once with
  `device.Listen(hook)` from `gui.device`; `gui.ui` calls every listener when
  a host event arrives, and the listener reads the new values and calls the
  user's hooks.
- Plain data crosses the host boundary: `int`, `f64`, `bool`, `str`, and
  `f64*` / `u8*` buffers the Salam side owns. Lists come back as one string
  with `\x1f` between fields and `\x1e` between records, like
  `salam_host_contacts`.
- Every `str` a host returns is heap memory the Salam side frees, or a static
  buffer the docs of that function say is static. Pick one and say which in
  the header.
- Pure logic (parsing, unit conversion, filters, encoders) lives in the
  public file or a plain helper file with no platform `if`, so it runs and is
  tested on Linux.
- Names: English and Persian for every public symbol (see
  `docs/ai/AGENTS.md`), an example under
  `website/content/<lang>/std-examples/device-<name>/`, docs keys in
  `website/content/<lang>/std/`, and tests in `tests/en/stdlib/` and
  `tests/fa/stdlib/`. `tools/salam/check-std-coverage-docs.salam` checks all
  of it.

## Android host

```
compiler/mobile/host/android/feature_<name>.c                        C side
compiler/mobile/host/android/project/app/src/main/java/ir/salamlang/host/<Name>.kt   Kotlin side
```

- Add `#include "feature_<name>.c"` to `compiler/mobile/host/android/features.c`.
  The feature file is compiled as part of `salam_host.c`, so the release pack
  and every build script pick it up with no change.
- Prefix every function, global, type and macro in the C file with `<name>_`,
  `static` ones too: every feature shares one translation unit with the host
  and the other features, so two `static void init(void)` would clash.
- Use the helpers in `salam_host_jni.h`: `salam_jni_env` / `salam_jni_done`
  around every call from a Salam thread, `salam_jni_class(env,
"ir.salamlang.host.<Name>")` once to get the Kotlin object (plain
  `FindClass` fails on threads the JVM did not start), `salam_jni_str` and
  `salam_jni_utf8` for strings, and `salam_host_device_changed(kind)` to wake
  the UI after new data arrives.
- The Kotlin side is an `object <Name>` with `@JvmStatic` functions. It reads
  `Host.activity`, uses only the framework (no AndroidX, minSdk 21; guard newer
  APIs with `Build.VERSION.SDK_INT`), and calls back into C through
  `external fun` declarations implemented in the feature C file as
  `Java_ir_salamlang_host_<Name>_native...`.
- Device event kinds: `salam_host_device_changed(kind)` takes a number that
  is unique per feature. Use the feature's block in the table below.

## iOS host

```
compiler/mobile/host/ios/feature_<name>.m
```

- Start the file with `#include "salam_host_ios.h"` and put the rest behind
  `#if SALAM_HOST_<NAME>`. The header declares the shared helpers, such as
  `top_controller()`.
- Add `#include "feature_<name>.m"` to `compiler/mobile/host/ios/features.m`,
  inside the `#if !SALAM_HOST_SPLIT` block. With Xcode the file is compiled as
  part of `salam_host.m` (ARC on). For apps built without Xcode it becomes an
  object of its own.
- Prefix every function, global and class with `<name>_` / `Salam<Name>`.
- Post `salam_host_post(SALAM_EV_DEVICE, kind, 0, 0, 0, 0, NULL)` with the same
  kind as on Android.
- In `compiler/mobile/tool/app/ios_code.salam`, add the name to `FEATURES`, its
  host calls to `feature_calls` and its frameworks to `feature_frameworks`. An
  app gets the feature only when it makes one of these calls.
- In `tools/bash/build-ios-pack.sh`, add `<name>:<NAME>` to `FEATURES` and a new
  framework to `FRAMEWORKS`.
- List every new system symbol in `compiler/mobile/ios/pack.syms`, and a new
  framework with a `lib` line. On a Mac, `build-ios-pack.sh --refresh` writes
  the file. Without one, add the lines by hand: the CI job "Build the files for
  iOS apps made without Xcode" prints the missing ones and notes a symbol listed
  under the wrong library.
- Add an app that uses the feature to `examples/mobile`. CI builds those apps
  with and without Xcode, so a forgotten step shows up there and not at a user.
- `tools/bash/build-ios-app.sh` only starts the tool; nothing is added to it.
- Only the Mac jobs of "Native UI - Build (iOS)" can compile the iOS host, so a
  PR that touches it waits for them.

## Web

- Write `web.salam` in Salam with `std/dom` (`dom.Global`, `dom.GetProp`,
  `dom.Call...`, `dom.OnWindowE`, `dom.OnEvent`), so the web backend needs no
  compiler change.
- Only when `std/dom` cannot express it (for example a promise), add
  `salam_web_<name>_*` functions to `compiler/driver/driver_js_browser.salam`
  and their names to the extern list in `compiler/jsgen/jsgen.salam`. That
  needs a compiler build to test, so keep such additions small and few.

## Desktop

- Reuse the shared bridges where they exist (`std/os/dbus` on Linux, the
  Objective-C runtime on macOS, Win32/WinRT on Windows) instead of binding the
  same system API again in each package.
- Desktop systems post no host events. A backend that has to be read or fed
  regularly calls `device.Watch(ms, ready)` while it runs and
  `device.Unwatch(id)` when it stops; `gui.ui` then calls the listeners each
  time `ready` returns true. See `std/device/sound/linux.salam`.
- A desktop target with no backend yet uses `none.salam` and reports
  `IsSupported() == false`.
- When most of the desktop code is the same on the three systems, put the
  `_os_*` functions in one `desktop.salam` and let `linux.salam`,
  `windows.salam` and `macos.salam` define only small private helpers it
  calls (`std/gui/device` does this with `_dk_*`).
- `gui/device` is linked into every native page app, so a desktop backend
  keeps its imports inside the platform `if` and adds no `link` line that a
  minimal system lacks: the C backend links every `link` of every imported
  package, used or not. Load optional system libraries at runtime
  (`LoadLibraryW`, `dlopen`) or run a system tool instead.

## Permissions

- Android: a `calls.Uses("<name>_...")` block in
  `compiler/mobile/tool/app/manifest.salam` adds the `uses-permission` and
  `uses-feature` lines, and the runtime permission name goes into the
  `permRequest` / `permState` mapping in `Host.kt`.
- iOS: a `p.Ask("NS...UsageDescription", ...)` line behind the same kind of
  check in `compiler/mobile/tool/app/ios_plist.salam`.
- Only apps that call the feature get the permission.

## Event kinds

| Feature                                                       | Kinds                                           |
| ------------------------------------------------------------- | ----------------------------------------------- |
| gui/device (existing)                                         | 1 to 99                                         |
| sensor                                                        | 100 to 109                                      |
| camera                                                        | 110 to 119                                      |
| audio (mic and playback)                                      | 120 to 129                                      |
| location watch                                                | 130 to 139                                      |
| ble                                                           | 140 to 149                                      |
| nfc                                                           | 150 to 159                                      |
| usb                                                           | 160 to 169                                      |
| files                                                         | 170 to 179                                      |
| video and audio elements (`std/gui/ui`, `salam_host_media_*`) | 180 to 189                                      |
| gamepad                                                       | 190 to 199                                      |
| speech                                                        | 210 to 219                                      |
| media session                                                 | 240 to 249                                      |
| next feature                                                  | take the next free block of ten and add it here |
