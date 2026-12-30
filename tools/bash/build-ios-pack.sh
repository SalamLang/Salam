#!/bin/sh
# Builds the files an iOS app needs when Salam makes it without Xcode, on
# Linux, Windows or a Mac. Runs once on a Mac with Xcode, for a release.
#
# Usage: tools/bash/build-ios-pack.sh [--refresh] OUT
#
# OUT gets one folder per platform, iphoneos and iphonesimulator, each with:
#   host/*.o              our own host code (compiler/mobile/host/ios) compiled for
#                         arm64 and iOS 14; an optional feature has two objects,
#                         NAME_on.o and NAME_off.o
#   System, usr/lib       link stubs (.tbd): the names of the system functions our
#                         code and std call, written from compiler/mobile/ios/pack.syms
#   SDKSettings.json      the SDK version the host code was compiled with
# No file of Apple's is copied.
#
# Every system symbol the host objects need has to be in pack.syms, or the build
# stops and prints the lines to add. --refresh writes pack.syms again: it asks Apple's linker which library
# has each symbol that the host code, std or a common C program calls.

set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
HOST=$ROOT/compiler/mobile/host
SYMS=$ROOT/compiler/mobile/ios/pack.syms
REFRESH=0
if [ "${1:-}" = --refresh ]; then
    REFRESH=1
    shift
fi
OUT=${1:?usage: build-ios-pack.sh [--refresh] OUT}
MIN=14.0
FEATURES="contacts:CONTACTS bluetooth:BLUETOOTH camera:CAMERA files:FILES gamepad:GAMEPAD haptic:HAPTICS keystore:KEYSTORE launcher:LAUNCHER media:MEDIA midi:MIDI
nfc:NFC sensor:SENSOR session:SESSION speech:SPEECH transfer:TRANSFER authsession:AUTHSESSION calendar:CALENDAR system:SYSTEM print:PRINT"
FRAMEWORKS="UIKit Foundation CoreFoundation CoreGraphics QuartzCore AVFoundation AudioToolbox CoreLocation PhotosUI
UserNotifications Security Network LocalAuthentication Contacts CoreBluetooth CoreMedia CoreVideo Photos
UniformTypeIdentifiers GameController CoreHaptics CoreMotion CoreMIDI CoreNFC MediaPlayer AuthenticationServices Speech EventKit"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

export LC_ALL=C
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)

compile() {
    obj=$1
    shift
    # shellcheck disable=SC2086
    $CC -O2 -fobjc-arc -Werror=unguarded-availability-new -fno-stack-check \
        -DSALAM_HOST_SPLIT=1 -DSALAM_NATIVE_PROGRAM=1 -c "$@" -o "$dir/host/$obj.o"
}

for platform in iphoneos iphonesimulator; do
    dir=$OUT/$platform
    rm -rf "$dir"
    mkdir -p "$dir/host"
    triple=arm64-apple-ios$MIN
    [ "$platform" = iphoneos ] || triple=$triple-simulator
    CC="xcrun --sdk $platform clang -target $triple -isysroot $(xcrun --sdk "$platform" --show-sdk-path)"
    compile salam_host "$HOST/ios/salam_host.m"
    compile salam_host_common "$HOST/common/salam_host_common.c"
    compile available "$HOST/ios/available.m"
    for spec in $FEATURES; do
        name=${spec%%:*}
        compile "${name}_on" "-DSALAM_HOST_${spec#*:}=1" "$HOST/ios/feature_$name.m"
        compile "${name}_off" "$HOST/ios/feature_$name.m"
    done
    printf '{"Version":"%s"}\n' "$(xcrun --sdk "$platform" --show-sdk-version)" >"$dir/SDKSettings.json"

    nm -gU "$dir"/host/*.o | awk 'NF == 3 { print $3 }' | sort -u >"$tmp/defined"
    nm -u "$dir"/host/*.o | awk 'NF == 1 && $1 !~ /:$/ { sub(/^_objc_msgSend\$.*/, "_objc_msgSend", $1); print $1 }' |
        sort -u | comm -23 - "$tmp/defined" | grep -v -x -e _main >"$tmp/need.$platform"
    echo "build-ios-pack: $platform needs $(wc -l <"$tmp/need.$platform" | tr -d ' ') system symbols"
done

