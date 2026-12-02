#!/bin/sh
# Tests that a runtime panic in a development build names the source file and
# line (index out of bounds, divide by zero, empty pop, no match arm) on the C,
# native and LLVM backends, and that a release build keeps its short message.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
lang=${SALAM_TEST_LANG:-en}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

cat >idx.salam <<'SRC'
func get(s: str): int:
    ret s.ToInt()
end

func main:
    arr := [1, 2, 3]
    i := get("5")
    println arr[i]
end
SRC

cat >vec.salam <<'SRC'
func main:
    mut v := Vector {} as Vector<int>
    v.Push(1)
    n := "7".ToInt()
    println v[n]
    v.Free()
end
SRC

cat >div.salam <<'SRC'
func main:
    n := "3".ToInt()
    z := "0".ToInt()
    println n / z
end
SRC

cat >pop.salam <<'SRC'
func main:
    mut v := Vector {} as Vector<int>
    defer v.Free()
    v.Push(3)
    p := v.Pop()
    q := v.Pop()
    println p, q
end
SRC

cat >arm.salam <<'SRC'
func main:
    n := "5".ToInt()
    r := match n:
        1: "one" end
        2: "two" end
    end
    println r
end
SRC

if [ "$lang" = fa ]; then
    for p in idx vec div pop arm; do
        "$salam" translate fa "$p.salam" --rewrite >/dev/null 2>&1
    done
fi

cat >run.py <<'PY'
import subprocess
import sys

p = subprocess.run([sys.argv[1]], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
sys.stdout.write(p.stdout.decode("utf-8", "replace"))
for line in p.stderr.decode("utf-8", "replace").splitlines():
    if line.startswith("salam: fatal signal") or line.startswith("Aborted") or line.startswith("Illegal"):
        continue
    print(line)
PY

for backend in c native llvm; do
    for prog in idx vec div pop arm; do
        echo "== $backend $prog"
        if ! "$salam" build "$prog.salam" --backend="$backend" --output="$prog-$backend" --log-level=error >build.txt 2>&1; then
            cat build.txt
            continue
        fi
        python3 -I run.py "./$prog-$backend"
    done
done

for prog in idx div pop; do
    if ! "$salam" build "$prog.salam" --release --output="$prog-rel" --log-level=error >build.txt 2>&1; then
        cat build.txt
        continue
    fi
    out=$(python3 -I run.py "./$prog-rel" 2>&1)
    case "$out" in
    *" at $prog.salam"*) echo "release $prog: has a location" ;;
    *) echo "release $prog: no location" ;;
    esac
done
