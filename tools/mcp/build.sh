#!/usr/bin/env sh
set -eu

root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
out=${1:-"$root/salam-mcp"}
case $out in
/*) ;;
*) out="$(pwd)/$out" ;;
esac

pick_compiler() {
    if [ -n "${SALAM:-}" ]; then
        printf '%s' "$SALAM"
        return
    fi
    if [ -x "$root/salam" ]; then
        printf '%s' "$root/salam"
        return
    fi
    if [ -x "$root/salam.exe" ]; then
        printf '%s' "$root/salam.exe"
        return
    fi
    printf 'salam'
}

salam=$(pick_compiler)
case $salam in
/*) ;;
*/*) salam="$(pwd)/$salam" ;;
esac
if ! command -v "$salam" >/dev/null 2>&1; then
    printf 'no salam compiler found: build one with tools/bash/build-selfhost.sh or set SALAM\n' >&2
    exit 1
fi

SALAM_STD=${SALAM_STD:-"$root/std"}
export SALAM_STD

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
build_with() {
    printf 'building salam-mcp with %s\n' "$1" >&2
    (cd "$scratch" && "$1" build "$root/tools/mcp/main.salam" --output="$out" --log-level=error) >&2
}

if ! build_with "$salam"; then
    fallback=$(command -v salam 2>/dev/null || true)
    if [ -n "${SALAM:-}" ] || [ -z "$fallback" ] || [ "$fallback" = "$salam" ]; then
        exit 1
    fi
    printf '%s could not build salam-mcp; trying %s\n' "$salam" "$fallback" >&2
    build_with "$fallback"
fi
printf 'built %s\n' "$out" >&2
