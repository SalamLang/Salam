#!/bin/sh
# Compiles the Android shell (compiler/mobile/host/android/project) into classes*.dex.
# The shell is the same for every app, so a release builds it once and users
# need no JDK or Gradle. Needs a JDK 21 and the Android SDK.
#
# It is built four times: with every device feature, in core/ with only the
# classes every page needs, and in play/ and phone/ with the features that games
# and everyday apps use. The classes of a small one are named in its classes.txt,
# and an app gets the smallest one that has every class its library names.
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
rules=$ROOT/compiler/mobile/host/android/project/app
for shell in true core play phone; do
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
    [ "$shell" = true ] || dest=$OUT/$shell
    mkdir -p "$dest"
    rm -f "$dest"/classes*.dex
    unzip -q -o -j "$apk" 'classes*.dex' -d "$dest"
    [ "$shell" = true ] || cat "$rules/shell-core.pro" "$rules/shell-$shell.pro" |
        sed -n 's/^-keep class ir\.salamlang\.host\.\([A-Za-z]*\) .*/\1/p' | sort -u >"$dest/classes.txt"
done
echo "dex: $OUT"
