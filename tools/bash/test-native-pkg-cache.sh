#!/bin/sh
# Tests the package object cache of the native and LLVM backends: library
# objects are reused across programs and edits, calls and runtime state cross
# the object boundary correctly, and stale or damaged entries are never
# linked. BACKEND picks the backend (native by default).

set -u

backend=${BACKEND:-native}
salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
mkdir -p "$work/lib/std"
cp -R "$root/std/." "$work/lib/std"
export SALAM_STD="$work/lib/std"
export SALAM_CACHE="$work/cache"
unset SALAM_PKG_CACHE SALAM_BUILD_DIR SALAM_LINKER SALAM_NG_OFF
cd "$work" || exit 1

pkg() {
    mkdir -p "$SALAM_STD/cachedemo"
    cat >"$SALAM_STD/cachedemo/cachedemo.salam" <<EOF
@fa "انبارک"
@en "cachedemo"
package cachedemo

const TABLE := [11, 22, 33, 44]

mut calls := 0

pub struct Pair:
    pub a: i64 = 0 as i64
    pub b: i64 = 0 as i64
end

pub struct Mixed:
    pub x: f64 = 0.0
    pub n: int = 0
    pub name: str = ""
end

pub struct Big:
    pub items: i64[8] = [0 as i64, 0, 0, 0, 0, 0, 0, 0]
end

pub noinline func Swap(p: Pair): Pair:
    calls++
    ret Pair { a = p.b, b = p.a }
end

pub noinline func Blend(m: Mixed, k: f64): Mixed:
    calls++
    ret Mixed { x = m.x * k, n = m.n + 1, name = m.name + "!" }
end

pub noinline func Fill(seed: i64): Big:
    mut b := Big {}
    repeat 8 in i:
        b.items[i] = seed + (i as i64)
    end
    ret b
end

pub noinline func Total(b: Big): i64:
    mut t := 0 as i64
    repeat 8 in i:
        t += b.items[i]
    end
    ret t
end

pub noinline func Squares(n: int): Vector<int>:
    mut v := Vector {} as Vector<int>
    repeat n in i:
        v.Push(i * i)
    end
    ret v
end

pub noinline func Half(n: int): int?:
    if n % 2 == 0:
        ret (n / 2) as int?
    end
    ret null
end

pub noinline func Divide(a: i128, b: i128): i128:
    ret a / b
end

pub noinline func Apply(p: Pair, f: func (Pair) Pair): Pair:
    ret f(p)
end

pub noinline func Doubler(k: int): int:
    twice := (n: int): ret n * 2 + k end
    ret twice(k)
end

pub noinline func Even(p: Pair, n: int): Pair:
    if n == 0:
        ret p
    end
    ret Odd(Pair { a = p.a + (1 as i64), b = p.b }, n - 1)
end

pub noinline func Odd(p: Pair, n: int): Pair:
    if n == 0:
        ret p
    end
    ret Even(Pair { a = p.a, b = p.b + (2 as i64) }, n - 1)
end

pub noinline func Say(word: str):
    println "library", word
    print "part "
end

pub noinline func Calls(): int:
    ret calls
end

@fa "جدولی"
@en "Table"
pub noinline func Table(i: int): int: ret TABLE[i] end

pub func Greeting(): str: ret "$1" end
EOF
}

prog() {
    mkdir -p "$1"
    cat >"$1/main.salam" <<EOF
import str
import cachedemo

func main:
    println "$1", str.Upper("ok"), cachedemo.Greeting()
    s := cachedemo.Swap(cachedemo.Pair { a = 1 as i64, b = 2 as i64 })
    println s.a, s.b
    m := cachedemo.Blend(cachedemo.Mixed { x = 1.5, n = 4, name = "m" }, 4.0)
    println m.x, m.n, m.name
    println cachedemo.Total(cachedemo.Fill(100 as i64))
    mut v := cachedemo.Squares(5)
    defer v.Free()
    println v
    mut even := null as int?
    even = cachedemo.Half(10)
    mut odd := 1 as int?
    odd = cachedemo.Half(7)
    println even.UnwrapOr(-1), odd.UnwrapOr(-1)
    big := (1000000000000 as i128) * (1000000000000 as i128)
    println cachedemo.Divide(big, 7 as i128)
    bump := (p: cachedemo.Pair): ret cachedemo.Pair { a = p.a + (10 as i64), b = p.b } end
    r := cachedemo.Apply(s, bump)
    println r.a, r.b, cachedemo.Doubler(5)
    e := cachedemo.Even(cachedemo.Pair { a = 10 as i64, b = 20 as i64 }, 7)
    println e.a, e.b
    println "main first"
    cachedemo.Say("one")
    println "main second"
    print "main part "
    cachedemo.Say("two")
    println "end", cachedemo.Calls()
end
EOF
}

