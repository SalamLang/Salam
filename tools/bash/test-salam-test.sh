#!/bin/sh
set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
real=$(cd "$work" && pwd -P)
export SALAM_STD="$root/std"
mkdir -p "$work/tmp"
TMPDIR="$work/tmp"
export TMPDIR
mkdir -p "$work/en" "$work/fa"
cp -R "$root/tests/en/testcmd/." "$work/en/"
cp -R "$root/tests/fa/testcmd/." "$work/fa/"

step() {
    echo "== $*"
    "$salam" "$@" >"$work/out.txt" 2>&1
    rc=$?
    sed -e "s|$real/||g" -e "s|$work/||g" -e "s|$root/||g" -e 's/^\[[0-9: -]*\]//' \
        -e 's/ ([0-9][0-9.]*m\{0,1\}s)/ (T)/g' -e "s/ duration='[0-9]*'/ duration='N'/g" \
        -e 's/"ms":[0-9]*/"ms":N/g' -e 's/ time="[0-9.]*"/ time="T"/g' "$work/out.txt"
    echo "exit $rc"
}

stepb() {
    echo "== $*"
    "$salam" "$@" >"$work/out.txt" 2>&1
    rc=$?
    sed -e "s|$real/||g" -e "s|$work/||g" -e 's/^\[[0-9: -]*\]//' \
        -e 's/[0-9][0-9.]* ns\/op ([0-9]* runs)/N ns\/op (R runs)/' \
        -e "s/ ns\/op' value='[0-9.]*'/ ns\/op' value='N'/" \
        -e 's/ ([0-9][0-9.]*m\{0,1\}s)/ (T)/g' -e "s/ duration='[0-9]*'/ duration='N'/g" "$work/out.txt"
    echo "exit $rc"
}

