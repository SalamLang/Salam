#!/bin/sh
# Opt in memory check for the generated SSR server: builds each test site,
# warms the server up, sends N more requests and compares the resident set
# size. Not part of the default runner.
#   usage: test-ssr-rss.sh [salam] [requests] [limit-kb]

set -u

salam=${1:-}
requests=${2:-2000}
limit=${3:-1024}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
pid=""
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
    sed -n 's/^VmRSS:[ \t]*\([0-9]*\) kB.*/\1/p' "/proc/$pid/status"
}

burst() {
    n=$1
    i=0
    set --
    while [ "$i" -lt "$n" ]; do
        for p in $paths; do
            set -- "$@" -o /dev/null "$base$p"
            i=$((i + 1))
        done
    done
    curl -s -g -m 120 -H 'Accept-Encoding: gzip' "$@"
    [ -n "$call" ] || return 0
    i=0
    set --
    while [ "$i" -lt "$((n / 4))" ]; do
        [ "$i" -eq 0 ] || set -- "$@" --next -s
        set -- "$@" -o /dev/null -H "X-Salam-Token: $token" \
            -H "Content-Type: application/json" --data "$body" "$base/_salam/fn/$call"
        i=$((i + 1))
    done
    curl -s -m 120 -H 'Accept-Encoding: gzip' "$@"
}

check() {
    name=$1
    paths=$2
    call=$3
    body=$4
    mkdir "$work/$name" || exit 1
    cd "$work/$name" || exit 1
    cp -R "$5" site
    "$salam" build site --platform=web --ssr="$work/$name/dist" --no-color --log-level=error >build.log 2>&1 || {
        echo "$name: build failed"
        sed 's/^/  /' build.log | head -20
        exit 1
    }
    PORT=0 HOST=127.0.0.1 ./dist/server >srv.log 2>&1 &
    pid=$!
    tries=0
    until grep -q "listening on" srv.log 2>/dev/null; do
        tries=$((tries + 1))
        [ "$tries" -lt 100 ] || {
            echo "$name: server did not start"
            exit 1
        }
        sleep 0.1
    done
    port=$(sed -n 's/.*127.0.0.1:\([0-9]*\).*/\1/p' srv.log | head -1)
    base="http://127.0.0.1:$port"
    token=$(curl -s -m 20 "$base/_salam/session" | sed 's/.*"token":"\([^"]*\)".*/\1/')
    if [ -n "$call" ]; then
        calls=$(curl -s -m 20 "$base/" | grep -o '"Items:[0-9a-f]*:[0-9]*":' | wc -l)
        [ "$calls" -eq 1 ] || {
            echo "$name: a server value used twice was fetched $calls times"
            exit 1
        }
    fi
    burst 1000
    before=$(rss)
    burst "$requests"
    after=$(rss)
    stop
    growth=$((after - before))
    echo "$name: requests $requests, rss $before kB to $after kB, growth $growth kB (limit $limit kB)"
    [ "$growth" -le "$limit" ] || {
        echo "$name: memory grows with requests"
        exit 1
    }
}

check site "/ /about /user/7 /total/7 /nope /user/abc /about?a=1&b=2 /admin /_salam/session" \
    "" "" "${SITE:-$root/tests/en/ssr/site}"
check memory "/ /?q=a%20b&w=40 /user/7 /user/abc /nope/%2F?x=1 /app.css" \
    Echo '{"args":{"word":"hi"}}' "$root/tests/en/ssr/memory"
check viewcall "/ /nope" "" "" "$root/tests/en/ssr/viewcall"
check argtemp "/ /nope" "" "" "$root/tests/en/ssr/argtemp"
echo "ok"
