# Home screen widgets

Status: design only. Nothing is built.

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
size = "2x1"
layout = "list"                 # text, list or progress
```

```salam fragment
import gui.widget

widget.Update("today", widget.Content { title = "3 tasks", lines = tasks, progress = 0.4 })
```

A few fixed layouts, not a layout language: every one of them can be written
with both `RemoteViews` and SwiftUI, and they follow the system light and dark
colours and the text direction.

`widget.Update` stores the content as JSON and asks the system to redraw. It
works while the app is running, or from a background task of the app. A tap
opens the app with the link `salam-widget://today`, delivered like any deep
link.

## Android

The host ships one `AppWidgetProvider` per layout. The build writes, per
`[widget.*]` table, a subclass, its `appwidget-provider` XML and the `receiver`
manifest entry, so the build goes through Gradle like native plugins (see
NATIVE_PLUGINS.md). Content is kept in `SharedPreferences`; `Update` calls
`AppWidgetManager.updateAppWidget`. A widget with no content yet shows its
title and description.

## iOS

A widget is a second executable (an app extension) written in SwiftUI. The host
ships one extension for the three layouts; the build adds the target, an App
Group shared with the app, and `WidgetCenter.reloadTimelines` behind `Update`.
It needs Xcode and a provisioning profile with the App Group, so it can only be
built on a Mac or in CI.

## Order of work

1. `[widget.*]` in the build, the Android providers and `gui.widget` with the
   `text` layout, checked by building the APK.
2. `list` and `progress`, and the tap link.
3. The iOS extension.

## Not planned

Running Salam code in the widget's process, buttons that do work without
opening the app, and free-form widget layouts.