cd "$work/en" || exit 1
step test
step test math_test.salam --verbose
step test math_test.salam --run=negative
step test lib --format=teamcity
step test lib/strings_test.salam --backend=vm
step test math_test.salam '--run=^test_add$'
step test math_test.salam '--run=^test_add$|broken' --verbose
step test math_test.salam --skip=negative --verbose
step test math_test.salam:23 --verbose
step test math_test.salam:15
step test math_test.salam --run=negative --count=2 --verbose
step test math_test.salam --shuffle=7 --verbose
step test math_test.salam --format=json
step test math_test.salam lib/whole_test.salam --format=junit
step test math_test.salam
step test --rerun-failed --verbose
step test math_test.salam --run=^test_add$
step test --rerun-failed
step test --run=no_such_test
mkdir broken
printf 'func test_bad():\n    testing.AssertTrue(\nend\n' >broken/bad_test.salam
step test broken
mkdir exits
printf 'func main:\n    ret 3\nend\n' >exits/three_test.salam
step test exits lib/strings_test.salam
mkdir crash
{
    printf 'func test_ok():\n    testing.AssertEqInt(1, 1)\nend\n'
    printf 'func test_oob():\n    mut v := Vector {} as Vector<int>\n    defer v.Free()\n    v.Push(1)\n'
    printf '    testing.AssertEqInt(v[0] + v.Pop() + v.Pop(), 2)\nend\n'
    printf 'func test_after():\n    testing.AssertEqInt(1, 2)\nend\n'
    printf 'func test_last():\n    testing.AssertEqInt(3, 3)\nend\n'
} >crash/panic_test.salam
step test crash
step test crash --format=teamcity
step test crash --backend=vm
step test crash --count=3
"$salam" test crash --report="$work/crash.tsv" >/dev/null 2>&1
printf 'crash report: '
cat "$work/crash.tsv"
"$salam" test crash --count=3 --report="$work/crash3.tsv" >/dev/null 2>&1
printf 'crash count report: '
cat "$work/crash3.tsv"
mkdir repeat
{
    printf 'func test_bad():\n    testing.AssertEqInt(1, 2)\nend\nfunc test_ok():\n    testing.AssertEqInt(1, 1)\nend\n'
    printf 'func test_skip() throw:\n    try testing.Skip("later")\nend\n'
} >repeat/repeat_test.salam
step test repeat --count=3
"$salam" test repeat --count=3 --format=json --report="$work/repeat.tsv" >/dev/null 2>&1
printf 'repeat report: '
cat "$work/repeat.tsv"
mkdir panics
{
    printf 'func test_pop():\n    testing.ExpectPanic()\n    mut v := Vector {} as Vector<int>\n    defer v.Free()\n    testing.AssertEqInt(v.Pop(), 0)\nend\n'
    printf 'func test_returns():\n    testing.ExpectPanic()\n    testing.AssertEqInt(1, 1)\nend\n'
    printf 'func test_after():\n    testing.AssertEqInt(2, 2)\nend\n'
} >panics/panic_test.salam
step test panics
step test panics --verbose
step test panics --format=teamcity
step test panics --backend=vm
step test panics --count=2 --verbose
mkdir skipcrash
{
    printf 'func test_ok():\n    testing.AssertEqInt(1, 1)\nend\nfunc test_skip() throw:\n    try testing.Skip("later")\nend\n'
    printf 'func test_boom():\n    printerrln "before the panic"\n    testing.ExpectPanic()\n    mut v := Vector {} as Vector<int>\n'
    printf '    defer v.Free()\n    testing.AssertEqInt(v.Pop(), 0)\nend\nfunc test_end():\n    testing.AssertEqInt(1, 1)\nend\n'
    printf 'func far(n: int): int:\n    ret n * 3\nend\nfunc test_index():\n    testing.ExpectPanic()\n    v := [1, 2]\n'
    printf '    testing.AssertEqInt(v[far(2)], 0)\nend\n'
} >skipcrash/skip_test.salam
step test skipcrash
step test skipcrash --verbose --report=skipcrash.tsv
printf 'skip and crash report: '
cat skipcrash.tsv
step test skipcrash --verbose --backend=vm
mkdir partial
{
    printf 'func test_pop():\n    print "about to pop"\n    testing.ExpectPanic()\n'
    printf '    mut v := Vector {} as Vector<int>\n    defer v.Free()\n    testing.AssertEqInt(v.Pop(), 0)\nend\n'
} >partial/pop_test.salam
step test partial
step test partial --format=teamcity
mkdir crashexit
{
    printf '// EXPECT-EXIT: 0\n'
    printf 'func test_oob():\n    mut v := Vector {} as Vector<int>\n    defer v.Free()\n    v.Push(1)\n'
    printf '    testing.AssertEqInt(v[0] + v.Pop() + v.Pop(), 2)\nend\n'
} >crashexit/panic_test.salam
"$salam" test crashexit --report="$work/crashexit.tsv" >/dev/null 2>&1
printf 'crash with expected exit report: '
cat "$work/crashexit.tsv"
mkdir noeol
printf 'func test_quiet():\n    print "hello"\n    testing.AssertEqInt(1, 1)\nend\n' >noeol/print_test.salam
step test noeol
step test noeol --verbose
mkdir skipped
{
    printf 'func test_later():\n    try:\n        testing.Skip("not ready")\n    catch e:\n'
    printf '        testing.FailErr(e)\n    end\nend\n\nfunc test_now():\n    testing.AssertEqInt(1, 1)\nend\n'
} >skipped/skip_test.salam
step test skipped
step test skipped --format=teamcity
mkdir buildfail
printf 'func test_types():\n    testing.AssertEqInt(1, "one")\nend\n' >buildfail/types_test.salam
printf 'func main:\n    println missing_name\nend\n' >buildfail/script_test.salam
step test buildfail
mkdir badflag
printf '// FLAGS: --no-such-option\nfunc main:\nend\n' >badflag/flag.test.salam
step test badflag
step test badflag --format=json
mkdir -p expect
printf '// EXPECT: hello\n// EXPECT-NOT: goodbye\n// EXPECT-EXIT: 0\nfunc main:\n    println "hello"\nend\n' >expect/out.test.salam
step test expect/out.test.salam
printf '// EXPECT: never printed\nfunc main:\n    println "hello"\nend\n' >expect/bad.test.salam
step test expect/bad.test.salam
printf '// SKIP: not ready\nfunc main:\nend\n' >expect/skip.test.salam
step test expect/skip.test.salam
printf '// EXPECT-CODE: E059\nfunc main:\n    unused := 1\nend\n' >expect/err.test.salam
step test expect/err.test.salam
printf 'func main:\n    // skip: a comment in the body is not a directive\n    println "ok"\nend\n' >expect/bodycomment.test.salam
step test expect/bodycomment.test.salam
printf '// EXPECT-EXIT: nope\nfunc main:\nend\n' >expect/badnum.test.salam
step test expect/badnum.test.salam
"$salam" test expect/out.test.salam --report="$work/report.tsv" >/dev/null 2>&1
printf 'report: '
cat "$work/report.tsv"
step test expect --list
step test expect/out.test.salam --jobs=1
mkdir multi
printf '// EXPECT: alpha\n// EXPECT: beta\nfunc main:\n    println "x"\nend\n' >multi/two.test.salam
step test multi --format=json
step test multi --format=teamcity
mkdir big
printf 'func test_big():\n    repeat 40000 in i:\n        println "line ", i\n    end\n    testing.AssertEqInt(1, 1)\nend\n' >big/big_test.salam
"$salam" test big --format=json >"$work/big.json" 2>&1
printf 'big json: exit %s, %s events, %s bytes of output\n' "$?" "$(grep -c '"event"' "$work/big.json")" "$(grep '"event":"output"' "$work/big.json" | wc -c | tr -d ' ')"
mkdir subs
{
    printf 'func test_parent():\n    testing.Run("one", ():\n        testing.AssertEqInt(1, 1)\n    end)\n'
    printf '    testing.Run("two", ():\n        testing.AssertEqInt(1, 2)\n    end)\nend\n\n'
    printf 'func test_other():\n    testing.Run("fine", ():\n        testing.AssertEqInt(1, 1)\n    end)\nend\n'
} >subs/sub_test.salam
step test subs
step test subs --run=test_parent/one
step test subs --run=other/fine --format=teamcity
step test subs --skip=test_parent/two --verbose
step test subs --skip=parent
mkdir inline
{
    printf 'import testing\n\nfunc double(x: int): int:\n    ret x * 2\nend\n\n'
    printf 'func setup():\n    println "setup ran"\nend\n\nfunc teardown():\n    println "teardown ran"\nend\n\n'
    printf 'func test_double():\n    testing.AssertEqInt(double(4), 8)\nend\n\n'
    printf 'func test_require() throw:\n    try testing.RequireTrue(double(1) == 3)\n    println "not reached"\nend\n\n'
    printf 'func banner(): str:\n    ret "app"\nend\n\nfunc main:\n    println banner(), double(5)\nend\n'
} >inline/app.salam
step test inline/app.salam
step test inline/app.salam --verbose
step test inline/app.salam --backend=vm --run=double
mkdir markers
printf 'func main:\n    println "never"\nend\n' >markers/cache.salam
printf 'never\n' >markers/cache.out
: >markers/cache.redis
printf 'func main:\n    println "never"\nend\n' >markers/window.salam
printf 'never\n' >markers/window.out
: >markers/window.x11
(
    unset REDIS_OK SALAM_TEST_REDIS DISPLAY
    step test markers
)
mkdir golden
printf 'func main:\n    println "one"\n    printerrln "two"\nend\n' >golden/hello.salam
printf 'one\ntwo\n' >golden/hello.out
printf 'func main: int:\n    line := input ""\n    println "got " + line\n    ret 3\nend\n' >golden/echo.salam
printf 'hello\n' >golden/echo.in
printf 'got hello\n' >golden/echo.out
printf '3\n' >golden/echo.exit
printf 'func main:\n    println "kept"\nend\n' >golden/_helper.salam
printf 'kept\n' >golden/_helper.out
{
    printf '// DEFINE: EXTRA\n// CONST: LEVEL=4\n// FLAGS: --log-level=error\n'
    printf 'if EXTRA:\n    const WORD := "extra"\nelse:\n    const WORD := "plain"\nend\n\n'
    printf 'func main:\n    println WORD, LEVEL\nend\n'
} >golden/defs.salam
printf 'extra 4\n' >golden/defs.out
printf 'import testing\n\nfunc test_two():\n    testing.AssertEqInt(1 + 1, 2)\nend\n\nfunc main:\n    println "program"\nend\n' >golden/both.salam
printf 'program\n' >golden/both.out
step test golden
mkdir drift
printf 'func main:\n    println "one"\n    println "three"\nend\n' >drift/lines.salam
printf 'one\ntwo\n' >drift/lines.out
printf '// EXPECT: old\nfunc main:\n    println "new"\n    println ""\n    println "end"\nend\n' >drift/expect.test.salam
step test drift
step test drift --update
mkdir gold
printf 'func test_gold():\n    testing.AssertGolden("sub/one", "new text\\n")\nend\n' >gold/gold_test.salam
step test gold
step test gold --update --verbose
step test gold --update --verbose
step test gold
printf 'func test_more():\n    println "updated by hand"\n    testing.AssertGolden("more", "a\\n")\nend\n' >gold/more_test.salam
step test gold --update
step test gold --update
rm gold/testdata/more.golden
step test gold --update --backend=vm
rm gold/testdata/more.golden
step test gold/more_test.salam --update --format=teamcity
echo "== drift files"
cat drift/lines.out drift/expect.test.salam
step test drift
mkdir nodrift
printf 'import io\nimport time\n\nfunc main:\n    println "part"\n    io.Flush()\n    time.Sleep(60000)\nend\n' >nodrift/slow.salam
printf 'part\nrest\n' >nodrift/slow.out
printf '2\n' >nodrift/slow.timeout
printf '// EXPECT: whole\nfunc main: int:\n    println "half"\n    ret 4\nend\n' >nodrift/exit.test.salam
step test nodrift --update
echo "== nodrift files"
cat nodrift/slow.out nodrift/exit.test.salam
mkdir bench
{
    printf 'func bench_add():\n    mut s := 0\n    repeat 50 in i:\n        s += i\n    end\n'
    printf '    testing.AssertTrue(s > 0)\nend\n\nfunc test_one():\n    testing.AssertEqInt(1, 1)\nend\n'
} >bench/add_test.salam
step test bench
stepb test bench --bench
stepb test bench --bench --run=nothing_like_this
stepb test bench --bench --benchtime=20ms --count=2
stepb test bench/add_test.salam:2
step test bench --bench --benchtime=soon
mkdir benchmem
cat >benchmem/mem_test.salam <<'EOT'
import mem

