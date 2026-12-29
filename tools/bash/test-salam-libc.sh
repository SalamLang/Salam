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
    if ! "$salam" build "$@" --force --no-color --log-level=info >build.log 2>&1; then
        echo "failed: salam build $*"
        sed 's/^/  /' build.log | head -20
        exit 1
    fi
}

once() {
    n=$(grep -c "analysis complete" build.log)
    [ "$n" = 1 ] || echo "analyzed $n times"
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

echo "== system libc"
build app.salam --libc=system -o app_sys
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

echo "== correctly rounded libm"
cat >libm.salam <<'EOS'
import os

extern:
    func cbrt(x: f64): f64
    func exp2(x: f64): f64
    func sinh(x: f64): f64
    func cosh(x: f64): f64
    func tanh(x: f64): f64
    func asin(x: f64): f64
    func acos(x: f64): f64
    func pow(x: f64, y: f64): f64
    func exp(x: f64): f64
end

func show(name: str, v: f64):
    a := [v]
    p := a as u64*
    println name, p[0]
end

func main:
    one := os.Args().Len() as f64
    show("cbrt 2.0", cbrt(2.0 * one))
    show("cbrt -10.0", cbrt(-10.0 * one))
    show("cbrt 1.0e+300", cbrt(1.0e+300 * one))
    show("cbrt 5.0e-324", cbrt(5.0e-324 * one))
    show("cbrt 3.5e-310", cbrt(3.5e-310 * one))
    show("cbrt 123456789.0", cbrt(123456789.0 * one))
    show("exp2 0.5", exp2(0.5 * one))
    show("exp2 10.25", exp2(10.25 * one))
    show("exp2 -3.75", exp2(-3.75 * one))
    show("exp2 1.0e-20", exp2(1.0e-20 * one))
    show("exp2 1023.999", exp2(1023.999 * one))
    show("exp2 -1021.5", exp2(-1021.5 * one))
    show("exp2 -0.1", exp2(-0.1 * one))
    show("sinh 1.0e-05", sinh(1.0e-05 * one))
    show("sinh 0.2", sinh(0.2 * one))
    show("sinh 0.3", sinh(0.3 * one))
    show("sinh 1.0", sinh(1.0 * one))
    show("sinh -2.5", sinh(-2.5 * one))
    show("sinh 30.0", sinh(30.0 * one))
    show("sinh 45.0", sinh(45.0 * one))
    show("sinh 709.5", sinh(709.5 * one))
    show("cosh 1.0e-05", cosh(1.0e-05 * one))
    show("cosh 0.2", cosh(0.2 * one))
    show("cosh 0.3", cosh(0.3 * one))
    show("cosh 1.0", cosh(1.0 * one))
    show("cosh -2.5", cosh(-2.5 * one))
    show("cosh 30.0", cosh(30.0 * one))
    show("cosh 45.0", cosh(45.0 * one))
    show("cosh 709.5", cosh(709.5 * one))
    show("tanh 1.0e-05", tanh(1.0e-05 * one))
    show("tanh 0.2", tanh(0.2 * one))
    show("tanh -0.3", tanh(-0.3 * one))
    show("tanh 1.0", tanh(1.0 * one))
    show("tanh 2.5", tanh(2.5 * one))
    show("tanh 19.0", tanh(19.0 * one))
    show("asin 1.0e-05", asin(1.0e-05 * one))
    show("asin 0.3", asin(0.3 * one))
    show("asin 0.5", asin(0.5 * one))
    show("asin -0.7", asin(-0.7 * one))
    show("asin 0.999999999", asin(0.999999999 * one))
    show("acos 1.0e-05", acos(1.0e-05 * one))
    show("acos 0.3", acos(0.3 * one))
    show("acos 0.5", acos(0.5 * one))
    show("acos -0.7", acos(-0.7 * one))
    show("acos 0.999999999", acos(0.999999999 * one))
    show("pow 2.1802166788022364 790.4855043321733", pow(2.1802166788022364 * one, 790.4855043321733))
    show("pow 2.1639686991865066 -855.1643062126104", pow(2.1639686991865066 * one, -855.1643062126104))
    show("exp -708.6067164258592", exp(-708.6067164258592 * one))
    show("exp2 -1023.5830470937364", exp2(-1023.5830470937364 * one))
    show("exp2 -1074.0", exp2(-1074.0 * one))
    show("exp2 -1075.0", exp2(-1075.0 * one))
    show("pow 8.939921807867648e+51 -5.925257253318466", pow(8.939921807867648e+51 * one, -5.925257253318466))
    show("pow 2.0 -1075.0", pow(2.0 * one, -1075.0))
    show("pow 5.697340647455879e-65 5.0", pow(5.697340647455879e-65 * one, 5.0))
end
EOS
build libm.salam --libc=salam -o libm_own
./libm_own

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

echo "== processes, terminals and users"
cat >proc.salam <<'EOS'
import mem
import os

extern:
    mut environ: void*
    func posix_spawnp(pid: void*, file: void*, fa: void*, attr: void*, argv: void*, envp: void*): int
    func posix_spawn(pid: void*, path: void*, fa: void*, attr: void*, argv: void*, envp: void*): int
    func posix_spawn_file_actions_init(fa: void*): int
    func posix_spawn_file_actions_addopen(fa: void*, fd: int, path: void*, flags: int, mode: int): int
    func posix_spawn_file_actions_destroy(fa: void*): int
    func posix_spawn_file_actions_addclose(fa: void*, fd: int): int
    func posix_spawnattr_init(attr: void*): int
    func posix_spawnattr_setflags(attr: void*, flags: i16): int
    func posix_spawnattr_setpgroup(attr: void*, group: int): int
    func waitpid(pid: int, status: void*, options: int): int
    func popen(cmd: void*, mode: void*): void*
    func pclose(fp: void*): int
    func fgets(buf: void*, n: int, fp: void*): void*
    func fputs(s: void*, fp: void*): int
    func setenv(name: void*, value: void*, overwrite: int): int
    func unsetenv(name: void*): int
    func putenv(entry: void*): int
    func getenv(name: void*): void*
    func openpty(m: void*, s: void*, name: void*, t: void*, w: void*): int
    func ptsname(fd: int): void*
    func tcgetattr(fd: int, t: void*): int
    func tcsetattr(fd: int, act: int, t: void*): int
    func cfmakeraw(t: void*)
    func cfsetspeed(t: void*, speed: u32): int
    func cfgetospeed(t: void*): u32
    func write(fd: int, buf: void*, n: u64): i64
    func read(fd: int, buf: void*, n: u64): i64
    func close(fd: int): int
    func open(path: void*, flags: int, mode: int): int
    func getpwuid(uid: u32): void*
    func getpwnam(name: void*): void*
    func getrlimit(res: int, out: void*): int
    func truncate(path: void*, len: i64): int
    func strcmp(a: void*, b: void*): int
end

func argv3(a: str, b: str, c: str): void*:
    v := mem.AllocateZeroed(32 as u64)
    w := v as i64*
    w[0] = (a as void*) as i64
    w[1] = (b as void*) as i64
    w[2] = (c as void*) as i64
    ret v
end

func exit_code(pid: int): int:
    st := mem.AllocateZeroed(8 as u64)
    waitpid(pid, st, 0)
    s := st as int*
    ret (s[0] >> 8) & 255
end

func first_line(cmd: str): str:
    fp := popen(cmd as void*, "r" as void*)
    buf := mem.AllocateZeroed(128 as u64)
    fgets(buf, 127, fp)
    rest := mem.AllocateZeroed(128 as u64)
    mut more := fgets(rest, 127, fp)
    until more != null:
        more = fgets(rest, 127, fp)
    end
    rc := pclose(fp)
    b := buf as u8*
    mut n := 0
    until b[n] != 0 and b[n] != 10:
        n++
    end
    b[n] = 0
    ret (buf as str) + " (" + ((rc >> 8) & 255) + ")"
end

func spawning():
    setenv("SALAM_SPAWN_T" as void*, "hello" as void*, 1)
    pidbuf := mem.AllocateZeroed(8 as u64)
    pid := pidbuf as int*
    fa := mem.AllocateZeroed(128 as u64)
    posix_spawn_file_actions_init(fa)
    posix_spawn_file_actions_addopen(fa, 1, "spawn.txt" as void*, 0x241, 420)
    args := argv3("sh", "-c", "echo \"$SALAM_SPAWN_T\" world")
    println "spawnp", posix_spawnp(pidbuf, "sh" as void*, fa, null, args, environ)
    println "exit", exit_code(pid[0])
    posix_spawn_file_actions_destroy(fa)
    println "file", first_line("cat spawn.txt")
    println "spawn", posix_spawn(pidbuf, "/bin/sh" as void*, null, null, argv3("sh", "-c", "exit 7"), environ)
    println "exit", exit_code(pid[0])
    println "missing", posix_spawnp(pidbuf, "salam-no-such-tool" as void*, null, null, argv3("x", "", ""), environ)
    println "no path", posix_spawn(pidbuf, "/salam/none" as void*, null, null, argv3("x", "", ""), environ)
    closer := mem.AllocateZeroed(128 as u64)
    posix_spawn_file_actions_init(closer)
    repeat 3 to 19 in cfd:
        posix_spawn_file_actions_addclose(closer, cfd)
    end
    println "closing", posix_spawn(pidbuf, "/salam/none" as void*, closer, null, argv3("x", "", ""), environ)
    println "closing ok", posix_spawn(pidbuf, "/bin/sh" as void*, closer, null, argv3("sh", "-c", "exit 4"), environ), exit_code(pid[0])
    posix_spawn_file_actions_destroy(closer)
    attr := mem.AllocateZeroed(512 as u64)
    posix_spawnattr_init(attr)
    posix_spawnattr_setflags(attr, 2 as i16)
    posix_spawnattr_setpgroup(attr, 0)
    posix_spawnp(pidbuf, "sh" as void*, null, attr, argv3("sh", "-c", "set -- $(cat /proc/$$/stat); test \"$5\" = \"$$\""), environ)
    println "own group", exit_code(pid[0])
    w := popen("cat > popen.txt" as void*, "w" as void*)
    fputs("written\n" as void*, w)
    println "write close", pclose(w)
    println "read", first_line("cat popen.txt")
    println "exit code", first_line("echo out; exit 3")
    unsetenv("SALAM_SPAWN_T" as void*)
    println "unset", first_line("echo ${SALAM_SPAWN_T:-gone}")
    putenv("SALAM_SPAWN_P=put" as void*)
    println "putenv", first_line("echo $SALAM_SPAWN_P"), getenv("SALAM_SPAWN_P" as void*) as str
    mut count := 0
    ep := environ as i64*
    until ep[count] != 0:
        count++
    end
    println "environ", count > 0
end

func terminals():
    fds := mem.AllocateZeroed(8 as u64)
    fd := fds as int*
    name := mem.AllocateZeroed(64 as u64)
    println "openpty", openpty(fds, (fds as i64 + 4) as void*, name, null, null)
    nm := name as str
    println "name", nm.StartsWith("/dev/pts/"), strcmp(ptsname(fd[0]), name) == 0
    t := mem.AllocateZeroed(128 as u64)
    println "get", tcgetattr(fd[1], t)
    cfmakeraw(t)
    println "speed", cfsetspeed(t, 38400 as u32), cfgetospeed(t)
    println "set", tcsetattr(fd[1], 0, t)
    t2 := mem.AllocateZeroed(128 as u64)
    tcgetattr(fd[1], t2)
    f := t2 as u32*
    println "raw", (f[3] & (2 as u32)) == (0 as u32), (f[2] & (0x100F as u32))
    write(fd[0], "ping\n" as void*, 5 as u64)
    buf := mem.AllocateZeroed(16 as u64)
    println "pty read", read(fd[1], buf, 15 as u64)
    close(fd[0])
    close(fd[1])
end

func users():
    pw := getpwuid(0 as u32)
    w := pw as i64*
    ids := pw as u32*
    home := (w[4] as void*) as str
    println "pw", (w[0] as void*) as str, home.StartsWith("/"), ids[4], ids[5]
    pn := getpwnam("root" as void*)
    ni := pn as u32*
    println "pwnam", ni[4]
    println "none", getpwnam("salam-no-such-user" as void*) == null
    lim := mem.AllocateZeroed(16 as u64)
    l := lim as i64*
    println "rlimit", getrlimit(7, lim), l[0] > 0
    fd := open("trunc.txt" as void*, 0x241, 420)
    write(fd, "abcdef" as void*, 6 as u64)
    close(fd)
    println "truncate", truncate("trunc.txt" as void*, 2 as i64)
    println "size", first_line("wc -c < trunc.txt")
end

func main:
    spawning()
    terminals()
    users()
    _ := os.Args()
end
EOS
build proc.salam --libc=salam -o proc_own
./proc_own >proc.out
echo "rc=$?"
cat proc.out

echo "== file status, locks, locale and dlopen"
cat >more.salam <<'EOS'
import mem
import os

extern:
    func statx(dirfd: int, path: void*, flags: int, mask: u32, buf: void*): int
    func flock(fd: int, op: int): int
    func open(path: void*, flags: int, mode: int): int
    func write(fd: int, buf: void*, n: u64): i64
    func close(fd: int): int
    func sigpending(set: void*): int
    func sigprocmask(how: int, set: void*, old: void*): int
    func raise(sig: int): int
    func setlocale(category: int, locale: void*): void*
    func dlopen(path: void*, flags: int): void*
    func dlerror(): void*
end

func main:
    fd := open("more.txt" as void*, 0x241, 420)
    write(fd, "abcdefg" as void*, 7 as u64)
    println "flock", flock(fd, 2), flock(fd, 8)
    close(fd)
    sx := mem.AllocateZeroed(256 as u64)
    println "statx", statx(-100, "more.txt" as void*, 0, 0x7FF as u32, sx)
    w := sx as u32*
    q := sx as i64*
    println "size", q[5], "mode", w[7] & 0xF000
    println "missing", statx(-100, "no-such-file" as void*, 0, 0x7FF as u32, sx)
    set := mem.AllocateZeroed(128 as u64)
    s := set as i64*
    s[0] = 1 << 9
    sigprocmask(0, set, null)
    raise(10)
    pend := mem.AllocateZeroed(128 as u64)
    p := pend as i64*
    println "pending", sigpending(pend), (p[0] >> 9) & 1
    println "locale", setlocale(6, "" as void*) as str, setlocale(6, "C" as void*) as str, setlocale(6, "xx_YY" as void*) == null
    h := dlopen("libm.so.6" as void*, 2)
    println "dlopen", h == null
    e := dlerror()
    println "dlerror", e != null, dlerror() == null
    _ := os.Args()
end
EOS
build more.salam --libc=salam -o more_own
./more_own >more.out
echo "rc=$?"
cat more.out

echo "== thread keys, once and groups"
cat >keys.salam <<'EOS'
import mem

extern:
    func pthread_key_create(key: u32*, dtor: void*): int
    func pthread_key_delete(key: u32): int
    func pthread_getspecific(key: u32): void*
    func pthread_setspecific(key: u32, value: void*): int
    func pthread_once(control: i32*, init: void*): int
    func pthread_create(out: i64*, attr: void*, start: void*, arg: void*): int
    func pthread_join(th: i64, result: i64*): int
    func usleep(us: u32): int
    func getgrgid(gid: u32): i64*
    func getgrnam(name: void*): i64*
    func getgrnam_r(name: void*, grp: i64*, buf: void*, len: u64, result: i64*): int
    func getgrouplist(user: void*, group: u32, groups: u32*, ngroups: int*): int
end

mut g_cells := 0 as i64

func cell(i: int): i64*:
    ret (g_cells + (i as i64) * 8) as i64*
end

func on_free(v: void*):
    atomic_add(cell(0), v as i64)
end

func once_init():
    usleep(20000)
    atomic_add(cell(1), 1 as i64)
end

func worker(arg: void*): void*:
    pthread_once(arg as i32*, &once_init)
    key := cell(2)[0] as u32
    before := pthread_getspecific(key) as i64
    pthread_setspecific(key, (100 as i64) as void*)
    ret (before * 1000 + pthread_getspecific(key) as i64) as void*
end

func main:
    g_cells = mem.AllocateZeroed(256 as u64) as i64
    keys := (g_cells + 64) as u32*
    println "create", pthread_key_create(keys, &on_free)
    cell(2)[0] = keys[0] as i64
    println "set", pthread_setspecific(keys[0], (7 as i64) as void*), pthread_getspecific(keys[0]) as i64
    ctl := (g_cells + 96) as i32*
    repeat 4 in i:
        pthread_create((g_cells + 128 + (i as i64) * 8) as i64*, null, &worker, ctl as void*)
    end
    mut sum := 0 as i64
    repeat 4 in i:
        pthread_join(cell(16 + i)[0], cell(3))
        sum += cell(3)[0]
    end
    println "threads", sum, "once", cell(1)[0], "freed", cell(0)[0], "main", pthread_getspecific(keys[0]) as i64
    println "delete", pthread_key_delete(keys[0]), pthread_key_delete(keys[0])
    pthread_key_create((g_cells + 68) as u32*, null)
    println "reused", keys[1] == keys[0], pthread_getspecific(keys[1]) as i64
    gr := getgrgid(0 as u32)
    println "group", (gr[0] as void*) as str, (gr as u32*)[4], getgrnam("root" as void*) != null
    println "none", getgrnam("salam-no-such-group" as void*) == null
    buf := mem.AllocateZeroed(4096 as u64)
    res := (g_cells + 200) as i64*
    println "small", getgrnam_r("root" as void*, (g_cells + 160) as i64*, buf, 8 as u64, res), res[0]
    println "fits", getgrnam_r("root" as void*, (g_cells + 160) as i64*, buf, 4096 as u64, res), res[0] != 0
    ng := (g_cells + 208) as int*
    ng[0] = 8
    ids := (g_cells + 224) as u32*
    println "grouplist", getgrouplist("salam-no-such-user" as void*, 4242 as u32, ids, ng), ids[0]
end
EOS
build keys.salam --libc=salam -o keys_own
./keys_own

echo "== strftime and getnameinfo"
cat >names.salam <<'EOS'
import mem

extern:
    func strftime(s: void*, max: u64, fmt: void*, tm: void*): u64
    func gmtime_r(t: i64*, tm: void*): void*
    func asctime_r(tm: void*, buf: void*): void*
    func getnameinfo(sa: void*, salen: u32, host: void*, hostlen: u32, serv: void*, servlen: u32, flags: int): int
    func inet_pton(af: int, src: void*, dst: void*): int
    func gethostname(name: void*, len: u64): int
end

func show(f: str, tm: void*, out: void*):
    n := strftime(out, 128 as u64, f as void*, tm)
    println n, out as str
end

func main:
    t := mem.AllocateZeroed(8 as u64) as i64*
    t[0] = 1700000000
    tm := mem.AllocateZeroed(64 as u64)
    gmtime_r(t, tm)
    out := mem.AllocateZeroed(128 as u64)
    show("%c|%F %T %Z %z|%s", tm, out)
    show("%j %U %W %V %G %g %u %w %a %A %b %B %p %I %l %k", tm, out)
    show("%10A|%-5d|%_5H|%^b|%#Z|%05s|%Ex %OS %Eu|%q|%", tm, out)
    println "short", strftime(out, 5 as u64, "%Y-%m" as void*, tm), strftime(out, 8 as u64, "%Y-%m" as void*, tm)
    println "asctime", asctime_r(tm, out) as str
    sa := mem.AllocateZeroed(28 as u64) as u8*
    sa[0] = 2
    sa[2] = 0x30
    sa[3] = 0x39
    inet_pton(2, "127.0.0.1" as void*, (sa as i64 + 4) as void*)
    host := mem.AllocateZeroed(256 as u64)
    serv := mem.AllocateZeroed(64 as u64)
    println "numeric", getnameinfo(sa as void*, 16 as u32, host, 256 as u32, serv, 64 as u32, 3), host as str, serv as str
    println "named", getnameinfo(sa as void*, 16 as u32, host, 256 as u32, null, 0 as u32, 0), host as str
    println "serv short", getnameinfo(sa as void*, 16 as u32, null, 0 as u32, serv, 3 as u32, 2), serv as str
    println "family", getnameinfo(sa as void*, 8 as u32, host, 256 as u32, serv, 64 as u32, 0)
    sa[0] = 10
    sa[2] = 0
    sa[3] = 80
    memset_zero(sa)
    inet_pton(10, "fe80::1" as void*, (sa as i64 + 8) as void*)
    scope := (sa as i64 + 24) as u32*
    scope[0] = 4000000000 as u32
    println "scoped", getnameinfo(sa as void*, 28 as u32, host, 256 as u32, serv, 64 as u32, 3), host as str, serv as str
    println "hostname", gethostname(host, 256 as u64)
end

func memset_zero(sa: u8*):
    repeat 16 in i:
        sa[8 + i] = 0
    end
end
EOS
build names.salam --libc=salam -o names_own
TZ=UTC ./names_own

echo "== strtod reads like the system libc"
cat >sd.salam <<'EOS'
import str

extern:
    func strtod(s: str, endp: void*): f64
    func __errno_location(): i32*
end

func exact_tiny(): str:
    mut ds := Vector {} as Vector<int>
    defer ds.Free()
    ds.Push(1)
    repeat 1074:
        mut carry := 0
        repeat ds.Len() in k:
            v := ds[k] * 5 + carry
            ds[k] = v % 10
            carry = v / 10
        end
        if carry > 0:
            ds.Push(carry)
        end
    end
    mut s := ""
    mut k := ds.Len() - 1
    until k >= 0:
        s += str.FromInt(ds[k])
        k--
    end
    ret s + "e-1074"
end

func check(x: str):
    ep := __errno_location()
    slot := [0 as u64]
    sp := slot as u64*
    ep[0] = 99
    v := strtod(x, sp as void*)
    er := ep[0]
    vb := [v]
    bp := vb as u64*
    println x.Len() > 40 ? "exact 2^-1074" : x, bp[0], (sp[0] - ((x as void*) as u64)) as i64, er
end

func main:
    xs := [
        "0x10", "-0x1.8p1", "0X1P3", "0x", "0x.p1", "0x1p-1074", "0x1.8p-1075", "0x1p1024",
        "0x1.fffffffffffff8p1023", "0x123456789abcdef0123p0", "1_000", "1e5_0", "5.", ".5e-1",
        "nan(12)", "nan(abc_1)", "nan(", "-inf", "infinityx", " 2.5", "1e400", "abc", "1e-400",
        "0x1.8p-1074", "0x0.fffffffffffff8p-1022", "1e-310", "0.0", "4.9406564584124654e-324",
        "2.4703282292062328e-324", "1.5_0"
    ]
    each x in xs:
        check(x)
    end
    check(exact_tiny())
end
EOS
build sd.salam --libc=system -o sd_sys
build sd.salam --libc=salam -o sd_own
./sd_sys >sd_sys.out
./sd_own >sd_own.out
if cmp -s sd_sys.out sd_own.out; then
    echo "strtod: same as the system libc"
else
    diff sd_sys.out sd_own.out
fi

echo "== malloc_trim gives freed blocks back"
cat >trim.salam <<'EOS'
import io

extern:
    func malloc(n: u64): void*
    func free(p: void*)
    func malloc_trim(pad: u64): int
end

func rss_kb(): int:
    data := io.ReadFile("/proc/self/status")
    at := data.Find("VmRSS:")
    rest := data.Substr(at + 6, data.Len() - at - 6).Trim()
    ret rest.Split(" ").Get(0).ToInt()
end

func main:
    mut ptrs := Vector {} as Vector<void*>
    repeat 1500 in i:
        n := (30000 + (i % 7) * 4096) as u64
        p := malloc(n) as u8*
        p[0] = 1
        p[n - 1] = 1
        ptrs.Push(p as void*)
    end
    each p in ptrs:
        free(p)
    end
    before := rss_kb()
    t := malloc_trim(0 as u64)
    after := rss_kb()
    q := malloc(30000) as u8*
    q[29999] = 7
    println t, before - after > before / 4, q[29999]
end
EOS
build trim.salam --libc=salam -o trim_own
./trim_own

echo "== cross builds need no sysroot"
for t in aarch64-linux-gnu riscv64-linux-gnu; do
    build app.salam --libc=salam --target=$t -o app_$t
    echo "$t machine $(od -An -tu2 -j18 -N2 app_$t | tr -d ' ')"
    static_check app_$t
done

echo "== the llvm backend keeps atomics inline for the salam libc"
real=$(command -v clang-22 || command -v clang)
mkdir cc
cat >cc/clang-22 <<EOS
#!/bin/sh
case "\$*" in *--target=aarch64*) set -- -moutline-atomics "\$@" ;; esac
exec "$real" "\$@"
EOS
chmod +x cc/clang-22
if PATH="$work/cc:$PATH" "$salam" build app.salam --backend=llvm --libc=salam --target=aarch64-linux-gnu \
    -o app_llvm_a64 --force --no-color >llvm.log 2>&1; then
    static_check app_llvm_a64
