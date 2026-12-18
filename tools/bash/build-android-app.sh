#!/bin/sh
# Builds a page or program with the native UI into an Android APK.
#
# Usage:
#   tools/bash/build-android-app.sh APP.salam --out DIR [--abi LIST]
#       [--id APPLICATION_ID] [--name LABEL] [--icon ICON.png] [--icon-bg COLOR]
#       [--splash-color COLOR] [--splash-icon ICON.png]
#       [--version NAME] [--build NUMBER] [--min-sdk N] [--target-sdk N]
#       [--orientation portrait|landscape|auto] [--category NAME] [--config FILE]
#       [--size] [--split] [--no-strip] [--release]
#       [--aab] [--keystore FILE --keystore-pass P --key-alias A --key-pass P]
#       [--fonts DIR] [--assets DIR] [--permission NAME]... [--scheme NAME]...
#       [--link-host HOST]... [--no-apk] [--run] [--key KEY.pem --cert CERT.pem]
#       [--gradle] [--native] [--llvm]
#
# The APK is written and signed by the packager in compiler/mobile/apk, from the
# prebuilt shell in compiler/mobile/host/android/dex, so no JDK, Gradle or SDK build
# tools are needed; only the NDK is. A debug key is made once and kept in
# ~/.salam/android. --key and --cert (PEM files, an RSA or P-256 key) sign
# with your own key. Gradle is used instead with --gradle, --aab, --keystore,
# or when there is no prebuilt dex (a source checkout
# before tools/bash/build-android-dex.sh has run).
#
# --icon ICON.png (one square PNG, 1024 pixels is best) becomes the adaptive
# icon (foreground over the --icon-bg colour, default #FFFFFF, plus a
# monochrome layer for themed icons) and the legacy launcher mipmaps.
#
# --splash-color COLOR and --splash-icon ICON.png set the launch screen (the
# Android 12 splash screen, and a window background on older versions). The
# colour defaults to white, or black in the dark theme, and the icon to --icon.
# The host remembers the page background it drew last and paints it behind the
# next launch, so a dark page does not start with a white frame.
#
# --version NAME and --build NUMBER set versionName and versionCode (1.0 and
# 1 by default). --min-sdk (24 by default, 14 (Android 4.0) or more) and --target-sdk (35 by
# default) set the API levels. --orientation locks the screen to portrait or
# landscape; auto, the default, follows the sensor. --category (game, social,
# productivity, music, video, photo, news or maps; the other names are for iOS)
# sets android:appCategory.
#
# --config FILE (default: salam.toml next to APP.salam) supplies any of these
# from its [app], [app.mobile] and [app.android] tables with the option names
# written with underscores: id, name, version, build, icon, icon_bg,
# splash_color, splash_icon, min_sdk, target_sdk, orientation, category, abi,
# fonts, assets, permissions, keystore (a path) and key_alias; the plain
# [android] table is read last. Options on the command line win. Passwords
# come only from --keystore-pass and --key-pass, or from SALAM_KEYSTORE_PASS
# and SALAM_KEY_PASS.
#
# --abi takes a comma separated list of arm64-v8a, armeabi-v7a, x86_64 and
# x86, or "all" for the first three (a release build with no --abi builds
# those three; a debug build only arm64-v8a). One APK holds every ABI listed;
# --split writes one APK per ABI instead, DIR/app-ABI.apk, which is what a
# store that serves by device wants.
#
# --dry-run prints the settings the build would use (the command line over
# salam.toml over the defaults) and stops before it needs the Android SDK.
#
# --size builds for size: -Oz, --gc-sections, identical code folding, and the
# symbols stripped. Release and --size builds strip the library by default;
# --no-strip keeps the symbols. The sizes of every library and APK are printed.
#
# --fonts DIR ships the .ttf, .otf and .ttc files of DIR in the APK. They are
# copied to the app files directory at start and found by the font collection.
#
# --assets DIR ships every file under DIR in the APK. They are copied to
# $HOME/assets at start, so DIR/logo.png is written as "asset:logo.png" in
# an image url. SVG is not supported by the native UI.
#
# --permission NAME (camera, microphone, location, notifications, contacts, bluetooth) declares a
# permission in the manifest so device.RequestPermission can ask for it. Calls
# that need a permission themselves, such as device.Vibrate, add it alone.
#
# --scheme NAME makes the app open links like NAME://path, and --link-host HOST
# makes it open https://HOST links (Android app links; the site still has to
# serve /.well-known/assetlinks.json). Read the link with device.LaunchURL and
# device.OnOpenURL.
#
# Salam emits C for each ABI, the NDK compiles it with the host shim in
# compiler/mobile/host/android into libsalamapp.so, and a prebuilt Gradle project
# packages the library with the Kotlin shell. DIR/app.apk is the result.

set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
MOBILE=$ROOT/compiler/mobile
[ -d "$MOBILE" ] || MOBILE=$ROOT/mobile
. "$MOBILE/host/common/icons.sh"
. "$MOBILE/host/common/app_config.sh"
. "$MOBILE/host/android/sqlite.sh"

