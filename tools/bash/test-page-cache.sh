#!/bin/sh
# Checks the page cache (style schema and layout generator output): cold, warm and
# cache-off builds write the same bytes, a changed std/layout file, design.toml,
# salam.toml or SALAM_DESIGN is never served from the cache, damaged entries are
# ignored, and two builds that share an empty cache both work.

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
mkdir -p "$work/lib" "$work/site"
cp -R "$root/std" "$work/lib/std"
export SALAM_STD="$work/lib/std"
export SALAM_CACHE="$work/cache"
unset SALAM_PKG_CACHE SALAM_DESIGN
cp "$root/tests/$lang/ssr/jscache/page.salam" "$work/site/page.salam"
cd "$work/site" || exit 1

build() {
    out=$1
    shift
    "$salam" build page.salam --platform=web --inline -o "$work/$out" --no-color \
        --log-level=info "$@" >"$work/$out.log" 2>&1 || {
            echo "$out: build failed"
            tail -20 "$work/$out.log"
        }
}

state() {
    line=$(sed -n 's/.*page cache: \([0-9]*\) reused, \([0-9]*\) made.*/\1 \2/p' "$work/$1.log" | tail -1)
    case "$line" in
    '') echo "no cache" ;;
    "0 "*) echo "made" ;;
    *" 0") echo "reused" ;;
    *) echo "mixed" ;;
    esac
}

same() {
    if cmp -s "$work/$1" "$work/$2"; then echo "$3: same"; else echo "$3: DIFFERENT"; fi
}

differs() {
    if cmp -s "$work/$1" "$work/$2"; then echo "$3: NOT SEEN"; else echo "$3: seen"; fi
}

fresh() {
    SALAM_PKG_CACHE=0 build "$1"
}

echo "== same output"
build cold.html
echo "first build: $(state cold.html)"
build warm.html
echo "second build: $(state warm.html)"
fresh off.html
echo "cache off: $(state off.html)"
same cold.html warm.html "cold and warm"
same warm.html off.html "warm and off"

echo "== design files"
printf 'design = "shadcn"\n' >design.toml
build design.html
fresh design_off.html
differs design.html warm.html "design.toml"
same design.html design_off.html "design.toml, cached and off"
printf 'design = "shadcn"\npalette = "zinc"\n' >design.toml
build zinc.html
fresh zinc_off.html
differs zinc.html design.html "edited design.toml"
same zinc.html zinc_off.html "edited design.toml, cached and off"
rm design.toml
build gone.html
same gone.html warm.html "removed design.toml"
printf '[design]\ndesign = "shadcn"\n' >../salam.toml
build parent.html
fresh parent_off.html
differs parent.html warm.html "salam.toml in the parent folder"
same parent.html parent_off.html "salam.toml, cached and off"
rm ../salam.toml
printf 'design = "shadcn"\n' >"$work/other-design.toml"
SALAM_DESIGN="$work/other-design.toml" build env.html
differs env.html warm.html "SALAM_DESIGN"

echo "== changed std"
sed 's/generated_name = "p"/generated_name = "section"/' "$SALAM_STD/layout/elements/paragraph.salam" >"$work/element.new"
if cmp -s "$work/element.new" "$SALAM_STD/layout/elements/paragraph.salam"; then echo "edit did not apply"; fi
cp "$work/element.new" "$SALAM_STD/layout/elements/paragraph.salam"
build std.html
fresh std_off.html
differs std.html warm.html "std/layout edit"
same std.html std_off.html "std/layout edit, cached and off"

echo "== damaged entries"
find "$work/cache/salam/pkgcache/page" -name '*.o' | while read -r f; do
    head -c 200 "$f" >"$f.cut"
    mv "$f.cut" "$f"
done
build cut.html
echo "after damage: $(state cut.html)"
same cut.html std_off.html "damaged and off"

echo "== two builds at once"
rm -rf "$work/cache"
build one.html &
build two.html &
wait
same one.html two.html "both builds"
same one.html std_off.html "shared and off"
left=$(find "$work/cache/salam/pkgcache/page" -name '*.tmp-*' | wc -l)
echo "temporary files left: $((left))"

echo "== design config is the only file reader"
grep -l '^import os\|^import io\|^import fs' "$root"/std/layoutgen/*.salam | sed 's|.*/||'
