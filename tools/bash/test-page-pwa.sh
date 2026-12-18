#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/pwa/site (en by default) as an installable app,
# as a later version, with pwa = false and without the keys, and the routes_split
# page as an installable app, then runs tools/js/test-page-pwa.js on the folders
# (CHROME, and playwright-core on NODE_PATH).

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

# a page with one script for each route, built inside its folder, that also reads a file
cp -R "$root/tests/$lang/page/pages/routes_split" split
if [ "$lang" = fa ]; then
    first='ناپایا مجموع'
    import='واردسازی سیستم پرونده'
    last='برگشت "بسته " + عدد'
    file='سیستم پرونده.وجود دارد'
else
    first='mut total'
    import='import fs'
    last='ret "closed " + n'
    file='fs.Exists'
fi
awk -v first="$first" -v import="$import" -v last="$last" -v file="$file" '
    index($0, first) == 1 { print import; print "" }
    index($0, last) > 0 { $0 = $0 " + (" file "(\"/salamfs/x\") ? \"!\" : \"\")" }
    { print }' "$root/tests/$lang/page/pages/routes_split/main.salam" >split/main.salam
printf '[project]\ntype = "dsl"\nplatforms = ["web"]\nweb = "spa"\n\n[app]\nname = "split"\n\n[web]\npwa = true\nstorage = "indexeddb"\n' \
    >split/salam.toml
(cd split && "$salam" build . --platform=web --minify --no-color --lang="$lang") >split.log 2>&1 || {
    echo "FAIL the build 'split' ended with an error"
    cat split.log
    exit 1
}
for file in index.html index.js sw.js manifest.webmanifest; do
    [ -s "split/$file" ] && continue
    echo "FAIL the build 'split' ended well but wrote no $file"
    cat split.log
    ls split
    exit 1
done

SALAM_TEST_LANG="$lang" node "$root/tools/js/test-page-pwa.js" "$work"