: "${SALAM:=salam}"
APP=
OUT=
ABIS=
ID=
NAME=
BUILD=assembleDebug
APK=1
ICON=
ICON_BG=
SPLASH_COLOR=
SPLASH_ICON=
VERSION=
BUILDNUM=
MINSDK=
TARGETSDK=
ORIENT=
CATEGORY=
CONFIG=
SIZE=0
SPLIT=0
STRIP=
FONTS=
ASSETS=
RUN=0
PERMS=
SCHEMES=
LINK_HOSTS=
AAB=0
DRY=0
KS=
KSPASS=
KEYALIAS=
KEYPASS=
KEYPEM=
CERTPEM=
GRADLE=0
NATIVE=0
NBACKEND=native
while [ $# -gt 0 ]; do
    case $1 in
    --out)
        OUT=$2
        shift 2
        ;;
    --abi)
        ABIS=$2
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
    --release)
        BUILD=assembleRelease
        shift
        ;;
    --icon)
        ICON=$2
        shift 2
        ;;
    --icon-bg)
        ICON_BG=$2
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
    --min-sdk)
        MINSDK=$2
        shift 2
        ;;
    --target-sdk)
        TARGETSDK=$2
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
    --dry-run)
        DRY=1
        shift
        ;;
    --size)
        SIZE=1
        shift
        ;;
    --split)
        SPLIT=1
        shift
        ;;
    --no-strip)
        STRIP=0
        shift
        ;;
    --aab)
        AAB=1
        BUILD=bundleRelease
        shift
        ;;
    --keystore)
        KS=$2
        shift 2
        ;;
    --keystore-pass)
        KSPASS=$2
        shift 2
        ;;
    --key-alias)
        KEYALIAS=$2
        shift 2
        ;;
    --key-pass)
        KEYPASS=$2
        shift 2
        ;;
    --key)
        KEYPEM=$2
        shift 2
        ;;
    --cert)
        CERTPEM=$2
        shift 2
        ;;
    --native)
        NATIVE=1
        shift
        ;;
    --llvm)
        NATIVE=1
        NBACKEND=llvm
        shift
        ;;
    --gradle)
        GRADLE=1
        shift
        ;;
    --fonts)
        FONTS=$2
        shift 2
        ;;
    --assets)
        ASSETS=$2
        shift 2
        ;;
    --scheme)
        SCHEMES="$SCHEMES $2"
        shift 2
        ;;
    --link-host)
        LINK_HOSTS="$LINK_HOSTS $2"
        shift 2
        ;;
    --permission)
        PERMS="$PERMS $2"
        shift 2
        ;;
    --run)
        RUN=1
        shift
        ;;
    --no-apk)
        APK=0
        shift
        ;;
    -*)
        echo "build-android-app: unknown argument '$1'" >&2
        exit 2
        ;;
    *)
        APP=$1
        shift
        ;;
    esac
done
[ -n "$APP" ] && [ -n "$OUT" ] || {
    echo "usage: build-android-app.sh APP.salam --out DIR [--abi LIST] [--id ID] [--name LABEL]" >&2
    exit 2
}
[ -f "$APP" ] || {
    echo "build-android-app: no such file: $APP" >&2
    exit 2
}

if [ -n "$KS" ]; then
    [ -f "$KS" ] || {
        echo "build-android-app: no such keystore: $KS" >&2
        exit 2
    }
    KS=$(cd "$(dirname "$KS")" && pwd)/$(basename "$KS")
fi

if [ -z "$CONFIG" ] && [ -f "$(dirname "$APP")/salam.toml" ]; then
    CONFIG=$(dirname "$APP")/salam.toml
fi
if [ -n "$CONFIG" ]; then
    [ -f "$CONFIG" ] || {
        echo "build-android-app: no such config file: $CONFIG" >&2
        exit 2
    }
    app_cfg_load "$CONFIG" android
    [ -n "$ID" ] || ID=$(app_cfg_get id)
    [ -n "$NAME" ] || NAME=$(app_cfg_get name)
    [ -n "$VERSION" ] || VERSION=$(app_cfg_get version)
    [ -n "$BUILDNUM" ] || BUILDNUM=$(app_cfg_get build)
    [ -n "$ICON" ] || ICON=$(app_cfg_path icon)
    [ -n "$ICON_BG" ] || ICON_BG=$(app_cfg_get icon_bg)
    [ -n "$SPLASH_COLOR" ] || SPLASH_COLOR=$(app_cfg_get splash_color)
    [ -n "$SPLASH_ICON" ] || SPLASH_ICON=$(app_cfg_path splash_icon)
    [ -n "$MINSDK" ] || MINSDK=$(app_cfg_get min_sdk)
    [ -n "$TARGETSDK" ] || TARGETSDK=$(app_cfg_get target_sdk)
    [ -n "$ORIENT" ] || ORIENT=$(app_cfg_get orientation)
    [ -n "$CATEGORY" ] || CATEGORY=$(app_cfg_get category)
    [ -n "$ABIS" ] || ABIS=$(app_cfg_get abi)
    [ -n "$FONTS" ] || FONTS=$(app_cfg_path fonts)
    [ -n "$ASSETS" ] || ASSETS=$(app_cfg_path assets)
    [ -n "$PERMS" ] || PERMS=$(app_cfg_get permissions)
    [ -n "$SCHEMES" ] || SCHEMES=$(app_cfg_get scheme)
    [ -n "$LINK_HOSTS" ] || LINK_HOSTS=$(app_cfg_get link_host)
    [ -n "$KS" ] || KS=$(app_cfg_path keystore)
    [ -n "$KEYALIAS" ] || KEYALIAS=$(app_cfg_get key_alias)
