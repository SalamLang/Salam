#!/bin/sh
# Builds a page or program with the native UI into an iOS app bundle.
#
# Usage: tools/bash/build-ios-app.sh APP.salam --out DIR [OPTION]...
#
# docs/MOBILE.md lists the options. SALAM names the compiler to use (default:
# salam).

set -eu
exec sh "$(dirname "$0")/app-tool.sh" ios "$@"
