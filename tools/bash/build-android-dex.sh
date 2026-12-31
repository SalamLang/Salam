#!/bin/sh
# Compiles the Android shell (compiler/mobile/host/android/project) into classes*.dex.
# The shell is the same for every app, so a release builds it once and users
# need no JDK or Gradle. Needs a JDK 21 and the Android SDK.
#
# It is built twice: with every device feature, and in core/ with only the
# classes every page needs, named in core/classes.txt. An app gets the small one
# when its library names no other class.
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
rules=$ROOT/compiler/mobile/host/android/project/app/shell-core.pro
for shell in true core; do
    (
        cd "$work"
        ./gradlew --no-daemon -q assembleRelease -PminSdkVersion=14 -Pshrink="$shell"
    )
    apk=$(find "$work/app/build/outputs/apk/release" -name '*.apk' | head -n 1)
    [ -n "$apk" ] || {
        echo "build-android-dex: Gradle produced no APK" >&2
        exit 1
    }
    dest=$OUT
    [ "$shell" != core ] || dest=$OUT/core
    mkdir -p "$dest"
    rm -f "$dest"/classes*.dex
    unzip -q -o -j "$apk" 'classes*.dex' -d "$dest"
done
sed -n 's/^-keep class ir\.salamlang\.host\.\([A-Za-z]*\) .*/\1/p' "$rules" >"$OUT/core/classes.txt"
echo "dex: $OUT"