fi
[ -n "$KSPASS" ] || KSPASS=${SALAM_KEYSTORE_PASS:-}
[ -n "$KEYPASS" ] || KEYPASS=${SALAM_KEY_PASS:-}
if [ -n "$KS" ] && [ ! -f "$KS" ]; then
    echo "build-android-app: no such keystore: $KS" >&2
    exit 2
fi
if [ -n "$BUILDNUM" ]; then
    app_check_int --build "$BUILDNUM" build-android-app || exit 2
fi
if [ -n "$MINSDK" ]; then
    app_check_int --min-sdk "$MINSDK" build-android-app || exit 2
    [ "$MINSDK" -ge 14 ] || {
        echo "build-android-app: --min-sdk must be 14 (Android 4.0) or more" >&2
        exit 2
    }
fi
if [ -n "$TARGETSDK" ]; then
    app_check_int --target-sdk "$TARGETSDK" build-android-app || exit 2
fi
app_check_orientation "$ORIENT" build-android-app || exit 2
app_category_known "$CATEGORY" build-android-app || exit 2
[ -n "$ICON_BG" ] || ICON_BG="#FFFFFF"
[ "$ABIS" != all ] || ABIS=arm64-v8a,armeabi-v7a,x86_64
if [ -z "$STRIP" ]; then
    STRIP=0
    if [ "$BUILD" != assembleDebug ] || [ "$SIZE" = 1 ]; then
        STRIP=1
    fi
fi
OPT=-O2
LDOPT=
if [ "$SIZE" = 1 ]; then
    OPT=-Oz
    LDOPT="-Wl,--icf=all"
fi
if [ "$STRIP" = 1 ]; then
    LDOPT="$LDOPT -Wl,--strip-all"
fi
if [ -z "$ABIS" ]; then
    if [ "$BUILD" = assembleDebug ]; then
        ABIS=arm64-v8a
    else
        ABIS=arm64-v8a,armeabi-v7a,x86_64
    fi
fi

if [ "$DRY" = 1 ]; then
    for kv in "id=$ID" "name=$NAME" "version=$VERSION" "build=$BUILDNUM" "icon=$ICON" "icon_bg=$ICON_BG" \
        "splash_color=$SPLASH_COLOR" "splash_icon=$SPLASH_ICON" "min_sdk=$MINSDK" "target_sdk=$TARGETSDK" \
        "orientation=$ORIENT" "category=$CATEGORY" "abi=$ABIS" "fonts=$FONTS" "assets=$ASSETS" \
        "permissions=$PERMS" "keystore=$KS" "key_alias=$KEYALIAS" "keystore_pass=${KSPASS:+set}" \
        "key_pass=${KEYPASS:+set}"; do
        printf '%s\n' "$kv"
    done
    exit 0
fi

if [ -n "$KEYPEM$CERTPEM" ]; then
    [ -f "$KEYPEM" ] && [ -f "$CERTPEM" ] || {
        echo "build-android-app: --key and --cert go together and must both be files" >&2
        exit 2
    }
    KEYPEM=$(cd "$(dirname "$KEYPEM")" && pwd)/$(basename "$KEYPEM")
    CERTPEM=$(cd "$(dirname "$CERTPEM")" && pwd)/$(basename "$CERTPEM")
fi
DEX=$MOBILE/host/android/dex
why=
[ -f "$DEX/classes.dex" ] || why="there is no prebuilt shell in $DEX"
[ -z "$KS" ] || why="a Java keystore was given"
[ "$AAB" = 0 ] || why="--aab was asked for"
if [ -n "$why" ] && [ "$GRADLE" = 0 ]; then
    GRADLE=1
    [ "$APK" = 0 ] || echo "build-android-app: building with Gradle (needs a JDK 21 and the SDK) because $why" >&2
fi
if [ "$GRADLE" = 1 ] && [ -n "$KEYPEM" ]; then
    echo "build-android-app: --key and --cert are not used by the Gradle build; use --keystore" >&2
    exit 2
fi

SDK=${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}}
[ -d "$SDK" ] || SDK=$HOME/Android/Sdk
NDK=${ANDROID_NDK_HOME:-}
[ -d "$SDK" ] || [ "$GRADLE$APK" != 11 ] || {
    echo "build-android-app: no Android SDK; install it and set ANDROID_HOME to its folder" >&2
    exit 1
}
if [ -z "$NDK" ]; then
    NDK=$(find "$SDK/ndk" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort | tail -n 1)
fi
PACK=${SALAM_ANDROID_SYSROOT:-$MOBILE/android-sysroot}
[ -d "$PACK/host" ] || PACK=
if [ ! -d "$NDK" ] && [ "$NATIVE" = 1 ] && [ -n "$PACK" ]; then
    NDK=
    export SALAM_ANDROID_SYSROOT=$PACK
