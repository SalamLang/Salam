# Packages with native Android and iOS code

Status: the Android half is built. The iOS half and events from a plugin to the
program are not.

## A package

```text
battery/
  salam.toml
  battery.salam                 the Salam API, built on gui.plugin
  android/
    AndroidManifest.xml         optional: permissions, services, providers
    java/ kotlin/ res/ assets/  an ordinary Android library folder
```

```toml
[package]
name = "battery"

[plugin.android]
dir = "android"                 # the default
dependencies = ["com.google.code.gson:gson:2.11.0"]
```

## How Salam reaches the native code

One string channel, `plugin.Call(type_name, method, arg)` from `gui.plugin`, and
not one generated stub per `extern` function:

- `extern` is the C calling convention. Mapping it to Kotlin and Swift needs a
  generator that writes a C, a JNI and a Swift file per signature, and every
  type that crosses has to be defined for both.
- A string in and a string out covers structured data as JSON, and the package
  wraps it in typed Salam functions, so users of the package never see it.
- A method is `public static String name(Activity activity, String arg)`
  (Kotlin: `@JvmStatic` in an `object`). Reflection finds it; the app build does
  not minify, so no keep rules are needed.

A missing class, a missing method and an exception are thrown to the caller with
the Java text.

## Threads

A call runs on the thread that made it, which for a page is the Salam UI thread,
never the Android main thread. Code that touches views uses
`activity.runOnUiThread`. A call blocks the page until it returns.

## The app build

The tool reads the `salam.toml` of the project, of its `path` dependencies and
of every package in `salam.lock`. Each `[plugin.android]` folder becomes a
Gradle library module of the generated project, so:

- a build with a plugin always uses Gradle (a JDK 21 and the Android SDK);
- Java and Kotlin are compiled, and Maven dependencies resolved, by Gradle;
- manifests are merged by the Android manifest merger. Two packages that ask for
  clashing entries stop the build, and the message names both module folders
  (`salam_<package>_<n>`).

A plugin is code that runs in the app with its permissions, and it may pull
Maven libraries. `salam deps audit` covers its files like the rest of the
package. The build prints the name of every package whose Android code it adds.
The `dir` must stay inside the package, and a dependency must be exactly
`group:artifact:version`, so a manifest cannot write Gradle code.

## Not built

- iOS: the same `plugin.Call` on a `[plugin.ios]` folder of Swift sources, with
  `@objc` classes, `Info.plist` keys merged into the app's (two packages setting
  one key to different values is an error that names both) and Swift packages.
  It needs Xcode, so only CI can check it.
- Events from a plugin to the program (callbacks). The plan is a
  `Plugins.post(name, text)` on the host that queues and wakes the UI thread,
  delivered to a `plugin.On(name, hook)` on that thread.
- Prebuilt `.aar` and `.so` files inside a package.
