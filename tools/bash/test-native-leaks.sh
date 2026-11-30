#!/bin/sh
# Runs small programs under valgrind and tests that the default native build
# and the C build free every temporary string, container and closure.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

cat >temps.salam <<'EOS'
import str

func mk(n: int): str:
    ret "item " + n
end

func floats(n: int):
    println 1.5 + n as f64, " ", n as f64 / 4.0, " ", (n as f32) / 4.0 as f32
    printerrln 2.5, " ", n as i128
    println "f=" + 0.5 + " n=" + n
end

func strings(n: int):
    mut s := ""
    repeat n in i:
        s += mk(i)
    end
    t := mk(n) + s
    println t.Len()
    if n > 2:
        ret
    end
    u := mk(n)
    println u
end

func containers(n: int):
    mut v := Vector {} as Vector<int>
    mut m := HashMap {} as HashMap<str, int>
    repeat n in i:
        v.Push(i)
    end
    m.Put("a", n)
    println v.Len(), " ", m.Get("a")
    parts := str.Split("a,b,c", ",")
    println str.Join(parts, "-")
end

func apply(f: func (int) int, x: int): int:
    ret f(x)
end

func closures(n: int):
    k := n * 3
    f := (x: int): ret x + k end
    println f(1), " ", apply((x: int): ret x * k end, 2)
end

func main:
    repeat 6 in i:
        floats(i)
        strings(i)
        containers(i)
        closures(i)
    end
end
EOS

cat >threads.salam <<'EOS'
func show(n: int):
    println 1.5 + n as f64, " ", n as f64 / 4.0, " ", (n as f32) / 4.0 as f32
    printerrln 2.5, " ", n as i128
    println "f=" + 0.5 + " n=" + n
end

func work(_arg: void*):
    show(100)
end

func main:
    t := spawn(work, null)
    join(t)
    repeat 4 in i:
        show(i)
    end
end
EOS

for name in temps threads; do
    for backend in native c; do
        if ! "$salam" build "$name.salam" --backend="$backend" -o "$name-$backend" --force --no-color \
            >build.log 2>&1 || grep -q "native backend could not" build.log; then
            echo "failed: build $name ($backend)"
            sed 's/^/  /' build.log | head -20
            exit 1
        fi
        if ! valgrind --quiet --leak-check=full --errors-for-leak-kinds=definite,indirect \
            --show-leak-kinds=definite,indirect --error-exitcode=9 --log-file=vg.log \
            "./$name-$backend" >"$name-$backend.out" 2>"$name-$backend.err"; then
            echo "failed: valgrind $name ($backend)"
            sed 's/^/  /' vg.log | head -30
            exit 1
        fi
    done
    if ! cmp -s "$name-native.out" "$name-c.out" || ! cmp -s "$name-native.err" "$name-c.err"; then
        echo "failed: $name prints different output on the two backends"
        exit 1
    fi
    echo "== $name: no leaks, same output"
done

cat >debug.salam <<'EOS'
struct Pt:
    pub x: int = 0
    pub name: str = ""
end

func main:
    repeat 4 in i:
        p := Pt { x = i, name = "q" }
        println p, " ", i as i128, " ", 1.5
        printerrln p
    end
end
EOS

for backend in native c; do
    if ! "$salam" build debug.salam -DSALAM_MEM_DEBUG --backend="$backend" -o "debug-$backend" --force --no-color \
        >build.log 2>&1 || grep -q "native backend could not" build.log; then
        echo "failed: build debug ($backend)"
        sed 's/^/  /' build.log | head -20
        exit 1
    fi
    if ! "./debug-$backend" >"debug-$backend.out" 2>"debug-$backend.err"; then
        echo "failed: run debug ($backend)"
        sed 's/^/  /' "debug-$backend.err" | head -20
        exit 1
    fi
done
if ! cmp -s debug-native.out debug-c.out || ! cmp -s debug-native.err debug-c.err; then
    echo "failed: debug prints different output on the two backends"
    exit 1
fi
echo "== debug: no crash with SALAM_MEM_DEBUG, same output"
