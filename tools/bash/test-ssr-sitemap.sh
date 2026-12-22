#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/ssr/head (en by default) with `sitemap` set in
# the [web] table of salam.toml and prints the generated sitemap.xml and
# robots.txt: static and prerendered routes, canonical and alternate links, no
# noindex route, no 404 and no guarded or parameter route without a list. Then
# checks the answer of the server, that a file in public/ wins, that a
# project without the setting gets neither file, and the lastmod of a route
# that sets `og updated time`, and the paths that the server func named by
# `sitemap_paths` adds when the server answers.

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

toml() {
    printf '[package]\nname = "head"\nversion = "0.1.0"\n\n[project]\ntype = "dsl"\nplatforms = ["web"]\nweb = "ssr"\n'
    [ -z "$1" ] || printf '\n[web]\nsitemap = "%s"\n' "$1"
    [ -z "${2:-}" ] || printf 'sitemap_lastmod = "%s"\n' "$2"
}

build() {
    "$salam" build "$1" --platform=web --ssr="$work/$2" --no-color --log-level=error --lang="$lang" >"$2.log" 2>&1 || {
        cat "$2.log"
        exit 1
    }
}

cp -R "$root/tests/$lang/ssr/head" site
toml "https://example.com/" >site/salam.toml
build site dist
echo "== sitemap.xml"
cat dist/public/sitemap.xml
echo "== robots.txt"
cat dist/public/robots.txt

PORT=0 HOST=127.0.0.1 dist/server >server.log 2>&1 &
pid=$!
url=""
tries=0
while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' server.log)
    tries=$((tries + 1))
done
echo "== served"
for path in /sitemap.xml /robots.txt; do
    curl -s -o served.out -w "$path %{http_code} %{content_type}\n" "$url$path"
    cmp -s served.out "dist/public$path" && echo "same as the file" || echo "differs from the file"
done
kill "$pid" 2>/dev/null
wait "$pid" 2>/dev/null
pid=""

cp -R "$root/tests/$lang/ssr/head" own
toml "https://example.com/" >own/salam.toml
mkdir -p own/public
printf 'my sitemap\n' >own/public/sitemap.xml
printf 'my robots\n' >own/public/robots.txt
build own dist_own
echo "== own files"
cat dist_own/public/sitemap.xml dist_own/public/robots.txt

cp -R "$root/tests/$lang/ssr/head" none
toml "" >none/salam.toml
build none dist_none
echo "== no setting"
[ ! -e dist_none/public/sitemap.xml ] && echo "no sitemap.xml" || echo "sitemap.xml present"
[ ! -e dist_none/public/robots.txt ] && echo "no robots.txt" || echo "robots.txt present"

cp -R "$root/tests/$lang/ssr/head" dated
toml "https://example.com" 2026-12-01 >dated/salam.toml
build dated dist_dated
echo "== lastmod date"
grep -o '<loc>[^<]*</loc>\|<lastmod>[^<]*</lastmod>' dist_dated/public/sitemap.xml | head -4

cp -R "$root/tests/$lang/ssr/head" built
toml "https://example.com" build >built/salam.toml
build built dist_built
echo "== lastmod build"
today=$(date +%Y-%m-%d)
yesterday=$(date -d yesterday +%Y-%m-%d 2>/dev/null || echo none)
total=$(grep -c '<loc>' dist_built/public/sitemap.xml)
dated=$(grep -c "<lastmod>\($today\|$yesterday\)</lastmod>" dist_built/public/sitemap.xml)
[ "$total" -gt 0 ] && [ "$total" = "$dated" ] && echo "every url has the lastmod of the build day"

cp -R "$root/tests/$lang/ssr/head" bad
toml "https://example.com" tomorrow >bad/salam.toml
"$salam" build bad --platform=web --ssr="$work/dist_bad" --no-color --log-level=warn --lang="$lang" >bad.log 2>&1
echo "== lastmod invalid"
grep -o 'sitemap_lastmod must be[^;]*' bad.log
grep -c '<lastmod>' dist_bad/public/sitemap.xml

cp -R "$root/tests/$lang/ssr/head" route
toml "https://example.com" 2026-12-01 >route/salam.toml
case "$lang" in
fa)
    printf 'همگانی بخش تازه:\n    زمان به روزرسانی اوپن گراف = "2026-11-05"\n    سرتیتر: اندازه = ۱ محتوا = "تازه" پایان\nپایان\n' >route/pages/news.salam
    printf 'همگانی بخش کهنه:\n    زمان به روزرسانی اوپن گراف = "دیروز"\n    سرتیتر: اندازه = ۱ محتوا = "کهنه" پایان\nپایان\n' >route/pages/old.salam
    ;;
