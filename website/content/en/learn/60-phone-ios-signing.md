---
part: Phone apps
title: Signing an iPhone app without a Mac
summary: Make the key and request, get the certificate and provisioning profile from Apple, build the signed ipa and install it
seo_title: Sign an iPhone app on Windows or Linux with Salam: key, certificate, profile | Salam course
description: Step by step: make a key and certificate request with salam build --new-key, get the iOS App Development certificate and the provisioning profile from Apple's site, build a signed ipa on Linux or Windows and install it with ideviceinstaller.
keywords: sign iOS app without Mac, mobileprovision, certSigningRequest, ipa Windows, ideviceinstaller, Apple Developer certificate
lead: An iPhone only runs an app signed with a certificate from Apple. Salam can do the signing on Linux and Windows, but Apple's files must come from Apple's site. This lesson takes you through each step in order.
---

## What you need first {#needs}

An account in the **paid Apple Developer Program**. Apple's site gives certificates to its members only. A free personal team works through Xcode on a Mac, not through this route. You also need the iPhone's unique device id (shown in Finder on a Mac, or by `ideviceinfo -k UniqueDeviceID` from libimobiledevice).

## Step 1: a key and a certificate request {#key}

```
salam build --platform=ios -- --new-key keys --name "Your Name"
```

writes `keys/key.pem` and `keys/request.certSigningRequest`. No Mac and no `openssl` are needed. Keep the key private. If you lose it, you must make a new certificate.

## Step 2: the certificate {#cert}

On <https://developer.apple.com/account/resources>, open Certificates, add one of type **iOS App Development** (for your own phones), upload `request.certSigningRequest`, and download the `.cer` file.

## Step 3: the phone, the App ID and the profile {#profile}

On the same site:

- Under Devices, add the phone with its unique id.
- Under Identifiers, add an App ID equal to the `--id` you will build with, for example `ir.example.notes`.
- Under Profiles, make an **iOS App Development** provisioning profile for that App ID, your certificate and your phone. Download the `.mobileprovision` file.

## Step 4: build the signed app {#build}

```
salam build --platform=ios app.salam -o out -- --ipa --id ir.example.notes \
    --key keys/key.pem --cert development.cer --profile notes.mobileprovision
```

Before it builds, Salam checks that the key, the certificate, the profile and the bundle id belong together and that none has expired. A mismatch stops the build with a message. Then it seals the files of the app and signs it. The signature also needs Apple's intermediate certificate. Salam downloads it once from the address in your certificate (`certs.apple.com`) and keeps it in the user cache. When you are offline, give it by hand with `--chain FILE.cer`.

The result is `out/App.app` and `out/App.ipa`.

## Step 5: install {#install}

Use a tool that talks to the phone over USB, for example libimobiledevice:

```
ideviceinstaller -i out/App.ipa
```

Trust your certificate on the phone (Settings, General, VPN and Device Management) the first time, and turn on Developer Mode (Settings, Privacy and Security) on iOS 16 and newer.

## Without a certificate: the ad hoc seal {#adhoc}

If you give no key, Salam still seals the app with an ad hoc signature. A real iPhone refuses it, so use it only to check the package.

## Distribution {#distribution}

An App Store or TestFlight upload needs a distribution certificate and an App Store profile, and Apple accepts only apps built with its current Xcode. Use a Mac, or a hosted macOS runner, with `salam build --platform=ios` and Xcode for that last step; see [iPhone and iPad apps](/learn/phone-ios/).

## What was tried {#tried}

CI signs an app on Linux and on Windows with a test certificate and checks it with Apple's `codesign`. An app signed this way has not yet been tried on a real iPhone. If the phone refuses it, the exact message from the phone is the most useful thing to report.
