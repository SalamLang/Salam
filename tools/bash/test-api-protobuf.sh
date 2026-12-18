#!/bin/sh
# Builds tests/<lang>/api/protobuf, which has no rpc/ folder, and checks the
# field numbers of rpc.lock, the .proto file, protobuf bodies over plain HTTP,
# and that a build after the fields moved keeps every number.
#   usage: SALAM_TEST_LANG=fa test-api-protobuf.sh [salam]

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
pid=""
# shellcheck disable=SC2329
cleanup() {
    [ -z "$pid" ] || kill "$pid" 2>/dev/null
    [ -z "$pid" ] || wait "$pid" 2>/dev/null
    rm -rf "$work"
}
trap cleanup EXIT INT TERM
export SALAM_STD="$root/std"
cp -R "$root/tests/$lang/api/protobuf" "$work/app"
cd "$work/app" || exit 1

build() {
    "$salam" build . --output="$work/server" --proto="$work/$1.proto" --no-color --log-level=error --lang="$lang" >"$work/build.log" 2>&1 || {
        cat "$work/build.log"
        exit 1
    }
}

build first
echo "== rpc.lock"
cat rpc.lock
echo "== proto"
cat "$work/first.proto"

PORT=0 HOST=127.0.0.1 "$work/server" >"$work/server.log" 2>&1 &
pid=$!
url=""
tries=0
while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' "$work/server.log")
    tries=$((tries + 1))
done
[ -n "$url" ] || {
    echo "server did not start"
    cat "$work/server.log"
    exit 1
}

ask() {
    method=$1
    path=$2
    accept=$3
    code=$(curl -s -X "$method" -o "$work/body" -w '%{http_code} %{content_type}' -H 'Content-Type: application/x-protobuf' \
        -H "Accept: $accept" --data-binary "@$work/send" "$url$path")
    echo "== $method $path $code"
    case "$code" in
    *protobuf) od -An -tx1 -v "$work/body" | tr -d ' \n' ;;
    *) sed 's/,"request_id":"[^"]*"//' "$work/body" ;;
    esac
    echo
}

pb=application/x-protobuf
printf '\012\003Ali\020\036\032\001a\032\001b' >"$work/send"
ask POST /users "$pb"
ask POST /users application/json
printf '\022\004Mina' >"$work/send"
ask PUT /users/300 "$pb"
printf '\012\003Al' >"$work/send"
ask POST /users "$pb"
printf '\012\003Ali\020\310\001' >"$work/send"
ask POST /users "$pb"
: >"$work/send"
ask GET /users "$pb"
ask GET /page "$pb"
ask GET /name "$pb"
ask GET /name application/json
printf '\012\003Ali' >"$work/send"
ask POST /photo application/json

printf '\012\003Ali\020\310\001\032\001A\040\373\377\377\377\377\377\377\377\377\001\051\000\000\000\000\000\000\004\100\060\001\072\006\012\002In\020\011' >"$work/send"
ask POST /mix "$pb"
ask POST /mix application/json

echo "== the fields move and the numbers stay"
cp rpc.lock "$work/old.lock"
f=inputs/users.salam
{
    sed -n '/^ \*\/$/q;p' "$f"
    echo ' */'
    sed '1,/^ \*\/$/d' "$f" | awk 'NR == 3 { held = $0; next } { print } NR == 4 { print held }'
} >"$work/moved" && cp "$work/moved" "$f"
build second
cmp -s rpc.lock "$work/old.lock" && echo "rpc.lock is the same"
diff "$work/first.proto" "$work/second.proto" | grep '^[<>]'
exit 0
