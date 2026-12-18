---
part: برنامه‌های موبایل
title: امضای برنامه آیفون بدون مک
summary: ساخت کلید و درخواست، گرفتن گواهی و پروفایل از اپل، ساخت ipa امضاشده و نصب آن
seo_title: امضای برنامه آیفون روی ویندوز یا لینوکس با سلام: کلید، گواهی، پروفایل | آموزش سلام
description: گام‌به‌گام: با salam build --new-key کلید و درخواست گواهی بسازید، گواهی iOS App Development و پروفایل را از سایت اپل بگیرید، روی لینوکس یا ویندوز ipa امضاشده بسازید و با ideviceinstaller نصب کنید.
keywords: امضای iOS بدون مک, mobileprovision, certSigningRequest, ipa ویندوز, ideviceinstaller, گواهی Apple Developer
lead: آیفون فقط برنامه‌ای را اجرا می‌کند که با گواهی اپل امضا شده باشد. سلام می‌تواند امضا را روی لینوکس و ویندوز انجام دهد، اما پرونده‌های اپل باید از سایت اپل بیایند. این درس شما را به ترتیب از هر گام می‌گذراند.
---

## نخست چه لازم است {#needs}

حساب در **برنامه پولی Apple Developer**. سایت اپل گواهی را فقط به اعضایش می‌دهد. تیم شخصی رایگان با Xcode روی مک کار می‌کند، نه با این راه. شناسه یکتای گوشی هم لازم است؛ در Finder روی مک دیده می‌شود، یا با `ideviceinfo -k UniqueDeviceID` از libimobiledevice.

## گام 1: کلید و درخواست گواهی {#key}

```
salam build --platform=ios -- --new-key keys --name "Your Name"
```

`keys/key.pem` و `keys/request.certSigningRequest` را می‌نویسد. مک و `openssl` لازم نیست. کلید را خصوصی نگه دارید. اگر گم شود باید گواهی تازه بسازید.

## گام 2: گواهی {#cert}

در <https://developer.apple.com/account/resources> بخش Certificates را باز کنید، یکی از نوع **iOS App Development** (برای گوشی‌های خودتان) بیفزایید، `request.certSigningRequest` را بارگذاری کنید و پرونده `.cer` را دانلود کنید.

## گام 3: گوشی، App ID و پروفایل {#profile}

در همان سایت:

- زیر Devices گوشی را با شناسه یکتایش بیفزایید.
- زیر Identifiers یک App ID برابر با `--id` ای که با آن می‌سازید بیفزایید، مثلاً `ir.example.notes`.
- زیر Profiles یک پروفایل **iOS App Development** برای آن App ID، گواهی شما و گوشی شما بسازید. پرونده `.mobileprovision` را دانلود کنید.

## گام 4: ساخت برنامه امضاشده {#build}

```
salam build --platform=ios app.salam -o out -- --ipa --id ir.example.notes \
    --key keys/key.pem --cert development.cer --profile notes.mobileprovision
```

پیش از ساخت، سلام بررسی می‌کند که کلید، گواهی، پروفایل و شناسه بسته به هم می‌خورند و هیچ‌کدام منقضی نشده است. ناهماهنگی ساخت را با پیام می‌ایستاند. سپس پرونده‌های برنامه را مهر می‌کند و امضا می‌کند. امضا گواهی میانی اپل را هم لازم دارد. سلام آن را یک بار از نشانی درون گواهی شما (`certs.apple.com`) دانلود می‌کند و در حافظه نهان کاربر نگه می‌دارد. وقتی آفلاین هستید آن را با `--chain FILE.cer` بدهید.

نتیجه `out/App.app` و `out/App.ipa` است.

## گام 5: نصب {#install}

از ابزاری استفاده کنید که از راه USB با گوشی حرف می‌زند، مثلاً libimobiledevice:

```
ideviceinstaller -i out/App.ipa
```

بار اول روی گوشی به گواهی خود اعتماد کنید (Settings، General، VPN and Device Management) و در iOS 16 به بالا حالت توسعه‌دهنده را روشن کنید (Settings، Privacy and Security).

## بدون گواهی: مهر ad hoc {#adhoc}

اگر کلیدی ندهید، سلام باز هم برنامه را با امضای ad hoc مهر می‌کند. آیفون واقعی آن را نمی‌پذیرد، پس فقط برای بررسی بسته به کار می‌آید.

## توزیع {#distribution}

بارگذاری در App Store یا TestFlight گواهی توزیع و پروفایل App Store می‌خواهد و اپل فقط برنامه‌هایی را می‌پذیرد که با Xcode جدید خودش ساخته شده‌اند. برای آن گام آخر یک مک، یا اجراکننده macOS میزبانی‌شده، را با `salam build --platform=ios` و Xcode به کار ببرید؛ [برنامه‌های آیفون و آی‌پد](/learn/phone-ios/) را ببینید.

## چه چیزی امتحان شده {#tried}

CI روی لینوکس و ویندوز برنامه‌ای را با گواهی آزمایشی امضا می‌کند و با `codesign` اپل بررسی می‌کند. برنامه‌ای که این‌طور امضا شده هنوز روی آیفون واقعی امتحان نشده است. اگر گوشی آن را نپذیرفت، پیام دقیق گوشی سودمندترین چیز برای گزارش است.