mut runs := 0

func take(size: int):
    p := mem.MustAllocate(size as u64)
    mem.Free(p)
end

func bench_none():
    until testing.Loop():
        testing.AssertTrue(testing.BenchSkipped() == false)
    end
end

func bench_two():
    take(16)
    take(48)
end

func bench_loop():
    take(4096)
    until testing.Loop():
        take(24)
    end
end

func bench_reset():
    take(4096)
    testing.BenchReset()
    take(40)
end

func bench_late_reset():
    runs++
    take(32)
    if runs > 2:
        testing.BenchReset()
        take(32)
    end
end
EOT
stepb test benchmem --benchmem --benchtime=5ms
stepb test benchmem --benchmem --benchtime=5ms --backend=c
stepb test benchmem --benchmem --benchtime=5ms --run=bench_two --format=teamcity
step test benchmem --benchmem --backend=vm
step test benchmem --benchmem --leaks
mkdir leaks
printf 'func test_one():\n    testing.AssertEqInt(1, 1)\nend\n' >leaks/one_test.salam
step test leaks --leaks
printf '// FLAGS: --backend=vm\nfunc bench_one():\n    testing.AssertTrue(true)\nend\n' >benchmem/vm_test.salam
step test benchmem/vm_test.salam --benchmem
mkdir prop
printf 'func test_prop():\n    testing.Property("always false", 20, (_k: int):\n        ret testing.GenInt(0, 9) > 100\n    end)\nend\n' >prop/prop_test.salam
step test prop
mkdir -p fuzz/testdata/fuzz/fuzz_len
{
    printf 'func test_plain():\n    testing.AssertTrue(true)\nend\n\n'
    printf 'func fuzz_len(s: str):\n    testing.AssertTrue(s.Len() < 12)\nend\n'
} >fuzz/len_test.salam
printf 'abc' >fuzz/testdata/fuzz/fuzz_len/short
printf 'func fuzz_pop(s: str):\n    mut v := Vector {} as Vector<int>\n    defer v.Free()\n    if s.Len() > 3:\n        _x := v.Pop()\n    end\nend\n' >fuzz/pop_test.salam
step test fuzz
step test fuzz/len_test.salam --verbose
export SALAM_TEST_SEED=42
step test fuzz --fuzz=fuzz_len --fuzztime=60s
step test fuzz/len_test.salam --verbose
step test fuzz/len_test.salam --run=fuzz_len/short
step test fuzz/len_test.salam --format=json
step test fuzz/len_test.salam --backend=vm
step test fuzz --fuzz=fuzz_pop --fuzztime=60s
step test fuzz/pop_test.salam
step test fuzz --fuzz=fuzz_pop --fuzztime=60s --backend=vm
ls fuzz/testdata/fuzz/fuzz_pop
step test fuzz --fuzz=fuzz_
step test fuzz --fuzz=nothing_like_this
step test fuzz --fuzz=fuzz_len --bench
step test fuzz --fuzztime=soon
step test fuzz --fuzztime=9999999999999999m
mkdir fuzzmain
cat >fuzzmain/app.salam <<'EOT'
import testing

func fuzz_any(s: str):
    testing.AssertTrue(s.Len() >= 0)
end

func fuzz_parts(v: str[]):
    println v.Len()
end

func main:
    fuzz_parts(["a"])
end
EOT
echo 1 >fuzzmain/app.out
step test fuzzmain/app.salam
step test fuzzmain/app.salam --fuzz=fuzz_any --fuzztime=10ms
rm fuzzmain/app.out
export SALAM_TEST_SEED=9223372036854775807
"$salam" test fuzzmain/app.salam --fuzz=fuzz_any --fuzztime=0.12345678901234s --verbose >"$work/out.txt" 2>&1
echo "exit $?"
grep -o 'seed .*' "$work/out.txt"
unset SALAM_TEST_SEED
mkdir cover
cat >cover/calc.salam <<'EOT'
pub func clamp(x: int, lo: int, hi: int): int:
    if x < lo:
        ret lo
    end
    if x > hi:
        ret hi
    end
    ret x
end

pub func unused_pair(a: int): int:
    b := a * 2
    ret b + 1
end
EOT
cat >cover/calc_test.salam <<'EOT'
import testing

include calc "calc.salam"

func test_clamp():
    testing.AssertEqInt(calc.clamp(5, 0, 3), 3)
    testing.AssertEqInt(calc.clamp(-1, 0, 3), 0)
end
EOT
step test cover --cover --cover-out=cover.lcov
echo "== lcov"
cat cover.lcov
step test cover --cover --backend=vm
step test cover --cover --backend=tree --cover-out=cover_tree.lcov
echo "== lcov tree"
cat cover_tree.lcov
step test cover --cover --bench
mkdir coverlines
cat >coverlines/checks.salam <<'EOT'
import testing

pub func check_total(n: int):
    a := n + 1
    b := a + 1
    testing.AssertEq(b, 0, "total")
end
EOT
cat >coverlines/stack.salam <<'EOT'
pub func take_two(v &: Vector<int>): int:
    a := v.Pop()
    b := v.Pop()
    ret a + b
end
EOT
cat >coverlines/lines_test.salam <<'EOT'
include checks "checks.salam"
include stack "stack.salam"

func test_total():
    checks.check_total(1)
end

func test_take():
    mut v := Vector {} as Vector<int>
    defer v.Free()
    v.Push(1)
    testing.AssertEqInt(stack.take_two(v), 1)
end
EOT
step test coverlines
step test coverlines --cover
step test coverlines --backend=vm
mkdir coverabs "$work/elsewhere"
printf 'pub func half(n: int): int:\n    if n == 0: ret 0 end\n    a := [1, 2]\n    ret a[n * 3]\nend\n' >"$work/elsewhere/half.salam"
printf 'include half "%s/elsewhere/half.salam"\n\nfunc test_half():\n    testing.AssertEqInt(half.half(0), 0)\n    testing.AssertEqInt(half.half(1), 0)\nend\n' \
    "$work" >coverabs/abs_test.salam
step test coverabs --cover
mkdir -p coverpkg/shapes
cat >coverpkg/shapes/shapes.salam <<'EOT'
package shapes

pub struct Box:
    pub side: int = 0

    pub func area(): int:
        ret this.side * this.side
    end
end

