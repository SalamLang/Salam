#!/bin/sh
# Builds a page or program with the native UI into an iOS app bundle.
#
# Usage:
#   tools/bash/build-ios-app.sh APP.salam --out DIR [--device] [--id BUNDLE_ID] [--name LABEL]
#       [--icon ICON.png] [--splash-color COLOR] [--splash-icon ICON.png]
#       [--version NAME] [--build NUMBER] [--min-ios VERSION]
#       [--orientation portrait|landscape|auto] [--category NAME] [--config FILE]
#       [--ipa] [--team TEAM_ID] [--profile FILE.mobileprovision] [--sign-identity NAME]
#       [--permission NAME]... [--scheme NAME]... [--native] [--linker builtin|system]
#       [--sim-arch arm64|x86_64]
#
# Salam emits C, clang builds it with the host shim in
# compiler/mobile/host/ios, and DIR/App.app is the result. The default target is the
# simulator; --device builds for a phone and still needs signing in Xcode.
#
# --sim-arch picks the processor of a simulator build: the one of this Mac by
# default, so x86_64 on an Intel Mac. An Apple silicon Mac runs x86_64 apps
# through Rosetta.
#
# --native compiles the program with Salam's native backend instead of C; Xcode's
# clang still builds the host and links the app. With --native, --linker builtin
# links the app with Salam's own Mach-O linker against the SDK's .tbd files
# instead of Xcode's ld; --linker system (the default) keeps Xcode's ld.
#
# --icon ICON.png (one square PNG, 1024 pixels is best) becomes the app icon.
# It goes through an asset catalog compiled with actool; without actool the
# icon sizes are written as loose PNG files that Info.plist names.
#
# --splash-color COLOR (#RGB, #RRGGBB or #AARRGGBB) and --splash-icon ICON.png
# fill the UILaunchScreen dictionary through the same asset catalog. Without
# them the launch screen is the system background, white or black to match the
# appearance. The host remembers the page background it drew last and uses it
# behind the next launch, so a dark page does not start with a white frame.
#
# --version NAME and --build NUMBER set CFBundleShortVersionString and
# CFBundleVersion (1.0 and 1 by default). --min-ios VERSION (15.0 by default,
# 12.0 at the lowest) is both MinimumOSVersion and the deployment target of the
# compile. Below 14.0 the launch screen is a storyboard compiled with ibtool,
# and below 13.0 the app runs without scenes, from the app delegate.
# --orientation portrait or landscape limits the supported orientations; auto,
# the default, allows portrait and both landscapes. --category (game, social,
# productivity, utilities, education, finance, health, lifestyle, music, news,
# photo, travel, weather, business, entertainment, sports, books, food, maps,
# video or reference) sets LSApplicationCategoryType.
#
# --config FILE (default: salam.toml next to APP.salam) supplies any of these
# from its [app], [app.mobile] and [app.ios] tables with the option names
# written with underscores: id, name, version, build, icon, splash_color,
# splash_icon, min_ios, orientation, category and permissions. Options on the
# command line win.
#
# --device builds the arm64 slice for a phone against the iphoneos SDK (no
# bitcode, which Xcode no longer accepts). A phone only runs a signed app, so
# the bundle also needs a certificate and a provisioning profile you own:
#
#   --team TEAM_ID         the 10 character team; the app gets development
#                          entitlements (application-identifier TEAM_ID.ID)
#   --profile FILE        a .mobileprovision for this bundle id and phone; it is
#                          embedded and its entitlements are used as they are
#   --sign-identity NAME  the codesign identity (default "Apple Development");
#                          "-" signs ad hoc, which a phone refuses
#
# Without --team or --profile the device build is signed ad hoc and the script
# says so. --ipa builds for a device and also writes DIR/App.ipa, a Payload
# folder holding App.app in a zip. To install it, sign with a development
# profile and use Xcode (Window, Devices and Simulators) or
# xcrun devicectl device install app --device DEVICE_ID DIR/App.app. For the
# App Store, sign with a distribution profile and upload the .ipa with
# Transporter or xcrun altool.
#
# --scheme NAME registers the URL scheme NAME, so links like NAME://path open the
# app; read them with device.LaunchURL and device.OnOpenURL. --link-host is read
# for a shared config and ignored: universal links need the Associated Domains
# capability, which comes with signing in Xcode.
#
# --permission NAME (camera, microphone, location, notifications, contacts, bluetooth) adds the
# usage description the system shows in its permission dialog, so
# device.RequestPermission can ask for it. Calls that need a description
# themselves, such as device.TakePhoto or device.RequestLocation, add it alone.

set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
MOBILE=$ROOT/compiler/mobile
[ -d "$MOBILE" ] || MOBILE=$ROOT/mobile
. "$MOBILE/host/common/icons.sh"
. "$MOBILE/host/common/app_config.sh"

