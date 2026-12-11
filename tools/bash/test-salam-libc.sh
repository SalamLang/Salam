#!/bin/sh
# Builds programs with --libc=salam and checks that they are static, import
# nothing from a C library and print the same as the default build.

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
    if ! "$salam" build "$@" --force --no-color >build.log 2>&1; then
        echo "failed: salam build $*"
        sed 's/^/  /' build.log | head -20
        exit 1
    fi
}

static_check() {
    if command -v readelf >/dev/null 2>&1; then
        if readelf -l "$1" | grep -q INTERP; then
            echo "$1: has a program interpreter"
        fi
        if readelf -d "$1" 2>/dev/null | grep -q NEEDED; then
            echo "$1: needs a shared library"
        fi
    fi
    echo "$1 static"
}

cat >app.salam <<'EOS'
import fs
import math
import os
import str

extern:
    func printf(format: str, ...): int
end

func main:
    println "hello", 42, 3.25, -0.5, 1e21
    mut v := Vector {} as Vector<int>
    repeat 1000 in i:
        v.Push(i * i)
    end
    println v.Len(), v.Get(999), math.Sqrt(2.0)
    m := HashMap {} as HashMap<str, int>
    repeat 300 in i:
        m.Put("k" + str.FromInt(i as i64), i)
    end
    println m.Size(), m.Get("k299")
    fs.WriteText("note.txt", "line one\nline two\n")
    println fs.ReadText("note.txt"), fs.Exists("note.txt"), fs.Exists("missing.txt")
    println str.ToFloat("2.5") * 2.0, str.ToInt("-17")
    println math.Sin(1.0), math.Cos(2.0), math.Tan(0.5), math.Atan2(1.0, -2.0)
    println math.Exp(1.5), math.Log(10.0), math.Log10(2.0), math.Pow(2.0, 0.5), math.Pow(1.5, 40.0)
    println math.Asin(0.3), math.Acos(-0.7), math.Hypot(3.0, 4.0), math.Floor(-2.5), math.Round(2.5)
    println math.Mod(10.0, 3.0), math.Sin(1.0e22), math.Exp(-745.0), math.Log(0.0)
    big := os.Args().Len() as i128 + 1000000000000000000000000000000
    println big / 7, big % 7, -big / 7, -big % 7, (big as u128) / (os.Args().Len() + 2) as u128
    printf("%5d|%-4s|%.3f|%x|%c|%%\n", 7, "ab", 2.0 / 3.0, 255, 66)
    println os.Run("exit 3")
    ret 5
end
EOS

echo "== default libc"
build app.salam -o app_sys
./app_sys
echo "rc=$?"

echo "== --libc=salam"
build app.salam --libc=salam -o app_own
./app_own >own.out
rc=$?
cat own.out
echo "rc=$rc"
static_check app_own

echo "== --libc=salam at -O2"
build app.salam --libc=salam -O2 -o app_llvm
./app_llvm >opt.out
rc=$?
cmp -s own.out opt.out || echo "the -O2 build prints something else"
echo "rc=$rc"
static_check app_llvm

echo "== stdin and a crash"
cat >io.salam <<'EOS'
import io
import os

func main:
    line := io.Input()
    println "got", line
    mut v := Vector {} as Vector<int>
    repeat os.Args().Len() in k:
        v.Push(k)
    end
    println v.Get(os.Args().Len() + 2)
end
EOS
build io.salam --libc=salam -o io_own
{
    echo "abc def" | ./io_own >io.out 2>io.err
    echo "rc=$?" >io.rc
} 2>/dev/null
cat io.out io.err io.rc

echo "== threads"
cat >threads.salam <<'EOS'
import str
import sync

const WORKERS := 8
const ROUNDS := 4000

mut lock := sync.Mutex {}
mut wg := sync.WaitGroup {}
mut cv := sync.CondVar {}
mut total := 0
mut chars := 0
mut ready := false

func worker():
    mut local := 0
    repeat ROUNDS in i:
        s := "item " + str.FromInt(i as i64)
        mut v := Vector {} as Vector<str>
        v.Push(s)
        v.Push(s + s)
        local += v.Get(1).Len()
        sync.Lock(lock)
        total++
        sync.Unlock(lock)
    end
    sync.Lock(lock)
    chars += local
    sync.Unlock(lock)
    sync.Done(wg)
end

func waiter():
    sync.Lock(lock)
    until not ready:
        sync.WaitCond(cv, lock)
    end
    total += 1000000
    sync.Unlock(lock)
end

func tiny():
    sync.Lock(lock)
    total++
    sync.Unlock(lock)
end

func main:
    lock = sync.NewMutex()
    wg = sync.NewWaitGroup()
    cv = sync.NewCondVar()
    sync.Add(wg, WORKERS as i64)
    mut hs := Vector {} as Vector<i64>
    repeat WORKERS:
        hs.Push(spawn(worker))
    end
    sync.Wait(wg)
    each h in hs:
        join(h)
    end
    println "workers", total, chars
    sync.Lock(lock)
    println "timed out", not sync.WaitCondTimeout(cv, lock, 30 as i64)
    sync.Unlock(lock)
    w := spawn(waiter)
    sync.SleepMs(20)
    sync.Lock(lock)
    ready = true
    sync.Signal(cv)
    sync.Unlock(lock)
    join(w)
    println "woken", total
    repeat 200:
        join(spawn(tiny))
    end
    println "spawned", total
end
EOS
build threads.salam --libc=salam -o threads_own
./threads_own
echo "rc=$?"
build threads.salam --libc=salam -O2 -o threads_opt
./threads_opt
echo "rc=$?"

echo "== --libc=salam refuses system libraries"
cat >lib.salam <<'EOS'
link dynamic "z"

func main:
    println "x"
end
EOS
"$salam" build lib.salam --libc=salam -o lib_own --no-color >lib.log 2>&1
grep -c "cannot link the system library" lib.log

echo "== --libc=salam refuses non-Linux targets"
"$salam" build app.salam --libc=salam --target=x86_64-apple-macos -o mac_own --no-color >mac.log 2>&1
grep -c "libSystem" mac.log
