#!/bin/sh
# Row memory check for API projects with a database: builds the SQLite starter,
# adds routes that keep row texts past the call in different ways (English only,
# the operator one in a second build because one such method keeps every text)
# and asks for them again after other calls, once with the address sanitizer, so
# a text freed too early fails. Without the sanitizer it then checks that the
# starter's list and find routes, and routes that read a large blob, no longer
# grow the resident set.
#   usage: SALAM_TEST_LANG=fa test-api-rows.sh [salam]

set -u

salam=${1:-}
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

(cd "$work" && "$salam" init --type=api --db=sqlite --lang="$lang" shop >/dev/null 2>&1) || {
    echo "FAIL salam init"
    exit 1
}
sed -i.bak -e 's/^"\*" = \["rate_limit"\]$/"*" = []/' -e 's/^port = 8080/port = 8080\naccess_log = false/' "$work/shop/salam.toml"
routes="users/1 users?limit=5"
if [ "$lang" = en ]; then
    cp -R "$root/tests/en/api/orm_rows/." "$work/shop/"
    for r in row last byref field method cross lambda boom names column plain; do
        routes="$routes $r?id=1"
    done
    for r in bvec brow bstruct bref blist blambda bcross bquery baddress bpeek bfree bpush bqueried bboom bnone bsize bout bdirect; do
        routes="$routes $r?id=1"
    done
fi
if [ "$lang" = fa ]; then
    name_key="نام" mail_key="رایانامه" word_key="گذرواژه"
else
    name_key="name" mail_key="email" word_key="password"
fi

start() {
    name=$1
    shift
    (cd "$work/shop" && "$salam" build . --output="$work/$name.bin" --no-color --log-level=error "$@") >"$work/$name.build" 2>&1 || {
        echo "FAIL $name: build failed"
        head -20 "$work/$name.build"
        exit 1
    }
    log="$work/$name.log"
    ASAN_OPTIONS=detect_leaks=0 SHOP_DATABASE_URL="sqlite:$work/$name.db" PORT=0 HOST=127.0.0.1 "$work/$name.bin" >"$log" 2>&1 &
    pid=$!
    tries=0
    until grep -q "listening on" "$log" 2>/dev/null; do
        tries=$((tries + 1))
        [ "$tries" -lt 200 ] || {
            echo "FAIL $name: the server did not start"
            head -20 "$log"
            exit 1
        }
        sleep 0.1
    done
    base="http://127.0.0.1:$(sed -n 's/.*127.0.0.1:\([0-9]*\).*/\1/p' "$log" | head -1)"
    for i in 1 2; do
        curl -s -f -g -m 60 -o /dev/null -X POST "$base/users" -H "Content-Type: application/json" \
            -d "{\"$name_key\":\"user number $i\",\"$mail_key\":\"a$i@example.com\",\"$word_key\":\"long enough $i\"}" || {
            echo "FAIL $name: a user could not be created"
            exit 1
        }
    done
}

ask_again() {
    for r in $routes; do
        first=$(curl -s -g -m 60 "$base/$r" | sed 's/"request_id":"[^"]*"//')
        case "$first" in
        *"user number 1"* | *"117,115,101,114,32,110,117,109,98,101,114,32,49"*) ;;
        *)
            echo "FAIL $r: unexpected answer: $first"
            failed=1
            ;;
        esac
        for _ in 1 2 3; do
            curl -s -g -m 60 -o /dev/null "$base/users?limit=5"
            again=$(curl -s -g -m 60 "$base/$r" | sed 's/"request_id":"[^"]*"//')
            [ "$again" = "$first" ] || {
                echo "FAIL $r: the answer changed to: $again"
                failed=1
                break
            }
        done
        grep -q "AddressSanitizer" "$log" && {
            echo "FAIL $r: the server stopped"
            grep -A12 "AddressSanitizer" "$log" | head -20
            exit 1
        }
    done
    stop
}

start checked --asan
ask_again

if [ -r /proc/self/status ]; then
    start plain
    loads="users/1:8000 users?limit=5:4000"
    [ "$lang" != en ] || loads="$loads bsize?id=2:2000"
    for r in $loads; do
        path=${r%:*}
        calls=${r##*:}
        awk -v n="$calls" -v url="$base/$path" 'BEGIN {
            for (i = 0; i < n; i++) {
                if (i) print "next"
                print "url = \"" url "\"\noutput = \"/dev/null\"\nsilent\nfail"
            }
        }' >"$work/curl.conf"
        curl -s -g -m 300 --fail-early -K "$work/curl.conf" || {
            echo "FAIL $path: a call failed"
            exit 1
        }
        before=$(sed -n 's/^VmRSS:[ \t]*\([0-9]*\) kB.*/\1/p' "/proc/$pid/status")
        curl -s -g -m 300 --fail-early -K "$work/curl.conf" || {
            echo "FAIL $path: a call failed"
            exit 1
        }
        after=$(sed -n 's/^VmRSS:[ \t]*\([0-9]*\) kB.*/\1/p' "/proc/$pid/status")
        growth=$((after - before))
        [ "$growth" -le 768 ] || {
            echo "FAIL $path: $calls calls grew memory by $growth kB"
            failed=1
        }
        [ -z "${VERBOSE:-}" ] || echo "$path: $calls calls, $growth kB"
    done
    stop
fi

if [ "$lang" = en ]; then
    cp -R "$root/tests/en/api/orm_rows_operator/." "$work/shop/"
    routes="operator?id=1"
    start operator --asan
    ask_again
fi

[ "$failed" = 0 ] || exit 1
echo "ok"