: "${SALAM:=salam}"
APP=
OUT=
DEVICE=0
ID=
NAME=
PERMS=
SCHEMES=
ICON=
SPLASH_COLOR=
SPLASH_ICON=
VERSION=
BUILDNUM=
MINIOS=
ORIENT=
CATEGORY=
CONFIG=
DRY=0
NATIVE=0
LINKER=system
SIMARCH=
TEAM=
PROFILE=
IDENTITY=
IPA=0
while [ $# -gt 0 ]; do
    case $1 in
    --out)
        OUT=$2
        shift 2
        ;;
    --dry-run)
        DRY=1
        shift
        ;;
    --native)
        NATIVE=1
        shift
        ;;
    --linker)
        LINKER=$2
        shift 2
        ;;
    --linker=*)
        LINKER=${1#--linker=}
        shift
        ;;
    --sim-arch)
        SIMARCH=$2
        shift 2
        ;;
    --sim-arch=*)
        SIMARCH=${1#--sim-arch=}
        shift
        ;;
    --device)
        DEVICE=1
        shift
        ;;
    --ipa)
        IPA=1
        DEVICE=1
        shift
        ;;
    --team)
        TEAM=$2
        shift 2
        ;;
    --profile)
        PROFILE=$2
        shift 2
        ;;
    --sign-identity)
        IDENTITY=$2
        shift 2
        ;;
    --id)
        ID=$2
        shift 2
        ;;
    --name)
        NAME=$2
        shift 2
        ;;
    --icon)
        ICON=$2
        shift 2
        ;;
    --splash-color)
        SPLASH_COLOR=$2
        shift 2
        ;;
    --splash-icon)
        SPLASH_ICON=$2
        shift 2
        ;;
    --version)
        VERSION=$2
        shift 2
        ;;
    --build)
        BUILDNUM=$2
        shift 2
        ;;
    --min-ios)
        MINIOS=$2
        shift 2
        ;;
    --orientation)
        ORIENT=$2
        shift 2
        ;;
    --category)
        CATEGORY=$2
        shift 2
        ;;
    --config)
        CONFIG=$2
        shift 2
        ;;
    --scheme)
        SCHEMES="$SCHEMES $2"
        shift 2
        ;;
    --link-host)
        shift 2
        ;;
    --permission)
        PERMS="$PERMS $2"
        shift 2
        ;;
    -*)
        echo "build-ios-app: unknown argument '$1'" >&2
        exit 2
        ;;
    *)
        APP=$1
        shift
        ;;
    esac
done
[ -n "$APP" ] && [ -n "$OUT" ] || {
    echo "usage: build-ios-app.sh APP.salam --out DIR [--device] [--id ID] [--name LABEL] [--icon ICON.png] [--permission NAME]..." >&2
    exit 2
}
[ -f "$APP" ] || {
    echo "build-ios-app: no such file: $APP" >&2
    exit 2
}
case $LINKER in
system) ;;
builtin)
    [ "$NATIVE" = 1 ] || {
        echo "build-ios-app: --linker builtin needs --native" >&2
        exit 2
    }
    ;;
*)
    echo "build-ios-app: --linker wants builtin or system, not '$LINKER'" >&2
    exit 2
    ;;
esac
case $SIMARCH in
"")
    SIMARCH=arm64
    [ "$(uname -sm)" != "Darwin x86_64" ] || SIMARCH=x86_64
    ;;
arm64 | x86_64)
    [ "$DEVICE" = 0 ] || {
        echo "build-ios-app: --sim-arch is for simulator builds; a phone is always arm64" >&2
        exit 2
    }
    ;;
*)
    echo "build-ios-app: --sim-arch wants arm64 or x86_64, not '$SIMARCH'" >&2
    exit 2
    ;;
esac
if [ -z "$CONFIG" ] && [ -f "$(dirname "$APP")/salam.toml" ]; then
    CONFIG=$(dirname "$APP")/salam.toml
fi
if [ -n "$CONFIG" ]; then
    [ -f "$CONFIG" ] || {
        echo "build-ios-app: no such config file: $CONFIG" >&2
        exit 2
    }
    app_cfg_load "$CONFIG" ios
    [ -n "$ID" ] || ID=$(app_cfg_get id)
    [ -n "$NAME" ] || NAME=$(app_cfg_get name)
    [ -n "$VERSION" ] || VERSION=$(app_cfg_get version)
    [ -n "$BUILDNUM" ] || BUILDNUM=$(app_cfg_get build)
    [ -n "$ICON" ] || ICON=$(app_cfg_path icon)
    [ -n "$SPLASH_COLOR" ] || SPLASH_COLOR=$(app_cfg_get splash_color)
    [ -n "$SPLASH_ICON" ] || SPLASH_ICON=$(app_cfg_path splash_icon)
    [ -n "$MINIOS" ] || MINIOS=$(app_cfg_get min_ios)
    [ -n "$ORIENT" ] || ORIENT=$(app_cfg_get orientation)
    [ -n "$CATEGORY" ] || CATEGORY=$(app_cfg_get category)
    [ -n "$PERMS" ] || PERMS=$(app_cfg_get permissions)
    [ -n "$SCHEMES" ] || SCHEMES=$(app_cfg_get scheme)
    if [ "$DEVICE" = 1 ]; then
        [ -n "$TEAM" ] || TEAM=$(app_cfg_get team)
        [ -n "$PROFILE" ] || PROFILE=$(app_cfg_path profile)
        [ -n "$IDENTITY" ] || IDENTITY=$(app_cfg_get sign_identity)
    fi
