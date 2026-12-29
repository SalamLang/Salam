---
part: برنامه‌های موبایل
title: ویژگی‌های موبایل: gui.device
summary: اشتراک، لرزش، مجوزها، اعلان‌ها، موقعیت، عکس، ذخیره امن، پیوندها، کنترل صفحه، مخاطبین، بلوتوث و زیست‌سنجی از یک بسته
seo_title: ویژگی‌های موبایل در سلام: اشتراک، دوربین، موقعیت، اعلان، زیست‌سنجی | آموزش سلام
description: بسته gui.device یک مجموعه فراخوانی برای اندروید، iOS و رومیزی می‌دهد: برگه اشتراک، لرزش، مجوزهای زمان اجرا، اعلان‌های محلی، موقعیت، انتخابگر عکس و دوربین، ذخیره امن، اطلاعات دستگاه، شبکه، پیوندها، کنترل صفحه، مخاطبین، بلوتوث و اثر انگشت یا چهره.
keywords: gui.device, برگه اشتراک سلام, موقعیت سلام, اعلان سلام, زیست‌سنجی سلام, بلوتوث سلام, ذخیره امن سلام
lead: هرچه موبایل می‌تواند و صفحه وب نمی‌تواند در یک بسته است، gui.device. فراخوانی‌ها روی اندروید، iOS و رومیزی یکی‌اند و وقتی سامانه‌ای آن ویژگی را ندارد فراخوانی نادرست یا مقدار خالی برمی‌گرداند، پس یک برنامه همه‌جا اجرا می‌شود.
---

## فراخوانی‌ها چطور رفتار می‌کنند {#rules}

بسته را یک بار وارد کنید:

```
واردسازی رابط گرافیکی.دستگاه
```

و `دستگاه.چیزی(...)` را صدا بزنید (در سلام انگلیسی `import gui.device` و `device.Something(...)`). سه قاعده کل بسته را می‌پوشاند:

- **همه‌جا یک نام.** روی سامانه‌ای بدون آن ویژگی، فراخوانی `false`، رشته خالی یا فهرست خالی برمی‌گرداند. هرگز خراب نمی‌شود. جایی که هست، اول با فراخوانی‌های `Can...` بپرسید (`device.CanShare()`، `device.CanVibrate()`).
- **ساخت آنچه به کار می‌برید را اعلام می‌کند.** وقتی `device.Vibrate` را صدا بزنید مانیفست اندروید `VIBRATE` می‌گیرد؛ اعلان‌ها `POST_NOTIFICATIONS` را می‌افزایند؛ موقعیت، زیست‌سنجی، بلوتوث و مخاطبین مجوز خودشان را، با متن‌های کاربردی که iOS لازم دارد. با `--permission` هم می‌توانید اعلام کنید.
- **پاسخ‌هایی که به کاربر وابسته‌اند بعداً می‌رسند.** پنجره مجوز، انتخابگر عکس یا پویش بلوتوث بعد از بازگشت فراخوانی شما تمام می‌شوند. `device.OnChange(...)` را ثبت کنید و درونش وضعیت را دوباره بخوانید.

هر نام فارسی هم دارد. در مثال‌های همین درس می‌بینید: `device.Haptic` می‌شود `دستگاه.بازخورد لمسی`، `device.Vibrate` می‌شود `دستگاه.لرزاندن`، `device.CanVibrate` می‌شود `دستگاه.قابل لرزش` و `device.HapticKind` می‌شود `دستگاه.نوع لرزش`. پرونده را با `salam translate fa` ترجمه کنید تا نام‌های بقیه را ببینید. در متن این درس نام‌های انگلیسی آمده‌اند چون یکسان و جستجوپذیرند.

صفحه‌ای که `gui.device` را وارد نمی‌کند هیچ‌کدام از این‌ها را ندارد؛ صفحه‌ای که وارد می‌کند باز هم در پنجره رومیزی اجرا می‌شود، جایی که بیشتر فراخوانی‌ها خالی برمی‌گردانند.

## اطلاعات دستگاه {#info}

`device.Platform()`، `Model()`، `OSName()`، `OSVersion()`، `Language()`، `Languages()`، `TimeZone()`، `ScreenDensity()`، `AppVersion()`، `BuildNumber()`، `IsDarkMode()`، `BatteryLevel()` (وقتی نامعلوم باشد منفی) و `IsCharging()` و `Network()` (آفلاین، Wi-Fi، سلولی، اترنت یا دیگر، به شکل `device.NetworkKind`). تغییر اتصال `device.OnChange` را اجرا می‌کند.

{{example.phone-info}}

## پوشه‌ها {#paths}

`device.DataDir()`، `CacheDir()`، `DocumentsDir()` و `TempDir()` پوشه‌های خود برنامه‌اند. روی رومیزی خالی‌اند.

{{example.phone-paths}}

## اشتراک، لرزش و بازخورد لمسی {#share}

`device.Share(text, url)` برگه اشتراک سامانه را باز می‌کند. `device.Haptic(kind)` با `device.HapticKind` بازخورد ضربه، سنگین، موفق یا ناموفق می‌دهد؛ `device.Vibrate(ms)` تا 5000 میلی‌ثانیه می‌لرزد. الگوهایی با شدت و تیزی `PlayPattern`، `PlayEffect` و `StopHaptics` را به کار می‌برند، و `CanPlayPatterns()` و `HasHapticIntensity()` می‌گویند گوشی چه می‌تواند.

{{example.phone-share}}

{{example.phone-haptic}}

## مجوزها {#permissions}

