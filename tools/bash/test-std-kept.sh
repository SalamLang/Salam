#!/bin/sh
# Checks page servers that are built again with the std code of an earlier build:
# after an edit of a page or of a server function the server has the same bytes
# as one built without it, another std function, a damaged record or a missing
# object builds everything again, and a server that needs a system library calls
# the event names its page script has.
#   usage: test-std-kept.sh [salam]

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
cp -R "$root/tests/$lang/ssr/std_kept/." "$work"
export SALAM_STD="$root/std"
unset SALAM_PKG_CACHE SALAM_DESIGN SALAM_DEV_HMR SALAM_CHECK_STD

server() {
    SALAM_CACHE="$work/$1" "$salam" build "$work/site/main.salam" --ssr-server --output="$work/$2" \
        --no-color --log-level=info --lang="$lang" >"$work/$2.log" 2>&1 || {
        echo "$2: build failed"
        tail -20 "$work/$2.log"
    }
}

# Both builds run side by side: one may keep std code, the other never does.
build() {
    rm -rf "$work/plain/salam/pkgcache/std-kept"
    server plain "$1-plain" &
    server kept "$1"
    wait
    how=built
    if grep -q 'std code: kept' "$work/$1.log"; then how=kept; fi
    if cmp -s "$work/$1" "$work/$1-plain"; then echo "$1: $how, same"; else echo "$1: $how, DIFFERENT"; fi
}

edit() {
    sed "s/$2/$3/" "$work/$1" >"$work/edit.new"
    cat "$work/edit.new" >"$work/$1"
}

echo "== edits"
build first
edit site/pages/index.salam text-one text-two
build page
edit site/server/greeting.salam server-one server-1
build function
cp "$work/site/server/greeting.salam" "$work/before.salam"
cp "$work/more.salam" "$work/site/server/greeting.salam"
build more
edit site/server/greeting.salam server-two server-2
build again
cp "$work/before.salam" "$work/site/server/greeting.salam"
edit site/pages/index.salam text-two text-three
build back

echo "== damaged"
for f in "$work"/kept/salam/pkgcache/std-kept/*.o; do
    head -c 3000 "$f" >"$f.cut"
    mv "$f.cut" "$f"
done
edit site/pages/index.salam text-three text-four
build damaged
find "$work/kept/salam/pkgcache" -name '*.o' ! -path '*/std-kept/*' ! -path '*/page/*' -exec rm {} +
edit site/pages/index.salam text-four text-five
build missing
edit site/pages/index.salam text-five text-six
build healed

echo "== system library"
case "$(uname -s)" in
MINGW* | MSYS* | CYGWIN*) grep -v '"dl"' "$work/system.salam" >"$work/site/server/greeting.salam" ;;
*) cp "$work/system.salam" "$work/site/server/greeting.salam" ;;
esac
if SALAM_CACHE="$work/kept" "$salam" build "$work/site" --platform=web --ssr="$work/dist" --no-color \
    --log-level=error --lang="$lang" >"$work/system.log" 2>&1; then
    grep -rhoa '__sl_ev_[0-9]*' "$work/dist" | sort -u
else
    echo "system: build failed"
    tail -20 "$work/system.log"
fi
