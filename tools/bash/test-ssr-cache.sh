#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/ssr/cache (en by default) and checks the render
# cache of the generated page server: public/_cache rules, hit and miss, ETag
# and 304, a query string and the Accept-Language header in the key, no caching
# of a page that reads the request, of a 404 or of a request with Authorization,
# the TTL, and the purge endpoint.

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

cp -R "$root/tests/$lang/ssr/cache" site
"$salam" build site --platform=web --ssr="$work/dist" --no-color --log-level=error --lang="$lang" >build.log 2>&1 || {
    cat build.log
    exit 1
}

token=0123456789abcdef0123
PORT=0 HOST=127.0.0.1 SALAM_SSR_PURGE_TOKEN=$token dist/server >server.log 2>&1 &
pid=$!
url=""
tries=0
while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' server.log)
    tries=$((tries + 1))
done

state() {
    curl -s -D "$work/h" -o "$work/b" "$@"
    code=$(sed -n '1s/^HTTP\/[0-9.]* \([0-9]*\).*/\1/p' "$work/h")
    how=$(tr -d '\r' <"$work/h" | sed -n 's/^[Xx]-[Ss]alam-[Cc]ache: //p')
    [ -n "$how" ] || how=none
    tag=$(tr -d '\r' <"$work/h" | sed -n 's/^[Ee][Tt]ag: //p')
    body=$(grep -o '<p[^>]*>[^<]*' "$work/b" | head -1 | sed 's/<[^>]*>//')
    render=$(printf '%s' "$body" | sed -n 's/.*[^0-9]\([0-9][0-9]*\)$/\1/p')
}

echo "== hit and miss"
state "$url/shop/1"
echo "first: $code $how"
a=$render
state "$url/shop/1"
echo "second: $code $how"
[ "$render" = "$a" ] && echo "same render: yes" || echo "same render: no"
cc=$(tr -d '\r' <"$work/h" | grep -i '^cache-control:' | sed 's/^[^:]*: *//')
echo "cache-control: $cc"
etag=$tag
state "$url/shop/2"
echo "other path: $code $how"
[ "$render" != "$a" ] && echo "other path renders again: yes" || echo "other path renders again: no"

echo "== etag"
state -H "If-None-Match: $etag" "$url/shop/1"
echo "match: $code $how"
state -H 'If-None-Match: W/"other"' "$url/shop/1"
echo "no match: $code $how"

echo "== key"
state "$url/shop/1?x=1"
echo "query: $code $how"
state -H "Accept-Language: fa" "$url/shop/1"
echo "language: $code $how"
state -H "Accept-Language: fa" "$url/shop/1"
echo "language again: $code $how"
state -H "Authorization: Bearer x" "$url/shop/1"
echo "authorization: $code $how"

echo "== request bound pages"
state -H "Cookie: user=ann" "$url/me/1"
echo "ann: $code $how"
a=$render
state -H "Cookie: user=bob" "$url/me/1"
echo "bob: $code $how"
grep -q "bob" "$work/b" && echo "bob sees bob: yes" || echo "bob sees bob: no"
grep -q "ann" "$work/b" && echo "bob sees ann: yes" || echo "bob sees ann: no"
state "$url/me/1"
echo "no cookie: $code $how"

echo "== not 200"
state "$url/gone/x"
echo "first: $code $how"
a=$render
state "$url/gone/x"
echo "second: $code $how"
[ "$render" != "$a" ] && echo "rendered again: yes" || echo "rendered again: no"

echo "== ttl"
state "$url/tick/1"
echo "first: $code $how"
a=$render
state "$url/tick/1"
echo "second: $code $how"
sleep 1.3
state "$url/tick/1"
echo "after expiry: $code $how"
[ "$render" != "$a" ] && echo "rendered again: yes" || echo "rendered again: no"

