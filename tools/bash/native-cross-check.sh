#!/bin/sh
# Builds tests with --backend=native for another target and runs them under an
# emulator, comparing the output with the .out files.
#
# The executable is linked by the built-in linker against a musl sysroot (set
# SALAM_MUSL_SYSROOT, or let tools/bash/fetch-musl-sysroots.sh fill the
# cache). Tests run from the repository root, since several read fixtures by
# relative path. Output is compared the way run-tests.sh compares it, ignoring
# trailing newlines.
#
# stdlib/jit_demo, stdlib/jit_calls_demo and stdlib/dl_float_demo need dlopen, which a static musl program cannot do.
# stdlib/gui_tray, the stdlib/gui_window_* tests, stdlib/net_wifi and stdlib/os_secret link X11, gio or libdl,
# which have no static archive in the musl sysroot. So do match/qualified_names, the stdlib/ai_ort,
# stdlib/gui_drop, stdlib/gui_notify, stdlib/gui_notify_bus, stdlib/net_sane_*, stdlib/net_wifi_access and stdlib/pdf_page tests.
# stdlib/libc_env_threads sets and reads the environment from several threads, which musl does not lock.
# The stdlib/device_*_linux tests use Linux calls and are skipped for Windows and Apple targets.
# The stdlib/gui_device* and stdlib/device_* tests open system libraries with dlopen.
# A test with a name.linux.out or name.windows.out file uses it instead of name.out on that system.
# A name.nontrap.out file is also accepted: it is what the test prints where integer division by zero
# does not trap, so the program reports it itself (AArch64, RISC-V, LoongArch).
# A test with a name.alsa file needs the Linux sound library and is skipped for other systems.
# stdlib/os_api is skipped under qemu, which prints a message when the forked child aborts.
# Each test gets the flags its comment lines ask for
# (tools/bash/native-test-flags.sh). Programs are built with --release, except
# where the expected output is that of a development build: a trap or a panic
# that names its source line, or one of the tests checked_of lists. They are
# built from the repository root by relative path, so those lines match on the
# machine a staged program later runs on.
#
# Some tests cannot pass on a cross target and are skipped: they need a
# database library, stdlib/net_udprelay needs POSIX pipes,
# general/condcomp_unused_arch prints other values on riscv64, and on 32-bit targets a few assume a
# 64-bit usize or declare C's int-returning abs() as i64, set file times through a 64-bit timeval, or allocate over a gigabyte. stdlib/os_platform_demo
# runs a different number of assertions per architecture, so its .out only
# matches on x86-64. NATIVE_CROSS_SKIP replaces the list.
#
# A test with a C file next to it (name.c beside name.salam) links that file as
# the static library lib<name>.a, compiled for the target with clang and
# archived with llvm-ar (NATIVE_CROSS_CC and NATIVE_CROSS_AR override them); it
# is skipped when either tool is missing.
#
# Each program gets NATIVE_CROSS_TIMEOUT seconds (180 by default); the larger
# tensor and nn demos take over a minute under qemu. NATIVE_CROSS_FLAGS adds
# build flags, such as --icf.
#
# With NATIVE_CROSS_STAGE=<dir> the programs are only built: each lands in
# <dir>/<group>/<name> (with .exe for Windows targets), for
# tools/bash/native-stage-tests.sh to run on a machine of the target's kind
# (macOS, Windows, AArch64 Linux). The runner argument is then ignored.
#
# Usage: tools/bash/native-cross-check.sh <salam> <triple> <runner> [group|group/name...]
#   e.g. tools/bash/native-cross-check.sh ./salam aarch64-linux-musl qemu-aarch64 basics general interop/ffi_libm
#   Use `env` as the runner for a target the host runs directly (i686).

