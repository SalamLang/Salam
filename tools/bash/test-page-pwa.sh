#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/pwa/site (en by default) as an installable app,
# as a later version, with pwa = false and without the keys, then runs
# tools/js/test-page-pwa.js on the four folders (CHROME, and playwright-core on
# NODE_PATH).

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

build() {
    mkdir -p "$work/$1"
    "$salam" build site --platform=web --output="$work/$1/index.html" --no-color --lang="$lang" >"$1.log" 2>&1 || {
        cat "$1.log"
        exit 1
    }
}

cp -R "$root/tests/$lang/pwa/site" site
build one
sed -i.bak 's/"#0a7d4f"/"#0a7d50"/; s/"#ffffff"/"#fffffe"/' site/salam.toml
build two
sed -i.bak 's/^pwa = true/pwa = false/' site/salam.toml
build off
sed -i.bak '/^\[web\]/,$d' site/salam.toml
build plain
SALAM_TEST_LANG="$lang" node "$root/tools/js/test-page-pwa.js" "$work"
