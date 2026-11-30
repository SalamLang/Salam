#!/bin/sh
# Tests that the default build keeps these on the native backend: a package of
# several files, --export and --link-object. The C backend must honor
# --link-object too. A release build must keep nested struct values intact.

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
build build "$root/tests/en/llvm/nested_struct_init.salam" --release -o nested
./nested >nested.out && cmp nested.out "$root/tests/en/llvm/nested_struct_init.out" && echo "release ok"

echo "== several input files"
"$salam" build use.salam api.salam --backend=native --no-color 2>&1 | sed -e 's/^\[[^]]*\]\[[A-Z]*\]\[[A-Z]*\] //'