set -u
GEN_SED='s|(<meta name="generator" content="Salam/)[^"]*"|\1VERSION"|g;/^timeout: the monitored command dumped core$/d;/^Aborted( \(core dumped\))?$/d;/^qemu: uncaught target signal/d'
SALAM=$1
case "$SALAM" in /*) ;; */*) SALAM="$(pwd)/$SALAM" ;; esac
TRIPLE=$2
RUNNER=$3
shift 3
TEST_GROUPS=${*:-basics features types data games match switch llvm general stdlib}
DEFAULT_SKIP="general/dbfile general/dbparams general/dbtest general/linkkind general/sqlite_* stdlib/db_extra stdlib/gpu_compute
llvm/ll_div_zero_runtime llvm/ll_mod_zero_compound llvm/ll_str_oom general/oom_* stdlib/os_platform_demo"
case "$TRIPLE" in
i686* | i386* | arm-* | armv7*) DEFAULT_SKIP="$DEFAULT_SKIP types/size_type llvm/size_type llvm/int_to_ptr_sign general/extern_builtin_protos general/extern_int128
    features/const_u64_high_bit general/usize_const_fold stdlib/vector_reserve_large stdlib/sevenzip_no_limit stdlib/vector_count_limit
    stdlib/archive_tar stdlib/rar_file_more stdlib/rar_links_demo stdlib/sevenzip_create stdlib/sevenzip_extract" ;;
esac
case "$TRIPLE" in
*windows*) DEFAULT_SKIP="$DEFAULT_SKIP general/extern_builtin_protos general/extern_int128 stdlib/net_udprelay
stdlib/device_*_linux stdlib/device_screen_capture" ;;
*apple*) DEFAULT_SKIP="$DEFAULT_SKIP stdlib/device_*_linux" ;;
esac
case "$TRIPLE" in
*musl*) DEFAULT_SKIP="$DEFAULT_SKIP stdlib/jit_demo stdlib/jit_calls_demo stdlib/dl_float_demo stdlib/net_wifi stdlib/gui_tray
stdlib/gui_window_* stdlib/os_secret stdlib/gui_device* stdlib/device_* match/qualified_names
stdlib/ai_ort stdlib/ai_ort_threads stdlib/gui_drop stdlib/gui_notify stdlib/gui_notify_bus stdlib/net_sane_* stdlib/net_wifi_access
stdlib/pdf_page stdlib/libc_env_threads" ;;
esac
case "$TRIPLE" in
riscv64*) DEFAULT_SKIP="$DEFAULT_SKIP general/condcomp_unused_arch" ;;
esac
case "$RUNNER" in
qemu*) DEFAULT_SKIP="$DEFAULT_SKIP stdlib/os_api stdlib/transport_accept stdlib/httpproxy_proxy stdlib/doh_h2" ;;
esac
SKIP=${NATIVE_CROSS_SKIP-$DEFAULT_SKIP}
STAGE=${NATIVE_CROSS_STAGE:-}
EXT=
SYS=linux
case "$TRIPLE" in
*windows*)
    EXT=.exe
    SYS=windows
    ;;
*apple* | *darwin* | *macos*) SYS=mac ;;
esac
if [ -n "$STAGE" ]; then
    mkdir -p "$STAGE"
    STAGE=$(cd "$STAGE" && pwd)
fi
LIMIT=${NATIVE_CROSS_TIMEOUT:-180}
XCC=${NATIVE_CROSS_CC:-clang}
XAR=${NATIVE_CROSS_AR:-llvm-ar}
XMARCH=
case "$TRIPLE" in riscv64*) XMARCH=-march=rv64gc ;; esac
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
ln -s "$ROOT/tests" "$work/tests"
ln -s "$ROOT/editor" "$work/editor"
ok=0
bad=0
skipped=0
checked_of() {
    case "$1" in
    general/enum_cast_large_enum | general/enum_cast_range_panic | general/enum_cast_wide_panic) return 0 ;;
    general/panic_flushes_output | general/slice_bounds_empty_array | general/slice_bounds_runtime) return 0 ;;
    general/slice_of_slice_bounds | general/slice_param_index_oob | llvm/enum_cast_range_panic) return 0 ;;
    esac
    return 1
}

