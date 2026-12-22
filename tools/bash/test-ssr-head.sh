#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/ssr/head (en by default) and prints the head
# settings of every pre-rendered page, from both page writers and from the
# generated server. With SALAM_TEST_BROWSER=1, playwright-core on NODE_PATH and
# CHROME set it also checks the head after client navigation.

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

cp -R "$root/tests/$lang/ssr/head" site
"$salam" build site --platform=web --ssr="$work/dist" --no-color --log-level=error --lang="$lang" >build.log 2>&1 || {
    cat build.log
    exit 1
}
if [ "$lang" = fa ]; then
    sed 's|^صفحه:$|صفحه:\n    سرور = "https://front.example.com"|' "$root/tests/$lang/ssr/head/main.salam" >site/main.salam
else
    sed 's|^page:$|page:\n    server = "https://front.example.com"|' "$root/tests/$lang/ssr/head/main.salam" >site/main.salam
fi
mkdir single
"$salam" build site/main.salam --platform=web --output="$work/single/index.html" --no-color --log-level=error --lang="$lang" >build.log 2>&1 || {
    cat build.log
    exit 1
}

head_of() {
    sed 's#</head>.*##' "$1" | grep -oE '<title>[^<]*</title>|<meta (name|property)="[^>]*>|<link rel="(canonical|alternate|prev|next)"[^>]*>' |
        grep -vE 'name="(viewport|generator|salam-router)"'
}

if [ "$lang" = fa ]; then other=english; else other=persian; fi
pages="index.html about/index.html plain/index.html article/one/index.html article/two/index.html"
for out in dist/public single; do
    for page in $pages; do
        echo "== $out/$page"
        head_of "$out/$page"
    done
done
for out in dist/public single; do
    echo "== $out/dutch/index.html"
    grep -oE '<html[^>]*>' "$out/dutch/index.html"
    echo "== $out/plain/index.html"
    grep -oE '<html[^>]*>' "$out/plain/index.html"
    echo "== $out/$other/index.html"
    grep -oE '<html[^>]*>' "$out/$other/index.html"
done
echo "== dist/public/404.html"
head_of dist/public/404.html

PORT=0 SALAM_PUBLIC="$work/dist/public" dist/server >server.log 2>&1 &
pid=$!
url=""
tries=0
while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' server.log)
    tries=$((tries + 1))
done
for path in /dutch /$other / /about /plain /article/three /post/hello /post/lost /nowhere /note/first /note/none; do
    echo "== server $path"
    curl -s -o served.html -w '%{http_code}\n' "$url$path"
    head_of served.html
    grep -oE '<html[^>]*>' served.html
    grep -oE '<script type="application/ld\+json">[^<]*</script>' served.html
done

if [ "${SALAM_TEST_BROWSER:-}" = 1 ]; then
    node "$root/tools/js/test-page-head.js" "$work/dist/public" "$lang" || exit 1
    node "$root/tools/js/test-page-head.js" "$url" "$lang" || exit 1
fi
