#!/bin/sh
# Checks static-PIE output of the built-in linker: the executable must be ET_DYN
# with PT_DYNAMIC, no PT_INTERP, no DT_NEEDED and only RELATIVE relocations,
# and (when a runner is given) must run and print the expected lines. It is
# built once with the Salam libc and once with musl's rcrt1.o.
#
# Usage: SALAM_MUSL_SYSROOT=<musl sysroot with rcrt1.o> \
#        tools/bash/native-static-pie-check.sh <salam> <x86_64|aarch64> [runner]
#        tools/bash/native-static-pie-check.sh run <stage>
#   Use `env` as the runner for a target the host runs directly. Without a
#   runner only the ELF structure is checked. With SALAM_STATIC_PIE_STAGE set,
#   the programs and their expected output are copied there; `run` then runs
#   them on a machine of that architecture without a compiler. A missing
#   rcrt1.o skips the check, except when CI is set, where it fails.

set -u
if [ "$1" = run ]; then
    dir=$2
    fail=0
    n=0
    for p in "$dir"/pie-*; do
        [ -f "$p" ] || continue
        chmod +x "$p"
        out=$("$p" 2>&1)
        rc=$?
        if [ "$rc" != 0 ] || [ "$out" != "$(cat "$dir/expected.txt")" ]; then
            echo "FAIL: ${p##*/} exit $rc, output '$out'"
            fail=1
        else
            echo "native static-pie run: ${p##*/} ok"
        fi
        n=$((n + 1))
    done
    [ "$n" = 2 ] || {
        echo "FAIL: expected 2 programs in $dir, found $n"
        fail=1
    }
    exit "$fail"
fi
SALAM=$1
case "$SALAM" in /*) ;; */*) SALAM="$(pwd)/$SALAM" ;; esac
ARCH=$2
RUNNER=${3:-}
STAGE=${SALAM_STATIC_PIE_STAGE:-}
case "$STAGE" in "" | /*) ;; *) STAGE="$(pwd)/$STAGE" ;; esac
SR=${SALAM_MUSL_SYSROOT:?set SALAM_MUSL_SYSROOT}
case "$SR" in /*) ;; *) SR="$(pwd)/$SR" ;; esac
if [ ! -f "$SR/rcrt1.o" ]; then
    echo "native static-pie check: $SR has no rcrt1.o, skipped"
    [ -z "${CI:-}" ]
    exit
fi
export SALAM_MUSL_SYSROOT="$SR"
READELF=$(command -v llvm-readelf || command -v readelf)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work" || exit 1
cat >pie.salam <<'SALAM'
import mem
import thread

mut names := ["alpha", "beta", "gamma"]

func twice(x: int): int:
    ret x * 2
end

func square(x: int): int:
    ret x * x
end

func worker(out: i64*):
    mut total := 0 as i64
    repeat 1000 in i:
        v := Vector {} as Vector<int>
        v.Push(i)
        total += v.Get(0) as i64
        v.Free()
    end
    out[0] = total
end

func main:
    mut ops := Vector {} as Vector<func (int) int>
    ops.Push((x): ret twice(x) end)
    ops.Push((x): ret square(x) end)
    each op in ops:
        println op(7)
    end
    m := HashMap {} as HashMap<str, int>
    repeat 3 in i:
        m.Put(names[i], i + 1)
    end
    println m.Get("gamma")
    mut res: i64[4]
    mut hs: i64[4]
    repeat 4 in k:
        res[k] = mem.Allocate(8 as u64) as i64
        hs[k] = spawn(worker, res[k] as i64*)
    end
    repeat 4 in k:
        thread.Join(thread.New(hs[k]))
    end
    repeat 4 in k:
        p := res[k] as i64*
        println p[0]
    end
    println 1.5 * 3.0
    println "static pie ok"
end
SALAM
printf '%s\n' 14 49 3 499500 499500 499500 499500 4.5 "static pie ok" >expected.txt
fail=0
for libc in salam musl; do
    exe=pie-$libc
    if ! "$SALAM" build pie.salam --backend=native --target="$ARCH-linux-musl" \
        --libc="$libc" --static-pie --output="$exe" --log-level=error >build.log 2>&1; then
        cat build.log
        echo "FAIL: $libc: build"
        fail=1
        continue
    fi
    hdr=$("$READELF" -W -h -l -d "$exe" 2>&1)
    echo "$hdr" | grep -q "Type:.*DYN" || {
        echo "FAIL: $libc: not ET_DYN"
        fail=1
    }
    echo "$hdr" | grep -q "DYNAMIC" || {
        echo "FAIL: $libc: no PT_DYNAMIC"
        fail=1
    }
    echo "$hdr" | grep -q "INTERP" && {
        echo "FAIL: $libc: has PT_INTERP"
        fail=1
    }
    echo "$hdr" | grep -q "NEEDED" && {
        echo "FAIL: $libc: has DT_NEEDED"
        fail=1
    }
    relocs=$("$READELF" -W -r "$exe" 2>&1 | grep -o 'R_[A-Z0-9_]*')
    [ -n "$relocs" ] || {
        echo "FAIL: $libc: no relocations"
        fail=1
    }
    echo "$relocs" | grep -qv '_RELATIVE$' && {
        echo "FAIL: $libc: a relocation is not RELATIVE"
        fail=1
    }
    if [ -n "$RUNNER" ]; then
        out=$($RUNNER "./$exe" 2>&1)
        rc=$?
        if [ "$rc" != 0 ] || [ "$out" != "$(cat expected.txt)" ]; then
            echo "FAIL: $libc: exit $rc, output '$out'"
            fail=1
        fi
    fi
    if [ -n "$STAGE" ]; then
        mkdir -p "$STAGE"
        cp "$exe" expected.txt "$STAGE/" || fail=1
    fi
done
[ "$fail" = 0 ] && echo "native static-pie check ($ARCH): ok"
exit "$fail"
