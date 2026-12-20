#!/bin/sh
# Installs APK (compiler/mobile/host/android/share), sends it shares and a
# shortcut with "am start" and compares what the page wrote to files/shared.txt.
#
# Usage: tools/bash/android-share.sh APK PACKAGE OUTDIR
set -u
APK=$1
PKG=$2
OUT=$3
ADB=${ADB:-adb}
SEND="am start -n $PKG/ir.salamlang.host.SalamActivity -a android.intent.action.SEND"
mkdir -p "$OUT"
"$ADB" install -r "$APK" || exit 1
"$ADB" logcat -c

expect() {
    i=0
    while [ $i -lt 45 ]; do
        "$ADB" shell "run-as $PKG cat files/shared.txt" 2>/dev/null | tr -d '\r' >"$OUT/shared.txt"
        if tail -n 1 "$OUT/shared.txt" | grep -qxF "$1"; then
            echo "android-share: $1"
            return
        fi
        sleep 2
        i=$((i + 1))
    done
    echo "android-share: expected '$1', the page wrote:" >&2
    cat "$OUT/shared.txt" >&2
    "$ADB" logcat -d >"$OUT/logcat-all.txt" || true
    grep -E '(salam|DEBUG|AndroidRuntime)' "$OUT/logcat-all.txt" | tail -60
    exit 1
}

if ! "$ADB" shell "cmd package query-activities --brief -a android.intent.action.SEND -t text/plain" | grep -q "$PKG/"; then
    echo "android-share: the app is not in the share sheet" >&2
    exit 1
fi
"$ADB" shell "$SEND -t text/plain --es android.intent.extra.SUBJECT Hi --es android.intent.extra.TEXT 'see https://example.com/a'" || exit 1
expect "share [Hi] [see https://example.com/a] [https://example.com/a] 0 0"
"$ADB" shell "$SEND -t image/png --eu android.intent.extra.STREAM file:///data/data/$PKG/files/shared.txt" || exit 1
expect "share [] [] [] 0 1"
"$ADB" shell "am start -n $PKG/ir.salamlang.host.SalamActivity -a android.intent.action.VIEW --es salam_shortcut /new" || exit 1
expect "shortcut /new"
[ "$(wc -l <"$OUT/shared.txt")" -eq 3 ] || {
    echo "android-share: something arrived twice" >&2
    cat "$OUT/shared.txt" >&2
    exit 1
}