fi
if [ -n "$BUILDNUM" ]; then
    app_check_int --build "$BUILDNUM" build-ios-app || exit 2
fi
case $MINIOS in
"" | [0-9] | [0-9].[0-9] | [0-9][0-9] | [0-9][0-9].[0-9] | [0-9][0-9].[0-9][0-9] | [0-9].[0-9][0-9]) ;;
*)
    echo "build-ios-app: --min-ios wants a version such as 15.0, not '$MINIOS'" >&2
    exit 2
    ;;
esac
[ -n "$MINIOS" ] || MINIOS=15.0
MINMAJOR=${MINIOS%%.*}
if [ "$MINMAJOR" -lt 12 ]; then
    echo "build-ios-app: --min-ios must be 12.0 or newer, the oldest iOS that Xcode still builds for, not '$MINIOS'" >&2
    exit 2
fi
app_check_orientation "$ORIENT" build-ios-app || exit 2
app_category_known "$CATEGORY" build-ios-app || exit 2
if [ -n "$ICON" ]; then
    icon_check "$ICON" build-ios-app || exit 2
    ICON=$(cd "$(dirname "$ICON")" && pwd)/$(basename "$ICON")
fi
if [ -n "$SPLASH_ICON" ]; then
    icon_check "$SPLASH_ICON" build-ios-app || exit 2
    SPLASH_ICON=$(cd "$(dirname "$SPLASH_ICON")" && pwd)/$(basename "$SPLASH_ICON")
fi
LAUNCH=
if [ -n "$SPLASH_COLOR" ]; then
    hex=${SPLASH_COLOR#"#"}
    case $hex in
    [0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]) hex=$(printf %s "$hex" | sed 's/./&&/g') ;;
    esac
    case $hex in
    [0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]) hex=FF$hex ;;
    [0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]) ;;
    *)
        echo "build-ios-app: --splash-color wants #RGB, #RRGGBB or #AARRGGBB, not '$SPLASH_COLOR'" >&2
        exit 2
        ;;
    esac
    SPLASH_COMPONENTS=$(printf %s "$hex" | awk '{
        h[1] = substr($0, 1, 2); h[2] = substr($0, 3, 2); h[3] = substr($0, 5, 2); h[4] = substr($0, 7, 2)
        for (i = 1; i <= 4; i++) {
            v = 0
            for (j = 1; j <= 2; j++) {
                v = v * 16 + index("0123456789ABCDEF", toupper(substr(h[i], j, 1))) - 1
            }
            out[i] = v / 255
        }
        printf "\"red\":\"%.4f\",\"green\":\"%.4f\",\"blue\":\"%.4f\",\"alpha\":\"%.4f\"", out[2], out[3], out[4], out[1]
    }')
    LAUNCH="<key>UIColorName</key><string>SplashColor</string>"
fi
if [ -n "$SPLASH_ICON" ]; then
    LAUNCH="$LAUNCH<key>UIImageName</key><string>SplashIcon</string>"
fi

APP=$(cd "$(dirname "$APP")" && pwd)/$(basename "$APP")
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
base=$(basename "$APP" .salam)
[ -n "$ID" ] || ID=app.salam.$(printf %s "$base" | tr -c 'A-Za-z0-9\n' '_' | tr '[:upper:]' '[:lower:]')
[ -n "$NAME" ] || NAME=$base

if [ -n "$PROFILE" ]; then
    [ -f "$PROFILE" ] || {
        echo "build-ios-app: no such provisioning profile: $PROFILE" >&2
        exit 2
    }
    PROFILE=$(cd "$(dirname "$PROFILE")" && pwd)/$(basename "$PROFILE")
fi
if [ -n "$TEAM" ]; then
    printf %s "$TEAM" | grep -Eq '^[A-Z0-9]{10}$' || {
        echo "build-ios-app: --team wants the 10 character team id, not '$TEAM'" >&2
        exit 2
    }
fi
if [ "$DEVICE" = 0 ] && { [ -n "$TEAM" ] || [ -n "$PROFILE" ] || [ -n "$IDENTITY" ]; }; then
    echo "build-ios-app: --team, --profile and --sign-identity only apply to a --device build" >&2
    exit 2
fi
CAPS='
    <key>UIRequiredDeviceCapabilities</key><array><string>arm64</string></array>'
if [ "$DEVICE" = 1 ]; then
    SDK=iphoneos
    PLATFORM=iPhoneOS
    TRIPLE=arm64-apple-ios$MINIOS
else
    SDK=iphonesimulator
    PLATFORM=iPhoneSimulator
    SIMMIN=$MINIOS
    if [ "$SIMARCH" = x86_64 ]; then
        CAPS=
    elif [ "$MINMAJOR" -lt 14 ]; then
        SIMMIN=14.0
    fi
    TRIPLE=$SIMARCH-apple-ios$SIMMIN-simulator
