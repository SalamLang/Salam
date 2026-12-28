#!/bin/sh
# Memory check for API projects: builds a server, warms it up, sends N calls
# of each kind and compares the resident set size. With ASAN=1 the server is
# built with the address sanitizer, so reading or freeing memory twice fails;
# sizes are not compared then.
# A list that a handler makes and returns in its output is freed when the call
# ends if the compiler can show the call made it (API_SHAPE.md, section 12); the
# routes of tests/<lang>/api/output_lists send lists of 40 items that would grow
# the resident set past the limit if they stayed, and some that the store keeps.
#   usage: SALAM_TEST_LANG=fa test-api-rss.sh [salam] [calls] [limit-kb]

set -u

salam=${1:-}
calls=${2:-2000}
limit=${3:-512}
asan=${ASAN:-0}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
pid=""
failed=0
stop() {
    [ -z "$pid" ] || kill "$pid" 2>/dev/null
    [ -z "$pid" ] || wait "$pid" 2>/dev/null
    pid=""
}
cleanup() {
    stop
    rm -rf "$work"
}
trap cleanup EXIT INT TERM
export SALAM_STD="$root/std"

rss() {
    sed -n 's/^VmRSS:[ \t]*\([0-9]*\) kB.*/\1/p' "/proc/$pid/status" 2>/dev/null
}

start() {
    name=$1
    dir=$2
    cd "$dir" || exit 1
    flags=""
    [ "$asan" = 0 ] || flags="--asan"
    "$salam" build . --output="$work/$name.bin" --no-color --log-level=error $flags >"$work/$name.build" 2>&1 || {
        echo "FAIL $name: build failed"
        head -20 "$work/$name.build"
        exit 1
    }
    log="$work/$name.log"
    ASAN_OPTIONS=detect_leaks=0 PORT=0 HOST=127.0.0.1 "$work/$name.bin" >"$log" 2>&1 &
    pid=$!
    tries=0
    until grep -q "listening on" "$log" 2>/dev/null; do
        tries=$((tries + 1))
        [ "$tries" -lt 200 ] || {
            echo "FAIL $name: the server did not start"
            exit 1
        }
        sleep 0.1
    done
    base="http://127.0.0.1:$(sed -n 's/.*127.0.0.1:\([0-9]*\).*/\1/p' "$log" | head -1)"
}

send() {
    conf="$work/curl.conf"
    awk -v n="$1" -v url="$base$3" -v m="$2" -v body="$4" 'BEGIN {
        for (i = 0; i < n; i++) {
            if (i) print "next"
            print "url = \"" url "\"\nrequest = \"" m "\"\noutput = \"/dev/null\"\nsilent"
            if (body != "") print "header = \"Content-Type: application/json\"\ndata-binary = \"@" body "\""
        }
    }' >"$conf"
    curl -s -g -m 120 -K "$conf"
}

kind() {
    label=$1
    want=$2
    method=$3
    path=$4
    body=$5
    n=${6:-$calls}
    data="$work/body.json"
    if [ -n "$body" ]; then printf '%s' "$body" >"$data"; else data=""; fi
    [ "$body" != "@" ] || data="$work/big.json"
    got=$(curl -s -g -m 60 -o "$work/answer" -w '%{http_code}' -X "$method" \
        ${data:+-H "Content-Type: application/json" --data-binary "@$data"} "$base$path")
    if [ "$got" != "$want" ]; then
        echo "FAIL $name, $label: status $got, expected $want"
        head -c 400 "$work/answer"
        echo
        failed=1
        return
    fi
    if [ -n "${expect:-}" ] && ! grep -qF -- "$expect" "$work/answer"; then
        echo "FAIL $name, $label: the answer has no $expect"
        head -c 400 "$work/answer"
        echo
        failed=1
    fi
    expect=""
    send "$((n / 4 + 1))" "$method" "$path" "$data"
    before=$(rss)
    send "$n" "$method" "$path" "$data"
    after=$(rss)
    if [ -z "$after" ] || grep -q "AddressSanitizer" "$log"; then
        echo "FAIL $name, $label: the server stopped"
        grep -A12 "AddressSanitizer" "$log" | head -20
        failed=1
        exit 1
    fi
    growth=$((after - before))
    if [ "$asan" = 0 ] && [ "$growth" -gt "$limit" ]; then
        echo "FAIL $name, $label: $n calls grew memory by $growth kB (limit $limit kB)"
        failed=1
    elif [ -n "${VERBOSE:-}" ]; then
        echo "$name, $label: $n calls, $growth kB"
    fi
}

big() {
    awk -v a="$1" -v b="$2" 'BEGIN { printf "%s", a; for (i = 0; i < 90000; i++) printf "0123456789"; printf "%s", b }' >"$work/big.json"
}

(cd "$work" && "$salam" init --type=api --lang="$lang" shop >/dev/null 2>&1) || {
    echo "FAIL salam init"
    exit 1
}
sed -i.bak -e '/rate_limit/d' -e 's/^port = 8080/port = 8080\naccess_log = false/' "$work/shop/salam.toml"
cp -R "$root/tests/$lang/api/input_memory" "$work/inputs"
if [ "$lang" = fa ]; then
    name_key="نام" mail_key="رایانامه" word_key="گذرواژه"