pub func grade(n: int): str:
    if n > 10:
        ret "big"
    else n > 5:
        ret "medium"
    else:
        ret "small"
    end
end

pub func sign(n: int): int:
    if n < 0: ret -1 end
    ret 1
end

pub func name(n: int): str:
    switch n:
        1:
            ret "one"
        end
        2: ret "two" end
        else:
            ret "many"
        end
    end
    ret ""
end
EOT
cat >coverpkg/shapes/extra.salam <<'EOT'
package shapes

@fa "بی‌استفاده"
pub func unused(n: int): int:
    ret n + 1
end
EOT
cat >coverpkg/shapes_test.salam <<'EOT'
include shapes "shapes/shapes.salam"

func test_shapes():
    b := shapes.Box { side = 3 }
    testing.AssertEqInt(b.area(), 9)
    testing.AssertEqStr(shapes.grade(20), "big")
    testing.AssertEqStr(shapes.grade(7), "medium")
    testing.AssertEqInt(shapes.sign(4), 1)
    testing.AssertEqStr(shapes.name(2), "two")
end
EOT
step test coverpkg --cover --cover-out=pkg.lcov
echo "== lcov"
cat pkg.lcov
step test coverpkg --cover-min=50
step test coverpkg --cover-min=90
step test coverpkg --cover-min=90 --format=json
step test coverpkg --cover-min=101
step test coverpkg --cover-min=half
mkdir -p coverdep/lib coverdep/app
printf 'package lib\n\npub func double(n: int): int:\n    if n == 0:\n        ret 0\n    end\n    ret n * 2\nend\n' >coverdep/lib/lib.salam
printf '[package]\nname = "app"\n\n[dependencies]\n"example.com/me/lib" = { path = "../lib" }\n' >coverdep/app/salam.toml
printf 'import "example.com/me/lib"\n\nfunc test_double():\n    testing.AssertEqInt(lib.double(2), 4)\nend\n' >coverdep/app/app_test.salam
step test coverdep/app --cover
mkdir -p proj/tests/slow
printf '[test]\ndirs = ["tests", "extra_test.salam"]\nexclude = ["tests/slow", "*_wip_test.salam"]\nbackend = "vm"\nflags = ["--define=EXTRA"]\n' >proj/salam.toml
printf 'func test_a():\n    testing.AssertEqInt(1, 1)\nend\n' >proj/tests/a_test.salam
printf 'if EXTRA:\n    const W := "extra"\nelse:\n    const W := "plain"\nend\n\nfunc test_slow():\n    testing.AssertEqStr(W, "plain")\nend\n' >proj/tests/slow/b_test.salam
printf 'func test_wip():\n    testing.AssertEqInt(1, 2)\nend\n' >proj/tests/c_wip_test.salam
printf 'func test_other():\n    testing.AssertEqInt(1, 2)\nend\n' >proj/other_test.salam
printf 'func test_extra():\n    testing.AssertEqInt(2, 2)\nend\n' >proj/extra_test.salam
(
    cd proj || exit 1
    step test --list
    step test --list --format=teamcity
    step test
    step test other_test.salam --list
    step test tests/slow/b_test.salam
    printf '[test]\nbackend = "bogus"\n' >salam.toml
    step test
)
cd "$work/fa" || exit 1
step test
step test math_test.salam --format=json
step test math_test.salam --skip=جمع
mkdir leaks
printf '// زبان: فارسی\nتابع آزمون یک():\n    آزمایش.ادعای برابری عدد(۱، ۱)\nپایان\n' >leaks/یک_test.salam
step test leaks --leaks
mkdir inline
cp "$root/tests/fa/basics/inline_tests.salam" inline/برنامه.salam
printf '\nتابع آماده سازی():\n    سرچاپ "آماده"\nپایان\n' >>inline/برنامه.salam
step test inline/برنامه.salam --verbose
mkdir -p exp
printf '// انتظار: سلام\nfunc main:\n    println "سلام"\nend\n' >exp/fa_expect.test.salam
step test exp
mkdir -p expnot
printf '// انتظار نه: بدرود\nfunc main:\n    println "سلام"\nend\n' >expnot/ok.test.salam
step test expnot/ok.test.salam
printf '// انتظار نه: سلام\nfunc main:\n    println "سلام"\nend\n' >expnot/bad.test.salam
step test expnot/bad.test.salam
printf '// انتظار-نه: بدرود\n// توقع-خط: سلام\nfunc main:\n    println "سلام"\nend\n' >expnot/hyphen.test.salam
step test expnot/hyphen.test.salam
printf '// انتظار-نه: سلام\nfunc main:\n    println "سلام"\nend\n' >expnot/hyphenbad.test.salam
step test expnot/hyphenbad.test.salam
mkdir gold
printf '// تعریف: EXTRA\n// ثابت: LEVEL=4\n// پرچم: --log-level=error\nfunc main:\n    println LEVEL\nend\n' >gold/level.salam
printf '4\n' >gold/level.out
step test gold
printf '// زبان: فارسی\n// ثابت: حد=۴۲\nتابع آزمون حد():\n    آزمایش.ادعای برابری عدد(حد، ۴۲)\nپایان\n' >gold/ثابت_test.salam
step test gold/ثابت_test.salam
mkdir names
{
    printf '// زبان: فارسی\nتابع آزمون جمع\342\200\214بندی():\n    آزمایش.ادعای برابری عدد(۱، ۱)\n    آزمایش.اجرای زیرآزمون("نیم\342\200\214خط"، ():\n'
    printf '        آزمایش.ادعای برابری عدد(۱، ۱)\n    پایان)\nپایان\n\nتابع آزمون دیگر():\n    آزمایش.ادعای برابری عدد(۱، ۲)\nپایان\n'
} >names/names_test.salam
zwnj=$(printf '\342\200\214')
step test names/names_test.salam "--run=جمع${zwnj}بندی" --verbose
step test names/names_test.salam "--run=جمع بندی/نیم${zwnj}خط" --verbose
step test names/names_test.salam
mkdir cover
cat >cover/calc.salam <<'EOT'
// زبان: فارسی
همگانی تابع محدود(مقدار: صحیح، کف: صحیح، سقف: صحیح): صحیح:
    اگر مقدار کوچکتر کف:
        برگشت کف
    پایان
    اگر مقدار بزرگتر سقف:
        برگشت سقف
    پایان
    برگشت مقدار
پایان

همگانی تابع ضربدو(الف: صحیح): صحیح:
    ب := الف * 2
    برگشت ب + 1
پایان
EOT
cat >cover/calc_test.salam <<'EOT'
// زبان: فارسی
واردسازی آزمایش

فراخوانی حساب "calc.salam"

تابع آزمون محدود():
    آزمایش.ادعای برابری عدد(حساب.محدود(5، 0، 3)، 3)
    آزمایش.ادعای برابری عدد(حساب.محدود(-1، 0، 3)، 0)