`device.CheckPermission(p)` مقدار `device.PermissionState` برمی‌گرداند (داده‌شده، ردشده، یا هنوز پرسیده‌نشده). `device.RequestPermission(p)` پنجره سامانه را نشان می‌دهد. هر دو `device.Permission` را به کار می‌برند (دوربین، اعلان‌ها و انواع دیگر). هنگام ساخت `--permission` مربوط را اعلام کنید و برای واکنش به بسته‌شدن پنجره `device.OnChange` را صدا بزنید. `device.OpenSettings()` صفحه تنظیمات برنامه را برای کاربری که نه گفته باز می‌کند.

{{example.phone-permission}}

## اعلان‌ها {#notifications}

`device.ShowNotification`، `ScheduleNotification` و `CancelNotification` اعلان محلی می‌فرستند. ساخت `POST_NOTIFICATIONS` را برایتان اعلام می‌کند؛ باز هم کاربر باید اجازه دهد.

{{example.phone-notification}}

## موقعیت {#location}

`device.RequestLocation()` یک موقعیت می‌خواهد؛ `device.LocationStatus()` و `device.LastLocation()` پاسخ را می‌خوانند. برای جریان موقعیت `CanWatchLocation`، `WatchLocation`، `StopWatch`، `IsWatching`، `WatchedLocation` و `OnLocation` هستند، و برای قطب‌نما `WatchHeading`، `Heading` و `OnHeading`. `DistanceBetween` و `BearingBetween` روی دو موقعیت حساب می‌کنند، بدون هیچ حسگری.

برای محدوده‌ها، `AddGeofence(id, center, radius)` و `OnGeofence` خبر می‌دهند که موقعیتِ پاییده‌شده کی به یک دایره وارد یا از آن خارج شده است، `IsInsideGeofence` وضعیت یک محدوده را می‌گوید و `RemoveGeofence` و `ClearGeofences` محدوده‌ها را برمی‌دارند. موقعیت فقط وقتی بررسی می‌شود که برنامه در حال اجرا و پاییدن باشد. `CheckGeofences(fix)` موقعیتی را که خودتان می‌دهید بررسی می‌کند، مثلاً پاسخ `LastLocation` یا موقعیتی ساختگی در یک آزمون.

{{example.phone-location}}

## عکس و دوربین {#photos}

`device.PickPhoto()` انتخابگر عکس سامانه را باز می‌کند، `device.TakePhoto()` برنامه دوربین را. `device.PhotoStatus()` می‌گوید چطور شد و `device.LastPhoto()` مسیر یک نسخه JPEG در پوشه نهان است.

{{example.phone-photo}}

## ذخیره امن {#secure}

`device.SecureSet(key, value)`، `SecureGet(key)` و `SecureDelete(key)` رازهای کوچک، مثل یک توکن، را در Keystore اندروید یا Keychain iOS نگه می‌دارند. `IsSecureReady()` می‌گوید ذخیره قابل استفاده است یا نه.

{{example.phone-secure}}

## پیوندها {#links}

`device.LaunchURL()` پیوندی است که برنامه را راه انداخته، `device.OnOpenURL(...)` با پیوندهایی که هنگام باز بودن می‌رسند اجرا می‌شود، `device.CanOpenSettings()` و `device.OpenSettings()` تنظیمات سامانه را باز می‌کنند. با `--scheme NAME` بسازید، یا برای اندروید با `--link-host HOST`، وگرنه هیچ پیوندی به برنامه نمی‌رسد.

{{example.phone-links}}

## کنترل صفحه {#screen}

`device.KeepAwake(on)`، `LockOrientation(o)`، `Immersive(on)`، `SetBarStyle(...)`، `SetBrightness(x)` و `Brightness()` صفحه را هنگام اجرا تغییر می‌دهند. `--orientation` هنوز تعیین می‌کند برنامه چطور شروع شود.

{{example.phone-screen}}

## اثر انگشت و چهره {#auth}

`device.CanAuthenticate()`، `device.Authenticate(...)` و `device.AuthStatus()` پنجره زیست‌سنجی را نشان می‌دهند (اندروید 10 به بالا، و iOS). ساخت وقتی صدایش بزنید `USE_BIOMETRIC` و متن Face ID را اعلام می‌کند.

{{example.phone-auth}}

## مخاطبین {#contacts}

`device.Contacts()` پس از اجازه کاربر نام‌ها، شماره‌های تلفن و نشانی‌های ایمیل را می‌خواند.

{{example.phone-contacts}}

## بلوتوث {#bluetooth}

`device.BluetoothStatus()`، `ScanBluetooth()`، `StopBluetoothScan()`، `IsScanningBluetooth()` و `BluetoothDevices()` دستگاه‌های بلوتوث کم‌مصرف (Low Energy) نزدیک را پیدا می‌کنند. برای اتصال به یکی، بسته `device.ble` را به کار ببرید.

{{example.phone-bluetooth}}

## بسته‌های دیگر دستگاه {#more}

بسته‌های بیشتری کنار `gui.device` هستند و از همان قاعده یک نام برای همه سکوها پیروی می‌کنند: `device.camera` (قاب‌های زنده دوربین)، `device.files` (باز و ذخیره از راه انتخابگر پرونده سامانه)، `device.gamepad`، `device.sensor` (شتاب‌سنج، ژیروسکوپ و جز آن)، `device.sound`، `device.speech` و `device.mediasession`. صفحه هر کدام در [مرجع کتابخانه استاندارد](/std/) همه فراخوانی‌ها را فهرست می‌کند. [برنامه‌های نمونه](/learn/phone-testing/#examples) بیشترشان را به کار می‌برند.

> [!NOTE]
> هنوز همه فراخوانی‌ها روی گوشی واقعی اجرا نشده‌اند. شبیه‌سازها و کارهای CI ساخت و مسیرهای اصلی را پوشش می‌دهند. اگر فراخوانی روی گوشی شما بد رفتار کرد، مدل گوشی و نسخه سامانه را گزارش کنید.
