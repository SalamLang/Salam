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

echo "== sockets, names and time"
cat >net.salam <<'EOS'
import mem
import os

extern:
    func socket(domain: int, kind: int, proto: int): int
    func socketpair(domain: int, kind: int, proto: int, fds: void*): int
    func bind(fd: int, addr: void*, len: u32): int
    func listen(fd: int, backlog: int): int
    func accept(fd: int, addr: void*, len: void*): int
    func connect(fd: int, addr: void*, len: u32): int
    func getsockname(fd: int, addr: void*, len: void*): int
    func send(fd: int, buf: void*, n: u64, flags: int): i64
    func recv(fd: int, buf: void*, n: u64, flags: int): i64
    func close(fd: int): int
    func epoll_create1(flags: int): int
    func epoll_ctl(epfd: int, op: int, fd: int, ev: void*): int
    func epoll_wait(epfd: int, evs: void*, max: int, timeout: int): int
    func getaddrinfo(node: void*, service: void*, hints: void*, res: void*): int
    func freeaddrinfo(res: void*)
    func inet_ntop(af: int, src: void*, dst: void*, size: u32): void*
    func localtime(t: void*): void*
    func mktime(tm: void*): i64
    func setenv(name: void*, value: void*, overwrite: int): int
end

mut server_addr := null as void*

func client(arg: void*):
    _ := arg
    fd := socket(2, 1, 0)
    if connect(fd, server_addr, 16 as u32) != 0:
        println "connect failed"
        ret
    end
    send(fd, "ping" as void*, 4 as u64, 16384)
    buf := mem.AllocateZeroed(16 as u64)
    n := recv(fd, buf, 15 as u64, 0)
    println "client got", n, buf as str
    close(fd)
end

func lookup(node: str, service: str, family: int):
    hints := mem.AllocateZeroed(48 as u64)
    h := hints as int*
    h[1] = family
    h[2] = 1
    slot := mem.AllocateZeroed(8 as u64)
    rc := getaddrinfo(node as void*, service as void*, hints, slot)
    print node, rc
    if rc == 0:
        sp := slot as i64*
        mut cur := sp[0]
        txt := mem.AllocateZeroed(64 as u64)
        until cur != 0:
            ai := cur as int*
            ap := cur as i64*
            sa := ap[3] as u8*
            off := ai[1] == 2 ? 4 : 8
            inet_ntop(ai[1], (ap[3] + off as i64) as void*, txt, 64 as u32)
            print " " + (txt as str), ((sa[2] as int) << 8) | (sa[3] as int)
            cur = ap[5]
        end
        freeaddrinfo(sp[0] as void*)
    end
    println ""
end

func clock(zone: str, epoch: i64):
    setenv("TZ" as void*, zone as void*, 1)
    tp := mem.AllocateZeroed(8 as u64)
    tq := tp as i64*
    tq[0] = epoch
    tm := localtime(tp)
    p := tm as int*
    zp := tm as i64*
    buf := mem.AllocateZeroed(64 as u64)
    b := buf as int*
    repeat 6 in i:
        b[i] = p[i]
    end
    b[8] = -1
    println zone, p[5] + 1900, p[4] + 1, p[3], p[2], p[1], p[8], zp[5], (zp[6] as void*) as str, mktime(buf) == epoch
end

func main:
    fd := socket(2, 1, 0)
    sa := mem.AllocateZeroed(16 as u64)
    sb := sa as u8*
    sb[0] = 2
    sb[4] = 127
    sb[7] = 1
    lenp := mem.AllocateZeroed(8 as u64)
    lp := lenp as u32*
    lp[0] = 16 as u32
    println "bind", bind(fd, sa, 16 as u32), listen(fd, 4), getsockname(fd, sa, lenp)
    server_addr = sa
    t := spawn(client, null)
    c := accept(fd, null, null)
    buf := mem.AllocateZeroed(16 as u64)
    n := recv(c, buf, 15 as u64, 0)
    println "server got", n, buf as str
    send(c, "pong" as void*, 4 as u64, 16384)
    join(t)
    close(c)
    close(fd)
    fds := mem.AllocateZeroed(8 as u64)
    fp := fds as int*
    println "pair", socketpair(1, 2, 0, fds)
    ep := epoll_create1(0)
    ev := mem.AllocateZeroed(16 as u64)
    ei := ev as u32*
    ei[0] = 1 as u32
    epoll_ctl(ep, 1, fp[1], ev)
    out := mem.AllocateZeroed(64 as u64)
    println "ready before", epoll_wait(ep, out, 4, 0)
    send(fp[0], "dgram" as void*, 5 as u64, 0)
    println "ready after", epoll_wait(ep, out, 4, 1000)
    got := mem.AllocateZeroed(16 as u64)
    println "pair got", recv(fp[1], got, 15 as u64, 0), got as str
    lookup("localhost", "8080", 2)
    lookup("127.0.0.1", "http", 2)
    lookup("::1", "443", 10)
    clock("UTC0", 1767225600 as i64)
    clock("EST5EDT,M3.2.0,M11.1.0", 1741503600 as i64)
    clock("<+0330>-3:30", 0 as i64)
    _ := os.Args()
end
EOS
build net.salam --libc=salam -o net_own
./net_own >net.out
echo "rc=$?"
cat net.out
build net.salam --libc=salam -O2 -o net_opt
./net_opt >net_opt.out
rc=$?
cmp -s net.out net_opt.out || echo "the -O2 build prints something else"
echo "rc=$rc"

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