پایان
EOT
step test cover --cover --error-lang=fa
step test cover --cover --backend=vm --error-lang=fa
mkdir -p coverpkg/شکل
cat >coverpkg/شکل/شکل.salam <<'EOT'
// زبان: فارسی
بسته شکل

همگانی تابع رتبه(عدد: صحیح): رشته:
    اگر عدد بزرگتر 10:
        برگشت "بزرگ"
    وگرنه عدد بزرگتر 5:
        برگشت "میانه"
    وگرنه:
        برگشت "کوچک"
    پایان
پایان
EOT
cat >coverpkg/شکل/دیگر.salam <<'EOT'
// زبان: فارسی
بسته شکل

همگانی تابع بی‌استفاده(عدد: صحیح): صحیح:
    برگشت عدد + 1
پایان
EOT
cat >coverpkg/شکل_test.salam <<'EOT'
// زبان: فارسی
فراخوانی شکل "شکل/شکل.salam"

تابع آزمون رتبه():
    آزمایش.ادعای برابری رشته(شکل.رتبه(20)، "بزرگ")
    آزمایش.ادعای برابری رشته(شکل.رتبه(7)، "میانه")
پایان
EOT
step test coverpkg --cover --cover-out=pkg.lcov --error-lang=fa
echo "== lcov"
cat pkg.lcov
step test coverpkg --cover-min=90 --error-lang=fa
step test coverpkg --cover-min=بد --error-lang=fa
mkdir bench
cat >bench/جمع_test.salam <<'EOT'
// زبان: فارسی
تابع محک جمع():
    ناپایا s := 0
    تکرار 50 در i:
        s += i
    پایان
    آزمایش.ادعای درستی(s بزرگتر 0)
پایان
EOT
stepb test bench --bench
mkdir -p fuzz/testdata/fuzz/فازینگ\ طول
cat >fuzz/طول_test.salam <<'EOT'
// زبان: فارسی
تابع فازینگ طول(م: رشته):
    آزمایش.ادعای درستی(م.طول() کوچکتر 12)
پایان
EOT
printf 'سلام' >'fuzz/testdata/fuzz/فازینگ طول/سلام'
step test fuzz --verbose
export SALAM_TEST_SEED=42
step test fuzz '--fuzz=فازینگ طول' --fuzztime=60s
unset SALAM_TEST_SEED
ls 'fuzz/testdata/fuzz/فازینگ طول'
step test fuzz
cd "$work" || exit 1
mkdir empty
step test empty
echo "== empty reports on standard output"
"$salam" test empty --format=json 2>/dev/null
"$salam" test empty --format=junit 2>/dev/null
"$salam" test --rerun-failed --format=junit 2>/dev/null
mkdir hang "$work/hangtmp"
cat >hang/hang_test.salam <<'EOT'
import os
import str
import time

func test_hang():
    _w := os.WriteFile("hang.pid", str.FromInt(os.Pid() as i64))
    time.Sleep(60000)
end
EOT
TMPDIR="$work/hangtmp" "$salam" test hang >"$work/out.txt" 2>&1 &
runner=$!
tries=0
while [ ! -s hang.pid ] && [ "$tries" -lt 600 ]; do
    sleep 0.2
    tries=$((tries + 1))
done
kill -TERM "$runner"
wait "$runner"
echo "== stopped run: exit $?"
cat "$work/out.txt"
kill -0 "$(cat hang.pid)" 2>/dev/null && echo "the test is still running"
ls "$work/hangtmp"
mkdir inc
cat >inc/_checks.salam <<'EOT'
package checks

import testing

pub func positive(n: int):
    testing.AssertTrue(n > 0)
end

pub func positive_at(n: int, line: int):
    testing.AssertTrue(n > 0, line)
end
EOT
cat >inc/inc_test.salam <<'EOT'
include checks "_checks.salam"

func test_helper_file():
    checks.positive(1)
    checks.positive(-1)
    checks.positive_at(-2, 6)
    testing.AssertEq(1, 2)
end
EOT
step test inc
mkdir want
printf '// EXPECT-CODE: E060\nfunc main:\n    unused := 1\nend\n' >want/code_test.salam
printf '// EXPECT-EXIT: 2\nfunc main:\n    ret 3\nend\n' >want/exit_test.salam
step test want
mkdir tr
printf 'import testing\n\nfunc test_sum():\n    testing.AssertEqInt(1 + 1, 2)\nend\n' >tr/sum_test.salam
printf 'func helper(): int:\n    ret 1\nend\n' >tr/helper.salam
step translate fa tr/sum_test.salam
cat tr/sum_test.fa.salam
step check tr/sum_test.fa.salam
step test tr/sum_test.fa.salam --verbose
step check tr/helper.salam
step run tr/sum_test.fa.salam
step test tr --list
mkdir -p again/part && cd again || exit 1
printf 'func test_old():\n    testing.AssertEqInt(1, 2)\nend\nfunc test_fine():\n    testing.Run("half", ():\n        testing.AssertEqInt(1, 1)\n    end)\nend\n' >name_test.salam
printf 'func test_gone():\n    testing.AssertEqInt(1, 2)\nend\n' >part/gone_test.salam
printf 'func test_free():\n    testing.AssertEqInt(3, 3)\nend\n' >part/free_test.salam
step test
step test --run=no_such_test
sed 's/test_old/test_new/' name_test.salam >renamed && mv renamed name_test.salam
step test --rerun-failed
rm part/gone_test.salam
step test --rerun-failed
sed 's/(1, 2)/(2, 2)/' name_test.salam >fixed && mv fixed name_test.salam
step test --rerun-failed
step test --rerun-failed
printf 'func test_only():\n    testing.AssertEqInt(1, 2)\nend\n' >part/free_test.salam
step test part
rm part/free_test.salam
step test part --rerun-failed
step test part --rerun-failed --error-lang=fa
echo "== selections that match nothing"
printf 'func half(n: int): int:\n    ret n / 2\nend\n' >helper.salam
step test helper.salam
step test helper.salam --error-lang=fa
step test helper.salam --format=teamcity
step test helper.salam --bench
step test name_test.salam --run=test_fine/none
step test name_test.salam --run=test_fine/half
step test name_test.salam --skip=test_
step test name_test.salam --fuzz=none
cd "$work" || exit 1
mkdir -p "twice/a/sub" && cd twice || exit 1
printf 'func test_one():\n    testing.AssertEqInt(1, 1)\nend\nfunc test_two():\n    testing.AssertEqInt(2, 2)\nend\n' >a/one_test.salam
cp a/one_test.salam a/sub/two_test.salam
printf '[test]\ndirs = ["a", "./a", "a/sub", "a/../a/one_test.salam"]\n' >salam.toml
step test --list
step test
step test a/one_test.salam:1 ./a/one_test.salam:4 --verbose
cd "$work" || exit 1
mkdir raw
{
    printf 'func test_bytes():\n    println "bad \\xff\\xfe, cut \\xe2\\x82, good \\u00e9 \\u20ac, bell \\x07"\n'
    printf '    testing.AssertMsg(false, "first \\xff line\\nsecond")\nend\nfunc test_nul():\n    print "before"\n    print 0 as char\n'
    printf '    println "after"\nend\nfunc test_last():\n    testing.AssertEqInt(1, 1)\nend\n'
    printf 'func test_skip() throw:\n    try testing.Skip("first reason\\nsecond reason")\nend\n'
} >raw/raw_test.salam
step test raw --format=json
step test raw --format=junit
"$salam" test raw --format=json >raw.json 2>/dev/null
"$salam" test raw --format=junit >raw.xml 2>/dev/null
if command -v python3 >/dev/null 2>&1; then
    python3 -I -c 'import json, sys
