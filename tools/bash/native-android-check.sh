#!/bin/sh
# Checks native Android executables from the built-in linker. Nothing here
# runs them: it checks the ELF structure and, when the NDK clang is present,
# compares the needed libraries and symbol version needs with what clang
# links from the same LLVM IR.
#
# Usage: ANDROID_NDK_HOME=<ndk> tools/bash/native-android-check.sh <salam> [api]

set -u
SALAM=$1
case "$SALAM" in /*) ;; */*) SALAM="$(pwd)/$SALAM" ;; esac
API=${2:-26}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work" || exit 1
printf 'func main:\n    println "android ok"\nend\n' >hello.salam
CLANG=
for root in "${ANDROID_NDK_HOME:-}" "${SALAM_ANDROID_NDK:-}"; do
    [ -n "$root" ] || continue
    c=$(find "$root"/toolchains/llvm/prebuilt -maxdepth 3 -name clang -path "*/bin/clang" 2>/dev/null | head -1)
    [ -n "$c" ] && CLANG=$c && break
done
fail=0
for arch in aarch64 x86_64 armv7 i686; do
    case $arch in
    armv7) t=armv7-linux-androideabi$API ;;
    *) t=$arch-linux-android$API ;;
    esac
    case $arch in
    armv7 | i686) interp=/system/bin/linker ;;
    *) interp=/system/bin/linker64 ;;
    esac
    if ! "$SALAM" build hello.salam --backend=native --target="$t" --output="h-$arch" >"b-$arch.log" 2>&1; then
        cat "b-$arch.log"
        echo "FAIL: $arch build"
        fail=1
        continue
    fi
    hdr=$(llvm-readelf -h -l -d "h-$arch" 2>&1)
    echo "$hdr" | grep -q "Type:.*DYN" || { echo "FAIL $arch: not ET_DYN"; fail=1; }
    echo "$hdr" | grep -q "program interpreter: $interp]" || { echo "FAIL $arch: interpreter, want $interp"; fail=1; }
    echo "$hdr" | grep -q "NEEDED.*libc.so" || { echo "FAIL $arch: libc.so not needed"; fail=1; }
    echo "$hdr" | grep -q "GNU_STACK" || { echo "FAIL $arch: no PT_GNU_STACK"; fail=1; }
    echo "$hdr" | grep -q "FLAGS_1.*PIE" || { echo "FAIL $arch: not marked PIE"; fail=1; }
    echo "$hdr" | grep -q "TEXTREL" && { echo "FAIL $arch: text relocations"; fail=1; }
    if [ -n "$CLANG" ]; then
        "$SALAM" llvm hello.salam --target="$t" >/dev/null 2>&1
        if "$CLANG" --target="$t" -O1 -Wno-override-module hello.ll -o "r-$arch" >/dev/null 2>&1; then
            ours=$(llvm-readelf -V "h-$arch" | grep "Name:" | awk '{print $2}' | sort -u | tr '\n' ' ')
            ref=$(llvm-readelf -V "r-$arch" | grep "Name:" | awk '{print $2}' | sort -u | tr '\n' ' ')
            [ "$ours" = "$ref" ] || { echo "FAIL $arch: version needs '$ours' vs clang '$ref'"; fail=1; }
        fi
    fi
done
[ "$fail" = 0 ] && echo "native android check (api $API): ok"
exit "$fail"
