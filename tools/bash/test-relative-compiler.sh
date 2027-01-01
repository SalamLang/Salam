#!/bin/sh
# Tests a compiler that is started by a relative path, as in ../salam/salam,
# and finds std next to itself: a page with a server, whose build changes the
# folder halfway, and the phone app tool, which works in folders of its own. The
# tool also has to come from the release when the app is in a source checkout,
# which has a std of its own.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
unset SALAM_STD SALAM_MOBILE_ROOT
mkdir "$work/release" "$work/app"
name=salam
case "$salam" in *.exe) name=salam.exe ;; esac
cp "$salam" "$work/release/$name"
cp -R "$root/std" "$work/release/std"
cd "$work/app" || exit 1
printf 'page:\n    paragraph:\n        content = "hi"\n    end\nend\n' >main.salam

"../release/$name" build main.salam --platform=web --ssr=out --no-color --log-level=error >build.log 2>&1
rc=$?
echo "ssr: $rc"
[ "$rc" = 0 ] || cat build.log
[ -s out/public/.shell.html ] && echo "ssr: page written"

mkdir -p "$work/release/mobile/tool"
cat >"$work/release/mobile/tool/main.salam" <<'EOF'
import filepath
import os

func main:
    each name in ["SALAM", "SALAM_MOBILE_ROOT"]:
        path := os.Env(name)
        println name, filepath.IsAbs(path), os.Exists(path)
    end
end
EOF
XDG_CACHE_HOME="$work/cache" "../release/$name" build main.salam --platform=ios -o phone --no-color --log-level=error 2>&1

checkout=$work/checkout
mkdir -p "$checkout/compiler/mobile/tool" "$checkout/app"
cp -R "$root/std" "$checkout/std"
echo 'package main' >"$checkout/compiler/main.salam"
printf 'func main:\n    println "the tool of the checkout"\nend\n' >"$checkout/compiler/mobile/tool/main.salam"
cp main.salam "$checkout/app/main.salam"
cd "$checkout/app" || exit 1
XDG_CACHE_HOME="$work/cache" "../../release/$name" build main.salam --platform=ios -o phone --no-color --log-level=error 2>&1
