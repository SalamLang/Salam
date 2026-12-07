#!/bin/sh
# Tests the user wide package build cache of development builds: reuse across
# programs, invalidation, the cases that must not use it, damaged and
# unwritable caches, concurrent builds, names that look generated, sources
# that change during a build, the fallback builds and cleaning.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
mkdir -p "$work/lib/std"
cp -R "$root/std/." "$work/lib/std"
export SALAM_STD="$work/lib/std"
export SALAM_CACHE="$work/cache"
unset SALAM_PKG_CACHE SALAM_BUILD_DIR
cd "$work" || exit 1

cc=${CC:-}
if [ -z "$cc" ]; then
    for c in cc gcc clang; do
        if command -v "$c" >/dev/null 2>&1; then
            cc=$c
            break
        fi
    done
fi

pkg() {
    mkdir -p "$SALAM_STD/cachedemo"
    cat >"$SALAM_STD/cachedemo/cachedemo.salam" <<EOF
package cachedemo

if CACHE_DEMO:
    pub func Flavor(): str: ret "defined" end
else:
    pub func Flavor(): str: ret "plain" end
end

pub func Greeting(): str: ret "$1" end

pub func Never(): int: ret 41 end
EOF
}

prog() {
    mkdir -p "$1"
    cat >"$1/main.salam" <<EOF
import str
import cachedemo

func main:
    println "$1", str.Upper("ok"), cachedemo.Greeting(), cachedemo.Flavor()
end
EOF
}

build() {
    dir=$1
    shift
    (cd "$dir" && "$salam" build main.salam --output=app --backend=c --cc="$cc" --log-level=info --no-color "$@") >"$dir.log" 2>&1 || {
        echo "build of $dir failed"
        cat "$dir.log"
        exit 1
    }
}

run() {
    "./$1/app"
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

pkg v1

echo "== first program fills the cache, a second one reuses it"
prog one
build one
summary one
run one
prog two
build two
summary two
run two

mkdir -p wider
cat >wider/main.salam <<'EOF2'
import str
import encoding.json
import cachedemo

struct Local:
    pub n: int = 7
end

func main:
    local := Local {}
    println "wider", str.Upper("ok"), cachedemo.Greeting(), cachedemo.Flavor(), local.n, json.Minify("[ 1 ]")
end
EOF2
build wider
summary wider
run wider

echo "== a changed package source"
pkg v2
prog three
build three
summary three
# shellcheck disable=SC2046
set -- $(counts three)
echo "recompiled packages: $2"
run three

echo "== defines"
build one -DCACHE_DEMO
summary one
run one
build one
summary one
run one

echo "== builds that never use the cache"
for flag in --release --no-pkg-cache -g --lto; do
    build two "$flag"
    echo "$flag"
    summary two
    run two
done
SALAM_PKG_CACHE=0 build two
echo "SALAM_PKG_CACHE=0"
summary two

echo "== damaged entries"
find "$SALAM_CACHE" -name '*.o' | while read -r f; do
    echo junk >"$f"
done
prog four
build four
summary four
run four
prog five
build five
summary five

echo "== unusable cache"
echo file >"$work/not-a-dir"
prog six
SALAM_CACHE="$work/not-a-dir" build six
summary six
run six

echo "== concurrent builds on an empty cache"
rm -rf "$SALAM_CACHE"
for n in c1 c2 c3 c4; do
    prog "$n"
done
for n in c1 c2 c3 c4; do
    build "$n" &
done
wait
for n in c1 c2 c3 c4; do
    run "$n"
done
leftover=$(find "$SALAM_CACHE" -name '*.tmp-*' | wc -l | tr -d ' ')
echo "temporary files left: $leftover"
prog c5
build c5
summary c5

recompiled() {
    # shellcheck disable=SC2046
    set -- "$1" $(counts "$1")
    echo "$1: recompiled $3"
}

echo "== names that only look generated stay apart"
named() {
    mkdir -p "$SALAM_STD/namedemo"
    cat >"$SALAM_STD/namedemo/namedemo.salam" <<EOF
package namedemo

pub func Doubled(n: int): int:
    $1 := n * 2
    ret $1
end
EOF
    mkdir -p "$2"
    cat >"$2/main.salam" <<EOF
import namedemo

func main:
    println "$2", namedemo.Doubled(21)
end
EOF
}
named __item12 n1
build n1
run n1
named __item34 n2
build n2
recompiled n2
run n2

real_cc=$(command -v "$cc")
mkdir shim
{
    echo '#!/bin/sh'
    echo 'if [ -n "${CACHE_DEMO_EDIT:-}" ]; then'
    echo '    case " $* " in *" -c "*)'
    echo '        for a in "$@"; do'
    echo '            case "$a" in *salam_mod_cachedemo.c) echo "extern int cachedemo_edited;" >>"${a%.c}.h" ;; esac'
    echo '        done ;;'
    echo '    esac'
    echo 'fi'
    echo "exec '$real_cc' \"\$@\""
} >shim/swapcc
chmod +x shim/swapcc

echo "== a source that changes while it is compiled is not published"
prog e1
(
    CACHE_DEMO_EDIT=1
    export CACHE_DEMO_EDIT
    PATH="$work/shim:$PATH" build e1 --cc=swapcc
) || exit 1
run e1
prog e2
PATH="$work/shim:$PATH" build e2 --cc=swapcc
recompiled e2
run e2
prog e3
PATH="$work/shim:$PATH" build e3 --cc=swapcc
recompiled e3

{
    echo '#!/bin/sh'
    echo 'case " $* " in *" -ffunction-sections "*)'
    echo '    for a in "$@"; do'
    echo '        case "$a" in *salam_mod_cachedemo.c)'
    echo '            case " $* " in *" -c "*)'
    echo '                while [ "$1" != -o ]; do shift; done'
    echo "                exec '$real_cc' -x c -c /dev/null -o \"\$2\" ;;"
    echo '            esac ;;'
    echo '        esac'
    echo '    done ;;'
    echo 'esac'
    echo "exec '$real_cc' \"\$@\""
} >shim/linkcc
chmod +x shim/linkcc

echo "== a failing cached link falls back"
prog l1
(cd l1 && PATH="$work/shim:$PATH" SALAM_CACHE="$work/linkcache" "$salam" build main.salam --output=app --backend=c --cc=linkcc --no-color) >l1.log 2>&1 || echo "fallback build failed"
grep -c "building again without it" l1.log
run l1

echo "== a failing cached build falls back"
{
    echo '#!/bin/sh'
    echo 'for a in "$@"; do [ "$a" = -ffunction-sections ] && exit 1; done'
    echo "exec '$real_cc' \"\$@\""
} >shim/shimcc
chmod +x shim/shimcc
prog seven
(cd seven && PATH="$work/shim:$PATH" "$salam" build main.salam --output=app --backend=c --cc=shimcc --no-color) >seven.log 2>&1 || echo "fallback build failed"
grep -c "building again without it" seven.log
run seven

echo "== clean"
"$salam" deps clean-build --no-color | sed -n 's/^removed [1-9][0-9]* cached object.*/removed cached objects/p'
[ -e "$SALAM_CACHE/salam/pkgcache" ] || echo "cache directory gone"
