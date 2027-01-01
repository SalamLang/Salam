#!/bin/sh
# Collects the few files the built-in linker needs to build an Android app, so
# an app can be built without installing the NDK. The result mirrors the NDK
# layout (sysroot/usr/lib/<triple>/<api>, lib/clang/<ver>/lib/linux) and adds
# the host shell objects compiled once, per ABI. SQLite is compiled once per
# ABI too, for the lowest level that ABI runs on (14 for armeabi-v7a and x86,
# 21 for the 64-bit ones), into sysroot/usr/lib/<triple>/libsqlite3.a, where
# the built-in linker finds it for a program that imports db.sqlite. Every
# function it calls is checked against the C library of that level; the one
# Android 4.0 lacks, mmap64, is a member of the 32-bit archives.
#
# Usage: tools/bash/stage-android-sysroot.sh [--no-sqlite] OUT [NDK]
#   OUT  the folder to create (for a release: <release>/mobile/android-sysroot)
#   NDK  an NDK folder; default $ANDROID_NDK_HOME or the newest in the SDK
#   --no-sqlite  leaves SQLite out (it is downloaded once from sqlite.org)

set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
MOBILE=$ROOT/compiler/mobile
[ -d "$MOBILE" ] || MOBILE=$ROOT/mobile
SQLITE=1
if [ "${1:-}" = --no-sqlite ]; then
    SQLITE=0
    shift
fi
OUT=${1:?usage: stage-android-sysroot.sh [--no-sqlite] OUT [NDK]}
NDK=${2:-${ANDROID_NDK_HOME:-}}
if [ -z "$NDK" ]; then
    SDK=${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}
    NDK=$(find "$SDK/ndk" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort | tail -n 1)
fi
[ -d "$NDK" ] || {
    echo "stage-android-sysroot: no NDK; pass its folder as the second argument" >&2
    exit 1
}
case $(uname -s) in
Darwin) HOST=darwin-x86_64 ;;
*) HOST=linux-x86_64 ;;
esac
LLVM=$NDK/toolchains/llvm/prebuilt/$HOST
API=24
SQLITE_DIR=
if [ "$SQLITE" = 1 ]; then
    . "$MOBILE/host/android/sqlite.sh"
    SQLITE_DIR=$(fetch_sqlite stage-android-sysroot)
fi

