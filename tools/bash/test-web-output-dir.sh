#!/bin/sh
# A page build whose output name has no .html writes the script and the style
# next to that output, not into the folder the command runs in.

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
    mkdir -p "$dir/run" "$dir/dist"
    if [ "$lang" = fa ]; then
        cat >"$dir/run/main.salam" <<'SRC'
ناپایا n := 0
صفحه:
    عنوان = "صفحه"
    دکمه:
        محتوا = "برو"
        کلیک = (): n++ پایان
    پایان
    پاراگراف: محتوا = "عدد " + n پایان
پایان
SRC
    else
        cat >"$dir/run/main.salam" <<'SRC'
mut n := 0
page:
    title = "T"
    button:
        content = "go"
        click = (): n++ end
    end
    paragraph: content = "n " + n end
end
SRC
    fi
    (
        cd "$dir/run" || exit 1
        "$salam" build main.salam --platform=web --lang="$lang" --output=../dist/shell \
            --no-color --log-level=error
    ) >"$dir/build.log" 2>&1
    here=$(find "$dir/run" -type f \( -name '*.js' -o -name '*.css' \) | wc -l | tr -d ' ')
    there=$(find "$dir/dist" -type f \( -name '*.js' -o -name '*.css' \) | wc -l | tr -d ' ')
    echo "$lang: beside the output $there, in the working folder $here"
done
