#!/bin/sh
# Runs `salam test` over small cases on the machine it is started on, to see
# that a pass, a failure, a crash, a timeout and an early exit are told apart
# there. tools/bash/test-salam-test.sh compares the exact output on Linux; this
# one only looks at exit codes and at the lines that matter, so it also runs on
# macOS, on Windows (Git Bash) and under wine.
#
# Usage: tools/bash/test-salam-test-host.sh <salam> [runner]
#   runner  a program that starts <salam>, such as wine

set -u
salam=$1
runner=${2:-}
case "$salam" in /* | [A-Za-z]:*) ;; */*) salam="$(pwd)/$salam" ;; esac
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work" || exit 1
passed=0
failed=0

# expect <exit code> <text in the output, or !text that must not be there>... -- <arguments>
expect() {
    want=$1
    shift
    : >wants.txt
    while [ "$1" != -- ]; do
        printf '%s\n' "$1" >>wants.txt
        shift
    done
    shift
    # shellcheck disable=SC2086
    $runner "$salam" test "$@" >out.raw 2>&1 </dev/null
    rc=$?
    tr -d '\r' <out.raw >out.txt
    bad=
    [ "$rc" = "$want" ] || bad="exit code $rc, want $want"
    while IFS= read -r text; do
        case "$text" in
        '!'*) grep -qF -e "${text#!}" out.txt && bad="$bad; the output has: ${text#!}" ;;
        *) grep -qF -e "$text" out.txt || bad="$bad; the output lacks: $text" ;;
        esac
    done <wants.txt
    if [ -z "$bad" ]; then
        passed=$((passed + 1))
        echo "ok   salam test $*"
    else
        failed=$((failed + 1))
        echo "FAIL salam test $*: $bad"
        sed 's/^/    /' out.txt | head -60
    fi
}

cat >mix_test.salam <<'EOT'
import os
import testing

func pop_empty():
    mut v := Vector {} as Vector<int>
    defer v.Free()
    _x := v.Pop()
end

func test_good():
    testing.AssertEqInt(1, 1)
end

func test_bad():
    testing.AssertEqInt(1, 2)
end

func test_skipped() throw:
    try testing.Skip("not today")
end

func test_crash():
    testing.AssertEqInt(3, 4)
    pop_empty()
end

func test_after_crash():
    testing.AssertEqInt(2, 2)
end

func test_exits():
    os.Exit(0)
end

func test_panics():
    testing.ExpectPanic()
    pop_empty()
end

func test_no_panic():
    testing.ExpectPanic()
end

func test_last():
    println "سلام"
    testing.AssertEqInt(5, 5)
end
EOT
expect 1 "--- PASS: test_good" "--- FAIL: test_bad" "mix_test.salam:15: ints differ: got 1 want 2" \
    "--- SKIP: test_skipped" "--- FAIL: test_crash (salam panic: Vector.pop: empty" \
    "--- PASS: test_after_crash" "--- FAIL: test_exits (the test ended the process)" \
    "--- PASS: test_panics" "expected a panic" "--- PASS: test_last" "سلام" "!EXPECT PANIC" \
    -- mix_test.salam --verbose
expect 1 "--- FAIL: test_crash (salam panic: Vector.pop: empty at ./mix_test.salam:7:" "--- PASS: test_last" "!EXPECT PANIC" \
    -- mix_test.salam --verbose --backend=vm
expect 0 "PASS: 1 tests in 1 files" -- mix_test.salam --run=test_good
expect 0 "PASS: 2 tests in 1 files" -- mix_test.salam "--run=test_good|test_panics"
expect 1 "no test matches" -- mix_test.salam --run=typo
expect 0 "PASS: 1 tests in 1 files" -- mix_test.salam:10
expect 2 "no test function contains line 1 " -- mix_test.salam:1
expect 1 '"event":"pass","file":"mix_test.salam","test":"test_last"' \
    '"test":"test_crash","line":22,"message":"ints differ: got 3 want 4","details":"mix_test.salam:23: ints differ: got 3 want 4\nsalam panic: Vector.pop: empty' \
    '"event":"skip","file":"mix_test.salam","test":"test_skipped","reason":"not today"' \
    '"tests":9,"failed":4,"skipped":1,"errors":0}' '!##teamcity' -- mix_test.salam --format=json
expect 1 '<testsuites name="salam test" tests="9" failures="4"' '<skipped message="not today"' \
    '</testsuites>' '!##teamcity' -- mix_test.salam --format=junit

cat >slow_test.salam <<'EOT'
import testing
import time

func test_quick():
    testing.AssertEqInt(1, 1)
end

func test_hangs():
    testing.AssertEqInt(1, 1)
    time.Sleep(60000)
end
EOT
expect 1 "--- PASS: test_quick" "--- FAIL: test_hangs (timed out" -- slow_test.salam --verbose --timeout=5000

mkdir hooks
cat >hooks/good_test.salam <<'EOT'
import testing

mut ready := 0

func setup():
    ready = 1
    println "set up"
end

func teardown():
    println "torn down"
end

func test_ready():
    testing.AssertEqInt(ready, 1)
end
EOT
printf 'import testing\n\nfunc teardown():\n    testing.AssertEqInt(1, 2)\nend\n\nfunc test_one():\n    testing.AssertEqInt(1, 1)\nend\n' >hooks/down_test.salam
expect 0 "set up" "torn down" "PASS: 1 tests in 1 files" -- hooks/good_test.salam --verbose
expect 1 "FAIL hooks/down_test.salam" -- hooks/down_test.salam

