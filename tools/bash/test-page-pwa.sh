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
    name=$1
    shift
    mkdir -p "$work/$name"
    "$salam" build site --platform=web --output="$work/$name/index.html" --no-color --lang="$lang" >"$name.log" 2>&1 || {
        echo "FAIL the build '$name' ended with an error"
        cat "$name.log"
        exit 1
    }
    for file in index.html "$@"; do
        [ -s "$work/$name/$file" ] && continue
        echo "FAIL the build '$name' ended well but wrote no $file"
        cat "$name.log"
        find . -type f -not -path './site/*' | sort
        exit 1
    done
}

cp -R "$root/tests/$lang/pwa/site" site
build one sw.js manifest.webmanifest
sed -i.bak 's/"#0a7d4f"/"#0a7d50"/; s/"#ffffff"/"#fffffe"/' site/salam.toml
build two sw.js manifest.webmanifest
sed -i.bak 's/^pwa = true/pwa = false/' site/salam.toml
build off sw.js
sed -i.bak '/^\[web\]/,$d' site/salam.toml
build plain
SALAM_TEST_LANG="$lang" node "$root/tools/js/test-page-pwa.js" "$work"
