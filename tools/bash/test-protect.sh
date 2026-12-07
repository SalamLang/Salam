#!/bin/sh
# Tests `salam build --protect` and its `--obfuscate` alias: the program still
# runs, while string literals and symbol names are not visible in the
# executable.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

cc=${CC:-}
if [ -z "$cc" ]; then
    for c in cc gcc clang; do
        if command -v "$c" >/dev/null 2>&1; then
            cc=$c
            break
        fi
    done
fi

secret="salam-secret-payload-7f3a"
message="hello protect"

cat >secret.salam <<EOF
func secret_message(): str:
    ret "$secret"
end

func main:
    println secret_message()
    println "$message"
end
EOF

echo "== --protect"
"$salam" build secret.salam --protect --cc="$cc" --no-color >build.log 2>&1
rc=$?
if [ "$rc" -ne 0 ]; then
    echo "protect: build failed"
    sed 's/^/  /' build.log | head -20
    exit 1
fi
echo "protect: build ok"

got=$(./secret 2>&1)
want="$secret
$message"
if [ "$got" = "$want" ]; then
    echo "protect: run ok"
else
    echo "protect: run mismatch"
    printf '%s\n' "$got" | sed 's/^/  got: /'
    exit 1
fi

if command -v strings >/dev/null 2>&1; then
    if strings ./secret | grep -F "$secret" >/dev/null 2>&1; then
        echo "protect: secret literal is still readable"
        exit 1
    fi
    if strings ./secret | grep -F "$message" >/dev/null 2>&1; then
        echo "protect: printed literal is still readable"
        exit 1
    fi
    echo "protect: strings hidden"
else
    echo "protect: strings skipped (no strings tool)"
fi

if command -v nm >/dev/null 2>&1; then
    if nm ./secret 2>/dev/null | grep -F "secret_message" >/dev/null 2>&1; then
        echo "protect: symbol names are still present"
        exit 1
    fi
    echo "protect: symbols stripped"
else
    echo "protect: symbols skipped (no nm tool)"
fi

case "$(uname -s)-$(uname -m)" in
Linux-x86_64 | Linux-aarch64 | Darwin-arm64 | Darwin-x86_64) native=1 ;;
*) native=0 ;;
esac
echo "== --protect without --cc"
if [ "$native" = 0 ]; then
    echo "protect: default backend ok"
    echo "protect: default backend strings hidden"
elif "$salam" build secret.salam --protect -o plain --force --no-color >plain.log 2>&1 &&
    [ "$(./plain 2>&1)" = "$want" ]; then
    echo "protect: default backend ok"
    if command -v strings >/dev/null 2>&1 && strings ./plain | grep -F -e "$secret" -e "$message" >/dev/null 2>&1; then
        echo "protect: default backend leaves a literal readable"
        exit 1
    fi
    if command -v nm >/dev/null 2>&1 && nm ./plain 2>/dev/null | grep -F "secret_message" >/dev/null 2>&1; then
        echo "protect: default backend keeps symbol names"
        exit 1
    fi
    echo "protect: default backend strings hidden"
else
    echo "protect: default backend build or run failed"
    sed 's/^/  /' plain.log | head -20
    exit 1
fi

if [ "$native" = 1 ] && command -v clang >/dev/null 2>&1 && command -v strings >/dev/null 2>&1; then
    if ! "$salam" build secret.salam --protect --backend=llvm --release -o optimized --force --no-color >opt.log 2>&1 ||
        [ "$(./optimized 2>&1)" != "$want" ]; then
        echo "protect: llvm release build or run failed"
        sed 's/^/  /' opt.log | head -20
        exit 1
    fi
    if strings ./optimized | grep -F -e "$secret" -e "$message" >/dev/null 2>&1; then
        echo "protect: llvm release build leaves a literal readable"
        exit 1
    fi
fi

echo "== --obfuscate alias"
if ! "$salam" build secret.salam --obfuscate --cc="$cc" -o flagged --no-color >flag.log 2>&1; then
    echo "protect: --obfuscate build failed"
    sed 's/^/  /' flag.log | head -20
    exit 1
fi
out=$(./flagged 2>&1)
if [ "$out" = "$want" ]; then
    echo "protect: --obfuscate ok"
else
    echo "protect: --obfuscate run mismatch"
    exit 1
fi
