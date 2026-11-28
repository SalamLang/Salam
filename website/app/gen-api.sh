#!/bin/sh

set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
. "$root/tools/bash/lib.sh"

if [ $# -ne 1 ]; then
    echo "usage: sh website/app/gen-api.sh <output folder>" >&2
    exit 2
fi
mkdir -p "$1"
out=$(cd "$1" && pwd)

cd "$root"
salam_ensure_compiler
case "$SALAM" in
/*) ;;
*/*) SALAM="$root/$SALAM" ;;
esac
export SALAM

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
: >"$work/docs"
: >"$work/seen"
for page in website/content/*/std/*.txt; do
    pkg=$(sed -n 's/^pkg\.en = //p' "$page")
    slug=$(printf '%s' "$pkg" | tr '/' '-')
    grep -qxF "$slug" "$work/seen" && continue
    printf '%s\n' "$slug" >>"$work/seen"
    src="std/$pkg"
    if grep -q '^pkg\.flat = true' "$page"; then
        src=$(mktemp -d "$work/flat.XXXXXX")
        cp "std/$pkg"/*.salam "$src/"
    fi
    printf '%s\n%s\n%s\n' "$src" "$out/$slug.json" "$pkg" >>"$work/docs"
done
jobs=$(nproc 2>/dev/null || echo 4)
tr '\n' '\0' <"$work/docs" |
    xargs -0 -n 3 -P "$jobs" sh -c '"$SALAM" doc "$1" --output="$2" >/dev/null || echo "website: salam doc failed for std/$3 (continuing)" >&2' sh || true
cp extensions/tree-sitter-salam/keywords.json "$out/keywords.json"
echo "website: API files for $(wc -l <"$work/seen" | tr -d ' ') packages are in $out"