fi
[ -z "$PACK" ] || [ "$NATIVE" = 1 ] || [ -d "$NDK" ] || PACK=
if [ "$NATIVE" = 1 ] && [ -n "$PACK" ] && [ "${MINSDK:-24}" -lt 21 ]; then
    export SALAM_ANDROID_SYSROOT=$PACK
fi
LEGACY=${SALAM_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}}/salam/android-sysroot
STAGER=$ROOT/tools/bash/stage-android-sysroot.sh
if [ "$NATIVE" = 1 ] && [ "${MINSDK:-24}" -lt 21 ] && [ -d "$NDK" ] && [ -z "${SALAM_ANDROID_SYSROOT:-}" ] &&
    [ -f "$STAGER" ] && [ -f "$MOBILE/android/legacy-arm.syms" ]; then
    key="$(cat "$STAGER" "$MOBILE"/android/legacy-*.syms | cksum | cut -d' ' -f1) $NDK"
    if [ "$(cat "$LEGACY/stamp" 2>/dev/null)" != "$key" ]; then
        echo "build-android-app: making the Android 4.0 C library stubs once, in $LEGACY" >&2
        rm -rf "$LEGACY.new.$$"
        sh "$STAGER" --no-sqlite "$LEGACY.new.$$" "$NDK" >/dev/null
        printf '%s\n' "$key" >"$LEGACY.new.$$/stamp"
        if [ "$(cat "$LEGACY/stamp" 2>/dev/null)" = "$key" ]; then
            rm -rf "$LEGACY.new.$$"
        else
            [ ! -d "$LEGACY" ] || mv "$LEGACY" "$LEGACY.old.$$"
            mv "$LEGACY.new.$$" "$LEGACY"
            rm -rf "$LEGACY.old.$$"
        fi
    fi
fi
[ -d "$NDK" ] || [ -n "$PACK" ] || {
    echo "build-android-app: no Android NDK; unpack one and set ANDROID_NDK_HOME, or install it in $SDK/ndk (sdkmanager \"ndk;28.2.13676358\")" >&2
    exit 1
}
is_jdk21() {
    [ -x "$1/bin/javac" ] && grep -q '^JAVA_VERSION="21' "$1/release" 2>/dev/null
}
find_jdk() {
    for jdk_dir in \
        "$([ -x /usr/libexec/java_home ] && /usr/libexec/java_home -v 21 2>/dev/null)" \
        /opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home \
        /usr/local/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home \
        /usr/lib/jvm/java-21-openjdk* \
        /usr/lib/jvm/jdk-21* \
        "/Applications/Android Studio.app/Contents/jbr/Contents/Home" \
        "$HOME/Applications/Android Studio.app/Contents/jbr/Contents/Home" \
        "$HOME/android-studio/jbr" \
        /opt/android-studio/jbr \
        /snap/android-studio/current/jbr; do
        if is_jdk21 "$jdk_dir"; then
            printf '%s\n' "$jdk_dir"
            return
        fi
    done
}
if [ "$GRADLE$APK" = 11 ] && [ -z "${JAVA_HOME:-}" ]; then
    JDK=$(find_jdk)
    if [ -n "$JDK" ]; then
        export JAVA_HOME="$JDK"
    elif ! java -version >/dev/null 2>&1; then
        echo "build-android-app: no JDK found; install JDK 21 (on macOS: brew install openjdk@21, or install Android Studio) or set JAVA_HOME to it" >&2
        exit 1
    fi
fi
if [ "$GRADLE$APK" = 11 ] && [ -n "${JAVA_HOME:-}" ] && [ ! -x "$JAVA_HOME/bin/java" ]; then
    echo "build-android-app: JAVA_HOME ($JAVA_HOME) has no bin/java; point it at a JDK 21" >&2
    exit 1
fi
case $(uname -s) in
Darwin) HOST=darwin-x86_64 ;;
*) HOST=linux-x86_64 ;;
esac
BIN=$NDK/toolchains/llvm/prebuilt/$HOST/bin

APP=$(cd "$(dirname "$APP")" && pwd)/$(basename "$APP")
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
base=$(basename "$APP" .salam)
[ -n "$ID" ] || ID=app.salam.$(printf %s "$base" | tr -c 'A-Za-z0-9\n' '_' | tr '[:upper:]' '[:lower:]')
[ -n "$NAME" ] || NAME=$base

rm -rf "$OUT/project"
mkdir -p "$OUT/project"
cp -R "$MOBILE/host/android/project/." "$OUT/project/"
chmod -R u+w "$OUT/project"
if [ -n "$ICON" ]; then
    icon_check "$ICON" build-android-app || exit 2
    RES=$OUT/project/app/src/main/res
    mkdir -p "$RES/drawable" "$RES/drawable-nodpi" "$RES/mipmap-anydpi-v26" "$RES/values"
    icon_resize "$ICON" 432 "$RES/drawable-nodpi/ic_launcher_art.png"
    for pair in mdpi:48 hdpi:72 xhdpi:96 xxhdpi:144 xxxhdpi:192; do
        mkdir -p "$RES/mipmap-${pair%%:*}"
        icon_resize "$ICON" "${pair##*:}" "$RES/mipmap-${pair%%:*}/ic_launcher.png"
    done
    cat >"$RES/drawable/ic_launcher_foreground.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<inset xmlns:android="http://schemas.android.com/apk/res/android"
    android:drawable="@drawable/ic_launcher_art"
    android:inset="16.667%" />