fi
if [ "$DRY" = 1 ]; then
    for kv in "id=$ID" "name=$NAME" "version=$VERSION" "build=$BUILDNUM" "icon=$ICON" \
        "splash_color=$SPLASH_COLOR" "splash_icon=$SPLASH_ICON" "min_ios=$MINIOS" \
        "orientation=$ORIENT" "category=$CATEGORY" "permissions=$PERMS" "team=$TEAM" \
        "profile=$PROFILE" "sign_identity=$IDENTITY"; do
        printf '%s\n' "$kv"
    done
    exit 0
fi
command -v xcrun >/dev/null 2>&1 || {
    echo "build-ios-app: xcrun not found; iOS apps need Xcode on macOS (install Xcode, then run: xcode-select -s /Applications/Xcode.app)" >&2
    exit 1
}
SYSROOT=$(xcrun --sdk "$SDK" --show-sdk-path 2>/dev/null) || {
    echo "build-ios-app: no $SDK SDK; install Xcode and select it with: xcode-select -s /Applications/Xcode.app" >&2
    exit 1
}
CC="xcrun --sdk $SDK clang -target $TRIPLE -isysroot $SYSROOT"

work="$OUT/work"
rm -rf "$work" "$OUT/App.app"
mkdir -p "$work/obj" "$OUT/App.app"
if [ "$NATIVE" = 1 ]; then
    (
        cd "$work"
        "$SALAM" llvm "$APP" --ui=native --backend=native --emit-obj --target="$TRIPLE" \
            --output="$work/obj/salam_app.o" --log-level=warn
    )
    NATIVE_DEFS=-DSALAM_NATIVE_PROGRAM=1
    NATIVE_LINK="-Wl,-e,_salam_host_main"
