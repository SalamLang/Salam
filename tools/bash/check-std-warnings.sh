#!/bin/sh
set -eu

root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
std=$(CDPATH='' cd -- "${1:-$root/std}" && pwd)
exe=$(command -v "${SALAM:-salam}")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

cp "$exe" "$work/salam"
ln -s "$std" "$work/std"
unset SALAM_STD

printf 'page:\n    title = "t"\n    box:\n        content = "hi"\n    end\nend\n' >"$work/main.salam"

failed=0

check() {
    name=$1
    shift
    mkdir "$work/$name"
    status=0
    (cd "$work/$name" && "$work/salam" build "$work/main.salam" "$@" --no-color --log-level=warn) \
        >"$work/$name.log" 2>&1 || status=$?
    if [ "$status" != 0 ] || grep -q '^warning' "$work/$name.log"; then
        printf '%s: FAILED\n' "$name" >&2
        cat "$work/$name.log" >&2
        failed=1
    else
        printf '%s: ok\n' "$name"
    fi
    rm -rf "${work:?}/$name"
}

SALAM_CHECK_STD=1
export SALAM_CHECK_STD
check web --platform=web
unset SALAM_CHECK_STD
for target in x86_64-linux-gnu x86_64-w64-windows-gnu x86_64-apple-darwin aarch64-apple-darwin \
    aarch64-linux-android armv7a-linux-androideabi aarch64-apple-ios; do
    check "$target" --ui=native --backend=c --emit-c "--target=$target"
done

exit "$failed"
