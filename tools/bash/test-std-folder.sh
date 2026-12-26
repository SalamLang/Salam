#!/bin/sh
# Tests that a wrong standard library folder is the only error, and that a
# failed import does not bring advice about variables it may have changed.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
cd "$work" || exit 1

mkdir -p stdA/core
cp "$root/std/core/core.salam" stdA/core/
printf 'import mem\nimport ai.tensor\n\nfunc main:\n    mut y := 1\n    tensor.change(y)\n    mem.nothing()\nend\n' >wrong.salam
printf 'import nosuch.pkg\n\nfunc main:\n    mut y := 1\n    pkg.change(y)\nend\n' >missing.salam

errors() {
    "$salam" check "$@" --no-color 2>&1 | grep -E '^error|\[ERROR\]|E0[0-9][0-9]' |
        grep -v 'build aborted' | sed -e "s|'[^']*stdA'|'stdA'|" -e 's|^.*E0|E0|' -e 's|\]:|:|'
}

echo "== folder not named std"
errors wrong.salam --stdlib-path="$work/stdA"
echo "== missing package"
SALAM_STD="$root/std" errors missing.salam
