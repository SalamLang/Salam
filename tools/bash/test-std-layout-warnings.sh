#!/bin/sh
# A std folder found beside the compiler, without SALAM_STD, is still a library:
# its library-only warnings stay hidden, while the same code in a user's own
# package is reported.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
unset SALAM_STD
cd "$work" || exit 1

leaky() {
    printf 'package %s\n\nstruct Hidden:\n    pub n: int = 0\nend\n\npub struct Holder:\n    pub inner: Hidden = Hidden {}\nend\n' "$1"
}

layout() {
    title=$1
    bin="$work/$2"
    lib="$work/$3"
    mkdir -p "$bin" "$lib/std/zzprobe"
    ln -s "$salam" "$bin/salam"
    for entry in "$root/std"/*; do
        ln -s "$entry" "$lib/std/"
    done
    printf 'package zzprobe\n\npub func Answer(): int:\n    ret 42\nend\n' >"$lib/std/zzprobe/zzprobe.salam"
    leaky zzprobe >"$lib/std/zzprobe/holder.salam"
    build "$title, std package" "$bin/salam" 'import zzprobe\n\nfunc main:\n    println zzprobe.Answer()\nend\n'
}

build() {
    # shellcheck disable=SC2059
    printf "$3" >"$work/app/main.salam"
    if "$2" build "$work/app/main.salam" --backend=c --emit-c --output="$work/app/main.c" --no-color --log-level=warn >"$work/build.log" 2>&1; then
        if grep -q 'warning\[W333\]' "$work/build.log"; then
            echo "$1: W333 reported"
        else
            echo "$1: no W333"
        fi
    else
        echo "$1: build failed"
        sed 's/^/  /' "$work/build.log" | head -20
    fi
}

mkdir "$work/app"
{
    leaky mine
    printf '\npub func Answer(): int:\n    ret 42\nend\n'
} >"$work/app/mine.salam"

layout "std beside the compiler" flat flat
layout "std under share/salam" prefix/bin prefix/share/salam
build "user package" "$work/flat/salam" 'include mine "mine.salam"\n\nfunc main:\n    println mine.Answer()\nend\n'
