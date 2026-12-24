#!/bin/sh
# Checks the helper of 'salam serve' that keeps std loaded between saves: what it
# builds has the same bytes and messages as a build of its own, after an edit, a
# broken save, another import and a changed std file. The same goes for the server
# of a page with server funcs. A helper that is gone does not stop the server, and
# none is left when the server stops.

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
helper=""
server=""
cleanup() {
    [ -n "$helper" ] && kill "$helper" 2>/dev/null
    [ -n "$server" ] && kill "$server" 2>/dev/null
    rm -rf "$work"
}
trap cleanup EXIT INT TERM
mkdir -p "$work/lib" "$work/site"
cp -R "$root/std" "$work/lib/std"
cp "$root/tests/$lang/ssr/dev_warm/"*.salam "$work/site"
# A std written in the last two seconds counts as still changing.
sleep 3
export SALAM_STD="$work/lib/std"
export SALAM_CACHE="$work/cache"
unset SALAM_PKG_CACHE SALAM_DESIGN SALAM_DEV_HMR SALAM_CHECK_STD SALAM_NO_WARM
tab=$(printf '\t')

start() {
    rm -f "$work/in" "$work/out"
    mkfifo "$work/in" "$work/out"
    "$salam" __warm <"$work/in" >"$work/out" 2>"$work/helper.err" &
    helper=$!
    exec 8>"$work/in" 9<"$work/out"
}

stop() {
    exec 8>&- 9<&-
    wait "$helper"
    echo "helper ended: $?"
    helper=""
}

ask() {
    rm -rf "$work/warm" "$work/cold"
    mkdir "$work/warm" "$work/cold"
    line="build --platform=web '$work/site/page.salam' --output=index.html --no-color --log-level=error"
    printf '%s\n' "$work/warm$tab$work/warm.log$tab$work/note$tab""1$tab$line" >&8
    read -r code <&9
    [ "$code" = again ] || read -r ready <&9
}

clean() {
    sed 's/^\[[^]]*\]//' "$1"
}

compare() {
    ask
    if [ "$code" = again ]; then
        echo "$1: std changed, helper started again"
        stop
        start
        ask
    fi
    (cd "$work/cold" && SALAM_DEV_HMR=1 "$salam" build --platform=web "$work/site/page.salam" \
        --output=index.html --no-color --log-level=error >"$work/cold.log" 2>&1)
    want=$?
    if [ "$code" = "$want" ]; then echo "$1: code $code"; else echo "$1: CODE $code, not $want"; fi
    [ "$code" = again ] || [ "$ready" = ready ] || echo "$1: helper NOT READY, said '$ready'"
    if diff -r "$work/warm" "$work/cold" >/dev/null; then echo "$1: same files"; else echo "$1: FILES DIFFER"; fi
    clean "$work/warm.log" >"$work/a"
    clean "$work/cold.log" >"$work/b"
    if cmp -s "$work/a" "$work/b"; then echo "$1: same messages"; else echo "$1: MESSAGES DIFFER"; fi
}

save() {
    cat "$work/site/$1.salam" >"$work/site/page.salam"
}

start
save plain
compare "plain page"
save gui
compare "page with gui.ui"
sed 's/one-label/two-label/' "$work/site/gui.salam" >"$work/site/page.salam"
compare "edited text"
if grep -rq two-label "$work/warm"; then echo "edited text: shown"; else echo "edited text: LOST"; fi
printf 'x = = y\n' >>"$work/site/page.salam"
compare "broken save"
save other
compare "another import"
save gui
compare "back again"

stop

