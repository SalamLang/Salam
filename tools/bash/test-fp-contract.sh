#!/bin/sh

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

mkdir own
cat >own/tensor.salam <<'SRC'
package tensor

pub noinline func OwnMix(a: f32, b: f32, c: f32): f32: ret a * b + c end
SRC

cat >user.salam <<'SRC'
include own "own/tensor.salam"

noinline func UserMix(a: f32, b: f32, c: f32): f32: ret a * b + c end

func main:
    println UserMix(2.0 as f32, 3.0 as f32, 4.0 as f32)
    println own.OwnMix(2.0 as f32, 3.0 as f32, 4.0 as f32)
end
SRC

cat >lib.salam <<'SRC'
import ai.tensor

noinline func UserMix(a: f32, b: f32, c: f32): f32: ret a * b + c end

func main:
    mut a := tensor.Arange(4)
    defer tensor.Free(a)
    mut b := tensor.Arange(4)
    defer tensor.Free(b)
    println tensor.Dot(a, b)
    println UserMix(2.0 as f32, 3.0 as f32, 4.0 as f32)
end
SRC

body() {
    awk -v name="$2" '/^define / && index($0, name) { on = 1 } on { print } on && /^}/ { on = 0 }' "$1"
}

state() {
    if [ -z "$(body "$1" "$2")" ]; then echo missing; return; fi
    if body "$1" "$2" | grep -qE 'f(add|mul) contract (float|double)'; then echo fused; else echo "not fused"; fi
}

emit() {
    out=$1
    shift
    "$salam" llvm "$@" --output="$out" --log-level=error || echo "llvm $* failed"
}

emit user.ll user.salam
emit lib.ll lib.salam
emit flag.ll user.salam --fp-contract
echo "llvm user: $(state user.ll UserMix)"
echo "llvm own package named tensor: $(state user.ll OwnMix)"
echo "llvm user next to ai.tensor: $(state lib.ll UserMix)"
echo "llvm ai.tensor: $(state lib.ll salam_tensor_)"
echo "llvm user with --fp-contract: $(state flag.ll UserMix)"

for prog in user lib; do
    mkdir "c-$prog"
    cp -R own "$prog.salam" "c-$prog/"
    (cd "c-$prog" && "$salam" build "$prog.salam" --backend=c --emit-c --log-level=error) || echo "build $prog failed"
    grep -l '^ *SALAM_FP_FUSED' "c-$prog"/.salam-build/salam_mod_*.c | sed "s|.*/salam_mod_|c $prog fused: |"
done

for backend in c native llvm; do
    if "$salam" build lib.salam --backend="$backend" --output="lib-$backend" --log-level=error >build.txt 2>&1; then
        echo "$backend: $("./lib-$backend" | paste -s -d ' ' -)"
    else
        cat build.txt
    fi
done

cat >last.salam <<'SRC'
import ai.tensor

noinline func mine(p: f32*, q: f32*, n: int): f32:
    mut s := 0.0 as f32
    repeat n in i: s += p[i] * q[i] end
    ret s
end

func main:
    mut a := tensor.Zeros2(1, 2)
    mut b := tensor.Zeros2(2, 1)
    x := 1.000244140625 as f32
    a.data[0] = -(x * x)
    b.data[0] = 1.0 as f32
    a.data[1] = x
    b.data[1] = x
    mut c := tensor.MatMul(a, b)
    println (c.data[0] as f64) != 0.0
    println (mine(a.data.data, b.data.data, 2) as f64) != 0.0
    tensor.Free(a)
    tensor.Free(b)
    tensor.Free(c)
end
SRC

want=false
case "$(uname -m)" in arm64 | aarch64) want=true ;; esac
"$salam" build last.salam --backend=native --release --output=last --log-level=error >build.txt 2>&1 || cat build.txt
got=$(./last | paste -s -d ' ' -)
if [ "$got" = "$want false" ]; then echo "native fuses ai.tensor on arm64 only"; else echo "native rounding: $got"; fi
