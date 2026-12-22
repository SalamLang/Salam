#!/bin/sh

set -eu

SALAM="${1:-./salam}"
ROOT="$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)"
SALAM="$(CDPATH='' cd -- "$(dirname -- "$SALAM")" && pwd)/$(basename -- "$SALAM")"
export SALAM_STD="${SALAM_STD:-$ROOT/std}"

dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT

count() {
    grep -o '__salam_[A-Za-z_0-9]*\|__sal_[A-Za-z_0-9]*' "$1" | wc -l
}

for lang in en fa; do
    for variant in plain norename; do
        cp -r "$ROOT/tests/$lang/page/projects/habits" "$dir/$lang-$variant"
        if [ "$variant" = norename ]; then
            (cd "$dir/$lang-$variant" && SALAM_NO_RENAME=1 "$SALAM" build main.salam --platform=web --minify --log-level=error)
        else
            (cd "$dir/$lang-$variant" && "$SALAM" build main.salam --platform=web --minify --log-level=error)
        fi
        node --check "$dir/$lang-$variant/index.js"
    done
    short=$(wc -c <"$dir/$lang-plain/index.js")
    long=$(wc -c <"$dir/$lang-norename/index.js")
    if [ "$short" -ge "$long" ]; then
        echo "FAIL $lang: renamed script $short bytes, not smaller than $long" >&2
        exit 1
    fi
    names_short=$(count "$dir/$lang-plain/index.js")
    names_long=$(count "$dir/$lang-norename/index.js")
    if [ "$names_short" -ge "$names_long" ]; then
        echo "FAIL $lang: $names_short internal names left, $names_long without renaming" >&2
        exit 1
    fi
    grep -o 'on[a-z]*=\\*"[A-Za-z_0-9]*(' "$dir/$lang-plain/index.js" | sed 's/.*"//; s/($//' | sort -u >"$dir/$lang-handlers"
    while IFS= read -r name; do
        if ! grep -q "function $name\b\|window\[\"$name\"\]" "$dir/$lang-plain/index.js"; then
            echo "FAIL $lang: handler $name is called from the markup but not defined" >&2
            exit 1
        fi
    done <"$dir/$lang-handlers"
    echo "ok $lang: $long -> $short bytes, internal names $names_long -> $names_short"
done
