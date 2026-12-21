#!/bin/sh
# Field flood check for typed routes: copies tests/<lang>/api/field_flood and calls
# /fresh in process with a query of 30000 fields (a 60 KB head), with 8000 distinct
# fields, and with a repeated field. Each call must be answered (422) in a few
# seconds; the cost of reading the fields must not grow with the square of their
# count. A normal call must still answer 200.
#   usage: SALAM_TEST_LANG=fa test-api-fields.sh [salam]

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"

cp -R "$root/tests/$lang/api/field_flood" "$work/flood"
mkdir -p "$work/flood/tests"
if [ "$lang" = fa ]; then
    cat >"$work/flood/tests/flood_test.salam" <<'TEST'
// زبان: فارسی
واردسازی آزمایش
واردسازی همگام سازی
واردسازی رشته

تابع آزمون پرسش‌ها():
    ناپایا ا := 0
    ناپایا همه := "/fresh?اندازه=3"
    تا ا کوچکتر 30000:
        همه += "&a"
        ا++
    پایان
    ناپایا جدا := "/fresh?اندازه=3"
    تکرار 8000 در ب:
        جدا += "&k" + رشته.از عدد(ب)
    پایان
    شروع := همگام سازی.اکنون میلی ثانیه()
    ن١ := رابط‌برنامه.تماس("GET"، همه، ""، "fa")
    ن٢ := رابط‌برنامه.تماس("GET"، جدا، ""، "fa")
    ن٣ := رابط‌برنامه.تماس("GET"، "/fresh?اندازه=3&اندازه=4"، ""، "fa")
    ن۴ := رابط‌برنامه.تماس("GET"، "/fresh?اندازه=3"، ""، "fa")
    گذشته := همگام سازی.اکنون میلی ثانیه() - شروع
    آزمایش.ادعای برابری عدد(ن١.وضعیت، 422)
    آزمایش.ادعای برابری عدد(ن٢.وضعیت، 422)
    آزمایش.ادعای برابری عدد(ن٣.وضعیت، 422)
    آزمایش.ادعای برابری عدد(ن۴.وضعیت، 200)
    آزمایش.ادعای درستی(گذشته کوچکتر 4000 برگردان صحیح۶۴)
    ن١.آزادسازی()
    ن٢.آزادسازی()
    ن٣.آزادسازی()
    ن۴.آزادسازی()
پایان
TEST
else
    cat >"$work/flood/tests/flood_test.salam" <<'TEST'
import testing
import sync
import str

func test_queries():
    mut all := "/fresh?size=3"
    mut i := 0
    until i < 30000:
        all += "&a"
        i++
    end
    mut distinct := "/fresh?size=3"
    repeat 8000 in k:
        distinct += "&k" + str.FromInt(k as i64)
    end
    start := sync.NowMs()
    r1 := api.Call("GET", all, "", "en")
    r2 := api.Call("GET", distinct, "", "en")
    r3 := api.Call("GET", "/fresh?size=3&size=4", "", "en")
    r4 := api.Call("GET", "/fresh?size=3", "", "en")
    took := sync.NowMs() - start
    testing.AssertEqInt(r1.status, 422)
    testing.AssertEqInt(r2.status, 422)
    testing.AssertEqInt(r3.status, 422)
    testing.AssertEqInt(r4.status, 200)
    testing.AssertTrue(took < 4000 as i64)
    r1.Free()
    r2.Free()
    r3.Free()
    r4.Free()
end
TEST
fi
if ! (cd "$work/flood" && "$salam" test --no-parallel . >"$work/run.log" 2>&1); then
    echo "FAIL $lang:"
    head -30 "$work/run.log"
    exit 1
fi
echo "ok"
