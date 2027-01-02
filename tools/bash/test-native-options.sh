#!/bin/sh
# Tests that the default build keeps these on the native backend: a package of
# several files, several input files, --entry, --export and --link-object. The
# C backend must honor --link-object too. A release build must keep nested
# struct values intact.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

build() {
    if ! "$salam" "$@" --force --no-color >build.log 2>&1 || grep -q "native backend could not" build.log; then
        echo "failed: salam $*"
        sed 's/^/  /' build.log | head -20
        exit 1
    fi
}

echo "== a package of several files"
mkdir shapes
cat >shapes/shapes.salam <<'EOS'
func main:
    println greet("multi"), total
end
EOS
cat >shapes/text.salam <<'EOS'
mut total := 40 + 2

func greet(who: str): str:
    ret "hello " + who
end
EOS
build build shapes/shapes.salam -o app
./app
"$salam" check shapes/shapes.salam --no-color --log-level=error && echo "check ok"

echo "== --export"
cat >api.salam <<'EOS'
pub func Twice(n: int): int:
    ret n * 2
end

pub func Unused(): int:
    ret 7
end

func main:
    println "main"
end
EOS
cat >host.c <<'EOS'
#include <stdio.h>
int c_twice(int);
int c_unused(void);
int main(void) { printf("%d %d\n", c_twice(21), c_unused()); return 0; }
EOS
build obj api.salam --export=Twice:c_twice --export=Unused:c_unused --protect -o api.o
objcopy --redefine-sym main=salam_main api.o hosted.o && cc host.c hosted.o -o host -lm && ./host
build build api.salam --export=Unused:c_unused -o apiexe
./apiexe

echo "== --link-object"
cat >ext.c <<'EOS'
int ext_answer(void) { return 42; }
EOS
cat >use.salam <<'EOS'
extern:
    func ext_answer(): int
end

func main:
    println ext_answer()
end
EOS
cc -c ext.c -o ext.o
build build use.salam --link-object=ext.o -o used
./used
build build use.salam --backend=c --link-object=ext.o -o usedc
./usedc

echo "== --release struct values"
build build "$root/tests/en/llvm/nested_struct_init.salam" --backend=native --release -o nested
./nested >nested.out && cmp nested.out "$root/tests/en/llvm/nested_struct_init.out" && echo "release ok"

plain() {
    sed -e 's/^\[[^]]*\]\[[A-Z]*\]\[[A-Z]*\] //'
}

echo "== several input files"
"$salam" build use.salam api.salam --backend=native --no-color 2>&1 | plain

mkdir several
cd several || exit 1
cat >util.salam <<'EOS'
package util

pub func Twice(n: int): int:
    ret n * 2
end
EOS
cat >main.salam <<'EOS'
include util "util.salam"

func main:
    println "included", util.Twice(21)
end
EOS
build build main.salam util.salam --backend=native -o direct
./direct
build build main.salam util.salam --log-level=info -o auto
if ! grep -qE "built-in link( \(Salam libc\))?:" build.log || grep -q -e "-> main\.c" build.log; then
    echo "not built natively"
fi
./auto

cat >loose.salam <<'EOS'
package loose

pub func Seven(): int:
    ret 7
end
EOS
"$salam" build main.salam loose.salam --backend=native --force --no-color 2>&1 | plain
build build main.salam loose.salam -o unreached
./unreached

cat >helper.salam <<'EOS'
package helper

pub func Nine(): int:
    ret 9
end
EOS
cat >second.salam <<'EOS'
func main:
    println "entry in the second file"
end
EOS
build build helper.salam second.salam -o later
./later

mkdir shapes
cat >shapes/shapes.salam <<'EOS'
func main:
    println greet()
end
EOS
cat >shapes/text.salam <<'EOS'
func greet(): str:
    ret "hi"
end
EOS
if "$salam" build shapes/shapes.salam shapes/text.salam --force --no-color >build.log 2>&1; then
    echo "a sibling listed again was accepted"
else
    echo "sibling listed again rejected"
fi

cat >broken.salam <<'EOS'
package broken

pub func Bad(): int:
    ret missing
end
EOS
mkdir -p rooted/lib
cp util.salam rooted/lib/util.salam
cat >rooted/main.salam <<'EOS'
include util "@/lib/util.salam"

func main:
    println "rooted", util.Twice(4)
end
EOS
build build rooted/main.salam rooted/lib/util.salam --backend=native -o atroot
./atroot

printf 'func main:\n    println (\nend\n' >syntax.salam
if "$salam" build syntax.salam util.salam --backend=native --force --no-color >build.log 2>&1 ||
    grep -q "several input files" build.log || ! grep -q "^error" build.log; then
    echo "a syntax error was not reported"
else
    echo "syntax error reported"
fi

if "$salam" build main.salam broken.salam --force --no-color >build.log 2>&1; then
    echo "a broken extra file was accepted"
else
    echo "broken extra file rejected"
fi
if "$salam" check main.salam broken.salam --no-color >build.log 2>&1; then
    echo "check accepted a broken extra file"
else
    echo "check rejected a broken extra file"
fi

echo "== --entry and --linker-script on a hosted target"
"$salam" build main.salam --entry=_start --linker-script=none.ld --force -o hosted --no-color 2>&1 | grep -v "^\["
./hosted
"$salam" build main.salam --backend=native --entry=_start --force -o hostednative --no-color 2>&1 | grep -v "^\["
./hostednative
"$salam" llvm main.salam --entry=_start -o hosted.ll --no-color >build.log 2>&1 || echo "salam llvm failed"
grep -v "^\[" build.log

echo "== AES instructions in LLVM output for x86-64"
"$salam" llvm "$root/tools/bench/aes_gcm_hw.salam" --target=x86_64-linux-gnu -o aes.ll --no-color >build.log 2>&1 || echo "salam llvm failed"
grep -q 'asm "pclmulqdq' aes.ll && grep -q 'asm "aesenc ' aes.ll && echo "instructions used"
if grep -q 'target-features' aes.ll; then
    echo "a function may use them without a test"
else
    echo "no function has them switched on"
fi
