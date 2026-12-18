#!/bin/sh
# Copies the mobile build files into a release folder, laid out as in the
# source tree so tools/bash/build-android-app.sh finds them from the folder
# that holds std/.
#
# The Android sysroot comes from android-sysroot.tar.gz next to classes.dex when
# the release made it once for every bundle, or else from the NDK in
# ANDROID_NDK_HOME.
#
# The files for iOS apps made without Xcode come from ios-pack.tar.gz, next to
# the Android ones or in compiler/mobile/ios, when a Mac made them.
#
# Usage: tools/bash/stage-mobile.sh DIST

set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
DIST=$1
mkdir -p "$DIST/tools/bash" "$DIST/mobile/host" "$DIST/android"
cp "$ROOT/tools/bash/build-android-app.sh" "$ROOT/tools/bash/build-ios-app.sh" \
    "$ROOT/tools/bash/app-tool.sh" "$ROOT/tools/bash/stage-android-sysroot.sh" "$DIST/tools/bash/"
cp -R "$ROOT/compiler/mobile/host/android" "$ROOT/compiler/mobile/host/common" "$ROOT/compiler/mobile/host/ios" "$DIST/mobile/host/"
cp -R "$ROOT/compiler/mobile/android" "$DIST/mobile/"
cp -R "$ROOT/android/gradle" "$ROOT/android/gradlew" "$ROOT/android/gradlew.bat" "$DIST/android/"
cp -R "$ROOT/compiler/mobile/apk" "$ROOT/compiler/mobile/tool" "$DIST/mobile/"
ready="$DIST/mobile/host/android/dex/android-sysroot.tar.gz"
if [ -f "$ready" ]; then
    mkdir -p "$DIST/mobile/android-sysroot"
    tar -xzf - -C "$DIST/mobile/android-sysroot" <"$ready"
    rm -f "$ready"
elif [ -n "${ANDROID_NDK_HOME:-}" ] && [ -d "$ANDROID_NDK_HOME" ]; then
    sh "$ROOT/tools/bash/stage-android-sysroot.sh" "$DIST/mobile/android-sysroot" "$ANDROID_NDK_HOME"
fi
for pack in "$DIST/mobile/host/android/dex/ios-pack.tar.gz" "$ROOT/compiler/mobile/ios/ios-pack.tar.gz"; do
    [ -f "$pack" ] || continue
    mkdir -p "$DIST/mobile/ios-pack"
    tar -xzf - -C "$DIST/mobile/ios-pack" <"$pack"
done
rm -f "$DIST/mobile/host/android/dex/ios-pack.tar.gz"