else
    name_key="name" mail_key="email" word_key="password"
fi
start starter "$work/shop"
expect='"Sara"'
kind "create" 201 POST /users "{\"$name_key\":\"Sara\",\"$mail_key\":\"sara@example.com\",\"$word_key\":\"long enough 1\"}" 1
kind "refused body" 422 POST /users "{\"$name_key\":\"Ali\",\"$mail_key\":\"bad\",\"$word_key\":\"x\"}"
kind "broken json" 400 POST /users '{'
kind "wrong login" 401 POST /sessions "{\"$mail_key\":\"nobody@example.com\",\"$word_key\":\"wrong-password\"}" "$((calls / 10 + 1))"
kind "bad path" 400 GET /users/abc ""
kind "missing" 404 GET /users/99999 ""
kind "list" 200 GET "/users?limit=5" ""
big "{\"$mail_key\":\"nobody@example.com\",\"$word_key\":\"" '"}'
kind "large wrong login" 401 POST /sessions "@" 40
big "{\"$mail_key\":\"bad\",\"$word_key\":\"x\",\"$name_key\":\"" '"}'
kind "large refused body" 422 POST /users "@" 40
expect='"Sara"'
kind "kept user" 200 GET /users/1 ""
stop

cp -R "$root/tests/$lang/api/output_lists" "$work/lists"
start lists "$work/lists"
expect="39"
kind "fresh page" 200 GET /fresh ""
expect="39"
kind "page made in the handler" 200 GET /direct ""
expect="39"
kind "fresh list" 200 GET /vec ""
expect="39"
kind "page of the list store keeps" 200 GET /kept ""
expect="39"
kind "list store keeps" 200 GET /kept_vec ""
expect="39"
kind "page of a list store keeps a copy of" 200 GET /stored ""
expect="39"
kind "page that gets the list of the store" 200 GET /assigned ""
expect="39"
kind "output with fresh lists" 200 GET /report ""
expect="39"
kind "output with a list store keeps" 200 GET /report_kept ""
expect="39"
kind "nested output with fresh lists" 200 GET /nested ""
expect="39"
kind "nested output with a list store keeps" 200 GET /nested_kept ""
expect="39"
kind "two nested outputs, one not proven" 200 GET /nested_mixed ""
expect="39"
kind "output kept in a local" 200 GET /bound ""
expect="39"
kind "nested output kept in a local" 200 GET /bound_nested ""
expect="39"
kind "output two structs deep" 200 GET /deep ""
expect="39"
kind "deep output with a list store keeps" 200 GET /deep_kept ""
expect="39"
kind "output that stores a list in a method" 200 GET /taken ""
expect="39"
kind "output copied to a second name" 200 GET /copied ""
expect="39"
kind "output handed to a function that keeps its list" 200 GET /handed ""
expect="39"
kind "output changed by a method that keeps nothing" 200 GET /counted ""
expect="39"
kind "output changed by a method that keeps a list" 200 GET /counted_kept ""
expect="39"
kind "struct local read more than once" 200 GET /reused ""
expect="39"
kind "output nine structs deep" 200 GET /taller ""
expect="39"
kind "deep output with a list store keeps" 200 GET /taller_kept ""
expect="39"
kind "list of owned texts" 200 GET /names ""
expect="39"
kind "list of literal texts" 200 GET /names_lit ""
expect="39"
kind "list of texts store keeps" 200 GET /names_kept ""
expect="39"
kind "owned texts from a throwing handler" 200 GET /names_throw ""
expect="39"
kind "owned texts forwarded with try" 200 GET /names_try ""
expect="39"
kind "store texts forwarded with try" 200 GET /names_try_kept ""
expect="39"
kind "borrowed texts from a throwing handler" 200 GET /names_throw_borrowed ""
expect="39"
kind "literal texts from a throwing handler" 200 GET /names_throw_lit ""
expect="39"
kind "same list in two structs" 200 GET /pair ""
expect="39"
kind "two structs with a list store keeps" 200 GET /pair_kept ""
expect="39"
kind "same list in the output and a struct in it" 200 GET /pair_top ""
expect="39"
kind "list from a std function" 200 GET /points ""
expect="39"
kind "std function list in a struct" 200 GET /points_struct ""
stop

start inputs "$work/inputs"
if [ "$lang" = fa ]; then
    rich='"ردیف ها":[{"عنوان":"الف","یکا":"box","افزوده ها":[{"کلید":"ک","یادداشت":"ی","نشان ها":["م","ن"]},{"کلید":""}]},{"عنوان":"ب"}],"برچسب ها":["x","","z"]'
    expect='"ردیف ها":2,"برچسب ها":["x","","z"]'
    kind "rich" 200 POST /orders "{\"نام\":\"n\",$rich}"
    expect='"برچسب ها":["x","","z","بیشتر"]'
    kind "handler grows it" 200 POST /orders "{\"نام\":\"grow\",$rich}"
    expect='"code":"conflict"'
    kind "handler throws" 409 POST /orders "{\"نام\":\"fail\",$rich}"
    kind "refused" 422 POST /orders "{\"نام\":\"n\",\"zip\":1,$rich}"
    trip='"مسیر رفت":{"شهر":"قم"},"برگشتی":{"شهر":"یزد"}'
    expect='"علی وب قم km یزد km"'
    kind "kept defaults" 200 POST /trips "{\"ثبت کننده\":\"علی\",$trip}"
    expect='"ثبت کننده"'
    kind "embedded field missing" 422 POST /trips "{$trip}"
    stop
    [ "$failed" = 0 ] || exit 1
    echo "ok"
    exit 0
