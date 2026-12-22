#!/bin/sh
# The tools of an API project: 'salam test' runs tests/ in process with the
# project's Start and Stop, 'salam new rpc' and 'salam new migration' write
# their files, 'salam migrate' applies and undoes migrations/ on sqlite, a
# project with its own main gets its config filled, and a doc comment above
# a handler is its OpenAPI summary (checked by one of the tests), and a
# project with gRPC on closes its gRPC port before Stop() and exits 0 on
# SIGTERM. Without a language line in the files and without --lang, 'salam test'
# and 'salam migrate' take the language of the project.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
lang=${SALAM_TEST_LANG:-en}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
unset DEMO_DATABASE_URL DEMO_GREETING DEMO_RETRIES

run() {
    echo "== $*"
    "$salam" "$@" --no-color --lang="$lang" >"$work/out.txt" 2>&1
    rc=$?
    grep -v '^\[' "$work/out.txt" | grep -v '^$'
    echo "exit $rc"
}

cp -R "$root/tests/$lang/api/_tools" "$work/app"
cd "$work/app" || exit 1
echo "== salam test"
"$salam" test --no-color --lang="$lang" --format=json >"$work/test.txt" 2>&1
echo "exit $?"
grep -oE '"event":"(pass|fail|skip)","file":"[^"]*","test":"[^"]*"' "$work/test.txt" | sed -E 's/"event":"([a-z]*)","file":"([^"]*)","test":"([^"]*)"/\1 \2 \3/'
run new rpc Users
cat rpc/users.salam
run new migration add_invoices
run new migration remove_notes
ls migrations
run migrate status
run migrate up
run migrate status
run migrate down
run migrate down
run migrate status
run migrate up --database=sqlite:other.db
[ -f demo.db ] && echo "demo.db exists"
[ -f other.db ] && echo "other.db exists"
export DEMO_DATABASE_URL=sqlite:env.db
run migrate status
unset DEMO_DATABASE_URL
[ -f env.db ] && echo "env.db exists"
run migrate sideways
run migrate status --database=oracle://u@h/db
run migrate status --database=oracle://u:hidden@h/db
run migrate status --database=mysql://u:hidden@127.0.0.1:1/db
run check .
rm -f migrations/001_users.down.sql
run migrate up
run migrate down
run migrate down
run migrate down

mkdir "$work/held"
mv migrations/002_* migrations/003_* "$work/held"
printf 'CREATE TABLE tail_t (id INTEGER);\n' >migrations/004_tail.sql
printf 'DROP TABLE tail_t;\n' >migrations/004_tail.down.sql
run migrate up --database=sqlite:late.db
mv "$work/held"/* migrations
run migrate status --database=sqlite:late.db
run migrate up --database=sqlite:late.db
run migrate down --database=sqlite:late.db
run migrate down --database=sqlite:late.db
run migrate down --database=sqlite:late.db
run migrate status --database=sqlite:late.db

cp -R "$root/tests/$lang/api/_tools" "$work/bare"
cd "$work/bare" || exit 1
find . -name '*.salam' | while read -r f; do
    grep -v -e '^// زبان:' -e '^// lang:' "$f" >"$work/bare.txt"
    cat "$work/bare.txt" >"$f"
done
echo "== no language line, no --lang"
"$salam" test --no-color --format=json >"$work/test.txt" 2>&1
echo "exit $?"
grep -oE '"event":"(pass|fail|skip)","file":"[^"]*","test":"[^"]*"' "$work/test.txt" | sed -E 's/"event":"([a-z]*)","file":"([^"]*)","test":"([^"]*)"/\1 \2 \3/'
"$salam" migrate status --no-color >"$work/out.txt" 2>&1
rc=$?
grep -v '^\[' "$work/out.txt" | grep -v '^$'
echo "exit $rc"

cp -R "$root/tests/$lang/api/_ownmain" "$work/own"
cd "$work/own" || exit 1
echo "== own main"
"$salam" build --output="$work/own.exe" --no-color --log-level=error >"$work/build.txt" 2>&1 || cat "$work/build.txt"
"$work/own.exe"
echo "exit $?"
DEMO_GREETING=salam DEMO_RETRIES=5 "$work/own.exe"
echo "exit $?"
DEMO_RETRIES=many "$work/own.exe" 2>&1
echo "exit $?"

cp -R "$root/tests/$lang/api/rpc" "$work/grpc"
cd "$work/grpc" || exit 1
echo "== grpc stop on SIGTERM"
"$salam" build --output="$work/grpc.exe" --no-color --log-level=error >"$work/build.txt" 2>&1 || cat "$work/build.txt"
: >"$work/grpc.log"
env PORT=0 GRPC_PORT=0 SECRET=s 'رمز=s' "$work/grpc.exe" >"$work/grpc.log" 2>&1 &
gpid=$!
gport=""
i=0
while [ "$i" -lt 300 ]; do
    gport=$(sed -n 's/^grpc listening on port \([0-9][0-9]*\).*/\1/p' "$work/grpc.log")
    [ -n "$gport" ] && break
    sleep 0.1
    i=$((i + 1))
done
if [ -n "$gport" ]; then
    echo "grpc listening"
    curl -s -o /dev/null --max-time 5 "http://127.0.0.1:$gport/" 2>/dev/null
    [ "$?" -ne 7 ] && echo "grpc port open"
else
    echo "grpc did not start"
    cat "$work/grpc.log"
fi
kill -TERM "$gpid" 2>/dev/null
(sleep 30 && kill -KILL "$gpid" 2>/dev/null) &
guard=$!
while kill -0 "$gpid" 2>/dev/null && ! grep -q '^stopping' "$work/grpc.log"; do
    sleep 0.1
done
if [ -n "$gport" ]; then
    curl -s -o /dev/null --max-time 5 "http://127.0.0.1:$gport/" 2>/dev/null
    [ "$?" -eq 7 ] && kill -0 "$gpid" 2>/dev/null && echo "grpc port closed before Stop ends"
fi
wait "$gpid"
echo "exit $?"
kill "$guard" 2>/dev/null