else
    grep -m5 -E "ERROR|undefined" llvm.log
fi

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

echo "== --static-pie runs with the salam libc"
build app.salam --libc=salam --static-pie -o pie_own
./pie_own >pie.out
echo "rc=$?"
cmp -s own.out pie.out || echo "the static PIE prints something else"
static_check pie_own

echo "== --static-pie is refused for riscv64"
"$salam" build app.salam --libc=salam --static-pie --target=riscv64-linux-gnu -o pie_rv --no-color >pie.log 2>&1
grep -q "not riscv64" pie.log && echo "refused"

echo "== the default picks the salam libc"
build app.salam -o app_auto
once
./app_auto >auto.out
cmp -s own.out auto.out || echo "the default build prints something else"
static_check app_auto
cat >throws.salam <<'EOS'
import conv

func main:
    try:
        println try conv.ParseInt("12")
    catch e:
        println e.message
    end
end
EOS
build throws.salam -o throws_auto
grep "^error" build.log
./throws_auto
static_check throws_auto
SALAM_LIBC=system build app.salam -o app_env
readelf -l app_env | grep -q INTERP && echo "SALAM_LIBC=system links the system libc"

echo "== an exported name wins over the salam libc"
cat >own_raise.salam <<'EOS'
extern:
    func abort()