*)
    printf 'pub component News:\n    og updated time = "2026-11-05"\n    heading: size = 1 content = "news" end\nend\n' >route/pages/news.salam
    printf 'pub component Old:\n    og updated time = "yesterday"\n    heading: size = 1 content = "old" end\nend\n' >route/pages/old.salam
    ;;
esac
"$salam" build route --platform=web --ssr="$work/dist_route" --no-color --log-level=warn --lang="$lang" >route.log 2>&1
echo "== lastmod of a route"
awk '/<loc>/ { loc = $0 } /<lastmod>/ { if (loc ~ /news|old|plain/) print loc $0 }' dist_route/public/sitemap.xml | sed 's/  */ /g'
grep -c 'og updated time of /old is not a date' route.log
grep -c 'property="og:updated_time" content="2026-11-05"' dist_route/public/news/index.html

cp -R "$root/tests/$lang/ssr/lazy" lazy
toml "https://example.com" >lazy/salam.toml
build lazy dist_lazy
echo "== non ASCII paths"
grep -o '<loc>[^<]*</loc>' dist_lazy/public/sitemap.xml

cp -R "$root/tests/$lang/ssr/head" listed
case "$lang" in
fa)
    func='سرور تابع نشانی‌های نوشته(): وکتور<رشته>:
    ناپایا مسیرها := بردار {} برگردان وکتور<رشته>
    مسیرها.افزودن("/post/hello")
    مسیرها.افزودن("/post/a b&<c>")
    مسیرها.افزودن("/post/نوشته")
    مسیرها.افزودن("/plain")
    مسیرها.افزودن("no-slash")
    برگشت مسیرها
پایان
'
    page='صفحه:'
    name='نشانی‌های نوشته'
    ;;
*)
    func='server func PostPaths(): Vector<str>:
    mut out := Vector {} as Vector<str>
    out.Push("/post/hello")
    out.Push("/post/a b&<c>")
    out.Push("/post/é")
    out.Push("/plain")
    out.Push("no-slash")
    ret out
end
'
    page='page:'
    name='PostPaths'
    ;;
esac
FUNC="$func" PAGE="$page" awk '$0 == ENVIRON["PAGE"] { print ENVIRON["FUNC"] } { print }' listed/main.salam >listed/main.new
mv listed/main.new listed/main.salam
{
    toml "https://example.com" 2026-12-01
    printf 'sitemap_paths = "%s"\n' "$name"
} >listed/salam.toml
build listed dist_listed
serve() {
    : >server.log
    PORT=0 HOST=127.0.0.1 "$1/server" >server.log 2>&1 &
    pid=$!
    url=""
    tries=0
    while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
        sleep 0.1
        url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' server.log)
        tries=$((tries + 1))
    done
}
stop() {
    kill "$pid" 2>/dev/null
    wait "$pid" 2>/dev/null
    pid=""
}
serve dist_listed
echo "== paths from a server func"
curl -s -o served.out -w '%{http_code} %{content_type}\n' "$url/sitemap.xml"
grep -o '<loc>[^<]*</loc>' served.out
grep -c '<lastmod>2026-12-01</lastmod>' served.out
tail -n 1 served.out
curl -s -o again.out "$url/sitemap.xml"
cmp -s served.out again.out && echo "same on the second request"
curl -s -o /dev/null -w '%{http_code}\n' "$url/.sitemap-paths"
stop

sed 's/^sitemap_paths = .*/sitemap_paths = "Missing"/' listed/salam.toml >listed/salam.new
mv listed/salam.new listed/salam.toml
build listed dist_missing
serve dist_missing
echo "== unknown server func"
curl -s -o /dev/null -w '%{http_code}\n' "$url/sitemap.xml"
curl -s -w ' %{http_code}\n' "$url/sitemap.xml"
curl -s -o /dev/null -w '%{http_code}\n' "$url/about"
stop
grep -c 'server func Missing does not exist' server.log

mkdir -p listed/public
printf 'my sitemap\n' >listed/public/sitemap.xml
build listed dist_ownlisted
serve dist_ownlisted
echo "== own file with paths set"
curl -s "$url/sitemap.xml"
stop
