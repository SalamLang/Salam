# System calendar and reminders API (design)

Status: events are built as `device.agenda` (the name `calendar` is taken by the
date package that `encoding.ical` imports) for Android and Linux; reminders, the
change hook, editing repeating events, iOS, macOS and Windows are not. The
Android half was not run on a phone. The pure Salam half already exists: `encoding.ical` reads
and writes `.ics` files and, with `Occurrences`, expands repeat rules, `EXDATE`,
`RDATE` and time zones. The host half (Android, iOS, macOS) needs a compiler
for each system, so it is listed here and not started.

The package follows `docs/design/DEVICE_APIS.md`.

## Package

`std/device/calendar/` imported as `import device.calendar` (Persian
`دستگاه.تقویم`).

```
calendar.salam   public API, types, @en/@fa names, pure helpers
mobile.salam     if SALAM_OS_ANDROID or defined(SALAM_OS_IOS): extern salam_host_calendar_*
macos.salam      if SALAM_OS_MAC: same calls through the Objective-C runtime
web.salam        none stub
linux.salam      file based store (see Linux)
windows.salam    none stub at first
none.salam       every other target: unsupported
```

`IsSupported(): bool` is true on Android, iOS and macOS, and on Linux for the
file store only.

## Types

Reuse the `encoding.ical` types so import and export need no conversion:

- `ical.Time` for every moment, `ical.Event` for an event (uid, summary,
  description, location, start, finish, rrule, exdates, alarm_minutes).
- `Source`: id, name, account, `writable: bool`, `color: int`.
- `Access`: enum `None`, `WriteOnly`, `Full`.

`Event.uid` is the stable id the host gives (Android `_ID` as text, iOS
`calendarItemExternalIdentifier`), so an event read from the store can be
edited and deleted by that id. A new event has an empty uid and gets one on
`Save`. Reminders use `ical.Todo` the same way.

## Calls

Names in English, each with a Persian name in the package.

```
IsSupported(): bool
Access(): Access
RequestAccess(write_only: bool): bool        starts the permission prompt
AccessState(): enum Idle Waiting Ready Denied Failed
Sources(): Vector<Source> throw
Events(source: str, from: ical.Time, to: ical.Time, limit: int): Vector<ical.Event> throw
Save(e &: ical.Event): str throw             returns the uid; adds or edits
Delete(uid: str) throw
Reminders(list: str, done: bool): Vector<ical.Todo> throw
SaveReminder(t &: ical.Todo): str throw
DeleteReminder(uid: str) throw
RemindersSupported(): bool
OnChange(hook)                               the store changed behind the app
```

Rules:

- `Events` returns occurrences, not masters: every host expands repeating
  events itself (Android reads the `Instances` table, EventKit predicates
  return occurrences). Each returned event carries its own `rrule` text for
  display and editing. Writing a repeating event writes the master with its
  rule and `exdates`.
- On a system with only `.ics` data (the Linux file store, a shared file), use
  `ical.Occurrences` to get the same shape.
- An unsupported target returns `IsSupported() == false` and every other call
  throws a clear error, never an empty list.
- Time zones: a `Time` with a zone name is stored with that zone; a floating
  time (no zone, not UTC) is stored in the device zone. All day events use
  `date_only`; Android requires UTC midnight for them, and that conversion
  stays inside the host file.
- The range and `limit` are always given. Hosts never return an unbounded
  list.

## Wire format

As in `DEVICE_APIS.md`: one string per list, `\x1f` between fields and `\x1e`
between records, host memory freed by the Salam side. Event record fields, in
order: uid, source, summary, description, location, start (unix seconds UTC),
end, all_day (0 or 1), zone, rrule, exdates (comma list of unix seconds),
alarm_minutes. Strings carry no separators; the host replaces them with a
space. Times cross as unix seconds so the host needs no date parsing; the
Salam side builds `ical.Time` with `ical.FromUnix` and `ical.ToZone`.

Event kind block for the change hook: 290 to 299 (take the next free block of
ten and add it to the table in `DEVICE_APIS.md`).

## Android

Files: `compiler/mobile/host/android/feature_calendar.c` and a Kotlin
`object` next to the other host classes, as in `DEVICE_APIS.md`.

- Content provider `CalendarContract` through `ContentResolver`: `Calendars`
  for sources, `Instances.query` for a range, `Events` for insert, update and
  delete, `Reminders` for alarms. No AndroidX needed.
