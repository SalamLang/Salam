#!/bin/sh
# Installs APK, drives it with a salam-script and checks that the smoke page
# wrote files/tapped.txt.
#
# Usage: tools/bash/android-smoke.sh APK PACKAGE OUTDIR
#
# run-as only reads the files of a debuggable app. SMOKE_ROOT=1 reads them as
# root instead, for a release app on an emulator image that allows it.
set -u
APK=$1
PKG=$2
OUT=$3
ADB=${ADB:-adb}
mkdir -p "$OUT"
READ="run-as $PKG cat files/tapped.txt"
if [ "${SMOKE_ROOT:-0}" = 1 ]; then
    "$ADB" root || exit 1
    "$ADB" wait-for-device
    READ="cat /data/data/$PKG/files/tapped.txt"
fi
"$ADB" install -r "$APK" || exit 1
"$ADB" logcat -c
"$ADB" shell "am start -n $PKG/ir.salamlang.host.SalamActivity --es salam-script 'wait 3000;tap 100,200;wait 1000;tap 100,200'" || exit 1
i=0
ok=0
while [ $i -lt 45 ]; do
    if "$ADB" shell "$READ" 2>/dev/null | tr -d '\r' | grep -qx tapped; then
        ok=1
        break
    fi
    sleep 2
    i=$((i + 1))
done
sleep 1
"$ADB" exec-out screencap -p >"$OUT/smoke.png" || true
"$ADB" logcat -d -s salam >"$OUT/logcat.txt" || true
"$ADB" logcat -d >"$OUT/logcat-all.txt" || true
if [ $ok -ne 1 ]; then
    tail -40 "$OUT/logcat.txt"
    grep -E '(DEBUG|libc|AndroidRuntime)' "$OUT/logcat-all.txt" | tail -60
    echo "android-smoke: the page did not record a tap" >&2
    exit 1
fi
echo "android-smoke: tap recorded"
