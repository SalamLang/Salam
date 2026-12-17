#!/bin/sh
# The tools of an API project: 'salam test' runs tests/ in process with the
# project's Start and Stop, 'salam new rpc' and 'salam new migration' write
# their files, 'salam migrate' applies and undoes migrations/ on sqlite, a
# project with its own main gets its config filled, and a doc comment above
# a handler is its OpenAPI summary (checked by one of the tests).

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
run migrate status --database=mysql://u@h/db
run check .
rm -f migrations/001_users.down.sql
run migrate up
run migrate down
run migrate down
run migrate down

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
