# Phone example apps

Five small apps written in Salam that run on Android and iOS. Each one is a
single `page:` file next to a `salam.toml`.

| App                                   | What it shows                                                                                 | Permissions asked on Android                |
| ------------------------------------- | --------------------------------------------------------------------------------------------- | ------------------------------------------- |
| [gallery](gallery/main.salam)         | camera app, photo picker, saving photos, grid, share, delete                                  | none                                        |
| [files](files/main.salam)             | folders and text files: create, edit, rename, delete                                          | none                                        |
| [device_info](device_info/main.salam) | model, system, language, battery, network, clipboard, share, vibration, keeping the screen on | network state, vibrate                      |
| [vault](vault/main.salam)             | fingerprint or face prompt, encrypted storage                                                 | biometric                                   |
| [permissions](permissions/main.salam) | asking for permissions, location, notifications, camera                                       | camera, microphone, location, notifications |

## Run one

You need a `salam` compiler and, for Android, the Android SDK with an NDK and a
JDK 21. See [docs/MOBILE.md](../../docs/MOBILE.md).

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

## Good to know

- The file manager works inside the app's own folders (data, documents and
  cache). Both systems let an app write there without asking. It does not browse
  the rest of the phone.
- The gallery shows the photos this app saved, not the whole photo library. The
  system picker and camera app hand over one photo at a time.
- Android only shows the fingerprint or face prompt on Android 10 and newer.
- `main.script` and `main.out` next to each app are the headless UI test that CI
  runs.
