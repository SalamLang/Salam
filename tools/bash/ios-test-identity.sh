#!/bin/sh
# Makes a throwaway signing identity to test how iOS apps are signed: a key, a
# certificate that signed itself and a provisioning profile with both. No phone
# accepts them. Needs openssl.
#
# Usage: tools/bash/ios-test-identity.sh DIR
#   writes DIR/key.pem, DIR/cert.cer and DIR/test.mobileprovision (team
#   ABCDE12345, every app id)

set -eu
DIR=$1
mkdir -p "$DIR"
cd "$DIR"
cat >req.cnf <<'CNF'
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = Salam Test Signing
OU = ABCDE12345
O = Salam Test
[ext]
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CNF
openssl req -x509 -newkey rsa:2048 -nodes -keyout key.pem -out cert.pem -days 30 -config req.cnf 2>/dev/null
openssl x509 -in cert.pem -outform DER -out cert.cer
cat >profile.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>DeveloperCertificates</key>
    <array>
        <data>
        $(openssl base64 -in cert.cer)
        </data>
    </array>
    <key>Entitlements</key>
    <dict>
        <key>keychain-access-groups</key><array><string>ABCDE12345.*</string></array>
        <key>get-task-allow</key><true/>
        <key>application-identifier</key><string>ABCDE12345.*</string>
        <key>com.apple.developer.team-identifier</key><string>ABCDE12345</string>
    </dict>
    <key>ExpirationDate</key><date>2099-01-01T00:00:00Z</date>
    <key>Name</key><string>Salam test profile</string>
    <key>TeamIdentifier</key><array><string>ABCDE12345</string></array>
</dict>
</plist>
PLIST
openssl cms -sign -nodetach -binary -in profile.plist -signer cert.pem -inkey key.pem -outform DER -out test.mobileprovision
