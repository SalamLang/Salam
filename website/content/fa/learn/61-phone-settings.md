---
part: برنامه‌های موبایل
title: تنظیمات برنامه و salam.toml
summary: همه گزینه‌های ساخت اندروید و iOS، جدول‌های salam.toml، نماد، صفحه شروع، دارایی‌ها، قلم‌ها، پیوندها و مجوزها
seo_title: گزینه‌های برنامه موبایل سلام: salam.toml، نماد، صفحه شروع، مجوز، نسخه | آموزش سلام
description: فهرست کامل گزینه‌های ساخت موبایل برای salam build --platform=android و ios، نگه‌داشتن آن‌ها در salam.toml با جدول‌های app و android و ios، چگونگی ساخت نماد و صفحه شروع و بسته‌بندی دارایی‌ها و قلم‌ها.
keywords: salam.toml موبایل, نماد اندروید, نماد iOS, صفحه شروع, مجوزها, min sdk, version code, شناسه بسته
lead: ساخت موبایل گزینه‌های بسیار دارد و نباید هر بار همه را تایپ کنید. این درس همه را فهرست می‌کند، نشان می‌دهد salam.toml چطور آن‌ها را نگه می‌دارد و نماد، صفحه شروع، پرونده‌های همراه، قلم‌ها، مجوزها و پیوندها را می‌گوید.
---

## گزینه‌ها {#options}

گزینه‌ها بعد از `--` در خط فرمان می‌آیند، یا کلیدهای `salam.toml` با زیرخط به‌جای خط تیره. گزینه خط فرمان بر پرونده می‌چربد و پرونده بر پیش‌فرض.

| گزینه                                                                                                                                                                                           | معنی                                                                                                                                                                                                                      |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `--id ir.example.app`                                                                                                                                                                           | شناسه برنامه (اندروید) و شناسه بسته (iOS)                                                                                                                                                                                 |
| `--name "My App"`                                                                                                                                                                               | برچسب زیر نماد                                                                                                                                                                                                            |
| `--version 1.2.0`                                                                                                                                                                               | `versionName` در اندروید، `CFBundleShortVersionString` در iOS                                                                                                                                                             |
| `--build 7`                                                                                                                                                                                     | `versionCode` در اندروید، `CFBundleVersion` در iOS؛ با هر انتشار بالاتر ببرید                                                                                                                                             |
| `--icon icon.png`                                                                                                                                                                               | یک PNG مربع، 1024 پیکسل بهترین است                                                                                                                                                                                        |
| `--icon-bg "#2A6DF4"`                                                                                                                                                                           | زمینه نماد تطبیقی اندروید (به‌طور پیش‌فرض سفید)                                                                                                                                                                           |
| `--splash-color "#101820"`                                                                                                                                                                      | رنگ صفحه شروع (به‌طور پیش‌فرض سفید، و در پوسته تیره سیاه)                                                                                                                                                                 |
| `--splash-icon logo.png`                                                                                                                                                                        | تصویر صفحه شروع (به‌طور پیش‌فرض خود نماد)                                                                                                                                                                                 |
| `--orientation portrait`                                                                                                                                                                        | `portrait`، `landscape` یا `auto`                                                                                                                                                                                         |
| `--category productivity`                                                                                                                                                                       | دسته فروشگاه؛ اندروید: game، social، productivity، music، video، photo، news، maps؛ iOS همچنین utilities، education، finance، health، lifestyle، travel، weather، business، entertainment، sports، books، food، reference |
| `--permission NAME`                                                                                                                                                                             | اعلام مجوز: `camera`، `microphone`، `location`، `notifications`، `contacts`، `bluetooth`؛ برای چندتا تکرار کنید                                                                                                           |
| `--scheme NAME`                                                                                                                                                                                 | طرح پیوند (`myapp://`) که برنامه را باز می‌کند، روی هر دو سکو                                                                                                                                                             |
| `--link-host HOST`                                                                                                                                                                              | پیوندهای برنامه اندروید برای `https://HOST`                                                                                                                                                                               |
| `--assets DIR`، `--fonts DIR`                                                                                                                                                                   | اندروید: بسته‌بندی پرونده‌ها و قلم‌ها (پایین‌تر)                                                                                                                                                                          |
| `--config FILE`                                                                                                                                                                                 | خواندن پرونده تنظیمات دیگر                                                                                                                                                                                                |
| `--dry-run`                                                                                                                                                                                     | تنظیماتی را که ساخت به کار می‌برد چاپ می‌کند و می‌ایستد؛ SDK نمی‌خواهد                                                                                                                                                    |
| `--release`، `--key`، `--cert`، `--aab`                                                                                                                                                         | اندروید: ساخت انتشاری، کلید امضا، بسته Google Play                                                                                                                                                                        |
| `--min-sdk N`، `--target-sdk N`، `--abi LIST`، `--split`، `--size`، `--no-strip`، `--native`، `--llvm`، `--gradle`، `--keystore`، `--key-alias`، `--no-apk`، `--keep`، `--run`، `--new-key DIR` | فقط اندروید؛ [برنامه‌های اندروید](/learn/phone-android/) را ببینید                                                                                                                                                        |
| `--device`، `--simulator`، `--ipa`، `--min-ios V`، `--team`، `--profile`، `--sign-identity`، `--chain`، `--key`، `--cert`، `--native`، `--linker`، `--sim-arch`، `--new-key DIR`                | فقط iOS؛ [درس‌های iOS](/learn/phone-ios/) را ببینید                                                                                                                                                                       |

