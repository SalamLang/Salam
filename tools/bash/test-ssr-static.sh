#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/ssr/static (en by default) twice with
# 'salam build --platform=web --ssr': once with static_pages = true in the [web]
# table of salam.toml and once without. Prints which route files and which
# answers of the generated server still carry a script tag and the hydration
# state block. With playwright-core on NODE_PATH and CHROME set,
# SALAM_TEST_BROWSER=1 also clicks through the build.

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
pid=""
pid_on=""
stop() {
    [ -z "$pid" ] || kill "$pid" 2>/dev/null
    pid=""
}
cleanup() {
    stop
    [ -z "$pid_on" ] || kill "$pid_on" 2>/dev/null
    rm -rf "$work"
}
trap cleanup EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

toml() {
    printf '[package]\nname = "plain"\nversion = "0.1.0"\n\n[project]\ntype = "dsl"\nplatforms = ["web"]\nweb = "ssr"\n'
    [ "$1" != on ] || printf '\n[web]\nstatic_pages = true\n'
}

build() {
    rm -rf "$1" "$2"
    cp -R "$root/tests/$lang/ssr/static" "$1"
    toml "$3" >"$1/salam.toml"
    "$salam" build "$1" --platform=web --ssr="$work/$2" --no-color --log-level="$4" --lang="$lang" >"$2.log" 2>&1 || {
        cat "$2.log"
        exit 1
    }
}

count() {
    grep -o "$2" "$1" | wc -l | tr -d ' '
}

files() {
    for page in index.html about/index.html docs/intro/index.html counter/index.html jump/index.html 404.html; do
        f="$1/public/$page"
        echo "$page: scripts $(count "$f" '<script') state $(count "$f" 'id="__salam"')"
    done
}

serve() {
    PORT=0 HOST=127.0.0.1 "$1/server" >"$1.server.log" 2>&1 &
    pid=$!
    url=""
    tries=0
    while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
        sleep 0.1
        url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' "$1.server.log")
        tries=$((tries + 1))
    done
}

answers() {
    for path in / /about /docs/intro /counter /jump /user/7 /nothing-here; do
        code=$(curl -s -o answer.out -w '%{http_code}' "$url$path")
        echo "$path $code: scripts $(count answer.out '<script') state $(count answer.out 'id="__salam"')"
    done
}

build site on_site on info
echo "== setting on: files"
files on_site
echo "== setting on: list"
sort on_site/public/.noscript
echo "== setting on: report"
sed -n 's/^.*static page /static page /p' on_site.log | sort
serve on_site
echo "== setting on: server"
answers
url_on=$url
pid_on=$pid
pid=""

build site2 off_site off error
echo "== setting off: files"
files off_site
[ ! -e off_site/public/.noscript ] && echo "no list"
echo "== setting off: report"
grep -c "static page" off_site.log
serve off_site
echo "== setting off: server"
answers
stop

on_html=$(wc -c <on_site/public/about/index.html | tr -d ' ')
off_html=$(wc -c <off_site/public/about/index.html | tr -d ' ')
[ "$on_html" -lt "$off_html" ] && echo "a plain page file is smaller with the setting"
stop

if [ "${SALAM_TEST_BROWSER:-}" = 1 ]; then
    node "$root/tools/js/test-ssr-static.js" "$url_on" "$lang" || exit 1
fi
