#!/bin/sh
# Runs Salam programs on Android for ARM, without an emulator: each program is
# built as an Android library, and a small loader opens it with Android's own
# dynamic linker and C library, taken from a system image.
#
# Usage:
#   tools/bash/android-arm-tests.sh build SALAM PACK NDK OUT [JOBS]
#       builds the libraries for arm64-v8a (Android 7.0) and armeabi-v7a
#       (Android 4.0.4). PACK is the folder of stage-android-sysroot.sh.
#   sudo tools/bash/android-arm-tests.sh run OUT ABI SYSTEM_IMG
#       runs them on an ARM Linux machine in a chroot with SYSTEM_IMG mounted.
#       armeabi-v7a runs through qemu-arm-static when it is installed.
set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
MODE=${1:?usage: android-arm-tests.sh build|run ...}
shift

build_one() {
    src=$1
    name=$(printf %s "${src#"$ROOT"/tests/en/}" | tr / _)
    name=${name%.salam}
    flags=$(sed -n 's,^// FLAGS: ,,p' "$src" | tr -d '\r')
    tmp=$(mktemp -d)
    if (cd "$tmp" && SALAM_ANDROID_SYSROOT="$PACK" "$SALAM" build "$src" --backend=native --linker=builtin --lib --target="$TARGET" \
        --link-object="$OUT/$ABI/shim.o" $COMPAT $flags \
        --output="$OUT/$ABI/t/$name.so" --log-level=error) >"$tmp/log" 2>&1 && [ -s "$OUT/$ABI/t/$name.so" ]; then
        cp "${src%.salam}.out" "$OUT/$ABI/t/$name.out"
        [ ! -f "${src%.salam}.exit" ] || cp "${src%.salam}.exit" "$OUT/$ABI/t/$name.exit"
    else
        {
            echo "== $src ($ABI)"
            tail -5 "$tmp/log"
        } >"$OUT/$ABI/fail/$name"
    fi
    rm -rf "$tmp"
}

if [ "$MODE" = build-one ]; then
    build_one "$1"
    exit 0
fi

