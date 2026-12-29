#!/bin/sh
# Runs test programs that tools/bash/native-cross-check.sh staged with
# NATIVE_CROSS_STAGE=<dir> on the machine they were built for (macOS, Windows,
# AArch64 Linux). Each <dir>/<group>/<name>[.exe] runs from the repository
# root, like the cross check runs them, and its output is compared with
# tests/en/<group>/<name>.out, ignoring carriage returns and trailing newlines.
# A name.nontrap.out file is accepted too, as in native-cross-check.sh.
#
# NATIVE_STAGE_SKIP lists group/name patterns that do not apply on this kind
# of machine; NATIVE_CROSS_TIMEOUT is the time each program gets (180 by
# default). NATIVE_STAGE_RUNNER runs each program through a command such as
# wine, to try a stage out away from its machine.
#
# Usage: tools/bash/native-stage-tests.sh <dir>

set -u
GEN_SED='s|(<meta name="generator" content="Salam/)[^"]*"|\1VERSION"|g;/^timeout: the monitored command dumped core$/d;/^Aborted( \(core dumped\))?$/d'
# macOS has no timeout, and the shell that waits for perl reports an abort into
# the output it captures.
GEN_SED="$GEN_SED"';/native-stage-tests\.sh: line [0-9]+: +[0-9]+ (Abort trap: 6|Floating point exception: 8) /d'
DIR=$(cd "$1" && pwd)
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
LIMIT=${NATIVE_CROSS_TIMEOUT:-180}
SKIP=${NATIVE_STAGE_SKIP:-}
RUNNER=${NATIVE_STAGE_RUNNER:-}
ok=0
bad=0
skipped=0
got=$(mktemp)
trap 'rm -f "$got"' EXIT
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
limited() {
    if command -v timeout >/dev/null 2>&1; then
        timeout "$LIMIT" "$@"
    else
        perl -e 'alarm shift; exec @ARGV' "$LIMIT" "$@"
    fi
}
case "$(uname -s)" in
MINGW* | MSYS* | CYGWIN*) host_os=windows ;;
Darwin) host_os=mac ;;
*) host_os=linux ;;
esac
[ "${OS:-}" = "Windows_NT" ] && host_os=windows
# Neither backend installs the fatal signal report on Windows.
if [ "$host_os" = windows ]; then
    GEN_SED="$GEN_SED"';/^salam: fatal signal /d'
fi
case "$(uname -m)" in
x86_64 | amd64) host_arch=x64 ;;
aarch64 | arm64) host_arch=arm64 ;;
i386 | i486 | i586 | i686 | x86) host_arch=x86 ;;
armv6l | armv7l | armv7 | arm) host_arch=arm ;;
*) host_arch=other ;;
esac
for exe in "$DIR"/*/*; do
    [ -f "$exe" ] || continue
    grp=$(basename "$(dirname "$exe")")
    name=$(basename "$exe" .exe)
    id=$grp/$name
    exp=$ROOT/tests/en/$id.out
    [ -f "$exp" ] || continue
    for variant in "$ROOT/tests/en/$id.$host_os.$host_arch.out" "$ROOT/tests/en/$id.$host_os.out"; do
        if [ -f "$variant" ]; then
            exp=$variant
            break
        fi
    done
    if skip_of "$id"; then
        skipped=$((skipped + 1))
        continue
    fi
    chmod +x "$exe" 2>/dev/null
    # shellcheck disable=SC2086
    if [ "$grp" = llvm ]; then
        # shellcheck disable=SC3045
        (
            cd "$ROOT" && ulimit -c 0 2>/dev/null
            limited $RUNNER "$exe" </dev/null >"$got" 2>/dev/null
        )
    else
        # shellcheck disable=SC3045
        (
            cd "$ROOT" && ulimit -c 0 2>/dev/null
            limited $RUNNER "$exe" </dev/null >"$got" 2>&1
        )
    fi
    rc=$?
    out=$(tr -d '\r' <"$got" | sed -E "$GEN_SED")
    alt=$ROOT/tests/en/$id.nontrap.out
    if [ "$out" = "$(tr -d '\r' <"$exp" | sed -E "$GEN_SED")" ] ||
        { [ -f "$alt" ] && [ "$out" = "$(tr -d '\r' <"$alt" | sed -E "$GEN_SED")" ]; }; then
        ok=$((ok + 1))
    else
        echo "DIFF $id (exit $rc)"
        tr -d '\r' <"$got" | sed -E "$GEN_SED" | diff "$exp" - | head -30
        bad=$((bad + 1))
    fi
done
echo "native staged tests: $ok ok, $bad differ, $skipped skipped"
[ "$bad" -eq 0 ] && [ "$ok" -gt 0 ]