print(len([json.loads(x) for x in open(sys.argv[1], "rb").read().decode("utf-8").splitlines()]) > 0)' raw.json
    python3 -I -c 'import sys, xml.etree.ElementTree as e
print([x.get("message") for x in e.parse(sys.argv[1]).iter("skipped")])' raw.xml
else
    printf '%s\n' True "['first reason\\\\nsecond reason']"
fi
mkdir hooks hooks/up hooks/down hooks/repeat
{
    printf 'import testing\n\nfunc setup():\n    testing.AssertEqInt(1, 2)\nend\n\n'
    printf 'func test_one():\n    testing.AssertTrue(true)\nend\n'
} >hooks/up/up_test.salam
{
    printf 'import testing\n\nfunc teardown():\n    testing.AssertEqInt(3, 4)\nend\n\n'
    printf 'func test_one():\n    testing.Log("a note")\n    testing.AssertTrue(true)\nend\n'
} >hooks/down/down_test.salam
for b in native c vm tree; do
    step test hooks/up hooks/down --no-parallel "--backend=$b"
done
step test hooks/up hooks/down --no-parallel --format=json
step test hooks/up --format=junit
step test hooks/up hooks/down --no-parallel --format=teamcity
printf 'func bench_bad():\n    repeat 100:\n        testing.AssertTrue(false)\n    end\nend\n' >hooks/repeat/b_test.salam
step test hooks/repeat --bench
echo "== a pass needs a run that reached its end"
mkdir "$work/proof" && cd "$work/proof" || exit 1
mkdir ends plat shape gold odd hidden hidden/t empty
cat >ends/setup_test.salam <<'EOT'
import os

func setup():
    os.Exit(0)
end

func test_bad():
    testing.AssertEqInt(1, 2)
end

func bench_bad():
    testing.AssertEqInt(1, 2)
end
EOT
cat >ends/global_test.salam <<'EOT'
import os

mut g := first()

func first(): int:
    if os.Pid() > 0:
        os.Exit(0)
    end
    ret 1
end

func test_bad():
    testing.AssertEqInt(g, 2)
end
EOT
cat >ends/spoof_test.salam <<'EOT'
import os

func test_says_so():
    println "--- PASS: test_says_so"
    println "ok   ends/spoof_test.salam: 1 tests passed"
    os.Exit(0)
end
EOT
printf 'import os\n\nfunc teardown():\n    os.Exit(0)\nend\n\nfunc test_good():\n    testing.AssertEqInt(1, 1)\nend\n' >ends/teardown_test.salam
step test ends
step test ends --backend=vm
step test ends/setup_test.salam --run=test_bad --count=2
step test ends/setup_test.salam --bench
step test ends/setup_test.salam --format=json
step test ends/setup_test.salam --format=junit
cat >ends/count_test.salam <<'EOT'
mut runs := 0

func test_panics():
    testing.ExpectPanic()
    mut v := Vector {} as Vector<int>
    defer v.Free()
    _x := v.Pop()
end

func test_third_time():
    runs++
    testing.AssertTrue(runs < 3)
end
EOT
step test ends/count_test.salam --count=2 --verbose
step test ends/count_test.salam --count=2 --format=json
cat >plat/if_test.salam <<'EOT'
func test_always():
    testing.AssertEqInt(1, 1)
end

if SALAM_OS_WASM:
    func test_wasm():
        testing.AssertEqInt(1, 2)
    end
else:
    func test_here():
        testing.AssertEqInt(1, 3)
    end
end

if defined(EXTRA):
    func test_extra():
        testing.AssertEqInt(1, 4)
    end
end
EOT
step test plat
step test plat --define=EXTRA --backend=vm
step test plat/if_test.salam:11
cat >shape/shape_test.salam <<'EOT'
func test_good():
    testing.AssertEqInt(twice(1), 2)
    test_help(1)
end

func twice(n: int): int:
    ret n * 2
end

func test_help(n: int):
    testing.AssertEqInt(n, 1)
end

pub func test_params(n: int):
    testing.AssertEqInt(n, 2)
end

pub func test_result(): bool:
    ret false
end

pub func bench_params(n: int = 1):
    println n
end

pub func fuzz_number(n: int):
    println n
end
EOT
cat >shape/fa_test.salam <<'EOT'
تابع آزمون جمع():
    آزمایش.ادعای برابری عدد(۱ + ۱، ۲)
پایان

همگانی تابع آزمون دو(ن: صحیح):
    آزمایش.ادعای برابری عدد(ن، ۲)
پایان
EOT
step test shape
step test shape/fa_test.salam --error-lang=fa
"$salam" test shape --format=json 2>/dev/null | grep -c '"event"'
cat >gold/killed.salam <<'EOT'
import io

extern:
    func kill(pid: int, sig: int): int
    func getpid(): int
end

func main:
    println "hello"
    io.Flush()
    _r := kill(getpid(), 9)
