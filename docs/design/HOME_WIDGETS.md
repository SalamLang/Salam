# Home screen widgets

Status: the Android half is built and compiles into an APK; it has not been placed
on a real home screen. iOS is not built.

## Why a widget is not a page

The app draws its own pixels in its own process. A widget lives in the launcher:
Android gives it `RemoteViews` (a fixed list of views) and iOS gives it a SwiftUI
timeline rendered by WidgetKit. Neither can run the page renderer or call into
the running app. So a widget is data that the app writes and a small native view
that reads it.

## In Salam

A widget is declared once in `salam.toml` and fed from the program:

```toml
[widget.today]
title = "Today"
description = "The next task"
size = "2x1"                    # columns x rows, 1x1 to 4x4
```

```salam fragment
import gui.widget

_shown := widget.Update("today", widget.Content { title = "3 tasks", lines = tasks, progress = 0.4 })
```

There is one layout, not a layout language: a title, up to six lines of text and
an optional progress bar. It can be written with both `RemoteViews` and SwiftUI,
and it follows the system light and dark colours and the text direction.

`widget.Update` stores the content on the phone and redraws the widgets already
on the home screen. It works while the app has an activity, and answers false
otherwise, for a name that `salam.toml` does not declare, and on other systems.
A tap opens the app with the link `salam-widget://today` (`widget.Link`),
delivered like any deep link: `device.LaunchURL` on a cold start and
`device.OnOpenURL` when the app is running.

## Android

The build writes, per `[widget.*]` table of the project, a subclass of the
host's `AppWidgetProvider`, its `appwidget-provider` XML, the title and
description strings and the `receiver` manifest entry, so a project with widgets
is built with Gradle like one with native plugins (see NATIVE_PLUGINS.md).
Content is kept in `SharedPreferences`. A widget with no content yet shows its
title and description.

## iOS

A widget is a second executable (an app extension) written in SwiftUI. The host
ships one extension for the three layouts; the build adds the target, an App
Group shared with the app, and `WidgetCenter.reloadTimelines` behind `Update`.
It needs Xcode and a provisioning profile with the App Group, so it can only be
built on a Mac or in CI.

## Left to do

The iOS extension, a check on phones with different launchers, and updating from
background work (#5665).

## Not planned

Running Salam code in the widget's process, buttons that do work without
opening the app, and free-form widget layouts.