if [ "$MODE" = build ]; then
    SALAM=$1
    PACK=$2
    NDK=$3
    OUT=$4
    JOBS=${5:-4}
    BIN=$(find "$NDK/toolchains/llvm/prebuilt" -maxdepth 2 -name bin | head -1)
    export SALAM PACK OUT
    failed=0
    for spec in arm64-v8a:aarch64-linux-android24 armeabi-v7a:armv7a-linux-androideabi15; do
        ABI=${spec%%:*}
        TARGET=${spec#*:}
        COMPAT=
        mkdir -p "$OUT/$ABI/t" "$OUT/$ABI/fail"
        if [ "$ABI" = arm64-v8a ]; then
            "$BIN/clang" --target=aarch64-linux-android24 -O2 "$ROOT/tools/android-arm/loader.c" -ldl -o "$OUT/$ABI/loader"
        else
            COMPAT=--link-object=$PACK/host/$ABI/salam_compat.o
            stubs=$PACK/sysroot/usr/lib/arm-linux-androideabi/14
            "$BIN/clang" --target=armv7a-linux-androideabi21 -O2 -fno-pic -fno-stack-protector -DLOADER_NO_CRT \
                -D__ANDROID_API__=14 -nostdlib -fuse-ld=lld -no-pie -Wl,--hash-style=sysv -Wl,-dynamic-linker,/system/bin/linker \
                "$ROOT/tools/android-arm/loader.c" "$PACK/host/$ABI/salam_compat.o" "$stubs/libc.so" "$stubs/libdl.so" \
                -o "$OUT/$ABI/loader"
        fi
        "$BIN/clang" --target="${TARGET%[0-9][0-9]}24" -O2 -fPIC -c "$ROOT/tools/android-arm/shim.c" -o "$OUT/$ABI/shim.o"
        export ABI TARGET COMPAT
        for d in basics features data types match switch; do
            for f in "$ROOT/tests/en/$d"/*.salam; do
                # It expects SALAM_OS to be "linux" whenever the Linux flag is on; on Android it is "android".
                [ "$d/${f##*/}" != switch/compile_time_values.salam ] || continue
                # These expect a 64-bit usize.
                case "$ABI:$d/${f##*/}" in
                armeabi-v7a:types/size_type.salam | armeabi-v7a:features/const_u64_high_bit.salam) continue ;;
                esac
                [ ! -f "${f%.salam}.out" ] || [ -f "${f%.salam}.in" ] || echo "$f"
            done
        done | xargs -P "$JOBS" -n 1 sh "$ROOT/tools/bash/android-arm-tests.sh" build-one
        rm -f "$OUT/$ABI"/t/*.h
        n=$(find "$OUT/$ABI/t" -name '*.so' | wc -l)
        m=$(find "$OUT/$ABI/fail" -type f | wc -l)
        echo "android-arm-tests: $ABI: $n built, $m failed"
        [ "$m" = 0 ] || {
            cat "$OUT/$ABI"/fail/*
            failed=1
        }
    done
    exit $failed
fi

[ "$MODE" = run ] || {
    echo "android-arm-tests: unknown mode '$MODE'" >&2
    exit 2
}
OUT=$(cd "$1" && pwd)
ABI=$2
IMG=$3
ROOTFS=$(mktemp -d)
cleanup() {
    for m in proc dev/null dev/zero dev/urandom dev/random system/bin/linker system; do
        umount "$ROOTFS/$m" 2>/dev/null || true
    done
    rm -rf "${ROOTFS:?}/data"
}
trap cleanup EXIT
mkdir -p "$ROOTFS/system" "$ROOTFS/data/tmp" "$ROOTFS/dev" "$ROOTFS/proc"
mount -o loop,ro "$IMG" "$ROOTFS/system"
mount -t proc proc "$ROOTFS/proc"
for n in null zero urandom random; do
    : >"$ROOTFS/dev/$n"
    mount --bind "/dev/$n" "$ROOTFS/dev/$n"
done
cp -R "$OUT/$ABI/." "$ROOTFS/data/"
[ ! -f "$OUT/$ABI/libsalamapp.so" ] || cp "$OUT/$ABI/libsalamapp.so" "$ROOTFS/data/"
chmod 755 "$ROOTFS/data/loader"
QEMU=
if [ "$ABI" = armeabi-v7a ] && command -v qemu-arm-static >/dev/null 2>&1; then
    cp "$(command -v qemu-arm-static)" "$ROOTFS/data/qemu"
    QEMU=/data/qemu
    # The linker of Android 4.0 starts with an empty segment at address 0. The
    # kernel skips it, but qemu counts it and then cannot map the file, so
    # qemu gets a copy with that one program header blanked.
    LD=$ROOTFS/system/bin/linker
    if [ "$(od -An -tu4 -j52 -N4 "$LD" | tr -d ' ')" = 1 ] &&
        [ "$(od -An -tu4 -j68 -N8 "$LD" | tr -s ' ')" = " 0 0" ]; then
        cp "$LD" "$ROOTFS/data/linker"
        printf '\0\0\0\0' | dd of="$ROOTFS/data/linker" bs=1 seek=52 conv=notrunc 2>/dev/null
        chmod 755 "$ROOTFS/data/linker"
        mount --bind "$ROOTFS/data/linker" "$LD"
    fi
fi
# The programs get Android's PATH, which does not have chroot.
CHROOT=$(command -v chroot)
droid() {
    timeout 120 env -i PATH=/system/bin ANDROID_ROOT=/system ANDROID_DATA=/data HOME=/data/tmp TMPDIR=/data/tmp \
        "$CHROOT" "$ROOTFS" $QEMU /data/loader "$@"
}
grep -E '^ro\.build\.version\.(release|sdk)=|^ro\.product\.cpu\.abi=' "$ROOTFS/system/build.prop" || true
bad=0
good=0
if [ -f "$ROOTFS/data/libsalamapp.so" ]; then
    if droid /data/libsalamapp.so --load-only; then
        echo "android-arm-tests: $ABI: the app library loads"
    else
        echo "android-arm-tests: $ABI: the app library does not load" >&2
        bad=1
    fi
fi
for so in "$ROOTFS"/data/t/*.so; do
    name=$(basename "$so" .so)
    want=
    [ ! -f "$ROOTFS/data/t/$name.exit" ] || want=$(tr -d ' \r\n' <"$ROOTFS/data/t/$name.exit")
    rc=0
    # The expected output has stderr in it. Without a .exit file the program may
    # end with any code of its own; 125 and up are load failures and signals.
    droid "/data/t/$name.so" >"$ROOTFS/data/raw" 2>&1 </dev/null || rc=$?
    grep -v '^WARNING: linker: ' "$ROOTFS/data/raw" >"$ROOTFS/data/got" || true
    if [ "$rc" = "${want:-$rc}" ] && { [ -n "$want" ] || [ "$rc" -lt 125 ]; } &&
        [ "$(cat "$ROOTFS/data/got")" = "$(cat "$ROOTFS/data/t/$name.out")" ]; then
        good=$((good + 1))
        continue
    fi
    bad=$((bad + 1))
    echo "FAIL $ABI $name (exit $rc${want:+, want $want})"
    diff "$ROOTFS/data/t/$name.out" "$ROOTFS/data/got" | head -6 || true
done
echo "android-arm-tests: $ABI: $good passed, $bad failed"
[ "$good" -gt 0 ] && [ "$bad" = 0 ]
