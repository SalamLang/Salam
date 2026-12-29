#!/bin/sh
# Leak check for the lists that API handlers return: copies tests/<lang>/api/output_lists,
# adds a test that calls every route many times with api.Call and runs it with
# `salam test --leaks` twice, with few and with many calls. A list that the call
# freed adds nothing per call, so both runs must report the same leak. Routes that
# return a list the store keeps must still answer correctly (the address sanitizer
# stops the run on a double free or a read after free).
#   usage: SALAM_TEST_LANG=fa test-api-lists.sh [salam] [few] [many]

set -u

salam=${1:-}
few=${2:-20}
many=${3:-220}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
if ! "$salam" --version >/dev/null 2>&1; then
    echo "FAIL $lang: no compiler at $salam"
    exit 1
fi

write_test() {
    mkdir -p "$work/lists/tests"
    if [ "$lang" = fa ]; then
        cat >"$work/lists/tests/lists_test.salam" <<TEST
// زبان: فارسی
واردسازی آزمایش

تابع آزمون فهرست‌ها():
    هر مسیر در ["/fresh", "/direct", "/vec", "/kept", "/kept_vec", "/stored", "/assigned", "/report", "/report_kept", "/nested", "/nested_kept", "/nested_mixed",
        "/bound", "/bound_nested", "/deep", "/deep_kept", "/tall", "/tall_kept", "/taken", "/copied", "/handed", "/twin", "/twin_kept",
        "/counted", "/counted_kept", "/reused", "/taller", "/taller_kept",
        "/names", "/names_lit", "/names_kept",
        "/names_throw", "/names_try", "/names_try_kept", "/names_throw_borrowed", "/names_throw_lit",
        "/tags", "/tags_throw", "/tags_kept", "/tags_mixed", "/tags_local", "/tags_local_throw",
        "/pair", "/pair_kept", "/pair_top", "/points", "/points_struct"]:
        تکرار $1:
            ن := رابط‌برنامه.تماس("GET"، مسیر، ""، "fa")
            آزمایش.ادعای برابری عدد(ن.وضعیت، 200)
            آزمایش.ادعای شامل بودن(ن.بدنه، "39")
            ن.آزادسازی()
        پایان
    پایان
پایان
TEST
    else
        cat >"$work/lists/tests/lists_test.salam" <<TEST
import testing

func test_lists():
    each path in ["/fresh", "/direct", "/vec", "/kept", "/kept_vec", "/stored", "/assigned", "/report", "/report_kept", "/nested", "/nested_kept", "/nested_mixed",
        "/bound", "/bound_nested", "/deep", "/deep_kept", "/tall", "/tall_kept", "/taken", "/copied", "/handed", "/twin", "/twin_kept",
        "/counted", "/counted_kept", "/reused", "/taller", "/taller_kept",
        "/names", "/names_lit", "/names_kept",
        "/names_throw", "/names_try", "/names_try_kept", "/names_throw_borrowed", "/names_throw_lit",
        "/tags", "/tags_throw", "/tags_kept", "/tags_mixed", "/tags_local", "/tags_local_throw",
        "/pair", "/pair_kept", "/pair_top", "/points", "/points_struct"]:
        repeat $1:
            res := api.Call("GET", path, "", "en")
            testing.AssertEqInt(res.status, 200)
            testing.AssertContains(res.body, "39")
            res.Free()
        end
    end
end
TEST
    fi
}

run() {
    write_test "$1"
    (cd "$work/lists" && "$salam" test --leaks --no-parallel . >"$work/$2.log" 2>&1)
    if grep -q "AddressSanitizer\|differ\|build failed" "$work/$2.log"; then
        echo "FAIL $lang, $1 calls per route:"
        head -30 "$work/$2.log"
        exit 1
    fi
    sed -n \
        -e 's/.*leaked \([0-9]*\) byte(s) in \([0-9]*\) allocation(s).*/\2/p' \
        -e 's/.*: [0-9]* بایت در \([0-9]*\) تخصیص نشت کرد.*/\1/p' \
        "$work/$2.log" | head -1 >"$work/$2.n"
    if [ ! -s "$work/$2.n" ]; then
        if grep -q "FAIL" "$work/$2.log"; then
            echo "FAIL $lang, $1 calls per route:"
            head -30 "$work/$2.log"
            exit 1
        fi
        echo 0 >"$work/$2.n"
    fi
}

cp -R "$root/tests/$lang/api/output_lists" "$work/lists"
run "$few" few
run "$many" many
a=$(cat "$work/few.n")
b=$(cat "$work/many.n")
if [ "$a" != "$b" ]; then
    echo "FAIL $lang: $few calls per route leak $a allocations, $many calls leak $b"
    exit 1
fi
echo "ok"
