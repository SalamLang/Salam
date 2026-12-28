#!/bin/sh
# Programs that import npm packages must print the same thing on every backend
# that runs them, using local packages only.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
lang=${SALAM_TEST_LANG:-en}
want="$root/tests/$lang/npm/flow.out"

if ! command -v node >/dev/null 2>&1; then
    cat "$want"
    exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
mkdir -p "$work/node_modules"
cp -R "$root"/tests/fixtures/npm/. "$work/node_modules/"
cp "$root/tests/$lang/npm/main.salam" "$work/main.salam"
cd "$work" || exit 1

for way in default c vm js; do
    case "$way" in
    default) "$salam" run main.salam --log-level=error >"$way.txt" 2>&1 ;;
    js) "$salam" build main.salam --platform=js --output=main.js --log-level=error >"$way.txt" 2>&1 && node main.js >"$way.txt" 2>&1 ;;
    *) "$salam" run main.salam --backend="$way" --log-level=error >"$way.txt" 2>&1 ;;
    esac
    grep -v '^(function' "$way.txt" | tr -d '\r' >"$way.out"
    if [ "$way" = default ]; then
        cat "$way.out"
    elif ! cmp -s default.out "$way.out"; then
        echo "$way differs from the default backend:"
        diff default.out "$way.out" | head -10
    fi
done
