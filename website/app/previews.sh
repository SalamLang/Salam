#!/bin/sh
set -eu
lang=$1
out=$2
content=$(cd "$(dirname "$0")/../content" && pwd)
salam=${SALAM:-salam}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$out/public/previews"
failed=0
for src in "$content/$lang/examples"/*.salam; do
    base=${src%.salam}
    name=${base##*/}
    if [ -f "$base.out" ] || [ -f "$base.sample" ] || [ -f "$base.server" ]; then
        continue
    fi
    grep -Eq '^(page|صفحه):[[:space:]]*$' "$src" || continue
    mkdir -p "$work/$name"
    cp "$src" "$work/$name/$name.salam"
    if (cd "$work/$name" && "$salam" build "$name.salam" --platform=web --inline --embed-font=/Vazirmatn.woff2 --no-color --log-level=error) > "$work/$name.log" 2>&1; then
        cp "$work/$name/$name.html" "$out/public/previews/$lang-$name.html"
    else
        echo "preview failed: $lang $name" >&2
        failed=$((failed + 1))
    fi
done
built=$(find "$out/public/previews" -maxdepth 1 -name "$lang-*" | wc -l)
echo "previews: $built built, $failed failed"
