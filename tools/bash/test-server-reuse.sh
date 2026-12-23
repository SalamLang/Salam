#!/bin/sh
# Checks the reuse of a whole page server (--ssr-server): an unchanged project
# gets the stored server back, and a changed page, a new page, an included file
# outside the project, a setting, the std folder, a damaged entry or a cache that
# is off never does. A reused server has the same bytes as a built one.

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
mkdir -p "$work/lib"
cp -R "$root/std" "$work/lib/std"
cp -R "$root/tests/$lang/ssr/server_reuse/." "$work"
export SALAM_STD="$work/lib/std"
export SALAM_CACHE="$work/cache"
unset SALAM_PKG_CACHE SALAM_DESIGN SALAM_DEV_HMR SALAM_CHECK_STD

build() {
    out=$1
    shift
    rm -f "$work/$out"
    "$salam" build "$work/site/main.salam" --ssr-server --output="$work/$out" --no-color \
        --log-level=error --lang="$lang" "$@" >"$work/$out.log" 2>&1 || {
        echo "$out: build failed"
        tail -20 "$work/$out.log"
        return
    }
    if grep -q 'server reused' "$work/$out.log"; then echo "$out: reused"; else echo "$out: built"; fi
}

same() {
    if cmp -s "$work/$1" "$work/$2"; then echo "$3: same"; else echo "$3: DIFFERENT"; fi
}

has() {
    if grep -aq "$2" "$work/$1"; then echo "$1 has $2"; else echo "$1 LACKS $2"; fi
}

edit() {
    sed "s/$2/$3/" "$work/$1" >"$work/edit.new"
    cat "$work/edit.new" >"$work/$1"
}

echo "== unchanged project"
build first
build again
same first again "built and reused"
if [ -x "$work/again" ]; then echo "again: can run"; else echo "again: NOT EXECUTABLE"; fi
SALAM_CACHE="$work/other" build fresh
same first fresh "reused and empty cache"
SALAM_PKG_CACHE=0 build off

echo "== changed input"
edit site/pages/about.salam about-one about-two
build page
has page about-two
edit site/pages/about.salam about-two about-one
build undone
same first undone "page changed back"
edit shared/words.salam shared-one shared-two
build outside
has outside shared-two
edit shared/words.salam shared-two shared-one
sed 's/about-one/extra-one/; s/About/Extra/; s/درباره/افزوده/' "$work/site/pages/about.salam" >"$work/site/pages/extra.salam"
build added
has added extra-one
rm "$work/site/pages/extra.salam"

echo "== changed setting"
build defined --define=SERVER_REUSE_TEST

echo "== damaged entry"
find "$work/cache/salam/pkgcache/server" -name '*.o' | while read -r f; do
    head -c 5000 "$f" >"$f.cut"
    mv "$f.cut" "$f"
done
build damaged
same first damaged "after damage"

echo "== changed std"
printf '\n' >>"$work/lib/std/str/str.salam"
build std

echo "== source inside the output folder"
mkdir -p "$work/site/made"
mv "$work/shared/words.salam" "$work/site/made/words.salam"
edit site/pages/about.salam '\.\.\/shared\/words' 'made\/words'
build site/made/server
build site/made/server
edit site/made/words.salam shared-one shared-two
build site/made/server
has site/made/server shared-two