# The server of a page: a request with a tag, whose answer has it in front.
# A macOS file is signed with its own name, so both servers have the same one.
server() {
    mkdir -p "$work/warm.d" "$work/cold.d"
    rm -f "$work/warm.d/server" "$work/cold.d/server"
    args="--ssr-server --no-color --log-level=error"
    line="build '$work/site/page.salam' $args --output='$work/warm.d/server'"
    printf '%s\n' "$work/site$tab$work/warm.log$tab$work/note$tab""0$tab$line$tab""T$2" >&8
    read -r code <&9
    # shellcheck disable=SC2086
    (cd "$work/site" && "$salam" build "$work/site/page.salam" $args \
        --output="$work/cold.d/server" >"$work/cold.log" 2>&1)
    echo "$1: answer $code, code $?"
    if [ ! -e "$work/warm.d/server" ] && [ ! -e "$work/cold.d/server" ]; then
        echo "$1: no server"
    elif cmp -s "$work/warm.d/server" "$work/cold.d/server"; then
        echo "$1: same server"
    else
        echo "$1: SERVER DIFFERS"
    fi
    clean "$work/warm.log" >"$work/a"
    clean "$work/cold.log" >"$work/b"
    if cmp -s "$work/a" "$work/b"; then echo "$1: same messages"; else echo "$1: MESSAGES DIFFER"; fi
}

start
save server
server "first server" 1
sed 's/one-name/two-name/' "$work/site/server.salam" >"$work/site/page.salam"
server "edited server" 2
printf 'x = = y\n' >>"$work/site/page.salam"
server "broken server" 3
save server
server "server again" 4
stop
start
sed 's/one-name/three-name/' "$work/site/server.salam" >"$work/site/page.salam"
server "server of a new helper" 5
sed 's/one-name/four-name/' "$work/site/server.salam" >"$work/site/page.salam"
server "next server of it" 6
stop
start
save gui
compare "page after a server"

# An old date: only the list of files tells that this one is new.
echo '{}' >"$work/lib/std/gui/ui/extra.json"
touch -t 200101010000 "$work/lib/std/gui/ui/extra.json"
compare "added std file"
sleep 3
compare "same std"
rm "$work/lib/std/gui/ui/extra.json"
compare "removed std file"

sleep 3
printf '\n// a later std\n' >>"$work/lib/std/gui/ui/ui.salam"
compare "changed std"
stop

helper_of() {
    ps -e -o pid= -o ppid= -o args= | awk -v p="$1" '$2 == p && /__warm/ { print $1; exit }'
}

shows() {
    i=0
    while [ $i -lt 200 ]; do
        if curl -s "http://127.0.0.1:$port/" | grep -q "$1"; then
            echo "$2"
            return
        fi
        sleep 0.1
        i=$((i + 1))
    done
    echo "$2: NOT SHOWN"
}

if command -v python3 >/dev/null 2>&1 && command -v curl >/dev/null 2>&1; then
    port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
    save plain
    "$salam" serve "$work/site/page.salam" --port="$port" >"$work/serve.log" 2>&1 &
    server=$!
    shows plain-label "server: first page"
    sed 's/plain-label/second-label/' "$work/site/plain.salam" >"$work/site/page.salam"
    shows second-label "server: saved page"
    one=$(helper_of "$server")
    if [ -n "$one" ]; then echo "server: has a helper"; else echo "server: NO HELPER"; fi
    kill -9 "$one"
    sed 's/plain-label/third-label/' "$work/site/plain.salam" >"$work/site/page.salam"
    shows third-label "server: saved page without its helper"
    kill "$server"
    wait "$server" 2>/dev/null
    server=""
    save plain
    "$salam" serve "$work/site/page.salam" --port="$port" >"$work/serve.log" 2>&1 &
    server=$!
    shows plain-label "server: started again"
    two=$(helper_of "$server")
    kill "$server"
    wait "$server" 2>/dev/null
    server=""
    sleep 1
    if [ -n "$two" ] && ! kill -0 "$two" 2>/dev/null; then echo "server: no helper left"; else echo "server: HELPER LEFT"; fi
else
    cat "$root/tests/$lang/ssr/dev_warm/server.txt"
fi
