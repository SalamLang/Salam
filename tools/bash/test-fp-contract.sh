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

cat >shapes.salam <<'SRC'
import mem

extern:
    func fma(a: f64, b: f64, c: f64): f64
    func fmaf(a: f32, b: f32, c: f32): f32
end

noinline func add32(a: f32*, b: f32*, c: f32*, r: f32*, n: int):
    repeat n in i: r[i] = c[i] + a[i] * b[i] end
end
noinline func sub32(a: f32*, b: f32*, c: f32*, r: f32*, n: int):
    repeat n in i: r[i] = c[i] - a[i] * b[i] end
end
noinline func msub32(a: f32*, b: f32*, c: f32*, r: f32*, n: int):
    repeat n in i: r[i] = a[i] * b[i] - c[i] end
end
noinline func add64(a: f64*, b: f64*, c: f64*, r: f64*, n: int):
    repeat n in i: r[i] = a[i] * b[i] + c[i] end
end
noinline func sub64(a: f64*, b: f64*, c: f64*, r: f64*, n: int):
    repeat n in i: r[i] = c[i] - a[i] * b[i] end
end
noinline func msub64(a: f64*, b: f64*, c: f64*, r: f64*, n: int):
    repeat n in i: r[i] = a[i] * b[i] - c[i] end
end
noinline func s1(a: f32, b: f32, c: f32): f32: ret a * b + c end
noinline func s2(a: f32, b: f32, c: f32): f32: ret c - a * b end
noinline func s3(a: f64, b: f64, c: f64): f64: ret a * b - c end
noinline func s4(a: f32, b: f32, c: f32): f32: ret a * b + a * b * c end
noinline func same(a: f32): f32: ret a * a + a end
noinline func sum(a: f32*, b: f32*, n: int): f32:
    mut s := 0.0 as f32
    repeat n in i: s += a[i] * b[i] end
    ret s
end

func same32(x: f32, y: f32): bool:
    ret x == y or (x != x and y != y)
end
func same64(x: f64, y: f64): bool:
    ret x == y or (x != x and y != y)
end

func main:
    a := mem.Allocate(256) as f32*
    b := mem.Allocate(256) as f32*
    c := mem.Allocate(256) as f32*
    r := mem.Allocate(256) as f32*
    da := mem.Allocate(512) as f64*
    db := mem.Allocate(512) as f64*
    dc := mem.Allocate(512) as f64*
    dr := mem.Allocate(512) as f64*
    zero := 0.0 as f32
    repeat 50 in i:
        a[i] = 1.0 as f32 + (i as f32) * (0.000244140625 as f32)
        b[i] = 1.0 as f32 + ((i * 7 % 11) as f32) * (0.000244140625 as f32)
        c[i] = -(a[i] * b[i])
        if i % 13 == 5: c[i] = (1.0 as f32) / zero end
        if i % 17 == 9: b[i] = zero / zero end
        da[i] = (a[i] as f64) * 1.1
        db[i] = (b[i] as f64) * 1.3
        dc[i] = da[i] * db[i]
    end
    mut bad := 0
    mut diff := 0
    repeat 48 in n:
        add32(a, b, c, r, n)
        repeat n in i:
            if not same32(r[i], fmaf(a[i], b[i], c[i])): bad++ end
            if not same32(r[i], a[i] * b[i]): diff++ end
        end
        sub32(a, b, c, r, n)
        repeat n in i: if not same32(r[i], fmaf(-a[i], b[i], c[i])): bad++ end end
        msub32(a, b, c, r, n)
        repeat n in i: if not same32(r[i], fmaf(a[i], b[i], -c[i])): bad++ end end
        add64(da, db, dc, dr, n)
        repeat n in i: if not same64(dr[i], fma(da[i], db[i], dc[i])): bad++ end end
        sub64(da, db, dc, dr, n)
        repeat n in i: if not same64(dr[i], fma(-da[i], db[i], dc[i])): bad++ end end
        msub64(da, db, dc, dr, n)
        repeat n in i: if not same64(dr[i], fma(da[i], db[i], -dc[i])): bad++ end end
        mut s := 0.0 as f32
        repeat n in i: s = fmaf(a[i], b[i], s) end
        if not same32(s, sum(a, b, n)): bad++ end
    end
    repeat 48 in i:
        if not same32(s1(a[i], b[i], c[i]), fmaf(a[i], b[i], c[i])): bad++ end
        if not same32(s2(a[i], b[i], c[i]), fmaf(-a[i], b[i], c[i])): bad++ end
        if not same64(s3(da[i], db[i], dc[i]), fma(da[i], db[i], -dc[i])): bad++ end
        if not same32(same(a[i]), fmaf(a[i], a[i], a[i])): bad++ end
        _x := s4(a[i], b[i], c[i])
    end
    println bad
    println diff > 0
end
SRC

if [ "$want" = true ]; then
    "$salam" build shapes.salam --backend=native --fp-contract --release --output=shapes --log-level=error >build.txt 2>&1 || cat build.txt
    got=$(./shapes | paste -s -d ' ' -)
else
    got="0 true"
fi
echo "native multiply-add shapes on arm64, wrong results: $got"
