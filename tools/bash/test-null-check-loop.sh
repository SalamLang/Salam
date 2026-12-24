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

cat >loop.salam <<'SRC'
import mem
import os

noinline func axpy(y: f32*, x: f32*, a: f32, n: int):
    repeat n in i: y[i] += a * x[i] end
end

noinline func talk(x: f32*, n: int): f32:
    mut s := 0.0 as f32
    repeat n in i:
        println "before", i
        s += x[i]
    end
    ret s
end

noinline func store_then_read(y: f32*, x: f32*, n: int):
    repeat n in i:
        y[i] = 7.0 as f32
        println "stored", y[i]
        y[i] = x[i]
    end
end

noinline func dropped(x: f32*, n: int): f32:
    mut p := x
    mut s := 0.0 as f32
    repeat n in i:
        s += p[i]
        println "read", i
        if i == 1: p = null as f32* end
    end
    ret s
end

func main:
    n := os.Env("NULL_COUNT").ToInt()
    y := mem.AllocateZeroed((n as u64) * size(f32)) as f32*
    x := mem.AllocateZeroed((n as u64) * size(f32)) as f32*
    defer mem.Free(x as void*)
    defer mem.Free(y as void*)
    repeat n in i: x[i] = i as f32 end
    none := null as f32*
    mode := os.Env("NULL_CASE")
    axpy(none, none, 2.0 as f32, 0)
    axpy(y, x, 2.0 as f32, n)
    println y[0], y[3]
    if mode == "target": axpy(none, x, 2.0 as f32, n)
    else mode == "source": axpy(y, none, 2.0 as f32, n)
    else mode == "talk": println talk(none, n)
    else mode == "store": store_then_read(y, none, n)
    else mode == "dropped": println dropped(x, n)
    end
end
SRC

cat >run.py <<'PY'
import subprocess
import sys

p = subprocess.run([sys.argv[1]], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
for line in p.stdout.decode("utf-8", "replace").splitlines():
    if line.startswith(("salam: fatal signal", "Aborted", "Illegal")):
        continue
    print(line)
PY

for backend in c native llvm; do
    if ! "$salam" build loop.salam --backend="$backend" --output="loop-$backend" --log-level=error >build.txt 2>&1; then
        cat build.txt
        continue
    fi
    for mode in none target source talk store dropped; do
        echo "== $backend $mode"
        NULL_COUNT=4 NULL_CASE=$mode python3 -I run.py "./loop-$backend"
    done
done

mkdir bin
cat >bin/record-cc <<'CC'
#!/bin/sh
printf '%s\n' "$*" >>"$CC_LOG"
exec cc "$@"
CC
chmod +x bin/record-cc
PATH="$work/bin:$PATH"
export CC_LOG="$work/cc.log"
for level in none -O0 -O1 -O2 -O3 -Os; do
    flag=$level
    [ "$level" = none ] && flag=
    : >cc.log
    # shellcheck disable=SC2086
    "$salam" build loop.salam --cc=record-cc $flag --output=loop-level --force --log-level=error
    echo "c $level: $(grep -- '^-c ' cc.log | grep -o -- ' -O[0-9sz]' | sort -u | paste -s -d ' ' - | tr -d ' ')"
done

if [ -n "$(command -v clang)" ]; then
    mkdir emit
    cp loop.salam emit/
    cd emit || exit 1
    "$salam" build loop.salam --backend=c --emit-c --log-level=error
    clang -c -O2 -w -fno-strict-aliasing -fwrapv -ffp-contract=off -I.salam-build -Rpass=loop-vectorize .salam-build/salam_mod_loop.c -o loop.o 2>remarks.txt
    if ! grep -q 'vectorized loop' remarks.txt; then
        echo "the loop in axpy is not vectorized"
        head -5 remarks.txt
    fi
fi
