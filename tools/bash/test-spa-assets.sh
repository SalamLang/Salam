#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/ssr/spa_assets (en by default), a project the
# browser renders, and prints the style sheet and script links of its
# index.html. In history mode the server answers every path with that page
# (/about, /users/3), so the links start at the route base; in hash mode the
# page is only ever served at its own address and they stay relative.

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

if [ "$lang" = fa ]; then
    page_kw="صفحه:"
    base_line='    پایه = "/app/"'
    hash_line='    حالت = "هش"'
else
    page_kw="page:"
    base_line='    base = "/app/"'
    hash_line='    mode = "hash"'
fi

for kind in history base hash; do
    cp -R "$root/tests/$lang/ssr/spa_assets" "$kind"
    case "$kind" in
    base) extra="$base_line" ;;
    hash) extra="$hash_line" ;;
    *) extra="" ;;
    esac
    if [ -n "$extra" ]; then
        awk -v kw="$page_kw" -v extra="$extra" '{ print } $0 == kw { print extra }' \
            "$root/tests/$lang/ssr/spa_assets/main.salam" >"$kind/main.salam"
    fi
    (cd "$kind" && "$salam" build . --platform=web --no-color --log-level=error --lang="$lang") >build.log 2>&1 || {
        cat build.log
        exit 1
    }
    echo "== $kind"
    grep -oE '<link rel="stylesheet" href="[^"]*"|<script src="[^"]*"' "$kind/index.html"
done