echo "== purge"
state "$url/shop/1"
a=$render
curl -s -o /dev/null -w "no token: %{http_code}\n" -X POST "$url/_salam/cache/purge?prefix=/shop/1"
curl -s -o /dev/null -w "wrong token: %{http_code}\n" -X POST -H "X-Salam-Purge: 0123456789abcdef9999" "$url/_salam/cache/purge?prefix=/shop/1"
echo "get: $(curl -s -o /dev/null -w '%{http_code}' -H "X-Salam-Purge: $token" "$url/_salam/cache/purge?prefix=/shop/1")"
state "$url/shop/1"
echo "still cached: $how"
printf 'purged: '
curl -s -X POST -H "X-Salam-Purge: $token" "$url/_salam/cache/purge?prefix=/shop/2"
echo
state "$url/shop/2"
echo "purged path: $code $how"
state "$url/shop/1"
echo "other path kept: $code $how"
printf 'clear: '
curl -s -X POST -H "X-Salam-Purge: $token" "$url/_salam/cache/purge" | sed 's/[0-9][0-9]*/N/'
echo
state "$url/shop/1"
echo "after clear: $code $how"

echo "== tags"
state "$url/shop/1"
echo "shop 1: $code $how"
state "$url/shop/2"
echo "shop 2: $code $how"
state "$url/item/7"
echo "item 7: $code $how"
state "$url/item/8"
echo "item 8: $code $how"
printf 'purge catalog: '
curl -s -X POST -H "X-Salam-Purge: $token" "$url/_salam/cache/purge?tag=catalog"
echo
state "$url/shop/1"
echo "shop 1: $code $how"
state "$url/item/7"
echo "item 7: $code $how"
printf 'purge item-7: '
curl -s -X POST -H "X-Salam-Purge: $token" "$url/_salam/cache/purge?tag=item-7"
echo
state "$url/item/7"
echo "item 7: $code $how"
state "$url/item/8"
echo "item 8: $code $how"
printf 'purge unknown: '
curl -s -X POST -H "X-Salam-Purge: $token" "$url/_salam/cache/purge?tag=nothing"
echo
curl -s -o /dev/null -w "tag without token: %{http_code}\n" -X POST "$url/_salam/cache/purge?tag=item-8"

echo "== stale while revalidate"
state "$url/swr/1"
echo "first: $code $how"
a=$render
sleep 1.3
state "$url/swr/1"
echo "after expiry: $code $how"
[ "$render" = "$a" ] && echo "old page served: yes" || echo "old page served: no"
sleep 0.7
state "$url/swr/1"
echo "after refresh: $code $how"
[ "$render" != "$a" ] && echo "new page: yes" || echo "new page: no"

echo "== files"
curl -s -o /dev/null -w "_cache: %{http_code}\n" "$url/_cache"
curl -s -o /dev/null -w "home: %{http_code}\n" "$url/"

echo "== workers"
kill "$pid" 2>/dev/null
wait "$pid" 2>/dev/null
PORT=0 HOST=127.0.0.1 SALAM_SSR_WORKERS=4 SALAM_SSR_PURGE_TOKEN=$token dist/server >workers.log 2>&1 &
pid=$!
url=""
tries=0
while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' workers.log)
    tries=$((tries + 1))
done

renders() {
    i=0
    jobs_list=""
    while [ "$i" -lt 80 ]; do
        curl -s -m 30 -o "$work/w$i" "$url/shop/1" &
        jobs_list="$jobs_list $!"
        i=$((i + 1))
    done
    for j in $jobs_list; do wait "$j"; done
    i=0
    while [ "$i" -lt 80 ]; do
        grep -o '<p[^>]*>[^<]*' "$work/w$i" | head -1 | sed 's/<[^>]*>//'
        i=$((i + 1))
    done | sort -u
}

renders >before.txt
renders >again.txt
[ -s before.txt ] && [ "$(comm -12 before.txt again.txt | wc -l)" -gt 0 ] &&
    echo "same page before the purge: yes" || echo "same page before the purge: no"
curl -s -o /dev/null -X POST -H "X-Salam-Purge: $token" "$url/_salam/cache/purge?tag=catalog"
renders >after.txt
old=$(cat before.txt again.txt | sort -u | comm -12 - after.txt | wc -l)
[ "$old" -eq 0 ] && echo "old page after the purge: no" || echo "old page after the purge: yes"
