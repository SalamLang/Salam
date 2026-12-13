#!/bin/sh

set -u

SALAM_BIN="${1:-}"
BACKEND="${2:-}"
[ -n "$SALAM_BIN" ] && [ -n "$BACKEND" ] || {
    cat >&2 <<'USAGE'
usage: backend-sweep.sh <salam-binary> <exec|js|llvm|native> [sections...]

Runs test programs on a backend other than the C one and compares their
output with the .out file the C backend is held to. run-tests.sh gives almost
every section a C build and only runs the interpreter for exec/ and the JS
backend for js/, so most tests never execute anywhere else; this is how to
cover that gap.

Default sections: general features basics types switch match data
    editor-selected interop stdlib

Each line is one of:

    AGREE            output matched the .out file
    DIVERGE          it ran and printed something else
    DIVERGE-TIMEOUT  it did not finish; output is whatever it flushed
    DIVERGE-EXIT     it exited with something other than its .exit file says
    SKIP-NOEXP       no .out file to compare against
    SKIP-FAIL        the backend could not build or emit it at all

Each test gets the flags its comment lines ask for, and the llvm and native
backends build it by relative path, so a trap or panic names its source line
the way the .out file spells it.

Output is compared exactly the way run-tests.sh compares it, so that a pass
here means the same thing a pass there does. A non-zero exit is not by itself
a failure unless the test has a .exit file, as in the runner.

A DIVERGE is not automatically a bug: the JS backend has no 64-bit integers,
sockets, sqlite or FFI, and the interpreter refuses variadic externs and is
far slower, so check the cause before reporting one.

Every DIVERGE the default sections produce under 'exec' as of 2026-10-05 was
checked, and none of them is an interpreter bug:

    interop/ffi_libm is a variadic extern, which it refuses with a clear
    error, and interop/redis_demo (en and fa) wants a live redis server.

    general/websocket_wss_loopback fails because std/tls enforces a 10s
    handshake read deadline (HANDSHAKE_READ_TIMEOUT_MS in std/tls/record)
    and the interpreted crypto needs about 75s a side, so the peer tears the
    connection down mid-handshake. The ssl/ section, which is not in the
    default set, fails the same way, and stdlib/tls_selftest runs the same
    crypto into the sweep timeout.

    stdlib/nn_transformer_demo is interpreted matmul meeting that timeout.

    stdlib/ssh_selftest exhausts memory in interpreted SSH crypto, so give
    it a 'ulimit -v' rather than letting the OOM killer choose a victim.

Under 'llvm' every section was swept on 2026-10-05 and the backend came out
clean: 681 agree over the default sections and 259 more over interop,
editor-selected and stdlib, with no divergence except interop/redis_demo.
Nothing there needs re-checking unless codegen changes.

'native' builds with the x86-64 machine-code backend (compiler/nativegen),
which takes the same IR as 'llvm' and writes the object itself, so a
DIVERGE there that 'llvm' does not show is a nativegen bug.

Under 'js' the same sections give about 100 DIVERGEs, and all of them were
triaged on 2026-10-05 without finding a bug. 74 print nothing where output
was expected and 15 throw, which is the program bailing out of a feature js
does not have (FFI, sockets, sqlite, threads, channels, atomics). Of the 14
that print a *different* value, 11 are the 2^53 limit on integers (u64 max
comes out as 18446744073709552000), one is 'v.cap()' because a js array has
no capacity separate from its length, one is a load through a raw
mem.Allocate pointer, and one is fa/general/condcomp_js_defined, which is
correct: SALAM_JS really is defined on this backend and the .out file holds
the native answer.

USAGE
    exit 2
}
case "$SALAM_BIN" in /* | [A-Za-z]:*) ;; *) SALAM_BIN="$(pwd)/$SALAM_BIN" ;; esac
[ -x "$SALAM_BIN" ] || {
    echo "backend-sweep: '$SALAM_BIN' is not executable" >&2
    exit 2
}
case "$BACKEND" in
exec | js | llvm | native) ;;
*)
    echo "backend-sweep: backend must be exec, js, llvm or native" >&2
    exit 2
    ;;
esac

ROOT=$(pwd)
[ -d "$ROOT/tests" ] || {
    echo "backend-sweep: run this from the repository root" >&2
    exit 2
}
if [ -z "${SALAM_STD:-}" ] && [ -d "$ROOT/std" ]; then
    SALAM_STD="$ROOT/std"
    export SALAM_STD
fi

shift 2
SECTIONS="$*"
[ -n "$SECTIONS" ] ||
    SECTIONS="general features basics types switch match data editor-selected interop stdlib"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/salam-sweep.XXXXXX") || exit 2
trap 'rm -rf "$WORK"' EXIT INT TERM
ln -s "$ROOT/tests" "$WORK/tests"
ln -s "$ROOT/editor" "$WORK/editor"

# Must match tools/bash/run-tests.sh: the expectation files are named after
# its spellings ('mac', 'x64'), not uname's.
case "$(uname -s 2>/dev/null)" in
Linux) HOST_OS=linux ;;
Darwin) HOST_OS=mac ;;
MINGW* | MSYS* | CYGWIN*) HOST_OS=windows ;;
*) HOST_OS="" ;;
esac
[ "${OS:-}" = "Windows_NT" ] && HOST_OS=windows
case "$(uname -m 2>/dev/null)" in
x86_64 | amd64) HOST_ARCH=x64 ;;
aarch64 | arm64) HOST_ARCH=arm64 ;;
i386 | i486 | i586 | i686 | x86) HOST_ARCH=x86 ;;
armv6l | armv7l | armv7 | arm) HOST_ARCH=arm ;;
*) HOST_ARCH="" ;;
esac

pick_expect() {
    if [ -n "$HOST_OS" ] && [ -n "$HOST_ARCH" ] && [ -f "$1.$HOST_OS.$HOST_ARCH.out" ]; then
        printf '%s\n' "$1.$HOST_OS.$HOST_ARCH.out"
    elif [ -n "$HOST_OS" ] && [ -f "$1.$HOST_OS.out" ]; then
        printf '%s\n' "$1.$HOST_OS.out"
    else
        printf '%s\n' "$1.out"
    fi
}

agree=0
diverge=0
skipped=0

for section in $SECTIONS; do
    for lang in en fa; do
        dir="tests/$lang/$section"
        [ -d "$dir" ] || continue
        for f in "$dir"/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            case "$name" in _*) continue ;; esac
            exp=$(pick_expect "$dir/$name")
            if [ ! -f "$exp" ]; then
                echo "SKIP-NOEXP $f"
                skipped=$((skipped + 1))
                continue
            fi
            defs=$(sh "$ROOT/tools/bash/native-test-flags.sh" "$f")
            want=$(tr -d '\r' <"$exp")
            got=""
            ok=1
            rc=0
            case "$BACKEND" in
            exec)
                interp=--backend=vm
                [ "${SALAM_VM:-}" = 0 ] && interp=--backend=tree
                exec 3>&2 2>/dev/null
                # shellcheck disable=SC2086
                (timeout "${SALAM_SWEEP_TIMEOUT:-150}" "$SALAM_BIN" run "$ROOT/$f" "$interp" $defs \
                    --no-color --log-level=error --lang="$lang" </dev/null 2>&1 3>&-) >"$WORK/run.out"
                rc=$?
                exec 2>&3 3>&-
                got=$(tr -d '\r' <"$WORK/run.out" | sed -E 's/^\[[^]]*\]\[DRIVER\]\[ERROR\] //')
                ;;
            js)
                # shellcheck disable=SC2086
                if (cd "$WORK" && timeout "${SALAM_SWEEP_TIMEOUT:-150}" "$SALAM_BIN" build "$ROOT/$f" --platform=js $defs \
                    --output=sweep.js --no-color --log-level=error --lang="$lang") >/dev/null 2>&1; then
                    (cd "$ROOT" && timeout 90 node "$WORK/sweep.js" </dev/null) >"$WORK/run.out" 2>&1
                    rc=$?
                    got=$(tr -d '\r' <"$WORK/run.out")
                else
                    ok=0
                fi
                ;;
            llvm | native)
                if [ -f "$dir/$name.c" ]; then
                    mkdir -p "$WORK/clib"
                    ${CC:-cc} -c "$dir/$name.c" -o "$WORK/clib/$name.o" >/dev/null 2>&1 &&
                        ar rcs "$WORK/clib/lib$name.a" "$WORK/clib/$name.o" >/dev/null 2>&1
                    defs="$defs --libpath=$WORK/clib"
                fi
                # shellcheck disable=SC2086
                if (cd "$WORK" && timeout "${SALAM_SWEEP_TIMEOUT:-200}" "$SALAM_BIN" build "$f" $defs \
                    --backend="$BACKEND" --output=sweep.exe --no-color --log-level=error --lang="$lang") >/dev/null 2>&1 &&
                    [ -x "$WORK/sweep.exe" ]; then
                    exec 3>&2 2>/dev/null
                    (cd "$ROOT" && timeout 90 "$WORK/sweep.exe" </dev/null 2>&1 3>&-) >"$WORK/run.out"
                    rc=$?
                    exec 2>&3 3>&-
                    got=$(tr -d '\r' <"$WORK/run.out")
                else
                    ok=0
                fi
                rm -f "$WORK/sweep.exe"
                ;;
            esac
            got=$(printf '%s' "$got" | sed -E 's|(<meta name="generator" content="Salam/)[^"]*"|\1VERSION"|g;/^timeout: the monitored command dumped core$/d;/^Aborted( \(core dumped\))?$/d')
            if [ "$ok" -eq 0 ]; then
                echo "SKIP-FAIL $f"
                skipped=$((skipped + 1))
            elif [ "$rc" -eq 124 ]; then
                echo "DIVERGE-TIMEOUT $f"
                diverge=$((diverge + 1))
            elif [ -f "$dir/$name.exit" ] && [ "$BACKEND" != js ] && [ "$rc" != "$(tr -d '\r\n' <"$dir/$name.exit")" ]; then
                echo "DIVERGE-EXIT $f (exit $rc)"
                diverge=$((diverge + 1))
            elif [ "$got" = "$want" ]; then
                echo "AGREE $f"
                agree=$((agree + 1))
            else
                echo "DIVERGE $f"
                diverge=$((diverge + 1))
            fi
        done
    done
done

echo "----------------------------------------"
echo "RESULT ($BACKEND): $agree agree, $diverge diverge, $skipped skipped"
[ "$diverge" -eq 0 ]
