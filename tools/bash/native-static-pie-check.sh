#!/bin/sh
# Checks static-PIE output of the built-in linker: the executable must be ET_DYN
# with PT_DYNAMIC, no PT_INTERP and no DT_NEEDED, and (when a runner is given)
# must run and print the expected line.
#
# Usage: SALAM_MUSL_SYSROOT=<musl sysroot with rcrt1.o> \
#        tools/bash/native-static-pie-check.sh <salam> <x86_64|aarch64> [runner]
#   Use `env` as the runner for a target the host runs directly. Without a
#   runner only the ELF structure is checked.

set -u
SALAM=$1
case "$SALAM" in /*) ;; */*) SALAM="$(pwd)/$SALAM" ;; esac
ARCH=$2
RUNNER=${3:-}
SR=${SALAM_MUSL_SYSROOT:?set SALAM_MUSL_SYSROOT}
if [ ! -f "$SR/rcrt1.o" ]; then
    echo "native static-pie check: $SR has no rcrt1.o, skipped"
    exit 0
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work" || exit 1
printf 'func main:\n    println "static pie ok"\nend\n' >hello.salam
if ! "$SALAM" build hello.salam --backend=native --target="$ARCH-linux-musl" \
    --static-pie --output=hello >build.log 2>&1; then
    cat build.log
    echo "FAIL: build"
    exit 1
fi
hdr=$(llvm-readelf -h -l -d hello 2>&1)
fail=0
echo "$hdr" | grep -q "Type:.*DYN" || { echo "FAIL: not ET_DYN"; fail=1; }
echo "$hdr" | grep -q "DYNAMIC" || { echo "FAIL: no PT_DYNAMIC"; fail=1; }
echo "$hdr" | grep -q "INTERP" && { echo "FAIL: has PT_INTERP"; fail=1; }
echo "$hdr" | grep -q "NEEDED" && { echo "FAIL: has DT_NEEDED"; fail=1; }
if [ -n "$RUNNER" ]; then
    out=$($RUNNER ./hello 2>&1)
    [ "$out" = "static pie ok" ] || { echo "FAIL: output '$out'"; fail=1; }
fi
[ "$fail" = 0 ] && echo "native static-pie check ($ARCH): ok"
exit "$fail"
