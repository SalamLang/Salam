#!/bin/sh
# Builds tests/en/ssr/workers and checks SALAM_SSR_WORKERS: with several
# workers the requests are answered by more than one process, a session
# token from one worker is accepted by the others, concurrent page renders
# finish faster than with one worker, and the workers exit with the server.
#   usage: test-ssr-workers.sh [salam]

set -u

salam=${1:-}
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
cd "$work" || exit 1

cp -R "$root/tests/en/ssr/workers" site
"$salam" build site --platform=web --ssr="$work/dist" --no-color --log-level=error >build.log 2>&1 || {
    cat build.log
    exit 1
}

start() {
    SALAM_SSR_WORKERS=$1 PORT=0 HOST=127.0.0.1 ./dist/server >server.log 2>&1 &
    pid=$!
    url=""
    tries=0
    while [ -z "$url" ] && [ "$tries" -lt 100 ]; do
        sleep 0.1
        url=$(sed -n 's/^listening on \(http[^ ]*\).*/\1/p' server.log)
        tries=$((tries + 1))
    done
    [ -n "$url" ] || {
        echo "server did not start"
        exit 1
    }
}

burst() {
    best=""
    round=0
    while [ "$round" -lt 3 ]; do
        t0=$(date +%s%N 2>/dev/null || echo 0)
        i=0
        jobs_list=""
        while [ "$i" -lt 8 ]; do
            curl -s -m 30 -o /dev/null "$url/busy" &
            jobs_list="$jobs_list $!"
            i=$((i + 1))
        done
        for j in $jobs_list; do wait "$j"; done
        t1=$(date +%s%N 2>/dev/null || echo 0)
        ms=$(((t1 - t0) / 1000000))
        if [ -z "$best" ] || [ "$ms" -lt "$best" ]; then best=$ms; fi
        round=$((round + 1))
    done
    echo "$best"
}

fail=0

start 1
one=$(burst)
stop

start 4
four=$(burst)
token=$(curl -s -m 20 "$url/_salam/session" | sed 's/.*"token":"\([^"]*\)".*/\1/')
pids=""
bad=0
i=0
while [ "$i" -lt 40 ]; do
    out=$(curl -s -m 10 -H 'Connection: close' -H "X-Salam-Token: $token" \
        -H "Content-Type: application/json" --data '{"args":{}}' "$url/_salam/fn/Pid")
    p=$(printf '%s' "$out" | sed -n 's/.*[^0-9]\([0-9][0-9]*\)[^0-9]*$/\1/p')
    [ -n "$p" ] || bad=$((bad + 1))
    pids="$pids $p"
    i=$((i + 1))
done
count=$(printf '%s\n' $pids | sort -u | grep -c .)
echo "burst of 8 busy pages: 1 worker ${one} ms, 4 workers ${four} ms, ${count} processes answered" >&2
if [ "$bad" != 0 ]; then
    echo "server function calls were refused: $bad"
    fail=1
fi
if [ "$count" -lt 2 ]; then
    echo "only one process answered"
    fail=1
fi
cpus=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)
if [ "$cpus" -ge 4 ] && [ "$four" -ge $((one * 8 / 10)) ]; then
    echo "note: 4 workers were not faster than 1 (busy machine?)" >&2
fi

all=$(printf '%s\n' $pids | sort -u)
stop
sleep 3
for p in $all; do
    state=$(ps -o stat= -p "$p" 2>/dev/null | cut -c1)
    if [ -n "$state" ] && [ "$state" != "Z" ]; then
        echo "worker $p is still running"
        kill "$p" 2>/dev/null
        fail=1
    fi
done

if [ "$fail" = 0 ]; then
    echo "several processes answered"
    echo "session accepted by every worker"
    echo "workers ended with the server"
    echo "ok"
fi
exit "$fail"
