#!/bin/sh
# Compiles the Android shell (compiler/mobile/host/android/project) into classes*.dex.
# The shell is the same for every app, so a release builds it once and users
# need no JDK or Gradle. Needs a JDK 21 and the Android SDK.
#
# Usage: tools/bash/build-android-dex.sh [OUTDIR]
#        (default: compiler/mobile/host/android/dex, where build-android-app.sh looks)

set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=${1:-$ROOT/compiler/mobile/host/android/dex}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

cp -R "$ROOT/compiler/mobile/host/android/project/." "$work/"
chmod -R u+w "$work"
mkdir -p "$work/gradle/wrapper"
cp "$ROOT/android/gradle/wrapper/gradle-wrapper.jar" "$ROOT/android/gradle/wrapper/gradle-wrapper.properties" "$work/gradle/wrapper/"
cp "$ROOT/android/gradlew" "$work/gradlew"
chmod +x "$work/gradlew"
(
    cd "$work"
    ./gradlew --no-daemon -q assembleRelease -PminSdkVersion=24
)
apk=$(find "$work/app/build/outputs/apk/release" -name '*.apk' | head -n 1)
[ -n "$apk" ] || {
    echo "build-android-dex: Gradle produced no APK" >&2
    exit 1
}
mkdir -p "$OUT"
rm -f "$OUT"/classes*.dex
unzip -q -o -j "$apk" 'classes*.dex' -d "$OUT"
echo "dex: $OUT"