## salam.toml {#toml}

`salam init` جدول `[app]` را برای پروژه صفحه می‌نویسد. کلیدهای مشترک در `[app]` هستند، همان جدولی که بسته رومیزی می‌خواند. جدول‌های سکو `[android]` و `[ios]` کلیدهای سکو را دارند و بر `[app]` می‌چربند:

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

پرونده‌های قدیمی‌تر با `[app.mobile]`، `[app.android]` و `[app.ios]` هنوز کار می‌کنند. کلیدهای جدول‌های سکو `min_sdk`، `target_sdk`، `abi`، `keystore`، `key_alias`، `min_ios`، `team`، `profile` و `sign_identity` هستند. مسیرهای درون پرونده (`icon`، `splash_icon`، `fonts`، `assets`) نسبت به خود پرونده‌اند. کلیدی که سلام نشناسد هشدار می‌دهد. فهرست کامل کلیدها در `docs/PROJECT_FILE.md` مخزن است.

رمزها هرگز در پرونده نمی‌آیند. `--keystore-pass` و `--key-pass` یا متغیرهای محیطی `SALAM_KEYSTORE_PASS` و `SALAM_KEY_PASS` را به کار ببرید. کلید رمز در پرونده هشدار می‌دهد.

```
salam build --platform=android app.salam -o out -- --dry-run
```

همه مقدارهایی را که ساخت به کار می‌برد چاپ می‌کند، پیش از آنکه برای ساخت وقت بگذارید.

## نماد و صفحه شروع {#icons}

یک PNG مربع بدهید. سلام با کد تصویر خودش، بدون ImageMagick، آن را به همه اندازه‌ها می‌رساند:

- اندروید: نماد تطبیقی با لایه تک‌رنگ (themed) به‌علاوه mipmapهای قدیمی. `--icon-bg` زمینه تطبیقی است.
- iOS با Xcode: کاتالوگ AppIcon که `actool` می‌سازد. بدون Xcode: پرونده‌های PNG جدا درون برنامه.
- صفحه شروع: `--splash-color` و `--splash-icon`. در iOS بدون Xcode زمینه ساده سامانه است.

روی هر دو سکو میزبان زمینه صفحه‌ای را که آخرین بار کشیده به یاد می‌سپارد و پیش از اجرای بعدی پشت آن می‌گذارد، پس صفحه تیره با قاب سفید شروع نمی‌شود.

## بسته‌بندی پرونده‌ها و قلم‌ها {#assets}

این دو گزینه برای ساخت اندروید هستند. ساخت iOS هنوز آن‌ها را نمی‌گیرد.

`--assets DIR` پرونده‌های `DIR` را درون برنامه می‌گذارد. هنگام شروع به `$HOME/assets` کپی می‌شوند و صفحه یکی را با پیشوند `asset:` نام می‌برد:

```
تصویر:
    نشانی = "asset:logo.png"
پایان
```

پوشه‌ها نام خود را نگه می‌دارند (`asset:icons/menu.png`). تصویرها می‌توانند PNG، JPEG، GIF، BMP یا WebP باشند. SVG را رابط بومی پشتیبانی نمی‌کند: آن را به PNG تبدیل کنید (اجرا `ui: image NAME: SVG is not supported` چاپ می‌کند و تصویر خالی می‌ماند). تصویری که خوانده نشود، اگر اندازه داشته باشد، یک جعبه خاکستری می‌کشد.

`--fonts DIR` همین کار را برای پرونده‌های `.ttf`، `.otf` و `.ttc` می‌کند. بدون آن قلم‌های سامانه گوشی به کار می‌روند، فارسی هم.

## مجوزها {#permissions}

آنچه برنامه به کار می‌برد را با `--permission camera` (یا `microphone`، `location`، `notifications`، `contacts`، `bluetooth`) یا `permissions = [...]` در پرونده اعلام کنید. این متن کاربردی را می‌دهد که اندروید و iOS در پنجره مجوز نشان می‌دهند. بسیاری وقتی تابع مربوط را صدا بزنید خودکار افزوده می‌شوند: `device.Vibrate` مجوز `VIBRATE` را می‌افزاید، اعلان‌ها `POST_NOTIFICATIONS`، `device.Network` مجوز `ACCESS_NETWORK_STATE`، پنجره زیست‌سنجی `USE_BIOMETRIC` و متن Face ID، و موقعیت مجوزهای موقعیت را. هنگام اجرا با `device.RequestPermission` درخواست کنید؛ [درس دستگاه](/learn/phone-device/) را ببینید.

## باز کردن برنامه از پیوند {#links}

روی هر سکو با `--scheme myapp` بسازید، یا روی اندروید با `--link-host example.com`. آن‌گاه `device.LaunchURL()` پیوندی است که برنامه را راه انداخته و `device.OnOpenURL` با پیوندهایی که هنگام اجرا می‌رسند اجرا می‌شود.