mkdir ends
cat >ends/exit_test.salam <<'EOT'
import os
import testing

func setup():
    os.Exit(0)
end

func test_bad():
    testing.AssertEq(1, 2)
end
EOT
cat >ends/setup_test.salam <<'EOT'
import testing

func setup():
    testing.AssertEq(1, 2)
end

func test_ok():
    testing.AssertTrue(true)
end
EOT
cat >ends/panic_test.salam <<'EOT'
import testing

func boom(v: Vector<int>, i: int):
    println v.Get(i)
end

func test_p():
    testing.AssertEq(1, 2)
    testing.ExpectPanic()
    v := Vector {} as Vector<int>
    boom(v, 5)
end
EOT
cat >ends/if_test.salam <<'EOT'
import testing

if SALAM_OS_WASM:
    func test_wasm():
        testing.AssertTrue(true)
    end
else:
    func test_here():
        testing.AssertEq(1, 2)
    end
end

func test_ok():
    testing.AssertTrue(true)
end
EOT
for backend in native vm; do
    expect 1 "the program ended before its tests finished" -- ends/exit_test.salam "--backend=$backend"
    expect 1 "values differ: got 1 want 2" -- ends/setup_test.salam "--backend=$backend"
    expect 1 "FAIL: 1 of 1 tests failed" -- ends/panic_test.salam "--backend=$backend"
    expect 1 "FAIL: 1 of 2 tests failed" -- ends/if_test.salam "--backend=$backend"
done

mkdir gold
printf 'func main: int:\n    println "hello"\n    ret 3\nend\n' >gold/three.salam
printf '3\n' >gold/three.exit
printf 'old\n' >gold/three.out
expect 1 "FAIL gold/three.salam" -- gold/three.salam
expect 0 -- gold/three.salam --update
tr -d '\r' <gold/three.out | grep -qx hello || {
    echo "FAIL --update did not write gold/three.out"
    failed=$((failed + 1))
}
expect 0 "ok   gold/three.salam" -- gold/three.salam
printf '4\n' >gold/three.exit
expect 1 "exit code 3, want 4" -- gold/three.salam

mkdir inc inc/lib
printf 'import testing\n\npub func test_hidden():\n    testing.AssertEqInt(1, 2)\nend\n\npub func One(): int:\n    ret 1\nend\n' >inc/lib/h.salam
printf 'import testing\n\ninclude h "lib/h.salam"\n\nfunc test_one():\n    testing.AssertEqInt(h.One(), 1)\nend\n' >inc/a_test.salam
hidden="inc/lib/h.salam:3: 'test_hidden' is not run from inc/a_test.salam; run it with: salam test inc/lib/h.salam"
expect 0 "$hidden" "PASS: 1 tests in 1 files" -- inc/a_test.salam
expect 0 "$hidden" '"errors":0}' -- inc/a_test.salam --format=json
expect 1 "inc/lib/h.salam:4: ints differ: got 1 want 2" "!is not run from" -- inc/a_test.salam inc/lib/h.salam
expect 1 '"event":"error","message":"no test matches --run=typo"' '"errors":1}' -- inc/a_test.salam --format=json --run=typo

mkdir pack pack/calc
printf 'package calc\n\npub func Add(a: int, b: int): int:\n    ret a + b\nend\n' >pack/calc/calc.salam
printf 'import testing\ninclude calc "calc.salam"\n\nfunc test_add():\n    testing.AssertEqInt(calc.Add(2, 3), 5)\nend\n' >pack/calc/calc_test.salam
printf 'include calc "calc/calc.salam"\n\nfunc main:\n    println "app", calc.Add(2, 3)\nend\n' >pack/app.salam
printf 'app 5\n' >pack/app.out
expect 0 "ok   pack/app.salam" "PASS: 2 tests in 2 files" -- pack

mkdir kid
printf 'import testing\n\nfunc main:\n    testing.AssertEq(1, 2)\nend\n' >kid/kid.salam
# shellcheck disable=SC2086
$runner "$salam" build kid/kid.salam --output=kid/kid.exe >out.txt 2>&1 || sed 's/^/    /' out.txt
cat >kid/parent_test.salam <<'EOT'
import os.process

func main:
    mut cmd := process.NewCommand("kid/kid.exe")
    r := process.RunCommand(cmd, "", 60000)
    cmd.Free()
    println "the child said:", r.stderr.Trim()
end
EOT
cat >kid/both_test.salam <<'EOT'
import os.process
import testing

func main:
    testing.AssertEq(5, 6)
    mut cmd := process.NewCommand("kid/kid.exe")
    r := process.RunCommand(cmd, "", 60000)
    cmd.Free()
    println "the child said:", r.stderr.Trim()
end
EOT
# The interpreters cannot start a process on Windows, so only the compiled
# program is checked there.
backends="native vm"
case "$(uname -s)$runner" in MINGW* | MSYS* | CYGWIN* | *wine*) backends=native ;; esac
for backend in $backends; do
    expect 0 "the child said: FAIL: values differ: got 1 want 2" -- kid/parent_test.salam --verbose "--backend=$backend"
    expect 1 "the child said: FAIL: values differ: got 1 want 2" "an assertion failed" \
        -- kid/both_test.salam --verbose "--backend=$backend"
done

echo "salam test on this host: $passed passed, $failed failed"
[ "$failed" -eq 0 ]
