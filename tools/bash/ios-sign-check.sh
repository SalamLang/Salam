#!/bin/sh
# Checks on a Mac that Apple's codesign accepts an app Salam signed, then signs
# the same app with codesign and compares what both signatures say. It trusts
# the test certificate on this machine, so run it on a CI machine only.
#
# Usage: tools/bash/ios-sign-check.sh APP.ipa IDENTITY
#   IDENTITY  a folder with the key.pem and cert.pem the app was signed with
#             (tools/bash/ios-test-identity.sh)

set -eu
IPA=$1
KEYS=$2
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

sudo security add-trusted-cert -d -r trustRoot -p codeSign -k /Library/Keychains/System.keychain "$KEYS/cert.pem"
unzip -q "$IPA" -d "$tmp/ours"
ours=$tmp/ours/Payload/App.app
codesign --verify --strict --verbose=4 "$ours"

pass=salam
openssl pkcs12 -export -inkey "$KEYS/key.pem" -in "$KEYS/cert.pem" -out "$tmp/id.p12" -passout "pass:$pass" -legacy 2>/dev/null ||
    openssl pkcs12 -export -inkey "$KEYS/key.pem" -in "$KEYS/cert.pem" -out "$tmp/id.p12" -passout "pass:$pass"
chain=$tmp/test.keychain
security create-keychain -p "$pass" "$chain"
security unlock-keychain -p "$pass" "$chain"
security import "$tmp/id.p12" -k "$chain" -P "$pass" -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple: -s -k "$pass" "$chain" >/dev/null
security list-keychains -d user -s "$chain" "$(security login-keychain | tr -d ' "')"

facts() {
    codesign -d -r- --verbose=4 "$1" 2>&1 |
        grep -E '^(Identifier|Format|Hash type|Authority|TeamIdentifier|Sealed Resources|Info.plist|Executable Segment|designated|# designated)' |
        sed 's/size=[0-9]*//' | sort
    codesign -d --entitlements - --xml "$1" 2>/dev/null | plutil -convert xml1 -o - -
}
facts "$ours" >"$tmp/ours.txt"
cp -R "$ours" "$tmp/apple.app"
codesign -d --entitlements "$tmp/ent.plist" --xml "$ours" 2>/dev/null
codesign --force --sign "Salam Test Signing" --keychain "$chain" --entitlements "$tmp/ent.plist" "$tmp/apple.app"
codesign --verify --strict --verbose=4 "$tmp/apple.app"
facts "$tmp/apple.app" >"$tmp/apple.txt"
cat "$tmp/ours.txt"
diff "$tmp/apple.txt" "$tmp/ours.txt" || echo "ios-sign-check: the two signatures differ as shown above" >&2

cp -R "$ours" "$tmp/broken.app"
echo changed >>"$tmp/broken.app/Info.plist"
if codesign --verify --strict "$tmp/broken.app" 2>/dev/null; then
    echo "ios-sign-check: a changed app was accepted" >&2
    exit 1
fi
echo "ios-sign-check: ok"
