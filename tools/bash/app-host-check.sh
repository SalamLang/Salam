#!/bin/sh
# Builds Android apps with a packaged compiler and nothing else: no Java, SDK
# or NDK. The program sits in a folder with a space and Persian letters, the
# home folder has them too, and salam.toml has a byte order mark and CRLF line
# ends, as Windows editors write them.
#
# Usage: tools/bash/app-host-check.sh SALAM OUT [--one]
#   SALAM  the compiler of an unpacked release folder
#   OUT    the folder for the APKs, made new
#   --one  builds one app only

set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SALAM=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
mkdir -p "$2"
OUT=$(cd "$2" && pwd)
ONE=${3:-}
DIR="$OUT/پوشه من"
HOUSE="$DIR/خانه کاربر"
mkdir -p "$HOUSE"
cp "$ROOT/compiler/mobile/host/ios/smoke.salam" "$DIR/برنامه.salam"
cp "$ROOT/tests/en/ui/android_sqlite.salam" "$DIR/notes.salam"
cp "$ROOT/android/app/src/main/res/drawable/logo.png" "$DIR/نشان.png"
printf '\357\273\277[app]\r\nname = "برنامه من"\r\nicon = "نشان.png"\r\nsplash_color = "#101820"\r\n' >"$DIR/salam.toml"

unset ANDROID_HOME ANDROID_SDK_ROOT ANDROID_NDK_HOME ANDROID_NDK_ROOT ANDROID_NDK JAVA_HOME
unset ANDROID_NDK_LATEST_HOME SALAM_STD SALAM_MOBILE_ROOT SALAM_ANDROID_SYSROOT XDG_CACHE_HOME
TOOLS=/usr/bin:/bin
case $(uname -s) in
MINGW* | MSYS* | CYGWIN*)
    HOUSE=$(cygpath -w "$HOUSE")
    export USERPROFILE="$HOUSE" LOCALAPPDATA="$HOUSE" APPDATA="$HOUSE"
    TOOLS="$TOOLS:/c/Windows/System32"
    ;;
esac
export HOME="$HOUSE"

build() {
    name=$1
    program=$2
    shift 2
    echo "building $name: $*"
    (cd "$DIR" && PATH=$TOOLS "$SALAM" build --platform=android "$program" -o "خروجی $name" -- \
        --id "app.salam.$name" "$@")
    cp "$DIR/خروجی $name/app.apk" "$OUT/$name.apk"
    test -s "$OUT/$name.apk"
    left=$(ls -A "$DIR/خروجی $name")
    [ "$left" = app.apk ] || {
        echo "app-host-check: files left next to app.apk: $left" >&2
        exit 1
    }
}

for tool in java javac clang; do
    if PATH=$TOOLS command -v "$tool" >/dev/null 2>&1; then
        echo "app-host-check: note: $tool is on the PATH" >&2
    fi
done
if (cd "$DIR" && "$SALAM" build --platform=android none.salam -o none) >"$OUT/none.txt" 2>&1; then
    echo "app-host-check: a missing file was accepted" >&2
    exit 1
fi
grep -qF none.salam "$OUT/none.txt"
build host24 برنامه.salam --abi x86_64
if [ "$ONE" != --one ]; then
    build host14 برنامه.salam --abi armeabi-v7a,x86 --min-sdk 14 --target-sdk 15
    build hostall برنامه.salam --abi arm64-v8a,armeabi-v7a,x86_64,x86 --release
    build hostsqlite notes.salam --abi x86_64
fi
ls -la "$OUT"/*.apk
echo "app-host-check: ok"