fi
rich='"lines":[{"title":"a","unit":"box","extras":[{"key":"k","note":"n","marks":["m","o"]},{"key":""}]},{"title":"b"}],'
rich=$rich'"tags":["x","","z"],"sizes":[1,2,3,4,5,6],"labels":{"a":"1","b":""},'
rich=$rich'"places":{"home":{"city":"Yazd"},"work":{}},"address":{"street":"s"},"comment":"c","other":{"city":"Qom"}'
expect='"lines":2,"units":"box kg ","tags":["x","","z"],"sizes":6,"labels":2,"city":"Tehran","comment":"c"'
kind "rich" 200 POST /orders "{\"name\":\"n\",$rich}"
expect='"name":"grown","lines":2,"units":"box kg ","tags":["x","","z","more"],"sizes":7,"labels":3'
kind "handler grows it" 200 POST /orders "{\"name\":\"grow\",$rich}"
expect='"lines":0,"units":"","tags":["x","","z"],"sizes":0,"labels":0'
kind "handler frees it" 200 POST /orders "{\"name\":\"free\",$rich}"
expect='"code":"conflict"'
kind "handler throws" 409 POST /orders "{\"name\":\"fail\",$rich}"
kind "defaults" 200 POST /orders '{"name":"n"}'
kind "refused" 422 POST /orders "{\"name\":\"n\",\"zip\":1,$rich}"
kind "repeated key" 422 POST /orders '{"name":"n","labels":{"a":"1","a":"2"}}'
kind "refused late" 422 POST /orders '{"name":"n","tags":["a","b"],"lines":[{"title":""}]}'
big '{"name":"n","labels":{"a":"' '"}}'
kind "large map value" 200 POST /orders "@" 40
trip='"first":{"city":"Qom"},"back":{"city":"Yazd","unit":"mile"},'
trip=$trip'"days":[{"Origin":{"by":"me"},"leg":{"city":"Rey"}},{"Origin":{"by":"you","source":"app"},"leg":{"city":"Bam","stops":5},"title":"t"}]'
expect='"Sara web, Qom km 2, back Yazd mile 2, day Rey km 2 me web, t Bam km 5 you app"'
kind "kept defaults" 200 POST /trips "{\"by\":\"Sara\",$trip}"
expect='"field":"by"'
kind "embedded field missing" 422 POST /trips "{$trip}"
expect='"field":"days[0].leg.city"'
kind "nested field missing" 422 POST /trips '{"by":"n","first":{"city":"c"},"days":[{"leg":{}}]}'
loads='"loads":["Empty",{"Box":{"label":"a","marks":["x","y"]}}],"by_door":{"left":{"Box":{"label":"bb","marks":[]}}}'
expect='"weight":76'
kind "enum payloads" 200 POST /trips "{\"by\":\"n\",\"first\":{\"city\":\"c\"},$loads}"
expect='"weight":47'
kind "enum payload replaces a default" 200 POST /trips "{\"by\":\"n\",\"first\":{\"city\":\"c\"},\"cargo\":{\"Box\":{\"label\":\"c\",\"marks\":[\"x\"]}},$loads}"
expect='"weight":7342'
kind "defaults inside an enum payload" 200 POST /trips '{"by":"n","first":{"city":"c"},"loads":[{"Crate":{"spec":{"count":2}}},{"Crate":{"spec":{"count":5,"unit":"t","marks":["x"]}}}]}'
expect='"field":"loads[0].Box.marks"'
kind "enum payload not complete" 422 POST /trips '{"by":"n","first":{"city":"c"},"loads":[{"Box":{"label":"a"}}]}'
expect='"field":"loads[0].Crate.spec.count"'
kind "struct in an enum payload not complete" 422 POST /trips '{"by":"n","first":{"city":"c"},"loads":[{"Crate":{"spec":{"unit":"t"}}}]}'
expect='"days":1'
kind "struct in a map" 200 POST /trips '{"by":"n","first":{"city":"c"},"by_day":{"monday":{"city":"d"}}}'
expect='"field":"by_day.monday.city"'
kind "struct in a map not complete" 422 POST /trips '{"by":"n","first":{"city":"c"},"by_day":{"monday":{"unit":"d"}}}'
expect='"field":"days[0].Origin"'
kind "nested embed missing" 422 POST /trips '{"by":"n","first":{"city":"c"},"days":[{"leg":{"city":"c"}}]}'
stop

[ "$failed" = 0 ] || exit 1
echo "ok"