else
    (
        cd "$work"
        "$SALAM" build "$APP" --ui=native --backend=c --emit-c --target="$TRIPLE" \
            --output="$work/app" --log-level=warn
    )
    for f in "$work"/.salam-build/*.c; do
        $CC -O2 -w -fno-strict-aliasing -fno-finite-loops -Dmain=salam_app_main \
            -I"$work/.salam-build" -c "$f" -o "$work/obj/$(basename "$f").o"
    done
    NATIVE_DEFS=
    NATIVE_LINK=
fi
uses_host_call() {
    if [ "$NATIVE" = 1 ]; then
        grep -qsa "_$1" "$work/obj/salam_app.o"
    else
        grep -qsw "$1" "$work"/.salam-build/*.c
    fi
}
wants_permission() {
    for wanted in $PERMS; do
        [ "$wanted" = "$1" ] && return 0
    done
    return 1
}
HOST_DEFS=
HOST_LIBS=
HOST_FWS=
CONTACTS=0
BLUETOOTH=0
if uses_host_call salam_host_contacts || wants_permission contacts; then
    CONTACTS=1
    HOST_DEFS="$HOST_DEFS -DSALAM_HOST_CONTACTS=1"
    HOST_LIBS="$HOST_LIBS -framework Contacts"
    HOST_FWS="$HOST_FWS Contacts"
fi
if uses_host_call salam_host_haptic_play || uses_host_call salam_host_haptic_caps; then
    HOST_DEFS="$HOST_DEFS -DSALAM_HOST_HAPTICS=1"
    HOST_LIBS="$HOST_LIBS -weak_framework CoreHaptics"
    HOST_FWS="$HOST_FWS CoreHaptics"
fi
if uses_host_call salam_host_bt_state || uses_host_call salam_host_bt_scan || uses_host_call salam_host_ble_connect ||
    wants_permission bluetooth; then
    BLUETOOTH=1
    HOST_DEFS="$HOST_DEFS -DSALAM_HOST_BLUETOOTH=1"
    HOST_LIBS="$HOST_LIBS -framework CoreBluetooth"
    HOST_FWS="$HOST_FWS CoreBluetooth"
fi
SENSOR=0
if uses_host_call salam_host_sensor_start || uses_host_call salam_host_sensor_available; then
    SENSOR=1
    HOST_DEFS="$HOST_DEFS -DSALAM_HOST_SENSOR=1"
    HOST_LIBS="$HOST_LIBS -framework CoreMotion"
    HOST_FWS="$HOST_FWS CoreMotion"
fi
if uses_host_call salam_host_gamepad_start; then
    HOST_DEFS="$HOST_DEFS -DSALAM_HOST_GAMEPAD=1"
    HOST_LIBS="$HOST_LIBS -framework GameController"
    HOST_FWS="$HOST_FWS GameController"
    case " $HOST_FWS " in
    *" CoreHaptics "*) ;;
    *)
        HOST_LIBS="$HOST_LIBS -weak_framework CoreHaptics"
        HOST_FWS="$HOST_FWS CoreHaptics"
        ;;
    esac
fi
MEDIA=0
if uses_host_call salam_host_media_open; then
    MEDIA=1
    HOST_DEFS="$HOST_DEFS -DSALAM_HOST_MEDIA=1"
fi
CAMERA=0
for call in supported list open close state torch seq read; do
    if uses_host_call "salam_host_camera_$call"; then
        CAMERA=1
    fi
done
if [ "$CAMERA" = 1 ]; then
    HOST_DEFS="$HOST_DEFS -DSALAM_HOST_CAMERA=1"
fi
if [ "$CAMERA" = 1 ] || [ "$MEDIA" = 1 ]; then
    HOST_LIBS="$HOST_LIBS -framework CoreMedia -framework CoreVideo"
    HOST_FWS="$HOST_FWS CoreMedia CoreVideo"
fi
NFC=0
if uses_host_call salam_host_nfc_start && [ -d "$SYSROOT/System/Library/Frameworks/CoreNFC.framework" ]; then
    NFC=1
    HOST_DEFS="$HOST_DEFS -DSALAM_HOST_NFC=1"
    HOST_LIBS="$HOST_LIBS -framework CoreNFC"
    HOST_FWS="$HOST_FWS CoreNFC"
fi
FILES=0
for call in open save gallery; do
    if uses_host_call "salam_host_files_$call"; then
        FILES=1
    fi
done
if [ "$FILES" = 1 ]; then
    HOST_DEFS="$HOST_DEFS -DSALAM_HOST_FILES=1"
    HOST_LIBS="$HOST_LIBS -framework Photos"
    HOST_FWS="$HOST_FWS Photos"
fi
# shellcheck disable=SC2086
$CC -O2 -fobjc-arc -Werror=unguarded-availability-new $HOST_DEFS $NATIVE_DEFS -c "$MOBILE/host/ios/salam_host.m" -o "$work/obj/salam_host_ios.o"
$CC -O2 -c "$MOBILE/host/common/salam_host_common.c" -o "$work/obj/salam_host_common.o"
SIM_ENT=
if [ "$DEVICE" = 0 ] && uses_host_call salam_host_secure_set; then
    cat >"$work/entitlements.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>application-identifier</key><string>$ID</string>
<key>keychain-access-groups</key><array><string>$ID</string></array>
</dict></plist>
PLIST
    SIM_ENT="-Wl,-sectcreate,__TEXT,__entitlements,$work/entitlements.plist"
fi
if [ "$LINKER" = builtin ]; then
    set --
    for obj in "$work"/obj/*.o; do
        [ "$obj" = "$work/obj/salam_app.o" ] || set -- "$@" "--link-object=$obj"
    done
    for fw in UIKit Foundation CoreGraphics QuartzCore AVFoundation AudioToolbox CoreLocation PhotosUI \
        UserNotifications Security Network LocalAuthentication $HOST_FWS; do
        set -- "$@" "--link-object=$SYSROOT/System/Library/Frameworks/$fw.framework/$fw.tbd"
    done
    set -- "$@" "--link-object=$SYSROOT/usr/lib/libobjc.tbd" "--link-object=$SYSROOT/usr/lib/libSystem.tbd"
    if [ "$DEVICE" = 1 ]; then
        rt=$($CC -print-resource-dir)/lib/darwin/libclang_rt.ios.a
    else
        rt=$($CC -print-resource-dir)/lib/darwin/libclang_rt.iossim.a
    fi
    [ ! -f "$rt" ] || set -- "$@" "--link-object=$rt"
    [ -z "$SIM_ENT" ] || set -- "$@" "--sectcreate=__TEXT,__entitlements,$work/entitlements.plist"
    (
        cd "$work"
        SDKROOT=$SYSROOT "$SALAM" build "$APP" --ui=native --backend=native --target="$TRIPLE" \
            --linker=builtin --entry=_salam_host_main --output="$OUT/App.app/App" --log-level=warn "$@"
    )
else
    $CC -o "$OUT/App.app/App" "$work"/obj/*.o -lm \
        -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore \
        -framework AVFoundation -framework AudioToolbox -framework CoreLocation -framework PhotosUI \
        -framework UserNotifications -framework Security -framework Network -framework LocalAuthentication $HOST_LIBS $SIM_ENT $NATIVE_LINK
fi

USAGE_KEYS=
add_usage() {
    case $USAGE_KEYS in
    *"<key>$1</key>"*) return 0 ;;
    esac
    USAGE_KEYS="$USAGE_KEYS
    <key>$1</key><string>$2</string>"
}
if uses_host_call salam_host_location_request || uses_host_call salam_host_location_watch; then
    add_usage NSLocationWhenInUseUsageDescription "$NAME uses your location."
fi
if [ "$CAMERA" = 1 ]; then
    add_usage NSCameraUsageDescription "$NAME shows and reads the live camera picture."
fi
if uses_host_call salam_host_files_gallery; then
    add_usage NSPhotoLibraryAddUsageDescription "$NAME saves pictures and videos to your photos."
fi
if uses_host_call salam_host_photo_request; then
    add_usage NSCameraUsageDescription "$NAME uses the camera to take photos."
    add_usage NSPhotoLibraryUsageDescription "$NAME reads photos you choose."
fi
add_category() {
    USAGE_KEYS="$USAGE_KEYS
    <key>LSApplicationCategoryType</key><string>public.app-category.$1</string>"
}
if uses_host_call salam_host_audio_capture_start; then
    add_usage NSMicrophoneUsageDescription "$NAME uses the microphone."
fi
if uses_host_call salam_host_auth_request; then
    add_usage NSFaceIDUsageDescription "$NAME uses Face ID to confirm it is you."
fi
if [ "$CONTACTS" = 1 ]; then
    add_usage NSContactsUsageDescription "$NAME reads your contacts."
fi
if [ "$SENSOR" = 1 ]; then
    add_usage NSMotionUsageDescription "$NAME reads the motion sensors and counts steps."
fi
if [ "$NFC" = 1 ]; then
    add_usage NFCReaderUsageDescription "$NAME reads and writes NFC tags."
fi
if [ "$BLUETOOTH" = 1 ]; then
    add_usage NSBluetoothAlwaysUsageDescription "$NAME uses Bluetooth to find and connect to nearby devices."
fi
for name in $PERMS; do
    case $name in
    contacts | bluetooth) ;;
    camera) add_usage NSCameraUsageDescription "$NAME uses the camera." ;;
    microphone) add_usage NSMicrophoneUsageDescription "$NAME uses the microphone." ;;
    location) add_usage NSLocationWhenInUseUsageDescription "$NAME uses your location." ;;
    notifications) ;;
    *)
        echo "build-ios-app: unknown permission '$name' (camera, microphone, location, notifications, contacts, bluetooth)" >&2
        exit 2
        ;;
    esac
done

URL_TYPES=
if [ -n "$SCHEMES" ]; then
    URL_TYPES='
    <key>CFBundleURLTypes</key><array><dict>
        <key>CFBundleURLName</key><string>'$ID'</string>
        <key>CFBundleURLSchemes</key><array>'
    for name in $SCHEMES; do
        URL_TYPES="$URL_TYPES<string>$name</string>"
    done
    URL_TYPES="$URL_TYPES</array></dict></array>"
fi

case $ORIENT in
portrait) ORIENT_KEYS='<string>UIInterfaceOrientationPortrait</string>' ;;
landscape)
    ORIENT_KEYS='<string>UIInterfaceOrientationLandscapeLeft</string>
        <string>UIInterfaceOrientationLandscapeRight</string>'
    ;;
*)
    ORIENT_KEYS='<string>UIInterfaceOrientationPortrait</string>
        <string>UIInterfaceOrientationLandscapeLeft</string>
        <string>UIInterfaceOrientationLandscapeRight</string>'
    ;;
esac
case $CATEGORY in
"") ;;
game) add_category games ;;
social) add_category social-networking ;;
health) add_category healthcare-fitness ;;
photo) add_category photography ;;
food) add_category food-drink ;;
maps) add_category navigation ;;
*) add_category "$CATEGORY" ;;
esac

LAUNCH_KEYS="<key>UILaunchScreen</key><dict>$LAUNCH</dict>"
if [ "$MINMAJOR" -lt 14 ]; then
    BOARD_COLOR='<color key="backgroundColor" white="1" alpha="1" colorSpace="custom" customColorSpace="genericGamma22GrayColorSpace"/>'
    if [ -n "$SPLASH_COLOR" ]; then
        BOARD_COLOR="<color key=\"backgroundColor\" $(printf %s "$SPLASH_COMPONENTS" | sed 's/"\([a-z]*\)":"\([0-9.]*\)"/\1="\2"/g; s/,/ /g') colorSpace=\"custom\" customColorSpace=\"sRGB\"/>"
    fi
    BOARD_ICON=
    BOARD_ICON_FIX=
    BOARD_ICON_RES=
    if [ -n "$SPLASH_ICON" ]; then
        BOARD_ICON='<subviews><imageView userInteractionEnabled="NO" contentMode="center" image="SplashIcon"
                            translatesAutoresizingMaskIntoConstraints="NO" id="sl-im-age"/></subviews>'
        BOARD_ICON_FIX='<constraints>
                            <constraint firstItem="sl-im-age" firstAttribute="centerX" secondItem="sl-vi-ew0" secondAttribute="centerX" id="sl-cx-000"/>
                            <constraint firstItem="sl-im-age" firstAttribute="centerY" secondItem="sl-vi-ew0" secondAttribute="centerY" id="sl-cy-000"/>
                        </constraints>'
        BOARD_ICON_RES='<resources><image name="SplashIcon" width="120" height="120"/></resources>'
    fi
    mkdir -p "$work/launch"
    cat >"$work/launch/LaunchScreen.storyboard" <<BOARD
<?xml version="1.0" encoding="UTF-8"?>
<document type="com.apple.InterfaceBuilder3.CocoaTouch.Storyboard.XIB" version="3.0" toolsVersion="21701"
    targetRuntime="iOS.CocoaTouch" propertyAccessControl="none" useAutolayout="YES" launchScreen="YES"
    useTraitCollections="YES" useSafeAreas="YES" colorMatched="YES" initialViewController="sl-vc-000">
    <dependencies>
        <plugIn identifier="com.apple.InterfaceBuilder.IBCocoaTouchPlugin" version="21679"/>
        <capability name="Safe area layout guides" minToolsVersion="9.0"/>
        <capability name="documents saved in the Xcode 8 format" minToolsVersion="8.0"/>
    </dependencies>
    <scenes>
        <scene sceneID="sl-sc-000">
            <objects>
                <viewController id="sl-vc-000" sceneMemberID="viewController">
                    <view key="view" contentMode="scaleToFill" id="sl-vi-ew0">
                        <rect key="frame" x="0.0" y="0.0" width="390" height="844"/>
                        <autoresizingMask key="autoresizingMask" widthSizable="YES" heightSizable="YES"/>
                        $BOARD_ICON
                        <viewLayoutGuide key="safeArea" id="sl-sa-000"/>
                        $BOARD_COLOR
                        $BOARD_ICON_FIX
                    </view>
                </viewController>
                <placeholder placeholderIdentifier="IBFirstResponder" id="sl-fr-000" userLabel="First Responder" sceneMemberID="firstResponder"/>
            </objects>
        </scene>
    </scenes>
    $BOARD_ICON_RES
</document>
BOARD
    if xcrun ibtool --compile "$OUT/App.app/LaunchScreen.storyboardc" "$work/launch/LaunchScreen.storyboard" \
        --minimum-deployment-target "$MINIOS" --target-device iphone --target-device ipad \
        >"$work/launch/ibtool.log" 2>&1 && [ -d "$OUT/App.app/LaunchScreen.storyboardc" ]; then
        LAUNCH_KEYS="<key>UILaunchStoryboardName</key><string>LaunchScreen</string>"
    else
        cat "$work/launch/ibtool.log" >&2
        echo "build-ios-app: ibtool failed; iOS 12 and 13 will show the app in a letterbox" >&2
    fi
fi
SCENE_KEYS=
if [ "$MINMAJOR" -ge 13 ]; then
    SCENE_KEYS='
    <key>UIApplicationSceneManifest</key>
    <dict>
        <key>UIApplicationSupportsMultipleScenes</key><false/>
        <key>UISceneConfigurations</key>
        <dict>
            <key>UIWindowSceneSessionRoleApplication</key>
            <array>
                <dict>
                    <key>UISceneConfigurationName</key><string>Default</string>
                    <key>UISceneDelegateClassName</key><string>SalamSceneDelegate</string>
                </dict>
            </array>
        </dict>
    </dict>'
fi
cat >"$OUT/App.app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>App</string>
    <key>CFBundleIdentifier</key><string>$ID</string>
    <key>CFBundleName</key><string>$NAME</string>
    <key>CFBundleDisplayName</key><string>$NAME</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VERSION:-1.0}</string>
    <key>CFBundleVersion</key><string>${BUILDNUM:-1}</string>
    <key>MinimumOSVersion</key><string>$MINIOS</string>
    $LAUNCH_KEYS$USAGE_KEYS$URL_TYPES$SCENE_KEYS
    <key>UIDeviceFamily</key><array><integer>1</integer><integer>2</integer></array>
    <key>CFBundleSupportedPlatforms</key><array><string>$PLATFORM</string></array>$CAPS
    <key>UISupportedInterfaceOrientations</key>
    <array>
        $ORIENT_KEYS
    </array>
</dict>
</plist>
PLIST
if [ -n "$ICON" ] || [ -n "$SPLASH_COLOR" ] || [ -n "$SPLASH_ICON" ]; then
    cat_dir=$work/icon/Assets.xcassets
    mkdir -p "$cat_dir"
    printf '%s\n' '{"info":{"author":"xcode","version":1}}' >"$cat_dir/Contents.json"
    ACTOOL_ICON=
    if [ -n "$ICON" ]; then
        ACTOOL_ICON="--app-icon AppIcon"
        mkdir -p "$cat_dir/AppIcon.appiconset"
        cp "$ICON" "$cat_dir/AppIcon.appiconset/icon.png"
        printf '%s\n' '{"images":[{"filename":"icon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}' \
            >"$cat_dir/AppIcon.appiconset/Contents.json"
    fi
    if [ -n "$SPLASH_COLOR" ]; then
        mkdir -p "$cat_dir/SplashColor.colorset"
        printf '%s\n' "{\"colors\":[{\"color\":{\"color-space\":\"srgb\",\"components\":{$SPLASH_COMPONENTS}},\"idiom\":\"universal\"}],\"info\":{\"author\":\"xcode\",\"version\":1}}" \
            >"$cat_dir/SplashColor.colorset/Contents.json"
    fi
    if [ -n "$SPLASH_ICON" ]; then
        mkdir -p "$cat_dir/SplashIcon.imageset"
        icon_resize "$SPLASH_ICON" 360 "$cat_dir/SplashIcon.imageset/splash.png"
        printf '%s\n' '{"images":[{"filename":"splash.png","idiom":"universal","scale":"3x"}],"info":{"author":"xcode","version":1}}' \
            >"$cat_dir/SplashIcon.imageset/Contents.json"
    fi
    if xcrun actool --compile "$OUT/App.app" --platform "$SDK" --minimum-deployment-target "$MINIOS" \
        $ACTOOL_ICON --target-device iphone --target-device ipad \
        --output-partial-info-plist "$work/icon/partial.plist" "$cat_dir" >"$work/icon/actool.log" 2>&1 &&
        [ -f "$work/icon/partial.plist" ]; then
        if [ -n "$ICON" ]; then
            /usr/libexec/PlistBuddy -c "Merge $work/icon/partial.plist" "$OUT/App.app/Info.plist"
        fi
    elif [ -n "$ICON" ]; then
        echo "build-ios-app: actool failed, writing loose icon files" >&2
        icon_resize "$ICON" 120 "$OUT/App.app/AppIcon60x60@2x.png"
        icon_resize "$ICON" 180 "$OUT/App.app/AppIcon60x60@3x.png"
        icon_resize "$ICON" 152 "$OUT/App.app/AppIcon76x76@2x~ipad.png"
        icon_resize "$ICON" 167 "$OUT/App.app/AppIcon83.5x83.5@2x~ipad.png"
        /usr/libexec/PlistBuddy \
            -c "Add :CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconFiles array" \
            -c "Add :CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconFiles:0 string AppIcon60x60" \
            -c "Add :CFBundleIcons~ipad:CFBundlePrimaryIcon:CFBundleIconFiles array" \
            -c "Add :CFBundleIcons~ipad:CFBundlePrimaryIcon:CFBundleIconFiles:0 string AppIcon60x60" \
            -c "Add :CFBundleIcons~ipad:CFBundlePrimaryIcon:CFBundleIconFiles:1 string AppIcon76x76" \
            -c "Add :CFBundleIcons~ipad:CFBundlePrimaryIcon:CFBundleIconFiles:2 string AppIcon83.5x83.5" \
            "$OUT/App.app/Info.plist"
    else
        echo "build-ios-app: actool failed, the launch screen has no colour or image" >&2
        if [ "$MINMAJOR" -ge 14 ]; then
            /usr/libexec/PlistBuddy -c "Delete :UILaunchScreen" -c "Add :UILaunchScreen dict" "$OUT/App.app/Info.plist"
        fi
    fi
fi
if [ -d "$MOBILE/host/fonts" ]; then
    mkdir -p "$OUT/App.app/fonts"
    cp "$ROOT"/mobile/host/fonts/* "$OUT/App.app/fonts/" 2>/dev/null || true
fi
if [ "$DEVICE" = 0 ]; then
    codesign --force --sign - "$OUT/App.app" >/dev/null 2>&1 || true
elif [ -z "$TEAM" ] && [ -z "$PROFILE" ]; then
    codesign --force --sign - "$OUT/App.app" >/dev/null 2>&1 || true
    echo "build-ios-app: the device build is signed ad hoc and a phone will not run it; pass --team and --profile, or sign it in Xcode" >&2
else
    ENT=$work/device-entitlements.plist
    if [ -n "$PROFILE" ]; then
        cp "$PROFILE" "$OUT/App.app/embedded.mobileprovision"
        security cms -D -i "$PROFILE" >"$work/profile.plist" || {
            echo "build-ios-app: cannot read the provisioning profile $PROFILE" >&2
            exit 1
        }
        /usr/libexec/PlistBuddy -x -c "Print :Entitlements" "$work/profile.plist" >"$ENT"
    else
        NFC_ENT=
        if [ "$NFC" = 1 ]; then
            NFC_OLD=
            [ "$MINMAJOR" -ge 13 ] || NFC_OLD='<string>NDEF</string>'
            NFC_ENT="
<key>com.apple.developer.nfc.readersession.formats</key><array>$NFC_OLD<string>TAG</string></array>"
        fi
        cat >"$ENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>application-identifier</key><string>$TEAM.$ID</string>
<key>com.apple.developer.team-identifier</key><string>$TEAM</string>
<key>get-task-allow</key><true/>$NFC_ENT
</dict></plist>
PLIST
    fi
    codesign --force --sign "${IDENTITY:-Apple Development}" --entitlements "$ENT" "$OUT/App.app" || {
        echo "build-ios-app: codesign failed; check that the identity is in your keychain (security find-identity -v -p codesigning)" >&2
        exit 1
    }
fi
if [ "$IPA" = 1 ]; then
    rm -rf "$work/ipa" "$OUT/App.ipa"
    mkdir -p "$work/ipa/Payload"
    cp -R "$OUT/App.app" "$work/ipa/Payload/"
    (
        cd "$work/ipa"
        zip -qry "$OUT/App.ipa" Payload
    )
    echo "ipa: $OUT/App.ipa"
fi
echo "app: $OUT/App.app ($ID)"
