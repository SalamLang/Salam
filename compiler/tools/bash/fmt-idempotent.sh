#!/bin/sh

set -eu

if [ $# -lt 2 ]; then
    echo "usage: $0 <salam> <dir> [dir ...]" >&2
    exit 2
fi

SALAM=$1
shift
[ -x "$SALAM" ] || {
    echo "error: not an executable: $SALAM" >&2
    exit 2
}
SALAM=$(cd "$(dirname "$SALAM")" && pwd)/$(basename "$SALAM")

ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT INT TERM
mkdir "$WORK/orig"

(cd "$ROOT" && find "$@" -name '*.salam' -print | cpio -pdm "$WORK/orig" > /dev/null 2>&1)

cp -R "$WORK/orig" "$WORK/once"
(cd "$WORK/once" && "$SALAM" format -r . > "$WORK/once.log" 2>&1) || true
cp -R "$WORK/once" "$WORK/twice"
(cd "$WORK/twice" && "$SALAM" format -r . > "$WORK/twice.log" 2>&1) || true

bad=0
total=0

if ! diff -rq "$WORK/once" "$WORK/twice" > "$WORK/idem.txt"; then
    echo "not idempotent: format changed these files a second time"
    sed -e 's|^Files .*/twice/\(.*\) differ$|  \1|' "$WORK/idem.txt"
    bad=1
fi

comments() {
    {
        grep -E '^[[:space:]]*(//|/\*|\*)' "$1" || true
    } | tr -d ' \t\r' | sort
}

(cd "$WORK/orig" && find . -name '*.salam' -print) | while IFS= read -r f; do
    if ! cmp -s "$WORK/orig/$f" "$WORK/once/$f"; then
        a=$(comments "$WORK/orig/$f")
        b=$(comments "$WORK/once/$f")
        if [ "$a" != "$b" ]; then
            echo "comments changed: $f"
            echo "x" >> "$WORK/lost.txt"
        fi
    fi
done

if [ -f "$WORK/lost.txt" ]; then
    bad=1
fi

total=$(cd "$WORK/orig" && find . -name '*.salam' | wc -l)
if [ "$bad" -ne 0 ]; then
    echo "fmt-idempotent: FAILED ($total files)"
    exit 1
fi
echo "fmt-idempotent: ok ($total files, second pass changed nothing, comments kept)"