build() {
    dir=$1
    shift
    (cd "$dir" && "$salam" build main.salam --output=app --log-level=info --no-color "$@") >"$dir.log" 2>&1 || {
        echo "build of $dir failed"
        cat "$dir.log"
        exit 1
    }
}

native() {
    dir=$1
    shift
    build "$dir" --backend="$backend" "$@"
}

run() {
    "./$1/app" | cat
}

counts() {
    sed -n 's/.*package cache: reused \([0-9]*\), compiled \([0-9]*\).*/\1 \2/p' "$1.log"
}

summary() {
    # shellcheck disable=SC2046
    set -- "$1" $(counts "$1")
    if [ $# -lt 3 ]; then
        echo "$1: cache not used"
        return
    fi
    hit=no
    miss=no
    [ "$2" -gt 0 ] && hit=yes
    [ "$3" -gt 0 ] && miss=yes
    echo "$1: reused=$hit compiled=$miss"
}

same() {
    run "$1" >"$1.cached"
    native "$1" --no-pkg-cache
    run "$1" >"$1.whole"
    if cmp -s "$1.cached" "$1.whole"; then
        echo "$1: same output as a whole build"
    else
        echo "$1: output differs from a whole build"
        diff "$1.whole" "$1.cached"
    fi
}

pkg v1

echo "== first program fills the cache, a second one reuses it"
prog one
native one
summary one
run one
same one
prog two
native two
summary two
run two | head -n 1

echo "== editing the program keeps the library objects"
sed -i 's/    println "main first"/    triple := (n: int): ret n * 3 end\n    println triple(14), "edited"\n    println "main first"/' two/main.salam
native two
summary two
run two | grep edited

if [ "$backend" = native ]; then
    echo "== the default backend uses it too"
    build two
    summary two
fi

echo "== a changed package source"
pkg v2
prog three
native three
# shellcheck disable=SC2046
set -- $(counts three)
echo "recompiled packages: $2"
run three | head -n 1

echo "== threads"
mkdir -p threads
cat >threads/main.salam <<'EOF'
import sync
import cachedemo

mut lock := sync.NewMutex()

func worker:
    repeat 50:
        sync.Lock(lock)
        cachedemo.Say("thread")
        println "done"
        sync.Unlock(lock)
    end
end

func main:
    a := spawn(worker)
    b := spawn(worker)
    join(a)
    join(b)
    println ""
    println "joined"
end
EOF
native threads
summary threads
run threads | sort | uniq -c | sed 's/^ *//'

echo "== --force rebuilds every library object"
native three --force
summary three

echo "== builds that never use the cache"
for flag in --release --no-pkg-cache -g --linker=system; do
    native two "$flag"
    echo "$flag"
    summary two
done
SALAM_PKG_CACHE=0 native two
echo "SALAM_PKG_CACHE=0"
summary two
if [ "$backend" = native ]; then
    SALAM_NG_OFF=gvn native two
    echo "SALAM_NG_OFF=gvn"
    summary two
fi

echo "== damaged entries"
find "$SALAM_CACHE" -name '*.o' | while read -r f; do
    echo junk >"$f"
done
prog four
native four
summary four
run four | head -n 1
native four
summary four

echo "== a cached object that does not link falls back"
rm -rf "$SALAM_CACHE"
prog filled
native filled
first=$(find "$SALAM_CACHE" -name '*.o' | sort | head -n 1)
find "$SALAM_CACHE" -name '*.o' | while read -r f; do
    [ "$f" = "$first" ] && continue
    cp "$first" "$f"
    cp "${first%.o}.sum" "${f%.o}.sum"
done
prog broken
native broken
grep -c "building again without it" broken.log
summary broken
run broken | head -n 1
native broken
summary broken
native broken
summary broken

echo "== the size limit drops old objects"
objects() { find "$SALAM_CACHE" -name '*.o' | wc -l | tr -d ' '; }
before=$(objects)
export SALAM_PKG_CACHE_MAX_MB=0
native two --force
[ "$(objects)" -ge "$before" ] && echo "no limit keeps every object"
export SALAM_PKG_CACHE_MAX_MB=junk
native two --force
[ "$(objects)" -ge "$before" ] && echo "a bad limit keeps the default"
stale="$SALAM_CACHE/salam/pkgcache/stale"
head -c 2000000 /dev/zero >"$stale.o"
echo sum >"$stale.sum"
touch -t 200001010000 "$stale.o"
export SALAM_PKG_CACHE_MAX_MB=1
native two --force
[ ! -e "$stale.o" ] && [ ! -e "$stale.sum" ] && echo "old objects dropped"
[ "$(objects)" -ge "$before" ] && echo "new objects kept"
unset SALAM_PKG_CACHE_MAX_MB
stamp="$SALAM_CACHE/salam/pkgcache/.trimmed"
native two --force
[ -e "$stamp" ] && echo "trim stamp written"
touch -d '-100 seconds' "$stamp"
touch -d '-50 seconds' "$work/trim-ref"
rm -f two/app
native two
[ "$stamp" -nt "$work/trim-ref" ] && echo "warm build walked the cache" || echo "warm build skips the cache walk"
touch -d '-1000 seconds' "$stamp"
rm -f two/app
native two
[ "$stamp" -nt "$work/trim-ref" ] && echo "old stamp walks the cache again"
run two | head -n 1
tables() {
    rm -rf "$work/kept"
    mkdir -p "$work/kept" "$1"
    cat >"$1/main.salam"
    TMPDIR="$work/kept" native "$1" --keep-temp --force
    echo "$1: table definitions $(cat "$work"/kept/salam-unit-*.ll | grep -Ec '^@g\.cachedemo\.TABLE = (internal )?constant \[4')"
}

echo "== unused library tables stay out of the generated units"
tables unused <<'EOF'
import cachedemo

func main:
    println cachedemo.Greeting()
end
EOF
run unused
tables used <<'EOF'
import cachedemo

func main:
    println cachedemo.Table(1) + cachedemo.Table(3)
end
EOF
same used
run used
tables used_fa <<'EOF'
واردسازی انبارک

تابع ریشه:
    سرچاپ انبارک.جدولی(۲)
پایان
EOF
same used_fa
run used_fa

echo "== unusable cache"
echo file >"$work/not-a-dir"
prog five
SALAM_CACHE="$work/not-a-dir" native five
summary five
run five | head -n 1

echo "== concurrent builds on an empty cache"
rm -rf "$SALAM_CACHE"
for n in c1 c2 c3; do
    prog "$n"
done
for n in c1 c2 c3; do
    native "$n" &
done
wait
for n in c1 c2 c3; do
    run "$n" | head -n 1
done
leftover=$(find "$SALAM_CACHE" -name '*.tmp-*' | wc -l | tr -d ' ')
echo "temporary files left: $leftover"
native c1
summary c1

echo "== an object dropped while a build holds it"
rm -rf "$SALAM_CACHE" "$work/kept"
mkdir -p "$work/kept"
prog held
native held
# shellcheck disable=SC2046
set -- $(counts held)
root=$(($1 + $2))
(
    n=0
    while [ "$n" -lt 1200 ]; do
        ls "$work"/kept/salam-unit-*-"$root".o.ll >/dev/null 2>&1 && break
        sleep 0.01
        n=$((n + 1))
    done
    find "$SALAM_CACHE" -name '*.o' -delete
) &
TMPDIR="$work/kept" native held --keep-temp
wait
grep -Ec 'cannot open|building again without it' held.log
summary held
run held | head -n 1
native held

echo "== clean"
"$salam" deps clean-build --no-color | sed -n 's/^removed [1-9][0-9]* cached object.*/removed cached objects/p'
[ -e "$SALAM_CACHE/salam/pkgcache" ] || echo "cache directory gone"
