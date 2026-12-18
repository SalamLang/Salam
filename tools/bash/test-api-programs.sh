#!/bin/sh
# Builds the example API projects of tests/<lang>/api (hello, users, authapi,
# blog, dependency and upload), starts each one and checks what it answers:
# typed JSON, HTML, forms, tokens and scopes, files, a setting from the
# environment, raw bodies and multipart uploads.
#   usage: SALAM_TEST_LANG=fa test-api-programs.sh [salam]

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
pid=""
url=""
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
unset AUTH_JWT_SECRET AUTH_ISSUER WELCOME_GREETING

if [ "$lang" = fa ]; then
    name=نام user=کاربر pass=گذرواژه access=دسترسی refresh=تمدید
    greeting=WELCOME_خوشامد title=عنوان text=متن note=یادداشت photo=عکس
else
    name=name user=user pass=pass access=access refresh=refresh
    greeting=WELCOME_GREETING title=title text=body note=note photo=photo
fi

start() {
    prog=$1
    shift
    echo "== $prog $*"
    if [ ! -x "$work/$prog/server" ]; then
        cp -R "$root/tests/$lang/api/$prog" "$work/$prog"
        (cd "$work/$prog" && "$salam" build . --output="$work/$prog/server" --no-color --log-level=error --lang="$lang") >"$work/build.log" 2>&1 || {
            cat "$work/build.log"
            exit 1
        }
    fi
    (cd "$work/$prog" && exec env PORT=0 HOST=127.0.0.1 "$@" ./server) >"$work/server.log" 2>&1 &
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
}

ask() {
    label=$1
    path=$2
    shift 2
    code=$(curl -s --max-time 20 --path-as-is -o "$work/body" -w '%{http_code} %{content_type}' "$@" "$url$path")
    echo "-- $label: $path $code"
    sed -E -e 's/,"request_id":"[^"]*"//' -e "s/\"($access|$refresh)\":\"[^\"]*\"/\"\1\":\"TOKEN\"/g" "$work/body"
    echo
}

json() {
    label=$1
    path=$2
    data=$3
    shift 3
    ask "$label" "$path" -H 'Content-Type: application/json' -d "$data" "$@"
}

token() {
    sed -n "s/.*\"$1\":\"\([^\"]*\)\".*/\1/p" "$work/body"
}

start hello
ask "home" /
ask "greet" /greet/Sara
ask "greet escapes" /greet/%3Cb%3E
ask "ping" /ping
ask "wrong method" /ping -X POST
stop

start users
ask "list" /api/users
ask "one" /api/users/1
ask "not there" /api/users/9
ask "not a number" /api/users/abc
json "create" /api/users "{\"$name\":\"Reza\"}"
json "no name" /api/users '{}'
json "empty name in Persian" /api/users "{\"$name\":\"\"}" -H 'Accept-Language: fa'
ask "list after create" /api/users
ask "delete" /api/users/3 -X DELETE
ask "delete again" /api/users/3 -X DELETE
ask "health" /health
echo "-- cors"
curl -s --max-time 20 -D - -o /dev/null -H 'Origin: http://x.test' "$url/api/users/1" | tr -d '\r' | grep -i '^access-control-allow-origin'
stop

start authapi
ask "stranger" /
json "wrong password" /auth/login "{\"$user\":\"ali\",\"$pass\":\"bad\"}"
json "login sara" /auth/login "{\"$user\":\"sara\",\"$pass\":\"salam\"}"
sara=$(token "$access")
json "login ali" /auth/login "{\"$user\":\"ali\",\"$pass\":\"salam\"}"
ali=$(token "$access")
again=$(token "$refresh")
ask "known" / -H "Authorization: Bearer $ali"
ask "me without a token" /api/me
ask "me" /api/me -H "Authorization: Bearer $ali"
ask "me with a refresh token" /api/me -H "Authorization: Bearer $again"
ask "stats" /api/admin/stats -H "Authorization: Bearer $ali"
ask "stats without the scope" /api/admin/stats -H "Authorization: Bearer $sara"
ask "refresh" /auth/refresh -X POST -H "Authorization: Bearer $again"
ask "refresh with an access token" /auth/refresh -X POST -H "Authorization: Bearer $ali"
ask "own settings" /api/users/ali/settings -H "Authorization: Bearer $ali"
ask "settings of someone else" /api/users/sara/settings -H "Authorization: Bearer $ali"
ask "a broken token" /api/users/ali/settings -H 'Authorization: Bearer x.y.z'
stop

start blog
mkdir -p "$work/blog/public/css"
printf 'body{color:red}\n' >"$work/blog/public/css/site.css"
ask "home" /
ask "post" /post/2
ask "post with a bad id" /post/abc
ask "form" /new
ask "publish" /new --data-urlencode "$title=Hi <there>" --data-urlencode "$text=Body"
ask "publish without a title" /new --data-urlencode "$text=Body"
ask "file" /static/css/site.css
ask "no such file" /static/css/none.css
ask "above the folder" /static/../salam.toml
ask "encoded dots" /static/%2e%2e/salam.toml
stop

start dependency
ask "welcome" /welcome/Sara
stop
start dependency "$greeting=Salam"
ask "welcome" /welcome/Sara
stop

start upload
printf 'salam\000\377\001end' >"$work/blob.bin"
ask "hash" /raw -H 'Content-Type: application/octet-stream' --data-binary "@$work/blob.bin"
curl -s --max-time 20 -o "$work/echo.bin" -H 'Content-Type: application/octet-stream' --data-binary "@$work/blob.bin" "$url/echo"
cmp -s "$work/blob.bin" "$work/echo.bin" && echo "-- echo: same bytes" || echo "-- echo: other bytes"
ask "upload" /upload -F "$note=hi" -F "$photo=@$work/blob.bin;type=image/png;filename=cat.png"
ask "upload without the photo" /upload -F "$note=hi"
stop
