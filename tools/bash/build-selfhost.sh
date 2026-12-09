#!/bin/sh
# Builds the self-hosted compiler: compiler/main.salam, compiled by a seed
# salam, producing a salam binary.
#
# This is what replaced `make -C c`. The seed is an already-built compiler -
# in CI, the released binary .github/actions/setup-salam installs; locally,
# whatever `salam` is on PATH. It has to be SEED_MIN (0.3.1) or newer, since
# older releases cannot resolve compiler/'s `../` imports.
#
# For a three-stage bootstrap with a fixpoint check, use
# compiler/tools/bash/bootstrap.sh instead. This is the one-stage version, for
# jobs that just need a working compiler.
#
# Usage:
#   tools/bash/build-selfhost.sh [--output FILE] [--seed PROG] [--llvm DIR]
#                                [--embed DIR] [--seed-is-builder]
#                                [-- <extra salam build args>]
#
# --seed-is-builder skips the intermediate C-backend stage when the seed was
# already built from this checkout for the target, so an embedded build needs
# one compile instead of two (a large saving inside QEMU).
#
# Env:
#   SALAM_SEED             same as --seed
#   SALAM_REQUIRE_CLEAN    1 fails the build when git status is not empty
#   SALAM_OFFICIAL_BUILD   release or nightly, shown by `salam version`

set -eu

OUT=$(pwd)/salam
SEED=${SALAM_SEED:-}
LLVM_DIR=
EMBED_DIR=
SEED_IS_BUILDER=0
EXTRA=

while [ $# -gt 0 ]; do
    case $1 in
    --seed-is-builder)
        SEED_IS_BUILDER=1
        shift
        ;;
    --output=*)
        OUT=${1#*=}
        shift
        ;;
    --seed=*)
        SEED=${1#*=}
        shift
        ;;
    --llvm=*)
        LLVM_DIR=${1#*=}
        shift
        ;;
    --embed=*)
        EMBED_DIR=${1#*=}
        shift
        ;;
    --output)
        OUT=$2
        shift 2
        ;;
    --seed)
        SEED=$2
        shift 2
        ;;
    --llvm)
        LLVM_DIR=$2
        shift 2
        ;;
    --embed)
        EMBED_DIR=$2
        shift 2
        ;;
    --)
        shift
        EXTRA="$*"
        break
        ;;
    -h | --help)
        sed -n '2,27p' "$0"
        exit 0
        ;;
    *)
        echo "unknown argument: $1" >&2
        exit 2
        ;;
    esac
done

if [ -z "$SEED" ]; then
    SEED=$(command -v salam 2>/dev/null || true)
fi
[ -n "$SEED" ] || {
    echo "error: no seed compiler on PATH." >&2
    echo "  The compiler is written in Salam, so building it needs a Salam." >&2
    echo "  Install a released one:  sh install.sh" >&2
    echo "  Or point at one:         --seed /path/to/salam  (or \$SALAM_SEED)" >&2
    echo "  In CI:                   uses: ./.github/actions/setup-salam" >&2
    exit 1
}

ROOT=$(cd "$(dirname "$0")/../.." && pwd)

# The stage 1 compiler is run by this path, so a bare name must not go to PATH.
case $OUT in
/* | [A-Za-z]:*) ;;
*) OUT=$(pwd)/$OUT ;;
esac

export SALAM_STD="$ROOT/std"

set --

[ -n "$LLVM_DIR" ] && set -- "$@" -DSALAM_HAVE_LLVM "--libpath=$LLVM_DIR"
[ -n "$EMBED_DIR" ] && set -- "$@" -DSALAM_HAVE_EMBED "--libpath=$EMBED_DIR"

STAMP_VERSION="$(cat "$ROOT/VERSION" 2>/dev/null || echo 0.0.0-dev)"
STAMP_COMMIT="$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || echo unknown)"
STAMP_DATE="$(git -C "$ROOT" show -s --format=%cI HEAD 2>/dev/null || echo unknown)"
STAMP_DIRTY=
if [ -n "$(git -C "$ROOT" status --porcelain 2>/dev/null)" ]; then
    STAMP_DIRTY=-dirty
fi
set -- "$@" "-dSALAM_VERSION=\"$STAMP_VERSION\"" "-dSALAM_GIT_COMMIT=\"$STAMP_COMMIT\""
set -- "$@" "-dSALAM_GIT_DATE=\"$STAMP_DATE\"" "-dSALAM_GIT_DIRTY=\"$STAMP_DIRTY\""

if [ "${SALAM_REQUIRE_CLEAN:-}" = 1 ]; then
    changes=$(git -C "$ROOT" status --porcelain) || {
        echo "error: SALAM_REQUIRE_CLEAN is set and git status failed in $ROOT" >&2
        exit 1
    }
    if [ -n "$changes" ]; then
        echo "error: SALAM_REQUIRE_CLEAN is set and the source tree is not clean:" >&2
        printf '%s\n' "$changes" >&2
        exit 1
    fi
fi
case ${SALAM_OFFICIAL_BUILD:-} in
release) set -- "$@" -DSALAM_OFFICIAL_RELEASE ;;
nightly) set -- "$@" -DSALAM_OFFICIAL_NIGHTLY ;;
esac

# shellcheck disable=SC2086 # a caller-supplied flag list; splitting is wanted
[ -n "$EXTRA" ] && set -- "$@" $EXTRA

# A seed older than the incremental summary pass needs about 6 GB to analyse
# the compiler, more than a 32-bit process can address, so a 32-bit host runs
# the seed without the ownership checks. The compiler built from this tree has
# outgrown a 32-bit address space too, so a 32-bit host skips them in every stage.
OWN=
if [ "$(getconf LONG_BIT 2>/dev/null)" = 32 ]; then
    OWN=--ownership=off
fi

echo "seed   : $SEED ($("$SEED" version 2>/dev/null | head -1))"
echo "output : $OUT"

if [ -n "$EMBED_DIR" ] && [ "$SEED_IS_BUILDER" = 0 ]; then
    echo "stage 1: a plain compiler, to build the embedded one with"
    "$SEED" build --backend=c "$ROOT/compiler/main.salam" --output="$OUT.stage1" --spelling=off --log-level=warn $OWN
    BUILDER=$OUT.stage1
else
    if [ "$SEED_IS_BUILDER" = 1 ]; then
        echo "seed   : already built from this checkout; skipping stage 1"
    fi
    BUILDER=$SEED
fi

if [ -n "$EMBED_DIR" ] && [ "$(getconf LONG_BIT 2>/dev/null)" != 32 ]; then
    OWN=
fi
# An explicit -O2 keeps the compiler itself on the LLVM or C backend: the
# native backend is only the default of a build that names no optimization.
"$BUILDER" build "$ROOT/compiler/main.salam" --output="$OUT" -O2 "$@" --spelling=off --log-level=warn $OWN
rm -f "$OUT.stage1"

[ -x "$OUT" ] || {
    echo "error: no binary at $OUT after the build" >&2
    exit 1
}
"$OUT" version | head -1