XML
    cat >"$RES/values/ic_launcher_background.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">$ICON_BG</color>
</resources>
XML
    cat >"$RES/mipmap-anydpi-v26/ic_launcher.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
XML
    sed -i.bak 's|android:supportsRtl="true"|android:supportsRtl="true" android:icon="@mipmap/ic_launcher" android:roundIcon="@mipmap/ic_launcher"|' \
        "$OUT/project/app/src/main/AndroidManifest.xml"
    rm -f "$OUT/project/app/src/main/AndroidManifest.xml.bak"
fi
if [ -n "$SPLASH_COLOR" ]; then
    printf %s "$SPLASH_COLOR" | grep -Eq '^#([0-9A-Fa-f]{3}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$' || {
        echo "build-android-app: --splash-color wants #RGB, #RRGGBB or #AARRGGBB, not '$SPLASH_COLOR'" >&2
        exit 2
    }
    for dir in values values-night; do
        mkdir -p "$OUT/project/app/src/main/res/$dir"
        cat >"$OUT/project/app/src/main/res/$dir/splash.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="splash_background">$SPLASH_COLOR</color>
</resources>
XML
    done
fi
[ -z "$SPLASH_ICON" ] && SPLASH_ICON=$ICON
if [ -n "$SPLASH_ICON" ]; then
    icon_check "$SPLASH_ICON" build-android-app || exit 2
    RES=$OUT/project/app/src/main/res
    mkdir -p "$RES/drawable-nodpi"
    icon_resize "$SPLASH_ICON" 288 "$RES/drawable-nodpi/splash_art.png"
    cat >"$RES/drawable/splash_icon.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<inset xmlns:android="http://schemas.android.com/apk/res/android"
    android:drawable="@drawable/splash_art"
    android:inset="25%" />
XML
    cat >"$RES/drawable/splash_window.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/splash_background" />
    <item>
        <bitmap android:src="@drawable/splash_art" android:gravity="center" />
    </item>
</layer-list>
XML
    for sf in values-v21 values-night-v21; do
        sed -i.bak 's|</style>|        <item name="android:windowSplashScreenAnimatedIcon">@drawable/splash_icon</item>\
    </style>|' "$RES/$sf/styles.xml"
        rm -f "$RES/$sf/styles.xml.bak"
    done
