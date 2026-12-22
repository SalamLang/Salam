#!/bin/sh
# A misspelled option, salam.toml key or table gets a did-you-mean, the
# [web] keys that exist are accepted without warnings, and 'salam build
# --help' shows the help of build.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
lang=${SALAM_TEST_LANG:-en}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"

mkdir -p "$work/app"
printf 'func main:\n    println 1\nend\n' >"$work/app/main.salam"

if (cd "$work/app" && "$salam" build main.salam --platfrm=web --lang="$lang" --no-color 2>&1) | grep -q -- "'--platform=web'"; then
    echo "option typo: ok"
else
    echo "option typo: failed"
fi

if (cd "$work/app" && "$salam" build --help --lang="$lang" --no-color 2>&1) | grep -q -- "--platform"; then
    echo "build --help: ok"
else
    echo "build --help: failed"
fi

{
    printf '[package]\nname = "demo"\nlicence = "MIT"\n\n'
    printf '[web]\nrouter = "history"\nrouter_mode = "x"\nroutter = "hash"\nserver_header = false\n'
    printf 'cors = "*"\nlong_cache = ["/assets"]\nstatic_pages = true\nsitemap = "https://example.com"\n\n'
    printf '[wbe]\nx = 1\n'
} >"$work/app/salam.toml"
(cd "$work/app" && "$salam" build --lang="$lang" --no-color --log-level=warn -o "$work/app/demo") >"$work/build.log" 2>&1

check() {
    if grep -qF -- "$2" "$work/build.log"; then echo "$1: ok"; else echo "$1: failed"; sed 's/^/  /' "$work/build.log" | head; fi
}
if [ "$lang" = fa ]; then
    check "package key" "'licence'"
    check "package key hint" "'license'"
    check "web key hint" "'router'"
    check "table hint" "[wbe]"
else
    check "package key" "unknown key 'licence' in [package]; did you mean 'license'?"
    check "web key hint" "unknown key 'routter' in [web]; did you mean 'router'?"
    check "table hint" "unknown table [wbe]; did you mean [web]?"
fi
if grep -qE "server_header|long_cache|static_pages|'cors'|'sitemap'" "$work/build.log"; then
    echo "known web keys: warned"
    sed 's/^/  /' "$work/build.log" | head
else
    echo "known web keys: ok"
fi
