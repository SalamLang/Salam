#!/bin/sh
# Runs the Salam program in compiler/mobile/tool that builds phone apps, the same
# one "salam build --platform=android|ios" runs. This script only compiles it,
# once per compiler and source version, into the user cache.
#
# Usage: tools/bash/app-tool.sh android|ios APP.salam --out DIR [OPTION]...
#
# SALAM names the compiler to use (default: salam).

set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
MOBILE=$ROOT/compiler/mobile
[ -d "$MOBILE" ] || MOBILE=$ROOT/mobile
: "${SALAM:=salam}"
case $SALAM in
/*) ;;
*/*) SALAM=$(cd "$(dirname "$SALAM")" && pwd)/$(basename "$SALAM") ;;
esac
export SALAM SALAM_MOBILE_ROOT="$ROOT"

cache=${SALAM_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}}/salam/app-tool
key=$({
    "$SALAM" version
    cat "$MOBILE"/tool/app/*.salam "$MOBILE"/apk/apk/*.salam
} | grep -v '^memory:' | cksum | tr ' ' '-')
tool=$cache/sh-$key/salam-app
if [ ! -x "$tool" ]; then
    work=$cache/sh-$key.$$
    mkdir -p "$work"
    (
        cd "$work"
        "$SALAM" build "$MOBILE/tool/main.salam" --output="$work/salam-app" --log-level=warn
    )
    [ -d "$cache/sh-$key" ] || mv "$work" "$cache/sh-$key"
    rm -rf "$work"
fi
exec "$tool" "$@"
