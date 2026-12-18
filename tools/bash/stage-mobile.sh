#!/bin/sh
# Copies the mobile build files into a release folder, laid out as in the
# source tree so tools/bash/build-android-app.sh finds them from the folder
# that holds std/.
#
# Usage: tools/bash/stage-mobile.sh DIST

set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
DIST=$1
mkdir -p "$DIST/tools/bash" "$DIST/mobile/host" "$DIST/android"
cp "$ROOT/tools/bash/build-android-app.sh" "$ROOT/tools/bash/build-ios-app.sh" \
    "$ROOT/tools/bash/stage-android-sysroot.sh" "$DIST/tools/bash/"
cp -R "$ROOT/compiler/mobile/host/android" "$ROOT/compiler/mobile/host/common" "$ROOT/compiler/mobile/host/ios" "$DIST/mobile/host/"
cp -R "$ROOT/compiler/mobile/android" "$DIST/mobile/"
cp -R "$ROOT/android/gradle" "$ROOT/android/gradlew" "$ROOT/android/gradlew.bat" "$DIST/android/"
cp -R "$ROOT/compiler/mobile/apk" "$ROOT/compiler/mobile/tool" "$DIST/mobile/"
if [ -n "${ANDROID_NDK_HOME:-}" ] && [ -d "$ANDROID_NDK_HOME" ]; then
    sh "$ROOT/tools/bash/stage-android-sysroot.sh" "$DIST/mobile/android-sysroot" "$ANDROID_NDK_HOME"
fi