# Links the symbols in $1 for the phone and writes "LIB SYMBOL" lines to $2 and
# the libraries as "LIB PATH CURRENT COMPATIBILITY" to $3. A symbol no library
# has is left out.
resolve() {
    sdk=$(xcrun --sdk iphoneos --show-sdk-path)
    {
        printf '.data\n.p2align 3\n'
        awk '{ printf ".quad \"%s\"\n", $1 }' "$1"
    } >"$tmp/probe.s"
    fws=
    for fw in $FRAMEWORKS; do
        fws="$fws -framework $fw"
    done
    # shellcheck disable=SC2086
    xcrun --sdk iphoneos clang -target "arm64-apple-ios$MIN" -isysroot "$sdk" -dynamiclib -o "$tmp/probe.dylib" \
        "$tmp/probe.s" $fws -lobjc -lsqlite3 -lz -Wl,-undefined,dynamic_lookup 2>"$tmp/probe.log" || {
            cat "$tmp/probe.log" >&2
            exit 1
        }
    nm -m "$tmp/probe.dylib" | sed -n 's/^ *(undefined) .*external \([^ ]*\) (from \([^)]*\))$/\2 \1/p' | sort -u >"$2"
    otool -L "$tmp/probe.dylib" |
        sed -n 's/^[[:space:]]*\([^ ]*\) (compatibility version \([0-9.]*\), current version \([0-9.]*\).*/\1 \3 \2/p' |
        awk '{ n = $1; sub(/.*\//, "", n); sub(/\..*/, "", n); print n, $0 }' | grep -v '^probe ' | sort -u >"$3"
}

if [ "$REFRESH" = 1 ]; then
    {
        cat "$tmp/need.iphoneos" "$tmp/need.iphonesimulator"
        cut -d' ' -f3 "$ROOT/compiler/mobile/android/legacy-arm.syms" | sed 's/^/_/'
        find "$ROOT/std" "$ROOT/compiler/nativegen" -name '*.salam' -exec cat {} + |
            grep -o 'func  *[A-Za-z_][A-Za-z0-9_]*' | awk '{ print "_" $2 }'
        grep -v '^#' "$ROOT/compiler/mobile/ios/extra.syms"
    } | sort -u >"$tmp/want"
    resolve "$tmp/want" "$tmp/found" "$tmp/libs"
    {
        echo "# Written by tools/bash/build-ios-pack.sh --refresh: the system libraries of iOS and"
        echo "# the symbols in them that Salam's host code, std or a common C program uses."
        awk '{ print "lib", $0 }' "$tmp/libs"
        awk '{ print "sym", $0 }' "$tmp/found"
    } >"$SYMS"
    grep 'ld\$\|warning' "$tmp/probe.log" | head -5 || true
fi

awk '$1 == "sym" { print $3 }' "$SYMS" | sort -u >"$tmp/known"
if [ "$REFRESH" = 0 ]; then
    sort -u "$tmp/need.iphoneos" "$tmp/need.iphonesimulator" >"$tmp/want"
    resolve "$tmp/want" "$tmp/found" "$tmp/libs"
    awk '$1 == "sym" { print $2, $3 }' "$SYMS" | sort -u >"$tmp/listed"
    comm -23 "$tmp/found" "$tmp/listed" | while read -r lib sym; do
        echo "build-ios-pack: note: this SDK has $sym in $lib, pack.syms does not say so"
    done
fi
for platform in iphoneos iphonesimulator; do
    comm -23 "$tmp/need.$platform" "$tmp/known" >"$tmp/missing"
    if [ -s "$tmp/missing" ]; then
        echo "build-ios-pack: these symbols are not in compiler/mobile/ios/pack.syms; run this script with --refresh or add" >&2
        resolve "$tmp/missing" "$tmp/found" "$tmp/libs"
        sed 's/^/sym /' "$tmp/found" >&2
        cut -d' ' -f2 "$tmp/found" | sort -u | comm -23 "$tmp/missing" - | sed 's/^/no library has /' >&2
        exit 1
    fi
    target=arm64-ios
    [ "$platform" = iphoneos ] || target=arm64-ios-simulator
    awk '$1 == "lib" { print $2, $3, $4, $5 }' "$SYMS" | while read -r lib path current compat; do
        case $path in
        */"$lib".framework/*) file=$OUT/$platform/System/Library/Frameworks/$lib.framework/$lib.tbd ;;
        /usr/lib/*) file=$OUT/$platform/usr/lib/$lib.tbd ;;
        *)
            echo "build-ios-pack: unexpected library path $path" >&2
            exit 1
            ;;
        esac
        mkdir -p "$(dirname "$file")"
        awk -v lib="$lib" -v path="$path" -v cur="$current" -v com="$compat" -v target="$target" '
            BEGIN {
                print "--- !tapi-tbd"
                print "tbd-version: 4"
                print "targets: [ " target " ]"
                print "install-name: \047" path "\047"
                print "current-version: " cur
                print "compatibility-version: " com
                print "exports:"
                print "  - targets: [ " target " ]"
                printf "    symbols: [ "
            }
            $1 == "sym" && $2 == lib { printf "%s\047%s\047", (n++ ? ",\n               " : ""), $3 }
            END { print " ]"; print "..." }' "$SYMS" >"$file"
    done
done
du -sh "$OUT"
