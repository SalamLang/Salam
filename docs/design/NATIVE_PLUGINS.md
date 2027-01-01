# Packages with native Android and iOS code

Status: the Android half is built, both calls and events. The iOS half is not.

Calling a Java class that Android already has needs no package: `device.android`
does it by reflection (`JavaApi.kt` in the app shell), and such an app is built
without Gradle. A package with its own Java or Kotlin is for a service, a
receiver, a subclass or a Maven library.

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

## Events

A call answers once. What happens later (a sensor value, a finished purchase) is
posted by name from the plugin, from any thread:

```java
import ir.salamlang.plugin.SalamEvents;

SalamEvents.post("battery", "80 312");
```

```salam fragment
plugin.On("battery", (text: str): show(text) end)
```

Call `On` from the page code. Hooks then run on the Salam UI thread, and the page
is drawn again after them. Each
name has one hook; a second `On` replaces it. Events wait in the app's memory,
the newest 256 of each name, until the program asks for them, so one posted
before `On` is not lost. They do not survive the process: a receiver that the
system starts while the app is closed has to store its data itself.

`SalamEvents` is part of the app. A plugin module compiles against a copy of it
(`salam_bridge`, `compileOnly`), so there is one class in the APK. Hooks are
delivered by the native page loop; a program without a `page:` gets none.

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

## Compiled vendor files

`libs/*.jar`, `libs/*.aar` and `jniLibs/<abi>/*.so` under the plugin folder are
copied into its module. A `.jar` is an `implementation` dependency of the module.
Gradle cannot pack a local `.aar` into another library, so the module only
compiles against it and the app depends on it. `.jar` and `.aar` filenames are limited to letters,
digits, `.`, `-`, `_` and `+`, so a name cannot write Gradle code.

## Not built

- iOS: the same `plugin.Call` on a `[plugin.ios]` folder of Swift sources, with
  `@objc` classes, `Info.plist` keys merged into the app's (two packages setting
  one key to different values is an error that names both) and Swift packages.
  It needs Xcode, so only CI can check it.
- Desktop equivalents: Objective-C sources on macOS and C++/WinRT on Windows.

`examples/mobile/plugin` is a package with its own Java code and an app that
uses it, and is a starting point for a new plugin.
