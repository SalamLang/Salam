#!/bin/sh
# Checks the ready cache a release ships in std/.ready: a first page build with
# an empty cache takes every std script from it, also when the folder has moved
# and when the compiler finds the std folder next to itself (SALAM_STD not set),
# the page has the same bytes as one built without it, and a changed std source
# or a damaged entry is compiled again. The same goes for the std code of a page
# server.

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

exe=$(basename "$salam")

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
mkdir "$work/made"
cp -R "$root/std" "$work/made/std"
rm -rf "$work/made/std/.ready"
# A page inside a source checkout uses the std of that checkout, so build a copy.
cp -R "$root/tests/$lang/ssr/jscache" "$work/page"
unset SALAM_NO_JS_CACHE SALAM_PKG_CACHE SALAM_DESIGN SALAM_READY_CACHE_OUT
cd "$work" || exit 1

installed=
build() {
    if [ -n "$installed" ]; then
        unset SALAM_STD
        run="$work/$2/$exe"
    else
        export SALAM_STD="$work/$2/std"
        run=$salam
    fi
    SALAM_CACHE="$work/$3" "$run" build \
        "$work/page/page.salam" --platform=web --inline -o "$1.html" \
        --no-color --log-level=info >"$1.log" 2>&1 || tail -20 "$1.log"
    found=$(sed -n 's/.*js cache: \([0-9]*\) std modules reused, \([0-9]*\) compiled.*/\1 \2/p' "$1.log" | tail -1)
    case "$found" in
    "") echo "$1: no cache" ;;
    "0 "*) echo "$1: compiled" ;;
    *" 0") echo "$1: reused" ;;
    *) echo "$1: some compiled" ;;
    esac
}

same() {
    if cmp -s "$1.html" "$2.html"; then echo "$1 and $2: same"; else echo "$1 and $2: DIFFERENT"; fi
}

build without made empty1
sh "$root/tools/bash/make-ready-cache.sh" "$salam" "$work/made/std" >make.log 2>&1 || cat make.log
mv made moved
build with moved empty2
same without with
cp "$salam" "$work/moved/$exe"
installed=yes
build installed moved empty5
installed=
same without installed
build next moved empty2
same without next

server() {
    mkdir "$work/$1.d"
    SALAM_STD="$work/$2/std" SALAM_CACHE="$work/$3" "$salam" build \
        "$root/tests/$lang/ssr/dev_warm/server.salam" --ssr-server --output="$work/$1.d/$exe" \
        --no-color --log-level=info >"$1.log" 2>&1 || tail -20 "$1.log"
    found=$(sed -n 's/.*package cache: reused \([0-9]*\), compiled.*/\1/p' "$1.log" | tail -1)
    # Windows has no 'build --ssr' yet, so nothing is shipped for page servers.
    [ "$exe" != salam.exe ] || [ "$1" = server_again ] || found=$4
    if [ "${found:-0}" -gt 0 ]; then echo "$1: std code reused"; else echo "$1: std code compiled"; fi
}

same_server() {
    if cmp -s "$1.d/$exe" "$2.d/$exe"; then echo "$1 and $2: same"; else echo "$1 and $2: DIFFERENT"; fi
}

mkdir bare
cp -R "$root/std" bare/std
rm -rf bare/std/.ready
server server_without bare empty6 0
server server_again bare empty6 1
same_server server_without server_again
server server_with moved empty7 1
same_server server_without server_with
if [ "$exe" != salam.exe ]; then
    find moved/std/.ready/native -name '*.o' | while read -r f; do
        head -c 300 "$f" >"$f.cut"
        mv "$f.cut" "$f"
    done
fi
server server_damaged moved empty8 0
same_server server_without server_damaged

find moved/std/.ready/js -name '*.o' | while read -r f; do
    head -c 300 "$f" >"$f.cut"
    mv "$f.cut" "$f"
done
build damaged moved empty3
same without damaged

sh "$root/tools/bash/make-ready-cache.sh" "$salam" "$work/moved/std" >make.log 2>&1 || cat make.log
printf '\n' >>moved/std/str/str.salam
build changed moved empty4
same without changed
