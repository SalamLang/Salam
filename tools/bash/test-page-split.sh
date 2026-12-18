#!/bin/sh

set -eu

SALAM="${1:-./salam}"
ROOT="$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)"
SALAM="$(CDPATH='' cd -- "$(dirname -- "$SALAM")" && pwd)/$(basename -- "$SALAM")"
export SALAM_STD="${SALAM_STD:-$ROOT/std}"

dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT

for lang in en fa; do
    cp -r "$ROOT/tests/$lang/page/pages/routes_split" "$dir/$lang"
    printf '[project]\ntype = "dsl"\nplatforms = ["web"]\nweb = "spa"\n\n[app]\nname = "split"\nversion = "0.1.0"\n' \
        >"$dir/$lang/salam.toml"
    (cd "$dir/$lang" && "$SALAM" build . --platform=web --minify --log-level=error)
done

node "$ROOT/tools/js/test-page-split.js" "$dir/en"
node "$ROOT/tools/js/test-page-split.js" --page=صفحه --count=شمار "$dir/fa"
