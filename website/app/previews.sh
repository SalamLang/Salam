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
face='@font-face{font-family:SalamCode;font-weight:100 900;font-display:swap;src:url(/'
range='U+0600-06FF,U+0750-077F,U+08A0-08FF,U+200C-200F,U+FB50-FDFF,U+FE70-FEFF'
fonts="${face}VazirCode.woff2) format(\"woff2\")}${face}Vazirmatn.woff2) format(\"woff2\");unicode-range:$range}code,kbd,samp,pre{font-family:SalamCode,ui-monospace,monospace}"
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
        sed "s#</head>#<style>$fonts</style></head>#" "$work/$name/$name.html" > "$out/public/previews/$lang-$name.html"
    else
        echo "preview failed: $lang $name" >&2
        failed=$((failed + 1))
    fi
done
built=$(find "$out/public/previews" -maxdepth 1 -name "$lang-*" | wc -l)
echo "previews: $built built, $failed failed"
