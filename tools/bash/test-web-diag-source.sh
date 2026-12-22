#!/bin/sh
# A page build that fails inside a component file shows the source line of that
# file under the error, the same line that salam check shows.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"

for lang in en fa; do
    dir="$work/$lang"
    mkdir -p "$dir/components" "$dir/pages"
    if [ "$lang" = fa ]; then
        want='    پاراگراف: محتوا = خوشامد() پایان'
        printf 'صفحه:\n    عنوان = "T"\n    نمای مسیر: پایان\nپایان\n' >"$dir/main.salam"
        printf 'همگانی بخش کارت:\n%s\nپایان\n' "$want" >"$dir/components/card.salam"
        printf 'همگانی بخش خانه:\n    کارت: پایان\nپایان\n' >"$dir/pages/index.salam"
    else
        want='    paragraph: content = greet() end'
        printf 'page:\n    title = "T"\n    Outlet: end\nend\n' >"$dir/main.salam"
        printf 'pub component Card:\n%s\nend\n' "$want" >"$dir/components/card.salam"
        printf 'pub component Home:\n    Card: end\nend\n' >"$dir/pages/index.salam"
    fi
    (
        cd "$dir" || exit 1
        "$salam" build main.salam --platform=web --lang="$lang" --output=out.html --no-color
    ) >"$dir/build.log" 2>&1
    if grep -qF "2 | $want" "$dir/build.log"; then
        echo "$lang: the excerpt is the line of the component file"
    else
        echo "$lang: the excerpt is from another file"
        grep -A4 -F -e '-->' "$dir/build.log" | head -8
    fi
done
