#!/bin/sh
# Builds iOS apps with a packaged compiler and nothing else: no Xcode, clang or
# Apple SDK. The program sits in a folder with a space and Persian letters.
#
# Usage: tools/bash/ios-host-check.sh SALAM OUT [--examples]
# With IDENTITY set to a folder of tools/bash/ios-test-identity.sh it also signs
# a phone app with it.
#
#   SALAM       the compiler of an unpacked release folder with mobile/ios-pack
#   OUT         the folder for the apps, made new: NAME.app.tar for a simulator
#               app and NAME.ipa for a phone app
#   --examples  also builds every app of examples/mobile for a phone

set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SALAM=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
mkdir -p "$2"
OUT=$(cd "$2" && pwd)
EXAMPLES=${3:-}
DIR="$OUT/پوشه من"
mkdir -p "$DIR/cache"
cp "$ROOT/compiler/mobile/host/ios/smoke.salam" "$DIR/برنامه.salam"
cp "$ROOT/android/app/src/main/res/drawable/logo.png" "$DIR/نشان.png"
printf '\357\273\277[app]\r\nname = "برنامه من"\r\nicon = "نشان.png"\r\n' >"$DIR/salam.toml"
unset SALAM_STD SALAM_MOBILE_ROOT SALAM_IOS_PACK SDKROOT
TOOLS=/usr/bin:/bin
case $(uname -s) in
MINGW* | MSYS* | CYGWIN*) TOOLS="$TOOLS:/c/Windows/System32" ;;
esac

build() {
    name=$1
    program=$2
    shift 2
    echo "building $name: $*"
    PATH=$TOOLS "$SALAM" build --platform=ios "$program" -o "$OUT/work $name" -- --id "app.salam.$name" "$@"
    test -s "$OUT/work $name/App.app/App"
    test -s "$OUT/work $name/App.app/Info.plist"
}

cd "$DIR"
build iossim برنامه.salam --simulator
tar -cf "$OUT/iossim.app.tar" -C "$OUT/work iossim" App.app
build iosphone برنامه.salam --ipa --min-ios 16.0
test -s "$OUT/work iosphone/App.app/AppIcon60x60@2x.png"
cp "$OUT/work iosphone/App.ipa" "$OUT/iosphone.ipa"
cd "$(dirname "$SALAM")"
PATH=$TOOLS "./$(basename "$SALAM")" build --platform=ios "$DIR/برنامه.salam" -o "$OUT/work relative" -- --ipa
test -s "$OUT/work relative/App.ipa"
cd "$DIR"
if [ -n "${IDENTITY:-}" ]; then
    cp "$IDENTITY/key.pem" "$DIR/کلید.pem"
    build iossigned برنامه.salam --ipa --key کلید.pem --cert "$IDENTITY/cert.cer" \
        --profile "$IDENTITY/test.mobileprovision"
    cp "$OUT/work iossigned/App.ipa" "$OUT/iossigned.ipa"
fi
if PATH=$TOOLS "$SALAM" build --platform=ios برنامه.salam -o "$OUT/work old" -- --min-ios 12.0 2>"$OUT/old.txt"; then
    echo "ios-host-check: --min-ios 12.0 must ask for Xcode" >&2
    exit 1
fi
grep -q "needs Xcode" "$OUT/old.txt"
if [ "$EXAMPLES" = --examples ]; then
    for app in "$ROOT"/examples/mobile/*/; do
        name=$(basename "$app" | tr -d _)
        [ -f "$app/main.salam" ] || app="${app}app"
        cd "$app"
        build "$name" main.salam --ipa
        cp "$OUT/work $name/App.ipa" "$OUT/$name.ipa"
    done
fi
ls -la "$OUT"
echo "ios-host-check: ok"
