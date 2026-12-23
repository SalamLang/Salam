#!/bin/sh
set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
fixture="$root/tests/en/tools/_migrate_diff"
cd "$work" || exit 1

diff_run() {
    "$salam" migrate diff "$@" --no-color --log-level=error 2>&1
    echo "exit $?"
}

show() {
    for f in "$@"; do
        echo "-- $f"
        cat "$f"
    done
}

for dialect in sqlite postgres mysql; do
    echo "== $dialect"
    mkdir -p "$dialect/models"
    printf '[db]\ndialect = "%s"\n' "$dialect" >"$dialect/salam.toml"
    cp "$fixture/main.salam" "$dialect/main.salam"
    cp "$fixture/before.salam" "$dialect/models/user.salam"
    if [ "$dialect" = mysql ]; then
        sed -i.bak 's/pub state: State = State.New/pub state: State? = null/; s/pub title: str = ""/pub title: str? = null/' "$dialect/models/user.salam"
    fi
    diff_run init "$dialect"
    show "$dialect"/migrations/001_init.sql "$dialect"/migrations/001_init.down.sql
    cp "$fixture/after.salam" "$dialect/models/user.salam"
    if [ "$dialect" = mysql ]; then
        sed -i.bak 's/pub state: State = State.New/pub state: State? = null/; s/pub title: str = ""/pub title: str? = null/' "$dialect/models/user.salam"
    fi
    diff_run change "$dialect"
    show "$dialect"/migrations/002_change.sql "$dialect"/migrations/002_change.down.sql
    diff_run again "$dialect"
    diff_run dropit "$dialect" --allow-drop
    show "$dialect"/migrations/003_dropit.sql
done

echo "== refused"
sed -i.bak 's/pub age: int = 18/pub age: str = "18"/' sqlite/models/user.salam
diff_run retype sqlite
sed -i.bak 's/pub age: str = "18"/pub age: int = 18/; s/pub views: i64? = null/pub views: i64? = null\n    pub words: int = 0\n    pub slug: str/' sqlite/models/user.salam
diff_run slug sqlite
ls sqlite/migrations

echo "== drop table"
printf 'CREATE TABLE "old_logs" ("id" INTEGER PRIMARY KEY);\n' >postgres/migrations/004_logs.sql
diff_run keep postgres
diff_run gone postgres --drop-table=old_logs
show postgres/migrations/005_gone.sql
