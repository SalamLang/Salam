#!/bin/sh
# Starts 'salam serve --render', changes files in public/ and checks that they are
# copied into the running build without a rebuild, that a source change still rebuilds and
# that the server build of the dev loop keeps the std objects in the package cache.

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
pid=""
cleanup() {
    [ -z "$pid" ] || kill "$pid" 2>/dev/null
    rm -rf "$work"
}
trap cleanup EXIT INT TERM
export SALAM_STD="$root/std"
export SALAM_CACHE="$work/cache"
unset SALAM_PKG_CACHE

cp -R "$root/tests/$lang/ssr/site" "$work/site"
mkdir "$work/site/public"
printf 'one' >"$work/site/public/note.txt"
port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
url="http://127.0.0.1:$port"

"$salam" serve "$work/site" --render --port="$port" --no-color --lang="$lang" >"$work/serve.log" 2>&1 &
pid=$!

waitfor() {
    want=$1
    path=$2
    i=0
    while [ "$i" -lt 60 ]; do
        got=$(curl -s -o "$work/body" -w '%{http_code}' "$url/$path" 2>/dev/null)
        if [ "$want" = 404 ]; then
            [ "$got" = 404 ] && return 0
        elif [ "$got" = 200 ] && [ "$(cat "$work/body")" = "$want" ]; then
            return 0
        fi
        i=$((i + 1))
        sleep 0.5
    done
    return 1
}

i=0
until curl -s -o /dev/null "$url/" 2>/dev/null; do
    i=$((i + 1))
    [ "$i" -lt 240 ] || break
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.5
done

waitfor one note.txt && echo "served: one" || echo "served: failed"
sleep 1.2
event=$(curl -s -m 5 "$url/__salam_hmr" | sed -n 's/^id: //p' | head -n 1)
printf 'second' >"$work/site/public/note.txt"
waitfor second note.txt && echo "changed: second" || echo "changed: failed"
if curl -s -m 30 -H "Last-Event-ID: $event" "$url/__salam_hmr" | grep -q '"kind":"reload"'; then
    echo "browser: reload"
else
    echo "browser: no reload"
fi
mkdir "$work/site/public/more"
printf 'fresh' >"$work/site/public/more/new.txt"
waitfor fresh more/new.txt && echo "added: fresh" || echo "added: failed"
rm "$work/site/public/note.txt"
waitfor 404 note.txt && echo "removed: 404" || echo "removed: failed"
printf 'robots one' >"$work/site/public/robots.txt"
waitfor 'robots one' robots.txt
printf 'robots three' >"$work/site/public/robots.txt"
waitfor 'robots three' robots.txt && echo "robots: changed" || echo "robots: failed"
printf '/*\n  X-Dev-Check: yes\n' >"$work/site/public/_headers"
i=0
until curl -s -D - -o /dev/null "$url/" 2>/dev/null | grep -qi '^x-dev-check: yes'; do
    i=$((i + 1))
    [ "$i" -lt 60 ] || break
    sleep 0.5
done
[ "$i" -lt 60 ] && echo "headers: applied" || echo "headers: failed"
if grep -q "rebuilt" "$work/serve.log"; then echo "rebuilds: yes"; else echo "rebuilds: none"; fi
if grep -q "without a rebuild" "$work/serve.log"; then echo "fast path: used"; else echo "fast path: not used"; fi

printf '\n' >>"$work/site/pages/about.salam"
i=0
until grep -q "rebuilt" "$work/serve.log"; do
    i=$((i + 1))
    [ "$i" -lt 240 ] || break
    sleep 0.5
done
if grep -q "rebuilt" "$work/serve.log"; then echo "source change: rebuilt"; else echo "source change: not rebuilt"; fi
waitfor fresh more/new.txt && echo "after rebuild: fresh" || echo "after rebuild: failed"
if [ "$(uname -sm)" != "Linux x86_64" ] || ls "$work"/cache/salam/pkgcache/??/*.o >/dev/null 2>&1; then
    echo "library objects: cached"
else
    echo "library objects: not cached"
fi