fi
if [ -n "$FONTS" ]; then
    [ -d "$FONTS" ] || {
        echo "build-android-app: no such fonts directory: $FONTS" >&2
        exit 2
    }
    mkdir -p "$OUT/project/app/src/main/assets/fonts"
    for f in "$FONTS"/*.ttf "$FONTS"/*.otf "$FONTS"/*.ttc; do
        if [ -f "$f" ]; then
            cp "$f" "$OUT/project/app/src/main/assets/fonts/"
        fi
    done
fi
if [ -n "$ASSETS" ]; then
    [ -d "$ASSETS" ] || {
        echo "build-android-app: no such assets directory: $ASSETS" >&2
        exit 2
    }
    mkdir -p "$OUT/project/app/src/main/assets/assets"
    cp -R "$ASSETS"/. "$OUT/project/app/src/main/assets/assets/"
fi
mkdir -p "$OUT/project/gradle/wrapper"
cp "$ROOT/android/gradle/wrapper/gradle-wrapper.jar" "$ROOT/android/gradle/wrapper/gradle-wrapper.properties" "$OUT/project/gradle/wrapper/"
cp "$ROOT/android/gradlew" "$OUT/project/gradlew"
chmod +x "$OUT/project/gradlew"

old_ifs=$IFS
IFS=,
for abi in $ABIS; do
    IFS=$old_ifs
    case $abi in
    arm64-v8a) triple=aarch64-linux-android clang=aarch64-linux-android21 ;;
    armeabi-v7a) triple=armv7a-linux-androideabi clang=armv7a-linux-androideabi21 ;;
    x86_64) triple=x86_64-linux-android clang=x86_64-linux-android21 ;;
    x86) triple=i686-linux-android clang=i686-linux-android21 ;;
    *)
        echo "build-android-app: unknown ABI '$abi'" >&2
        exit 2
        ;;
    esac
    work="$OUT/work/$abi"
    rm -rf "$work"
    mkdir -p "$work/obj"
    (
        cd "$work"
        "$SALAM" build "$APP" --ui=native --backend=c --emit-c --target="$triple" \
            --output="$work/app" --log-level=warn
    )
    CC=$BIN/$clang-clang
    xf=
    [ "$abi" != x86 ] || [ "${MINSDK:-24}" -ge 24 ] || xf=-mstackrealign
    native=$NATIVE
    tapi=${MINSDK:-24}
    case $abi in
    arm64-v8a | x86_64) [ "$tapi" -ge 21 ] || tapi=21 ;;
    esac
    lib="$OUT/project/app/src/main/jniLibs/$abi"
    mkdir -p "$lib"
    if [ "$native" = 0 ]; then
        for f in "$work"/.salam-build/*.c; do
            "$CC" $OPT $xf -w -fPIC -fno-strict-aliasing -ffunction-sections -fdata-sections \
                -Dmain=salam_app_main -I"$work/.salam-build" -c "$f" -o "$work/obj/$(basename "$f").o"
        done
    fi
    if [ "$native" = 0 ] && grep -q 'sqlite3_open' "$work"/.salam-build/*.c 2>/dev/null; then
        sqlite_dir=$(fetch_sqlite build-android-app)
        # shellcheck disable=SC2086
        "$CC" $OPT $xf -fPIC -w $SQLITE_CFLAGS -c "$sqlite_dir/sqlite3.c" -o "$work/obj/sqlite3.o"
    fi
    entry=
    [ "$native" = 0 ] || entry=-Dsalam_app_main=main
    if [ ! -d "$NDK" ]; then
        [ -f "$PACK/host/$abi/salam_host.o" ] || {
            echo "build-android-app: $PACK has no host objects for $abi" >&2
            exit 1
        }
        cp "$PACK/host/$abi/salam_host.o" "$PACK/host/$abi/salam_host_common.o" "$work/obj/"
        systri=${triple#armv7a-}
        [ "$systri" = "$triple" ] || systri=arm-$systri
        if grep -q 'sqlite3_open' "$work"/.salam-build/*.c 2>/dev/null && [ ! -f "$PACK/sysroot/usr/lib/$systri/libsqlite3.a" ]; then
            echo "build-android-app: $PACK has no SQLite for $abi; make it again with tools/bash/stage-android-sysroot.sh, or install the NDK" >&2
            exit 1
        fi
        if [ "${MINSDK:-24}" -lt 21 ] && [ -f "$PACK/host/$abi/salam_compat.o" ]; then
            cp "$PACK/host/$abi/salam_compat.o" "$work/obj/"
        fi
    else
        hostapi=21
        case $abi in
        armeabi-v7a | x86) [ "$native" = 0 ] || [ "${MINSDK:-24}" -ge 21 ] || hostapi=14 ;;
        esac
        "$CC" --target="${triple}$hostapi" $OPT $xf -fPIC $entry -c "$MOBILE/host/android/salam_host.c" -o "$work/obj/salam_host.o"
        "$CC" --target="${triple}$hostapi" $OPT $xf -fPIC -c "$MOBILE/host/common/salam_host_common.c" -o "$work/obj/salam_host_common.o"
        [ "$hostapi" = 21 ] || "$CC" --target="${triple}$hostapi" $OPT $xf -fPIC -c "$MOBILE/host/android/salam_compat.c" -o "$work/obj/salam_compat.o"
    fi
    compat=
    [ ! -f "$work/obj/salam_compat.o" ] || compat=--link-object=$work/obj/salam_compat.o
    if [ "$native" = 0 ]; then
        "$CC" -shared -o "$lib/libsalamapp.so" "$work"/obj/*.o -landroid -llog -lm -ldl \
            -Wl,--gc-sections -Wl,-z,max-page-size=16384 $LDOPT
    else
        (
            cd "$work"
            "$SALAM" build "$APP" --ui=native --backend="$NBACKEND" --linker=builtin --lib \
                --target="$triple$tapi" \
                --link-object="$work/obj/salam_host.o" --link-object="$work/obj/salam_host_common.o" $compat --output="$lib/libsalamapp.so" --log-level=warn
        )
        rm -f "$lib"/*.h
        [ "$STRIP" = 0 ] || [ ! -d "$NDK" ] || "$BIN/llvm-strip" --strip-unneeded "$lib/libsalamapp.so"
    fi
    echo "built $lib/libsalamapp.so ($(wc -c <"$lib/libsalamapp.so" | tr -d ' ') bytes)"
    IFS=,
done
IFS=$old_ifs

MANIFEST=$OUT/project/app/src/main/AndroidManifest.xml
case $ORIENT in
portrait | landscape)
    sed -i.bak "s|android:launchMode=\"singleTask\"|android:launchMode=\"singleTask\" android:screenOrientation=\"$ORIENT\"|" "$MANIFEST"
    rm -f "$MANIFEST.bak"
    ;;
esac
case $CATEGORY in
game | social | productivity | news | maps | video) APP_CATEGORY=$CATEGORY ;;
music) APP_CATEGORY=audio ;;
photo) APP_CATEGORY=image ;;
*) APP_CATEGORY= ;;
esac
if [ -n "$APP_CATEGORY" ]; then
    sed -i.bak "s|android:label=\"@string/app_name\"|android:label=\"@string/app_name\" android:appCategory=\"$APP_CATEGORY\"|" "$MANIFEST"
    rm -f "$MANIFEST.bak"
fi
FILTERS=
VIEW='<action android:name="android.intent.action.VIEW" />'
VIEW="$VIEW"'<category android:name="android.intent.category.DEFAULT" />'
VIEW="$VIEW"'<category android:name="android.intent.category.BROWSABLE" />'
for name in $SCHEMES; do
    FILTERS="$FILTERS<intent-filter>$VIEW<data android:scheme=\"$name\" /></intent-filter>"
done
for name in $LINK_HOSTS; do
    FILTERS="$FILTERS<intent-filter android:autoVerify=\"true\">$VIEW"
    FILTERS="$FILTERS<data android:scheme=\"https\" android:host=\"$name\" /></intent-filter>"
done
if [ -n "$FILTERS" ]; then
    awk -v add="$FILTERS" '/<\/activity>/ { print add } { print }' "$MANIFEST" >"$MANIFEST.new"
    mv "$MANIFEST.new" "$MANIFEST"
fi
declare_permission() {
    grep -q "permission.$1\"" "$MANIFEST" && return 0
    awk -v line="    <uses-permission android:name=\"android.permission.$1\" />" \
        '{ print } /android.permission.INTERNET/ { print line }' "$MANIFEST" >"$MANIFEST.new"
    mv "$MANIFEST.new" "$MANIFEST"
}
uses_host_call() {
    grep -qsw "$1" "$OUT"/work/*/.salam-build/*.c
}
if uses_host_call salam_host_vibrate || uses_host_call salam_host_haptic_play || uses_host_call salam_host_haptic_effect; then
    declare_permission VIBRATE
fi
if uses_host_call salam_host_location_request || uses_host_call salam_host_location_watch; then
    declare_permission ACCESS_FINE_LOCATION
    declare_permission ACCESS_COARSE_LOCATION
fi
if uses_host_call salam_host_auth_request; then
    declare_permission USE_BIOMETRIC
fi
if uses_host_call salam_host_network; then
    declare_permission ACCESS_NETWORK_STATE
fi
if uses_host_call salam_host_notify; then
    declare_permission POST_NOTIFICATIONS
fi
BLUETOOTH=0
if uses_host_call salam_host_bt_state || uses_host_call salam_host_bt_scan || uses_host_call salam_host_ble_connect; then
    BLUETOOTH=1
fi
if uses_host_call salam_host_contacts; then
    declare_permission READ_CONTACTS
fi
if uses_host_call salam_host_sensor_start; then
    declare_permission ACTIVITY_RECOGNITION
    declare_permission HIGH_SAMPLING_RATE_SENSORS
fi
if uses_host_call salam_host_camera_open; then
    declare_permission CAMERA
    grep -q 'android.hardware.camera"' "$MANIFEST" || {
        awk '{ print } /android.permission.CAMERA"/ && !done {
            print "    <uses-feature android:name=\"android.hardware.camera\" android:required=\"false\" />"
            done = 1
        }' "$MANIFEST" >"$MANIFEST.new"
        mv "$MANIFEST.new" "$MANIFEST"
    }
fi
if uses_host_call salam_host_nfc_start; then
    declare_permission NFC
    grep -q 'android.hardware.nfc"' "$MANIFEST" || {
        awk '{ print } /android.permission.NFC"/ && !done {
            print "    <uses-feature android:name=\"android.hardware.nfc\" android:required=\"false\" />"
            done = 1
        }' "$MANIFEST" >"$MANIFEST.new"
        mv "$MANIFEST.new" "$MANIFEST"
    }
fi
if uses_host_call salam_host_audio_capture_start; then
    declare_permission RECORD_AUDIO
fi
if uses_host_call salam_host_audio_capture_start || uses_host_call salam_host_audio_play_start; then
    declare_permission MODIFY_AUDIO_SETTINGS
fi
if uses_host_call salam_host_files_gallery && ! grep -q 'permission.WRITE_EXTERNAL_STORAGE"' "$MANIFEST"; then
    awk '{ print } /android.permission.INTERNET/ && !done {
        print "    <uses-permission android:name=\"android.permission.WRITE_EXTERNAL_STORAGE\" android:maxSdkVersion=\"28\" />"
        done = 1
    }' "$MANIFEST" >"$MANIFEST.new"
    mv "$MANIFEST.new" "$MANIFEST"
fi
for name in $PERMS; do
    case $name in
    contacts) declare_permission READ_CONTACTS ;;
    bluetooth) BLUETOOTH=1 ;;
    camera) declare_permission CAMERA ;;
    microphone) declare_permission RECORD_AUDIO ;;
    location)
        declare_permission ACCESS_FINE_LOCATION
        declare_permission ACCESS_COARSE_LOCATION
        ;;
    notifications) declare_permission POST_NOTIFICATIONS ;;
    *)
        echo "build-android-app: unknown permission '$name' (camera, microphone, location, notifications, contacts, bluetooth)" >&2
        exit 2
        ;;
    esac
done
if [ "$BLUETOOTH" = 1 ]; then
    awk -v tag='    <uses-permission android:name="android.permission.' '
        { print }
        /android.permission.INTERNET/ && !done {
            print tag "BLUETOOTH\" android:maxSdkVersion=\"30\" />"
            print tag "BLUETOOTH_ADMIN\" android:maxSdkVersion=\"30\" />"
            print tag "BLUETOOTH_SCAN\" android:usesPermissionFlags=\"neverForLocation\" />"
            print tag "BLUETOOTH_CONNECT\" />"
            print "    <uses-feature android:name=\"android.hardware.bluetooth_le\" android:required=\"false\" />"
            done = 1
        }' "$MANIFEST" >"$MANIFEST.new"
    mv "$MANIFEST.new" "$MANIFEST"
    if ! grep -q 'permission.ACCESS_FINE_LOCATION"' "$MANIFEST"; then
        awk '{ print } /android.permission.INTERNET/ && !done {
            print "    <uses-permission android:name=\"android.permission.ACCESS_FINE_LOCATION\" android:maxSdkVersion=\"30\" />"
            done = 1
        }' "$MANIFEST" >"$MANIFEST.new"
        mv "$MANIFEST.new" "$MANIFEST"
    fi
fi

[ "$APK" = 1 ] || exit 0

run_app() {
    ADB=$SDK/platform-tools/adb
    [ -x "$ADB" ] || ADB=$(command -v adb) || {
        echo "build-android-app: no adb; copy $OUT/app.apk to the phone and open it to install" >&2
        exit 1
    }
    "$ADB" install -r "$OUT/app.apk"
    "$ADB" shell am start -n "$ID/ir.salamlang.host.SalamActivity"
    echo "logs: $ADB logcat -s salam"
}

pack() {
    "$packager" --manifest "$MANIFEST" --res "$OUT/project/app/src/main/res" --dex "$DEX" \
        --lib "$OUT/project/app/src/main/jniLibs" --assets "$OUT/project/app/src/main/assets" \
        --id "$ID" --name "$NAME" --version "${VERSION:-1.0}" --build "${BUILDNUM:-1}" \
        --min-sdk "${MINSDK:-24}" --target-sdk "${TARGETSDK:-35}" "$@"
}

if [ "$GRADLE" = 0 ]; then
    packager=$OUT/work/packager/apk-packager
    rm -rf "$OUT/work/packager"
    mkdir -p "$OUT/work/packager"
    (
        cd "$OUT/work/packager"
        "$SALAM" build "$MOBILE/apk/main.salam" --output="$packager" --log-level=warn
    )
    set --
    [ "$BUILD" != assembleDebug ] || set -- --debuggable
    [ -z "$KEYPEM" ] || set -- "$@" --key "$KEYPEM" --cert "$CERTPEM"
    if [ "$SPLIT" = 1 ]; then
        rm -f "$OUT"/app-*.apk
        for abi in $(printf %s "$ABIS" | tr ',' ' '); do
            pack "$@" --abi "$abi" --out "$OUT/app-$abi.apk"
            echo "apk: $OUT/app-$abi.apk ($(wc -c <"$OUT/app-$abi.apk" | tr -d ' ') bytes)"
        done
        exit 0
    fi
    pack "$@" --abi "$ABIS" --out "$OUT/app.apk"
    echo "apk: $OUT/app.apk ($(wc -c <"$OUT/app.apk" | tr -d ' ') bytes)"
    [ "$RUN" = 0 ] || run_app
    exit 0
fi

export ANDROID_HOME=$SDK
set -- "$BUILD" "-PappId=$ID" "-PappName=$NAME"
[ "$SPLIT" = 0 ] || set -- "$@" "-PsplitAbis=$ABIS"
[ -z "$VERSION" ] || set -- "$@" "-PappVersion=$VERSION"
[ -z "$BUILDNUM" ] || set -- "$@" "-PappVersionCode=$BUILDNUM"
[ -z "$MINSDK" ] || set -- "$@" "-PminSdkVersion=$MINSDK"
[ -z "$TARGETSDK" ] || set -- "$@" "-PtargetSdkVersion=$TARGETSDK"
if [ -n "$KS" ]; then
    set -- "$@" "-PstoreFile=$KS" "-PstorePassword=$KSPASS" "-PkeyAlias=$KEYALIAS" "-PkeyPassword=${KEYPASS:-$KSPASS}"
fi
(
    cd "$OUT/project"
    ./gradlew --no-daemon -q "$@"
)
if [ "$AAB" = 1 ]; then
    aab=$(find "$OUT/project/app/build/outputs/bundle" -name '*.aab' | head -n 1)
    [ -n "$aab" ] || {
        echo "build-android-app: Gradle produced no AAB" >&2
        exit 1
    }
    cp "$aab" "$OUT/app.aab"
    echo "aab: $OUT/app.aab"
    exit 0
fi
if [ "$SPLIT" = 1 ]; then
    rm -f "$OUT"/app-*.apk
    for f in "$OUT"/project/app/build/outputs/apk/*/*.apk; do
        n=$(basename "$f" .apk)
        n=${n#app-}
        n=${n%-unsigned}
        n=${n%-debug}
        n=${n%-release}
        cp "$f" "$OUT/app-$n.apk"
        echo "apk: $OUT/app-$n.apk ($(wc -c <"$OUT/app-$n.apk" | tr -d ' ') bytes)"
    done
    exit 0
fi
apk=$(find "$OUT/project/app/build/outputs/apk" -name '*.apk' | head -n 1)
[ -n "$apk" ] || {
    echo "build-android-app: Gradle produced no APK" >&2
    exit 1
}
cp "$apk" "$OUT/app.apk"
echo "apk: $OUT/app.apk ($(wc -c <"$OUT/app.apk" | tr -d ' ') bytes)"
[ "$RUN" = 0 ] || run_app
