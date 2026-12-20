#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/page/pages/routes_split (en by default) as a
# minified spa and checks the names of the lazy chunks: each one is
# index.rN.<hash>.js, the hash is the one the chunk registers itself with and
# has a digit, the loader requests that name and no query string is left.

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

cp -R "$root/tests/$lang/page/pages/routes_split" site
printf '[project]\ntype = "dsl"\nplatforms = ["web"]\nweb = "spa"\n\n[app]\nname = "split"\nversion = "0.1.0"\n' >site/salam.toml
(cd site && "$salam" build . --platform=web --minify --no-color --log-level=error --lang="$lang") >build.log 2>&1 || {
    cat build.log
    exit 1
}
out=site

fixed=0
ok=0
bad=0
for f in "$out"/index.r*.js; do
    [ -e "$f" ] || continue
    name=${f##*/}
    case "$name" in
    index.r[0-9]*.????????.js) ;;
    *)
        fixed=$((fixed + 1))
        continue
        ;;
    esac
    hash=${name#index.r*.}
    hash=${hash%.js}
    num=${name#index.r}
    num=${num%%.*}
    if printf '%s' "$hash" | grep -q '[0-9]' && head -c 80 "$f" | grep -qF "__salam_chunk($num,\"$hash\","; then
        ok=$((ok + 1))
    else
        bad=$((bad + 1))
    fi
done
[ "$ok" -ge 3 ] && echo "hashed chunk files: yes" || echo "hashed chunk files: no"
echo "chunk files with a fixed name: $fixed"
echo "chunk files whose name and registered hash differ: $bad"
if grep -qF '.js?h=' "$out/index.js"; then echo "loader query string: yes"; else echo "loader query string: no"; fi
if grep -qF '"+__salam_ch[c]+".js"' "$out/index.js"; then echo "loader requests the hashed name: yes"; else echo "loader requests the hashed name: no"; fi