skip_of() {
    set -f
    for pat in $SKIP; do
        # shellcheck disable=SC2254
        case "$1" in $pat)
            set +f
            return 0
            ;;
        esac
    done
    set +f
    return 1
}
for spec in $TEST_GROUPS; do
    case "$spec" in
    */*) set -- "$ROOT/tests/en/$spec.salam" ;;
    *) set -- "$ROOT"/tests/en/"$spec"/*.salam ;;
    esac
    for f in "$@"; do
        exp=${f%.salam}.out
        [ -f "$exp" ] || continue
        [ ! -f "${f%.salam}.$SYS.out" ] || exp=${f%.salam}.$SYS.out
        grp=$(basename "$(dirname "$f")")
        id=$grp/$(basename "$f" .salam)
        if skip_of "$id" || { [ "$SYS" != linux ] && [ -f "${f%.salam}.alsa" ]; }; then
            skipped=$((skipped + 1))
            continue
        fi
        libarg=
        if [ -f "${f%.salam}.c" ]; then
            if ! command -v "$XCC" >/dev/null 2>&1 || ! command -v "$XAR" >/dev/null 2>&1; then
                echo "SKIP $id (its C helper needs $XCC and $XAR)"
                skipped=$((skipped + 1))
                continue
            fi
            rm -rf "$work/clib"
            mkdir -p "$work/clib"
            # shellcheck disable=SC2086
            if ! "$XCC" --target="$TRIPLE" $XMARCH -O2 -ffreestanding -fno-stack-protector -c "${f%.salam}.c" \
                -o "$work/clib/helper.o" >"$work/build.log" 2>&1 ||
                ! "$XAR" rcs "$work/clib/lib$(basename "$f" .salam).a" "$work/clib/helper.o" >>"$work/build.log" 2>&1; then
                echo "BUILDFAIL $id (C helper)"
                head -3 "$work/build.log"
                bad=$((bad + 1))
                continue
            fi
            libarg=--libpath=$work/clib
        fi
        exe=$work/t$EXT
        rm -f "$exe"
        # shellcheck disable=SC2086
        relflag=--release
        if checked_of "$id" || grep -q ' at tests/' "$exp"; then
            relflag=
        fi
        testflags=$(sh "$ROOT/tools/bash/native-test-flags.sh" "$f")
        # shellcheck disable=SC2086
        if ! (cd "$work" && "$SALAM" build "tests/en/$id.salam" --backend=native ${relflag:+"$relflag"} --target="$TRIPLE" \
            --output="$exe" --log-level=error ${libarg:+"$libarg"} $testflags ${NATIVE_CROSS_FLAGS:-} >"$work/build.log" 2>&1); then
            echo "BUILDFAIL $id"
            head -3 "$work/build.log"
            bad=$((bad + 1))
            continue
        fi
        if [ -n "$STAGE" ]; then
            mkdir -p "$STAGE/$grp"
            if cp "$exe" "$STAGE/$id$EXT"; then
                ok=$((ok + 1))
            else
                echo "STAGEFAIL $id"
                bad=$((bad + 1))
            fi
            continue
        fi
        if [ "$grp" = llvm ]; then
            # shellcheck disable=SC3045
            (
                cd "$ROOT" && ulimit -c 0 2>/dev/null
                timeout "$LIMIT" $RUNNER "$exe" </dev/null >"$work/got" 2>/dev/null
            )
        else
            # shellcheck disable=SC3045
            (
                cd "$ROOT" && ulimit -c 0 2>/dev/null
                timeout "$LIMIT" $RUNNER "$exe" </dev/null >"$work/got" 2>&1
            )
        fi
        rc=$?
        out=$(tr -d '\r' <"$work/got" | sed -E "$GEN_SED")
        alt=${f%.salam}.nontrap.out
        if [ "$out" = "$(tr -d '\r' <"$exp")" ] ||
            { [ -f "$alt" ] && [ "$out" = "$(tr -d '\r' <"$alt")" ]; }; then
            ok=$((ok + 1))
        else
            echo "DIFF $id (exit $rc)"
            tr -d '\r' <"$work/got" | sed -E "$GEN_SED" | diff "$exp" - | head -20
            bad=$((bad + 1))
        fi
    done
done
if [ -n "$STAGE" ]; then
    echo "native cross stage ($TRIPLE): $ok staged in $STAGE, $bad failed to build, $skipped skipped"
    [ "$bad" -eq 0 ]
    exit
fi
echo "native cross check ($TRIPLE): $ok ok, $bad differ, $skipped skipped"
[ "$bad" -eq 0 ]