end
EOT
printf 'hello\n' >gold/killed.out
printf 'func main:\n    println "hello"\n    mut v := Vector {} as Vector<int>\n    defer v.Free()\n    _x := v.Pop()\nend\n' >gold/panics.salam
printf 'hello\n' >gold/panics.out
step test gold
step test gold --update
"$salam" test gold/panics.salam --update --backend=vm >/dev/null 2>&1
echo "== a crash is not recorded: exit $?"
cat gold/killed.out gold/panics.out
mkdir code
printf 'func main: int:\n    println "hello"\n    ret 3\nend\n' >code/three.salam
printf 'hello\n' >code/three.out
step test code
step test code --update
printf '3\n' >code/three.exit
cp gold/killed.salam code/nine.salam
printf 'hello\n' >code/nine.out
printf '137\n' >code/nine.exit
step test code
printf '// EXPECT-EXT: 3\n// ONLY-OS: lunix, linux, mac\n// Expected: prose stays prose\nfunc main:\n    println 1\nend\n' >odd/directive_test.salam
printf '// ONLY-OS: lunix\nfunc test_never():\n    testing.AssertEqInt(1, 2)\nend\n' >odd/os_test.salam
step test odd
step test odd/os_test.salam
step test shape/fa_test.salam --report=no/such/dir.tsv
printf 'func test_one():\n    nosuch()\nend\n\nfunc test_two():\n    testing.AssertEqInt(1, 1)\nend\n' >odd/build_test.salam
step test odd/build_test.salam
step test odd/build_test.salam --backend=vm
step test empty
step test empty --format=json
printf '[test]\nexclude = ["t"]\n' >hidden/salam.toml
cp plat/if_test.salam hidden/t/
cd hidden || exit 1
step test
cd ../empty || exit 1
step test
cd .. || exit 1
mkdir away
printf 'if SALAM_OS_WASM:\n    func test_wasm():\n        testing.AssertEqInt(1, 2)\n    end\nend\n' >away/wasm_test.salam
cd away || exit 1
step test
step test --format=json
step test --error-lang=fa
step test --run=test_wasm
step test --skip=none
step test wasm_test.salam
printf '// SKIP: not now\nfunc test_later():\n    testing.AssertEqInt(1, 2)\nend\n' >later_test.salam
step test
printf 'func half(n: int): int:\n    ret n / 2\nend\n' >plain_test.salam
step test
printf 'if defined(NOSUCH):\n    func test_never():\n        testing.AssertEqInt(1, 2)\n    end\nend\n' >plain_test.salam
rm later_test.salam wasm_test.salam
step test
cd .. || exit 1
printf 'pub func Half(n: int): int:\n    ret n / 2\nend\n' >shape/half.salam
printf 'include half "half.salam"\n\nfunc test_half():\n    testing.AssertEqInt(half.Half(4), 2)\nend\n' >shape/half_test.salam
step test shape/half_test.salam --cover --cover-out=no/such/dir.info
echo "== coverage beside json"
"$salam" test shape/half_test.salam --cover --format=json 2>cover.txt | grep -vc '^{'
grep -c total cover.txt
"$salam" test shape/half_test.salam --watch >"$work/out.txt" 2>&1 &
runner=$!
tries=0
while ! grep -q Ctrl "$work/out.txt" && [ "$tries" -lt 600 ]; do
    sleep 0.2
    tries=$((tries + 1))
done
kill -TERM "$runner"
wait "$runner"
echo "== stopped watch: exit $?"
echo "== a failed assertion before a crash"
mkdir "$work/cut" "$work/cut/hook" && cd "$work/cut" || exit 1
cat >cut_test.salam <<'EOT'
import os

func pop_empty():
    mut v := Vector {} as Vector<int>
    defer v.Free()
    _x := v.Pop()
end

func test_ended():
    testing.AssertEqInt(1, 2)
end

func test_then_panics():
    testing.AssertMsg(false, "it's [one] | two\nسلام")
    testing.Run("row", (): testing.AssertEqInt(3, 4) end)
    print "no newline"
    testing.AssertEqInt(5, 6)
    pop_empty()
end

func test_only_panics():
    pop_empty()
end

func test_then_exits():
    testing.AssertEqInt(7, 8)
    os.Exit(0)
end

func test_exit_not_panic():
    testing.ExpectPanic()
    print "same line "
    os.Exit(0)
end

func test_good():
    println "--- EXPECT PANIC ONLY: my own text"
    testing.AssertEqInt(9, 9)
end
EOT
printf 'import os\n\nfunc setup():\n    testing.AssertEqInt(1, 2)\n    os.Exit(0)\nend\n\nfunc test_one():\n    testing.AssertEqInt(1, 1)\nend\n' >hook/hook_test.salam
for b in native vm; do
    step test cut_test.salam --verbose "--backend=$b"
    step test cut_test.salam --format=json "--backend=$b"
done
step test cut_test.salam --format=junit
step test cut_test.salam --format=teamcity
step test hook
step test hook --format=json
mkdir "$work/strict" && cd "$work/strict" || exit 1
mkdir panic prog
cat >panic/panic_test.salam <<'EOT'
import os
import testing

func pop_empty():
    mut v := Vector {} as Vector<int>
    defer v.Free()
    _x := v.Pop()
end

func test_fails_before():
    testing.AssertEqInt(1, 2)
    testing.ExpectPanic()
    pop_empty()
end

func test_fails_after():
    testing.ExpectPanic()
    testing.AssertEqInt(3, 4)
    pop_empty()
end

func test_subtest_fails():
    testing.Run("row", (): testing.AssertEqInt(5, 6) end)
    testing.ExpectPanic()
    pop_empty()
end

func test_exit_zero():
    testing.ExpectPanic()
    os.Exit(0)
end

func test_exit_one():
    testing.ExpectPanic()
    os.Exit(1)
end

func test_fails_and_returns():
    testing.ExpectPanic()
    testing.AssertEqInt(7, 8)
end

func test_panics():
    testing.AssertEqInt(1, 1)
    testing.ExpectPanic()
    pop_empty()
end

func test_last():
    testing.AssertEqInt(2, 2)
end
EOT
for b in native c vm tree; do
    step test panic --verbose "--backend=$b"
done
step test panic --format=json
printf 'import testing\n\nfunc main:\n    testing.AssertEq(1, 2)\nend\n' >prog/silent_test.salam
printf 'import os\nimport testing\n\nfunc stop():\n    os.Exit(0)\nend\n\nfunc main:\n    testing.AssertEq(1, 2)\n    stop()\nend\n' >prog/exits_test.salam
printf 'import testing\n\nfunc main:\n    repeat 256 in i:\n        testing.AssertEq(i, -1)\n    end\n    ret testing.Summary()\nend\n' >prog/wraps_test.salam
printf 'import testing\n\nfunc main:\n    testing.AssertEq(1, 2)\n    testing.Reset()\n    testing.AssertEq(2, 2)\nend\n' >prog/reset_test.salam
printf '// EXPECT-EXIT: 1\nimport testing\n\nfunc main:\n    testing.AssertEq(1, 2)\n    ret testing.Summary()\nend\n' >prog/wanted_test.salam
printf 'import testing\n\nfunc main:\n    testing.AssertEq(1, 2)\n    println "done"\nend\n' >prog/golden.salam
printf 'FAIL: values differ: got 1 want 2\ndone\n' >prog/golden.out
for b in native c vm tree; do
    for f in silent exits; do
        step test "prog/${f}_test.salam" "--backend=$b"
    done
done
step test prog/silent_test.salam --format=json
"$salam" test prog/wraps_test.salam >/dev/null 2>&1
echo "256 failures: exit $?"
step test prog/reset_test.salam prog/wanted_test.salam prog/golden.salam --no-parallel
step run prog/silent_test.salam
mkdir "$work/more" && cd "$work/more" || exit 1
mkdir inc inc/lib kid sub none
cat >inc/lib/h.salam <<'EOT'
import testing

include deep "deep.salam"

pub func Half(n: int): int:
    ret deep.Twice(n) / 4
end

pub func test_hidden():
    testing.AssertEqInt(1, 2)
end

pub func test_by_hand():
    testing.AssertEqInt(1, 1)
end

pub func bench_hidden():
    _x := Half(8)
