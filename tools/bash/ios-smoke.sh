#!/bin/sh
# Installs an iOS simulator app, drives it with a salam-script and checks that
# the smoke page wrote Documents/tapped.txt.
#
# Usage: tools/bash/ios-smoke.sh APP.app BUNDLE_ID OUTDIR
set -eu
APP=$1
ID=$2
OUT=$3
mkdir -p "$OUT"
dev=$(xcrun simctl list devices available | grep -m1 'iPhone' | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
[ -n "$dev" ] || {
    echo "ios-smoke: no iPhone simulator" >&2
    exit 1
}
xcrun simctl boot "$dev" 2>/dev/null || true
xcrun simctl bootstatus "$dev" -b
xcrun simctl install "$dev" "$APP"
data=$(xcrun simctl get_app_container "$dev" "$ID" data)
rm -f "$data/Documents/tapped.txt"
xcrun simctl launch "$dev" "$ID" \
    -salam-script "wait 4000;tap 200,300;wait 4000;tap 200,300;wait 4000;tap 200,300;wait 4000;tap 200,300;wait 4000;tap 200,300"
i=0
while [ $i -lt 90 ]; do
    [ ! -f "$data/Documents/tapped.txt" ] || break
    sleep 2
    i=$((i + 1))
done
xcrun simctl io "$dev" screenshot "$OUT/$ID.png" || true
if [ ! -f "$data/Documents/tapped.txt" ]; then
    find "$data" -maxdepth 2 | head -30
    xcrun simctl spawn "$dev" launchctl list | grep "$ID" || true
    xcrun simctl spawn "$dev" log show --last 5m --style compact --predicate 'process == "App"' | tail -60 || true
    find "$HOME/Library/Logs/DiagnosticReports" -name 'App*' -newer "$APP/Info.plist" -exec head -c 6000 {} \; 2>/dev/null || true
    xcrun simctl uninstall "$dev" "$ID" || true
    echo "ios-smoke: $ID recorded no tap" >&2
    exit 1
fi
xcrun simctl uninstall "$dev" "$ID" || true
echo "ios-smoke: tap recorded ($ID)"