- Permissions `READ_CALENDAR` and `WRITE_CALENDAR`, requested at runtime
  together (one permission group). Add a `calls.Uses("calendar_...")` block to
  `compiler/mobile/tool/app/manifest.salam` and the name to `permRequest` and
  `permState` in `Host.kt`.
- Writing needs a calendar with owner or contributor access. `Sources` marks
  the others `writable = false`. A device with no account has no calendar to
  write to; creating a local one is done only when the user asks, never
  silently.
- Tasks and reminders: the platform has no public reminders provider, so
  `RemindersSupported()` is false on Android and apps use event alarms.
- Change hook: a `ContentObserver` on `CalendarContract.CONTENT_URI`, posted
  with `salam_host_device_changed(kind)`.

## iOS and macOS

Files: `compiler/mobile/host/ios/feature_calendar.m` behind
`#if SALAM_HOST_CALENDAR`, plus the steps for `ios_code.salam`,
`build-ios-pack.sh` and `pack.syms` from `DEVICE_APIS.md`. macOS reuses the
same Objective-C calls through `macos.salam`.

- `EKEventStore`, one instance for the program. Framework: `EventKit`.
- Access on iOS 17 and later: `requestFullAccessToEvents`,
  `requestWriteOnlyAccessToEvents` (write only can add events but not read
  any, so `Events` then throws "write only access") and
  `requestFullAccessToReminders`. Before iOS 17: `requestAccessToEntityType:`.
  `Access()` maps `EKAuthorizationStatus`: `fullAccess` to `Full`, `writeOnly`
  to `WriteOnly`, `notDetermined` to `Idle`.
- Info.plist keys through `p.Ask`: `NSCalendarsFullAccessUsageDescription`,
  `NSCalendarsWriteOnlyAccessUsageDescription`,
  `NSRemindersFullAccessUsageDescription`, and the older
  `NSCalendarsUsageDescription` and `NSRemindersUsageDescription` for iOS 16.
  Only apps that call the feature get the keys.
- Range: `predicateForEventsWithStartDate:endDate:calendars:` and
  `enumerateEventsMatchingPredicate:`. The predicate call is synchronous, so
  the host runs it off the UI thread. Reminders use
  `fetchRemindersMatchingPredicate:completion:`.
- Repeat rules: EventKit holds `EKRecurrenceRule` objects, not text. The host
  converts both ways (frequency, interval, end by count or date, days of week
  with week numbers, days of month, months, set positions). Rules `EventKit`
  cannot hold (`BYHOUR`, sub daily frequency) throw. The conversion can be
  tested on Linux against the `encoding.ical` parser.
- Change hook: `EKEventStoreChangedNotification`, posted with
  `salam_host_post(SALAM_EV_DEVICE, kind, ...)`.
- A PR for this host touches the iOS host and waits for the iOS job; it cannot
  be checked on Linux.

## Linux and Windows

- Linux has no system store. `linux.salam` offers a file backed calendar: a
  directory of `.ics` files (under the XDG data directory) read with
  `ical.Parse` and written with `ical.Format`, so the same calls work and apps
  can import and export. Reading Evolution Data Server over D-Bus
  (`org.gnome.evolution.dataserver.Calendar`) with `std/os/dbus` is a possible
  later backend; it needs a desktop session to test.
- Windows `Windows.ApplicationModel.Appointments` is low priority and needs
  package identity; `none.salam` until someone can run it.

## Testing plan without a device

- Unit tests (Linux): the record encoding and decoding, range and limit rules,
  the file backed store, and the repeat rule conversion to and from the
  EventKit field set, all against `encoding.ical`, in `tests/en/stdlib` and
  `tests/fa/stdlib`.
- Fakes: `mobile.salam` talks to `salam_host_calendar_*` externs, so a test
  links a fake host in C that returns canned records, the way other device
  packages are tested.
- Host files: type checked for each target with `salam check --target=...`
  where possible; the Kotlin and Objective-C parts compile only in the CI jobs
  for Android and iOS. Each PR says that nothing ran on a device.

## Done when (from the issue)

An example that adds an event to the system calendar on Android and iOS.
Health data (steps, heart rate and so on) is a separate package,
`device.health`, with its own note: Health Connect on Android needs an AAR
dependency, HealthKit on iOS needs an entitlement.
