#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/ssr/assets (en by default) and checks the
# asset names and cache rules of the generated server: the script and the style
# sheet carry a content hash in their names, the page points at them, they are
# cached for a year, the page itself is revalidated, and a rebuild after a
# change gives a new name.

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
cd "$work" || exit 1

cp -R "$root/tests/$lang/ssr/assets" site
"$salam" build site --platform=web --ssr="$work/dist" --no-color --log-level=error --lang="$lang" >build.log 2>&1 || {
    cat build.log
    exit 1
}

jsname=""
for f in dist/public/index.??????????.js; do [ -e "$f" ] && jsname=${f##*/}; done
cssname=""
for f in dist/public/index.??????????.css; do [ -e "$f" ] && cssname=${f##*/}; done
echo "== files"
[ -n "$jsname" ] && echo "hashed script: yes" || echo "hashed script: no"
[ -n "$cssname" ] && echo "hashed style: yes" || echo "hashed style: no"
[ ! -e dist/public/index.js ] && echo "plain index.js: absent" || echo "plain index.js: present"
[ ! -e dist/public/index.css ] && echo "plain index.css: absent" || echo "plain index.css: present"
grep -c "src=\"/$jsname\"" dist/public/index.html | sed 's/^/page names the script: /'
grep -c "href=\"/$cssname\"" dist/public/index.html | sed 's/^/page names the style: /'

PORT=0 HOST=127.0.0.1 dist/server >server.log 2>&1 &
pid=$!
url=""
tries=0
while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' server.log)
    tries=$((tries + 1))
done

show() {
    label=$1
    path=$2
    code=$(curl -s -o /dev/null -w '%{http_code}' "$url$path")
    cache=$(curl -s -I "$url$path" | tr -d '\r' | grep -i '^cache-control:' | sed 's/^[^:]*: *//')
    echo "$label: $code $cache"
}
echo "== requests"
show "page" /
show "script" "/$jsname"
show "style" "/$cssname"
show "old script name" /index.js
show "assets folder" /assets/f.txt
show "plain file" /note.txt
kill "$pid" 2>/dev/null
wait "$pid" 2>/dev/null
pid=""

sed -i.bak 's/margin: 0/margin: 1px/' site/main.salam
"$salam" build site --platform=web --ssr="$work/dist2" --no-color --log-level=error --lang="$lang" >build2.log 2>&1 || {
    cat build2.log
    exit 1
}
css2=""
for f in dist2/public/index.??????????.css; do [ -e "$f" ] && css2=${f##*/}; done
js2=""
for f in dist2/public/index.??????????.js; do [ -e "$f" ] && js2=${f##*/}; done
echo "== after a style change"
[ "$css2" != "$cssname" ] && echo "style name changed: yes" || echo "style name changed: no"
[ "$js2" = "$jsname" ] && echo "script name kept: yes" || echo "script name kept: no"