rm -rf "$OUT"
mkdir -p "$OUT"
for spec in aarch64:aarch64-linux-android:aarch64-linux-android:arm64-v8a \
    arm:arm-linux-androideabi:armv7a-linux-androideabi:armeabi-v7a \
    x86_64:x86_64-linux-android:x86_64-linux-android:x86_64 \
    i686:i686-linux-android:i686-linux-android:x86; do
    arch=${spec%%:*}
    rest=${spec#*:}
    tri=${rest%%:*}
    rest=${rest#*:}
    cc=${rest%%:*}
    abi=${rest#*:}
    for api in 21 $API; do
        src=$LLVM/sysroot/usr/lib/$tri/$api
        dst=$OUT/sysroot/usr/lib/$tri/$api
        mkdir -p "$dst"
        for f in libc.so libm.so libdl.so liblog.so libandroid.so \
            crtbegin_so.o crtend_so.o crtbegin_dynamic.o crtend_android.o; do
            cp "$src/$f" "$dst/"
        done
    done
    for ver in "$LLVM"/lib/clang/*; do
        v=$(basename "$ver")
        lin=$OUT/lib/clang/$v/lib/linux
        udir=$arch
        [ "$arch" != i686 ] || udir=i386
        mkdir -p "$lin/$udir"
        cp "$ver/lib/linux/libclang_rt.builtins-$arch-android.a" "$lin/"
        cp "$ver/lib/linux/$udir/libunwind.a" "$lin/$udir/"
    done
    host=$OUT/host/$abi
    mkdir -p "$host"
    CC=$LLVM/bin/${cc}$API-clang
    xf=
    [ "$arch" != i686 ] || xf=-mstackrealign
    # Hidden functions in their own sections, so the linker leaves out the
    # device features an app does not call. JNI entry points stay exported.
    small="-ffunction-sections -fdata-sections -fvisibility=hidden"
    hostapi=21
    case $arch in arm | i686) hostapi=14 ;; esac
    # shellcheck disable=SC2086
    "$CC" --target="${cc}$hostapi" -O2 -fPIC $xf $small -Dsalam_app_main=main -c "$MOBILE/host/android/salam_host.c" -o "$host/salam_host.o"
    # shellcheck disable=SC2086
    "$CC" --target="${cc}$hostapi" -O2 -fPIC $xf $small -c "$MOBILE/host/common/salam_host_common.c" -o "$host/salam_host_common.o"
    case $arch in
    arm | i686)
        "$CC" --target="${cc}14" -O2 -fPIC $xf -c "$MOBILE/host/android/salam_compat.c" -o "$host/salam_compat.o"
        list=$MOBILE/android/legacy-arm.syms
        [ "$arch" != i686 ] || list=$MOBILE/android/legacy-x86.syms
        old=$OUT/sysroot/usr/lib/$tri/14
        mkdir -p "$old" "$OUT/work"
        : >"$OUT/work/empty.c"
        for crt in crtbegin_so.o crtend_so.o crtbegin_dynamic.o crtend_android.o; do
            "$CC" --target="${cc}14" -c "$OUT/work/empty.c" -o "$old/$crt"
        done
        for lib in libc libm libdl liblog libandroid; do
            awk -v lib="$lib" '$1 == lib {
                size = $4 < 1 ? 1 : $4
                if ($2 == "F") printf "void %s(void) {}\n", $3
                else if ($2 == "o") printf "__attribute__((weak)) char %s[%d] = {1};\n", $3, size
                else printf "char %s[%d] = {1};\n", $3, size
            }' "$list" >"$OUT/work/$lib.c"
            "$CC" --target="${cc}14" -shared -nostdlib -fno-builtin -w -fPIC \
                -Wl,-soname,"$lib.so" -Wl,--hash-style=both -o "$old/$lib.so" "$OUT/work/$lib.c"
        done
        ;;
    esac
    if [ -n "$SQLITE_DIR" ]; then
        floor=21
        compat=
        mkdir -p "$OUT/work"
        case $arch in
        arm | i686)
            floor=14
            compat=$OUT/work/salam_mmap64.o
            "$CC" --target="${cc}14" -O2 -fPIC $xf -c "$MOBILE/host/android/salam_mmap64.c" -o "$compat"
            ;;
        esac
        # shellcheck disable=SC2086
        "$CC" --target="${cc}$floor" -O2 -fPIC -w $xf -ffunction-sections -fdata-sections $SQLITE_CFLAGS -c "$SQLITE_DIR/sqlite3.c" -o "$OUT/work/sqlite3.o"
        lib=$OUT/sysroot/usr/lib/$tri
        {
            for so in libc.so libm.so libdl.so liblog.so; do
                "$LLVM/bin/llvm-nm" -D --defined-only "$lib/$floor/$so"
            done
            "$LLVM/bin/llvm-nm" --defined-only "$OUT"/lib/clang/*/lib/linux/libclang_rt.builtins-"$arch"-android.a
            [ -z "$compat" ] || "$LLVM/bin/llvm-nm" --defined-only "$compat"
        } 2>/dev/null | awk 'NF >= 2 { sub(/@.*/, "", $NF); print $NF }' | sort -u >"$OUT/work/have.txt"
        "$LLVM/bin/llvm-nm" -u "$OUT/work/sqlite3.o" | awk '{ print $NF }' | grep -v '^_GLOBAL_OFFSET_TABLE_$' | sort -u >"$OUT/work/need.txt"
        missing=$(comm -23 "$OUT/work/need.txt" "$OUT/work/have.txt")
        [ -z "$missing" ] || {
            echo "stage-android-sysroot: SQLite for $abi calls functions Android $floor does not have: $(printf '%s' "$missing" | tr '\n' ' ')" >&2
            exit 1
        }
        rm -f "$lib/libsqlite3.a"
        # shellcheck disable=SC2086
        "$LLVM/bin/llvm-ar" rcs "$lib/libsqlite3.a" "$OUT/work/sqlite3.o" $compat
    fi
done
rm -rf "$OUT/work"
cp "$LLVM/NOTICE" "$OUT/NOTICE" 2>/dev/null || cp "$NDK/NOTICE" "$OUT/NOTICE" 2>/dev/null || true
echo "staged $OUT ($(du -sk "$OUT" | cut -f1) KiB)"
