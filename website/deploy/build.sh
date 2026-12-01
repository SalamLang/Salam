#!/bin/sh
# Builds one release of the new website into a directory:
#
#   sh website/deploy/build.sh OUT_DIR
#
#   OUT_DIR/en, OUT_DIR/fa   the server rendered app (server and public/)
#   OUT_DIR/static/en, fa    the static site nginx falls back to
#   OUT_DIR/website, VERSION what the app reads at run time, laid out as in
#                            the repository (content, images, API JSON)
#   OUT_DIR/site.env         the release numbers the pages show
#   OUT_DIR/routes           the pages server-deploy.sh checks
#   OUT_DIR/Dockerfile ...   everything server-deploy.sh needs
#
# It builds the committed HEAD, so the working tree is never touched.
#
# Env:
#   SALAM     compiler built from this checkout (default ./salam)
#   EN_URL    public address of the English site (default https://en.salamlang.ir)
#   SITE_RELEASE_VERSION, SITE_AGENT_TAG, SITE_AGENT_VERSION,
#   SITE_ANDROID_TAG, SITE_ANDROID_VERSION
#             the published releases the download links point at

set -eu

root=$(cd "$(dirname "$0")/../.." && pwd)
[ $# -eq 1 ] || {
    echo "usage: sh website/deploy/build.sh OUT_DIR" >&2
    exit 2
}
mkdir -p "$1"
out=$(cd "$1" && pwd)
[ -z "$(ls -A "$out")" ] || {
    echo "deploy build: '$out' is not empty" >&2
    exit 2
}

SALAM=${SALAM:-$root/salam}
case $SALAM in
/*) ;;
*) SALAM=$(cd "$(dirname "$SALAM")" && pwd)/$(basename "$SALAM") ;;
esac
[ -x "$SALAM" ] || {
    echo "deploy build: no compiler at '$SALAM'; run tools/bash/build-selfhost.sh first" >&2
    exit 1
}
export SALAM
EN_URL=${EN_URL:-https://en.salamlang.ir}
FA_URL=https://www.salamlang.ir

work=$(mktemp -d "${TMPDIR:-/tmp}/salam-site.XXXXXX")
trap 'rm -rf "$work"' EXIT HUP INT TERM
tree=$work/tree
commit=$(git -C "$root" rev-parse HEAD)
git clone -q --shared --no-checkout "$root" "$tree"
git -C "$tree" checkout -q --detach "$commit"

en_site=$tree/website/content/en/site.txt
sed -e 's|^site\.base = .*$|site.base =|' \
    -e "s|^site\.url = .*$|site.url = $EN_URL|" \
    "$en_site" >"$work/en-site.txt"
cp "$work/en-site.txt" "$en_site"
grep -qx "site.url = $EN_URL" "$en_site" || {
    echo "deploy build: content/en/site.txt has no site.url line to replace" >&2
    exit 1
}

fa_site=$tree/website/content/fa/site.txt
sed -e 's|^site\.lang_tag = .*$|site.lang_tag = fa|' "$fa_site" >"$work/fa-site.txt"
cp "$work/fa-site.txt" "$fa_site"

echo "==> static site"
(cd "$tree" && SALAM_STD="$tree/std" WEBSITE_EXAMPLES=${WEBSITE_EXAMPLES:-skip} sh website/build.sh)
mkdir -p "$out/static" "$out/website/assets" "$out/website/dist"
cp -R "$tree/website/dist/en" "$out/static/en"
cp -R "$tree/website/dist/fa" "$out/static/fa"
cp -R "$tree/website/dist/api" "$out/website/dist/api"
cp -R "$tree/website/content" "$out/website/content"
cp -R "$tree/website/assets/img" "$out/website/assets/img"
cp "$tree/VERSION" "$out/VERSION"
mkdir -p "$out/extensions/tree-sitter-salam"
cp "$tree/extensions/tree-sitter-salam/keywords.json" "$out/extensions/tree-sitter-salam/"

: >"$out/site.env"
for name in SITE_RELEASE_VERSION SITE_AGENT_TAG SITE_AGENT_VERSION SITE_ANDROID_TAG SITE_ANDROID_VERSION; do
    eval "value=\${$name:-}"
    case $value in
    *[!A-Za-z0-9._-]*)
        echo "deploy build: $name has an unexpected value" >&2
        exit 1
        ;;
    esac
    [ -z "$value" ] || printf '%s=%s\n' "$name" "$value" >>"$out/site.env"
done

(cd "$tree/website/app/pages" && find . -name '*.salam' ! -name '_*' ! -path '*\[*') |
    sed -e 's|^\./|/|' -e 's|\.salam$||' -e 's|/index$|/|' -e 's|\([^/]\)$|\1/|' |
    LC_ALL=C sort >"$out/routes"
grep -qx / "$out/routes" || {
    echo "deploy build: no home page among the routes" >&2
    exit 1
}

app() {
    lang=$1
    dir=$2
    other=$3
    other_name=$4
    echo "==> server rendered app ($lang)"
    (cd "$tree/website/app" && SALAM_STD="$tree/std" "$SALAM" build --platform=web --ssr="$out/$lang" \
        -dSITE_LANG="\"$lang\"" -dSITE_DIR="\"$dir\"" \
        -dSITE_OTHER="\"$other\"" -dSITE_OTHER_NAME="\"$other_name\"" \
        --no-color --log-level=error .)
    [ -x "$out/$lang/server" ] || {
        echo "deploy build: no server binary for $lang" >&2
        exit 1
    }
    static=$out/static/$lang
    public=$out/$lang/public
    for file in sitemap.xml robots.txt blog/atom.xml llms.txt llms-full.txt site.webmanifest favicon.ico search-index.json; do
        mkdir -p "$(dirname "$public/$file")"
        cp "$static/$file" "$public/$file"
    done
    rm -rf "$public/assets"
    cp -R "$static/assets" "$public/assets"
    (cd "$tree" && SALAM_STD="$tree/std" sh website/app/previews.sh "$lang" "$out/$lang")
}

app en ltr "$FA_URL/" "فارسی"
app fa rtl "$EN_URL/" "English"

deploy=$tree/website/deploy
cp "$deploy/Dockerfile" "$deploy/compose.yml" "$deploy/server-deploy.sh" "$out/"
cp -R "$deploy/nginx" "$out/nginx"
git -C "$root" rev-parse --short=12 HEAD >"$out/RELEASE"

echo "==> release $(cat "$out/RELEASE") is in $out"
