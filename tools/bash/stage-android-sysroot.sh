#!/bin/sh
# Collects the few files the built-in linker needs to build an Android app, so
# an app can be built without installing the NDK. The result mirrors the NDK
# layout (sysroot/usr/lib/<triple>/<api>, lib/clang/<ver>/lib/linux) and adds
# the host shell objects compiled once, per ABI.
#
# Usage: tools/bash/stage-android-sysroot.sh OUT [NDK]
#   OUT  the folder to create (for a release: <release>/mobile/android-sysroot)
#   NDK  an NDK folder; default $ANDROID_NDK_HOME or the newest in the SDK

set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
MOBILE=$ROOT/compiler/mobile
[ -d "$MOBILE" ] || MOBILE=$ROOT/mobile
OUT=${1:?usage: stage-android-sysroot.sh OUT [NDK]}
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
    hostapi=$API
    case $arch in arm | i686) hostapi=14 ;; esac
    "$CC" --target="${cc}$hostapi" -O2 -fPIC -Dsalam_app_main=main -c "$MOBILE/host/android/salam_host.c" -o "$host/salam_host.o"
    "$CC" --target="${cc}$hostapi" -O2 -fPIC -c "$MOBILE/host/common/salam_host_common.c" -o "$host/salam_host_common.o"
    case $arch in
    arm | i686)
        "$CC" --target="${cc}14" -O2 -fPIC -c "$MOBILE/host/android/salam_compat.c" -o "$host/salam_compat.o"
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
done
rm -rf "$OUT/work"
cp "$LLVM/NOTICE" "$OUT/NOTICE" 2>/dev/null || cp "$NDK/NOTICE" "$OUT/NOTICE" 2>/dev/null || true
echo "staged $OUT ($(du -sk "$OUT" | cut -f1) KiB)"
