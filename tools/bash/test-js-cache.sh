#!/bin/sh
# Builds a page and a js program twice with the std js cache and once with
# SALAM_NO_JS_CACHE, and checks that the output is byte for byte the same, that
# a changed std source is never served from the cache, and that a damaged cache
# entry is ignored.

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
mkdir "$work/lib"
cp -R "$root/std" "$work/lib/std"
export SALAM_STD="$work/lib/std"
export SALAM_CACHE="$work/cache"
unset SALAM_NO_JS_CACHE
fix="$root/tests/$lang/ssr/jscache"
cd "$work" || exit 1

build() {
    out=$1
    src=$2
    shift 2
    "$salam" build "$src" "$@" -o "$out" --no-color --log-level=info >"$out.log" 2>&1
}

counts() {
    sed -n 's/.*js cache: \([0-9]*\) std modules reused, \([0-9]*\) compiled.*/\1 \2/p' "$1" | tail -1
}

state() {
    found=$(counts "$1")
    # shellcheck disable=SC2086
    set -- $found
    if [ $# -eq 0 ]; then
        echo "no cache"
    elif [ "$1" -eq 0 ] && [ "$2" -gt 0 ]; then
        echo "compiled"
    elif [ "$1" -gt 0 ] && [ "$2" -eq 0 ]; then
        echo "reused"
    else
        echo "mixed"
    fi
}

same() {
    if cmp -s "$1" "$2"; then echo "$3: same"; else echo "$3: DIFFERENT"; fi
}

echo "== page"
build cold.html "$fix/page.salam" --platform=web --inline || { sed 's/^/  /' cold.html.log | tail -20; exit 1; }
echo "first build: $(state cold.html.log)"
build warm.html "$fix/page.salam" --platform=web --inline
echo "second build: $(state warm.html.log)"
SALAM_NO_JS_CACHE=1 build off.html "$fix/page.salam" --platform=web --inline
echo "disabled build: $(state off.html.log)"
same cold.html warm.html "cold and warm"
same warm.html off.html "warm and disabled"

echo "== js"
build cold.js "$fix/program.salam" --platform=js
echo "first build: $(state cold.js.log)"
build warm.js "$fix/program.salam" --platform=js
echo "second build: $(state warm.js.log)"
SALAM_NO_JS_CACHE=1 build off.js "$fix/program.salam" --platform=js
echo "disabled build: $(state off.js.log)"
same cold.js warm.js "cold and warm"
same warm.js off.js "warm and disabled"

echo "== other program"
build more.js "$fix/program_more.salam" --platform=js
SALAM_NO_JS_CACHE=1 build more_off.js "$fix/program_more.salam" --platform=js
same more.js more_off.js "cached and disabled"
build plain.js "$fix/program.salam" --platform=js --no-minify
SALAM_NO_JS_CACHE=1 build plain_off.js "$fix/program.salam" --platform=js --no-minify
same plain.js plain_off.js "unminified, cached and disabled"
if cmp -s plain.js warm.js; then echo "flags in key: NO"; else echo "flags in key: yes"; fi

echo "== changed std"
sed 's/^pub inline pure func Upper(s: str): str: ret s.Upper() end$/pub inline pure func Upper(s: str): str: ret s.Upper() + "!" end/' \
    "$work/lib/std/str/case.salam" >"$work/case.new"
if cmp -s "$work/case.new" "$work/lib/std/str/case.salam"; then echo "edit did not apply"; fi
cp "$work/case.new" "$work/lib/std/str/case.salam"
build edit.js "$fix/program.salam" --platform=js
echo "after edit: $(state edit.js.log)"
SALAM_NO_JS_CACHE=1 build edit_off.js "$fix/program.salam" --platform=js
same edit.js edit_off.js "edited, cached and disabled"
if cmp -s edit.js warm.js; then echo "edit seen: NO"; else echo "edit seen: yes"; fi
build edit2.js "$fix/program.salam" --platform=js
echo "again: $(state edit2.js.log)"
same edit.js edit2.js "edited, cold and warm"

echo "== damaged entries"
find "$work/cache" -name '*.o' | while read -r f; do
    head -c 200 "$f" >"$f.cut"
    mv "$f.cut" "$f"
done
build cut.js "$fix/program.salam" --platform=js
echo "after damage: $(state cut.js.log)"
same cut.js edit_off.js "damaged cache and disabled"
find "$work/cache" -name '*.o' | while read -r f; do
    printf 'x' >>"$f"
done
build cut2.js "$fix/program.salam" --platform=js
echo "after appended bytes: $(state cut2.js.log)"
same cut2.js edit_off.js "appended bytes and disabled"