end

export:
    func raise(code: i32): i32:
        println "own raise", code
        ret code + 1
    end
end

func main:
    println raise(6 as i32)
    abort()
end
EOS
for c in salam system; do
    build own_raise.salam --libc=$c -o own_raise_$c
    ./own_raise_$c >own_raise_$c.out 2>/dev/null
    echo "rc=$?"
    cat own_raise_$c.out
done

echo "== the default falls back to the system libc"
cat >gap.salam <<'EOS'
extern:
    func iconv_open(dst: str, src: str): void*
end

func main:
    println iconv_open("UTF-8", "LATIN1") != null
end
EOS
build gap.salam -o gap_auto
./gap_auto
readelf -l gap_auto | grep -q INTERP && echo "a C function the salam libc lacks: system libc"
build lib.salam -o lib_auto
once
readelf -l lib_auto | grep -q INTERP && echo "link dynamic z: system libc"
cat >dyn.salam <<'EOS'
extern:
    func dlopen(name: void*, mode: i32): void*
end

func main:
    n := "libm.so.6"
    println dlopen(n as void*, 2 as i32) != null
end
EOS
build dyn.salam -o dyn_auto
once
./dyn_auto
readelf -l dyn_auto | grep -q INTERP && echo "declares dlopen: system libc"
cat >loader.salam <<'EOS'
extern:
    func dlsym(h: void*, name: void*): void*
end

pub func Say(text: str):
    n := "puts"
    f := dlsym(0 as void*, n as void*) as extern func (void*) i32
    f(text as void*)
end
EOS
cat >user.salam <<'EOS'
include loader "loader.salam"

func main:
    loader.Say("found through dlsym")
end
EOS
build user.salam -o user_auto
once
./user_auto
readelf -l user_auto | grep -q INTERP && echo "an included file declares dlsym: system libc"
build dyn.salam --libc=salam -o dyn_own
./dyn_own
static_check dyn_own

echo "== the default keeps the system libraries on macOS and Windows"
build app.salam --target=x86_64-apple-macos -o app_mac
[ "$(head -c 4 app_mac | od -An -tx1 | tr -d ' ')" = "cffaedfe" ] && echo "macOS: Mach-O"
build app.salam --target=x86_64-windows-msvc -o app_win.exe
[ "$(head -c 2 app_win.exe)" = "MZ" ] && echo "Windows: PE"