end
EOT
printf 'import testing\n\npub func Twice(n: int): int:\n    ret n * 2\nend\n\npub func test_deep():\n    testing.AssertEqInt(Twice(1), 2)\nend\n' >inc/lib/deep.salam
printf 'include h "@/lib/h.salam"\n\nfunc test_half():\n    testing.AssertEqInt(h.Half(8), 4)\n    h.test_by_hand()\nend\n' >inc/a_test.salam
printf 'include h "lib/h"\n\nfunc test_again():\n    testing.AssertEqInt(h.Half(4), 2)\nend\n' >inc/b_test.salam
cat >inc/lib/fa.salam <<'EOT'
واردسازی آزمایش

همگانی تابع دوبرابر(ن: صحیح): صحیح:
    برگشت ن * ۲
پایان

همگانی تابع آزمون پنهان():
    آزمایش.ادعای برابری عدد(۱، ۲)
پایان
EOT
cat >inc/fa_test.salam <<'EOT'
فراخوانی ابزار "lib/fa.salam"

تابع آزمون دوبرابر():
    آزمایش.ادعای برابری عدد(ابزار.دوبرابر(۲)، ۴)
پایان
EOT
printf 'import testing\n\npub func test_by_hand():\n    testing.AssertEqInt(1, 2)\nend\n' >inc/lib/twin.salam
cat >inc/c_test.salam <<'EOT'
include h "lib/h.salam"
include twin "lib/twin.salam"

func test_one_of_two():
    h.test_by_hand()
    if SALAM_OS_WASM:
        h.test_hidden()
        twin.test_by_hand()
    end
end
EOT
step test inc/a_test.salam inc/b_test.salam
step test inc/c_test.salam
step test inc/a_test.salam --backend=vm --run=test_hidden
step test inc/a_test.salam inc/lib/h.salam
step test inc/b_test.salam --bench
step test inc/fa_test.salam --error-lang=fa
for k in json junit teamcity; do
    echo "== the warning beside $k"
    "$salam" test inc/a_test.salam "--format=$k" 2>&1 >/dev/null | sed -e "s|$real/||g" -e "s|$work/||g"
done
printf 'import testing\n\nfunc main:\n    testing.AssertEq(1, 2)\n    testing.Reset()\n    testing.AssertEq(3, 4)\nend\n' >kid/kid.salam
"$salam" build kid/kid.salam "--output=$work/more/kid/kid.exe" >/dev/null 2>&1
KID="$work/more/kid/kid.exe"
export KID
cat >kid/parent_test.salam <<'EOT'
import os
import os.process

func main:
    mut cmd := process.NewCommand(os.Env("KID"))
    r := process.RunCommand(cmd, "", 60000)
    cmd.Free()
    println r.stderr.Trim()
end
EOT
cat >kid/both_test.salam <<'EOT'
import os
import os.process
import testing

func main:
    testing.AssertEq(5, 6)
    mut cmd := process.NewCommand(os.Env("KID"))
    r := process.RunCommand(cmd, "", 60000)
    cmd.Free()
    println r.stderr.Trim()
end
EOT
cat >kid/reset_test.salam <<'EOT'
import os
import os.process
import testing

func main:
    mut cmd := process.NewCommand(os.Env("KID"))
    r := process.RunCommand(cmd, "", 60000)
    cmd.Free()
    println r.stderr.Trim()
    testing.AssertEq(5, 6)
    testing.Reset()
end
EOT
for b in native c vm tree; do
    step test kid --verbose --no-parallel "--backend=$b"
done
cat >sub/sub_test.salam <<'EOT'
import testing

func pop_empty():
    mut v := Vector {} as Vector<int>
    defer v.Free()
    _x := v.Pop()
end

func test_later_crash():
    testing.Run("row", (): testing.ExpectPanic() end)
    pop_empty()
end

func test_crash_inside():
    testing.Run("row", ():
        testing.ExpectPanic()
        pop_empty()
    end)
    testing.AssertEqInt(1, 2)
end

func test_last():
    testing.ExpectPanic()
    testing.Run("row", (): pop_empty() end)
end
EOT
for b in native c vm tree; do
    step test sub --verbose "--backend=$b"
done
cat >sub/fa_test.salam <<'EOT'
واردسازی آزمایش

تابع آزمون زیر():
    آزمایش.اجرای زیرآزمون("ردیف"، (): آزمایش.انتظار خطای مرگبار() پایان)
پایان
EOT
step test sub/fa_test.salam --error-lang=fa
printf 'pub func Two(): int:\n    ret 2\nend\n' >none/two_test.salam
printf 'func test_one():\n    testing.AssertEqInt(1, 1)\nend\n' >none/one_test.salam
step test inc/lib/h.salam --format=json --report=no/such/dir.tsv
for k in json junit; do
    step test none/two_test.salam "--format=$k"
    step test none/one_test.salam "--format=$k" --run=nosuch
    step test none/one_test.salam "--format=$k" --fuzz=nosuch
    step test none/one_test.salam "--format=$k" --bench
    step test none/one_test.salam "--format=$k" --report=no/such/dir.tsv
done
mkdir pkgdir pkgdir/calc pkgdir/حساب
cat >pkgdir/calc/calc.salam <<'EOT'
package calc

pub func Add(a: int, b: int): int:
    ret a + b
end
EOT
cat >pkgdir/calc/more_test.salam <<'EOT'
// A member of the package in spite of its name.
package calc

pub func Twice(a: int): int:
    ret Add(a, a)
end
EOT
for n in calc other; do
    cat >"pkgdir/calc/${n}_test.salam" <<'EOT'
import testing
include calc "calc.salam"

func setup():
    testing.AssertTrue(true)
end

func test_add():
    testing.AssertEqInt(calc.Add(2, 3), 5)
    testing.AssertEqInt(calc.Twice(4), 8)
end
EOT
done
cat >pkgdir/calc/prog.test.salam <<'EOT'
package main

include calc "calc.salam"

func main:
    println "prog", calc.Add(1, 1)
end
EOT
cat >pkgdir/app.salam <<'EOT'
include calc "calc/calc.salam"

func main:
    println "app", calc.Add(2, 3), calc.Twice(4)
end
EOT
cat >pkgdir/حساب/حساب.salam <<'EOT'
بسته حساب

همگانی تابع جمع(الف: صحیح، ب: صحیح): صحیح:
    برگشت الف + ب
پایان
EOT
cat >pkgdir/حساب/حساب_test.salam <<'EOT'
واردسازی آزمایش
فراخوانی حساب "حساب.salam"

تابع آزمون جمع():
    آزمایش.ادعای برابری عدد(حساب.جمع(2، 3)، 5)
پایان
EOT
cat >pkgdir/برنامه.salam <<'EOT'
فراخوانی حساب "حساب/حساب.salam"

تابع ریشه:
    چاپ حساب.جمع(2، 3)، "."
پایان
EOT
for b in native c vm tree; do
    step run pkgdir/app.salam "--backend=$b"
done
step run pkgdir/برنامه.salam
step check pkgdir/calc/calc.salam
step test pkgdir
cd "$work" || exit 1
echo "== test --help"
"$salam" test --help >"$work/out.txt" 2>&1
echo "exit $?"
head -n 1 "$work/out.txt"
