#!/bin/sh
# Generates a page project with 300 route files, more than the parser allows a
# hand written program to nest or chain, builds it with server rendering and
# asks the server for routes on both sides of those limits.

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

mkdir -p site/pages
case "$lang" in
fa)
    printf 'صفحه:\n    عنوان = "بزرگ"\n    نمای مسیر: پایان\nپایان\n' >site/main.salam
    ;;
*)
    printf 'page:\n    title = "Big"\n    Outlet: end\nend\n' >site/main.salam
    ;;
esac
i=0
while [ "$i" -lt 300 ]; do
    case "$lang" in
    fa)
        {
            printf 'همگانی بخش برگه%s:\n    شمار := 0\n    پاراگراف:\n        محتوا = "متن %s - " + شمار\n    پایان\n    دکمه:\n' "$i" "$i"
            printf '        کلیک = (): شمار++ پایان\n        محتوا = "افزودن"\n    پایان\nپایان\n'
        } >"site/pages/p$i.salam"
        ;;
    *)
        {
            printf 'pub component P%s:\n    clicks := 0\n    paragraph:\n        content = "text %s - " + clicks\n    end\n    button:\n' "$i" "$i"
            printf '        click = (): clicks++ end\n        content = "Add"\n    end\nend\n'
        } >"site/pages/p$i.salam"
        ;;
    esac
    i=$((i + 1))
done

"$salam" build site/main.salam --platform=web --ssr="$work/dist" --no-color --log-level=error --lang="$lang" >build.log 2>&1 || {
    cat build.log
    exit 1
}
echo "== built"

PORT=0 HOST=127.0.0.1 dist/server >server.log 2>&1 &
pid=$!
url=""
tries=0
while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' server.log)
    tries=$((tries + 1))
done
for n in 0 125 126 130 255 257 299; do
    curl -s -o served.out -w "$n %{http_code} " "$url/p$n"
    grep -o '<p[^>]*>[^<]*</p>' served.out | sed 's/<[^>]*>//g'
done
