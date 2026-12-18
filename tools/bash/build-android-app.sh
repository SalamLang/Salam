#!/bin/sh
# Builds a page or program with the native UI into an Android APK.
#
# Usage: tools/bash/build-android-app.sh APP.salam --out DIR [OPTION]...
#
# docs/MOBILE.md lists the options. SALAM names the compiler to use (default:
# salam).

set -eu
exec sh "$(dirname "$0")/app-tool.sh" android "$@"
