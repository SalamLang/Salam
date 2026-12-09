#!/bin/sh
# 'salam build page.salam --ui=native' keeps the page as the entry point when a
# desktop platform is named with --platform.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1
printf 'page:\n    title = "t"\n    paragraph:\n        content = "hi"\n    end\nend\n' >page.salam

for platform in windows macos linux native; do
    rm -rf .salam-build
    if "$salam" build page.salam --ui=native --platform="$platform" --backend=c --emit-c --no-color --log-level=error >build.log 2>&1 &&
        grep -rq 'int main(' .salam-build; then
        echo "$platform: built"
    else
        echo "$platform: build failed"
        sed 's/^/  /' build.log | head -20
    fi
done
