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
sed -i.bak 's/pub title: str = ""/pub title: int = 0/' sqlite/models/user.salam
diff_run retype sqlite
sed -i.bak 's/pub title: int = 0/pub title: str = ""/; s/pub views: i64? = null/pub views: i64? = null\
    pub words: int = 0\
    pub slug: str/' sqlite/models/user.salam
diff_run slug sqlite
ls sqlite/migrations

echo "== drop table"
printf 'CREATE TABLE "old_logs" ("id" INTEGER PRIMARY KEY);\n' >postgres/migrations/004_logs.sql
diff_run keep postgres
diff_run gone postgres --drop-table=old_logs
show postgres/migrations/005_gone.sql

echo "== rebuild"
mkdir -p re/models
printf '[db]\ndialect = "sqlite"\n' >re/salam.toml
printf 'include models "models/all.salam"\n\nfunc main:\n    a := models.Account {}\n    println a.id\nend\n' >re/main.salam
account() {
    printf 'package models\n\npub struct Account:\n    table = "accounts"\n    pub id: int = 0\n%s\nend\n' "$1" >re/models/all.salam
}
account '    pub age: int = 18
    pub bio: str? = null
    pub spare: str? = null
    unique(age)'
diff_run init re
printf 'CREATE INDEX "by_spare" ON "accounts" ("spare");\n' >re/migrations/002_hand.sql
account '    pub age: str = "18"
    pub about: str = ""
    was(about, "bio")'
diff_run change re
show re/migrations/003_change.sql re/migrations/003_change.down.sql
diff_run again re
account '    pub age: str = "19"
    pub about: str? = null'
diff_run keepdef re
grep DEFAULT re/migrations/004_keepdef.sql
rm re/migrations/004_keepdef.sql re/migrations/004_keepdef.down.sql
account '    pub age: str = "18"
    pub about: str = ""
    pub ratio: f64 = 0.5'
diff_run ratio re
account '    pub age: str = "18"
    pub about: str = ""
    pub ratio: str = ""'
diff_run text re
rm re/migrations/004_ratio.sql re/migrations/004_ratio.down.sql
printf 'CREATE TRIGGER t AFTER DELETE ON accounts BEGIN SELECT 1; END;\n' >re/migrations/004_trigger.sql
account '    pub age: str? = null
    pub about: str = ""'
diff_run trigger re
printf 'ALTER TABLE accounts ADD COLUMN mark TEXT CHECK (mark <> %s);\n' "''" >re/migrations/004_trigger.sql
diff_run check re
ls re/migrations

models() {
    mkdir -p "$1/models"
    printf '[db]\ndialect = "%s"\n' "$2" >"$1/salam.toml"
    printf 'include models "models/all.salam"\n\nfunc main:\n    a := models.Node {}\n    b := models.Leaf {}\n    println a.id, b.id\nend\n' >"$1/main.salam"
    {
        printf 'package models\n\n'
        printf 'pub struct %s:\n    table = "%s"\n    pub id: int = 0\n%s\nend\n\n' Node nodes "$3" Leaf leaves "$4"
    } >"$1/models/all.salam"
}

nl='
'
for dialect in postgres mysql sqlite; do
    echo "== edges $dialect"
    d="edge_$dialect"
    one="    pub leaf: int? = null${nl}    pub tag: int? = null${nl}    references(leaf, Leaf)${nl}    index(tag)"
    two="    pub node: int? = null${nl}    references(node, Node, \"cascade\")"
    models "$d" "$dialect" "$one" "$two"
    diff_run init "$d"
    show "$d"/migrations/001_init.down.sql
    two="    pub node: int? = null${nl}    references(node, Node, \"set null\")"
    one="    pub leaf: int? = null${nl}    references(leaf, Leaf)"
    models "$d" "$dialect" "$one" "$two"
    diff_run action "$d" --allow-drop
    cat "$d"/migrations/002_action.sql 2>/dev/null
    models "$d" "$dialect" "$one" "    pub node: int? = null"
    diff_run unlink "$d"
    cat "$d"/migrations/00*_unlink.sql 2>/dev/null
done

item() {
    mkdir -p "$1/models"
    printf '[db]\ndialect = "%s"\n' "$2" >"$1/salam.toml"
    printf 'include models "models/all.salam"\n\nfunc main:\n    a := models.Item {}\n    println a.id\nend\n' >"$1/main.salam"
    {
        printf 'package models\n\n'
        printf 'pub enum State:\n    New\n    Paid\nend\n\n'
        printf 'pub type Label: str\n    length = 0 to 40\nend\n\n'
        printf 'pub struct Item:\n    table = "items"\n    pub id: int = 0\n%s\nend\n' "$3"
    } >"$1/models/all.salam"
}

first="    pub qty: int = 1
    pub price: f64 = -1.5
    pub open: bool = true
    pub name: Label = \"it's\"
    pub path: Label = \"a\\\\b\"
    pub state: State = State.New
    pub later: int
    pub note: int? = null"
second="    pub qty: int = -20
    pub price: f64 = 2.25
    pub open: bool = false
    pub name: Label = \"o'k\"
    pub path: Label = \"c\\\\d\"
    pub state: State = State.Paid
    pub later: int = 7
    pub note: int? = null"

for dialect in sqlite postgres mysql; do
    echo "== defaults $dialect"
    d="def_$dialect"
    item "$d" "$dialect" "$first"
    diff_run init "$d"
    grep DEFAULT "$d"/migrations/001_init.sql
    item "$d" "$dialect" "$second"
    diff_run change "$d"
    show "$d"/migrations/002_change.sql "$d"/migrations/002_change.down.sql
    diff_run again "$d"
    item "$d" "$dialect" "    pub qty: int
    pub price: f64
    pub open: bool
    pub name: Label
    pub path: Label
    pub state: State
    pub later: int
    pub note: int? = null"
    diff_run removed "$d"

    echo "== hand $dialect"
    d="hand_$dialect"
    item "$d" "$dialect" "$second"
    mkdir -p "$d/migrations"
    case $dialect in
    sqlite)
        values="(-020)|'2.250'|0|'o''k'|'c\\d'|'Paid'|+7|'3'"
        ;;
    postgres)
        values="'-20'::integer|(2.250)|'f'|'o''k'::character varying|'c\\d'::text|'Paid'::character varying(4)|((7))|3"
        ;;
    mysql)
        values="'-20'|225e-2|FALSE|'o''k'|'c\\\\d'|'Paid'|(7)|3"
        ;;
    esac
    printf '%s\n' "$values" | {
        IFS='|' read -r qty price open name path state later note
        printf 'CREATE TABLE items (\n    id INTEGER PRIMARY KEY,\n'
        printf '    qty INTEGER NOT NULL DEFAULT %s,\n' "$qty"
        printf '    price DOUBLE PRECISION NOT NULL DEFAULT %s,\n' "$price"
        printf '    open BOOLEAN NOT NULL DEFAULT %s,\n' "$open"
        printf '    name VARCHAR(40) NOT NULL DEFAULT %s,\n' "$name"
        printf '    path VARCHAR(40) NOT NULL DEFAULT %s,\n' "$path"
        printf '    state VARCHAR(4) NOT NULL DEFAULT %s,\n' "$state"
        printf '    later INTEGER NOT NULL DEFAULT %s,\n' "$later"
        printf '    note INTEGER DEFAULT %s\n);\n' "$note"
    } >"$d/migrations/001_hand.sql"
    if [ "$dialect" = sqlite ]; then
        sed -i.bak 's/DOUBLE PRECISION/REAL/; s/BOOLEAN/INTEGER/; s/VARCHAR([0-9]*)/TEXT/' "$d/migrations/001_hand.sql"
        rm "$d/migrations/001_hand.sql.bak"
    fi
    diff_run same "$d"
    ls "$d/migrations"
    sed -i.bak 's/qty INTEGER NOT NULL DEFAULT .*,/qty INTEGER NOT NULL DEFAULT (abs(3)),/; s/name \(.*\) DEFAULT .*,/name \1 DEFAULT (lower('"'"'A'"'"')),/' "$d/migrations/001_hand.sql"
    rm "$d/migrations/001_hand.sql.bak"
    diff_run unknown "$d"
    ls "$d/migrations"
done

echo "== zero defaults"
item zero sqlite "    pub qty: int = 0
    pub name: Label = \"\"
    pub rate: f64 = 0.0
    pub open: bool = false
    pub size: int = 3"
mkdir -p zero/migrations
printf 'CREATE TABLE items (id INTEGER PRIMARY KEY, %s, %s, size INTEGER NOT NULL DEFAULT 3);\n' \
    'qty INTEGER NOT NULL, name TEXT NOT NULL' 'rate REAL NOT NULL, open INTEGER NOT NULL' >zero/migrations/001_hand.sql
diff_run same zero
ls zero/migrations
item zero sqlite "    pub qty: int = 0
    pub name: Label = \"\"
    pub rate: f64 = 0.0
    pub open: bool = false
    pub size: int = 5"
diff_run mixed zero
show zero/migrations/002_mixed.sql

for dialect in sqlite postgres mysql; do
    echo "== retyped $dialect"
    d="retype_$dialect"
    item "$d" "$dialect" "    pub qty: Label = \"19\"
    pub code: Label
    pub calc: Label = \"19\"
    pub size: int = 5"
    mkdir -p "$d/migrations"
    printf 'CREATE TABLE items (id INTEGER PRIMARY KEY, %s, %s, size INTEGER DEFAULT %s);\n' \
        'qty INTEGER NOT NULL DEFAULT 18, code INTEGER NOT NULL DEFAULT 7' \
        'calc INTEGER NOT NULL DEFAULT (abs(19))' "'4'" >"$d/migrations/001_hand.sql"
    diff_run change "$d"
    show "$d"/migrations/002_change.sql "$d"/migrations/002_change.down.sql
    diff_run again "$d"
done

echo "== text column"
item text mysql "    pub note: Label = \"x\""
mkdir -p text/migrations
printf 'CREATE TABLE items (id INTEGER PRIMARY KEY, note TEXT NULL);\n' >text/migrations/001_hand.sql
diff_run required text
show text/migrations/002_required.sql

echo "== checked table"
item chk sqlite "    pub qty: int = 5
    pub extra: int? = null"
mkdir -p chk/migrations
printf 'CREATE TABLE items (id INTEGER PRIMARY KEY, qty INTEGER NOT NULL DEFAULT 1 CHECK (qty > 0));\n' >chk/migrations/001_hand.sql
diff_run add chk
show chk/migrations/002_add.sql chk/migrations/002_add.down.sql

echo "== rename and require"
models ren postgres "    pub bio: str? = null" "    pub n: int = 0"
diff_run init ren
models ren postgres "    pub about: str = \"\"${nl}    was(about, \"bio\")" "    pub n: int = 0"
diff_run about ren
show ren/migrations/002_about.sql ren/migrations/002_about.down.sql

echo "== bad history"
printf 'SELECT 1;\n' >ren/migrations/schema.sql
diff_run bad ren

echo "== indexed column"
models idx sqlite "    pub tag: int? = null${nl}    index(tag)" "    pub n: int = 0"
diff_run init idx
models idx sqlite "    pub other: int? = null" "    pub n: int = 0"
diff_run drop idx --allow-drop
show idx/migrations/002_drop.sql idx/migrations/002_drop.down.sql

echo "== time"
stamp() {
    mkdir -p "$1/models"
    printf '[db]\ndialect = "%s"\n' "$2" >"$1/salam.toml"
    printf 'include models "models/all.salam"\n\nfunc main:\n    a := models.Event {}\n    println a.id\nend\n' >"$1/main.salam"
    printf 'package models\n\nimport time\n\npub struct Event:\n    table = "events"\n    pub id: int = 0\n%s\nend\n' "$3" >"$1/models/all.salam"
}

for dialect in sqlite postgres mysql; do
    echo "== time $dialect"
    d="time_$dialect"
    stamp "$d" "$dialect" "    pub at: time.DateTime = time.DateTime {}"
    diff_run init "$d"
    show "$d"/migrations/001_init.sql
    stamp "$d" "$dialect" "    pub at: time.DateTime = time.DateTime {}${nl}    pub ends: time.DateTime? = null"
    diff_run ends "$d"
    show "$d"/migrations/002_ends.sql
    stamp "$d" "$dialect" "    pub at: time.DateTime = time.DateTime {}${nl}    pub ends: time.DateTime? = null${nl}    pub seen: time.DateTime = time.DateTime {}"
    diff_run seen "$d"
    stamp "$d" "$dialect" "    pub at: i64 = 0${nl}    pub ends: time.DateTime? = null"
    diff_run number "$d"
done

echo "== blob"
for dialect in sqlite postgres mysql; do
    echo "== blob $dialect"
    d="blob_$dialect"
    stamp "$d" "$dialect" "    pub data: Vector<u8>"
    diff_run init "$d"
    show "$d"/migrations/001_init.sql
    stamp "$d" "$dialect" "    pub data: Vector<u8>${nl}    pub thumb: Vector<u8>? = null"
    diff_run thumb "$d"
    show "$d"/migrations/002_thumb.sql
    diff_run again "$d"
    stamp "$d" "$dialect" "    pub data: Vector<u8>${nl}    pub thumb: Vector<u8>? = null${nl}    pub seen: Vector<u8>"
    diff_run seen "$d"
    stamp "$d" "$dialect" "    pub data: str? = null${nl}    pub thumb: Vector<u8>? = null"
    diff_run text "$d"
    stamp "$d" "$dialect" "    pub data: Vector<u8>${nl}    pub thumb: Vector<u8>? = null${nl}    unique(data)"
    diff_run unique "$d"
done

echo "== exact"
money() {
    mkdir -p "$1/models"
    printf '[db]\ndialect = "%s"\n' "$2" >"$1/salam.toml"
    printf 'include models "models/all.salam"\n\nfunc main:\n    s := models.Sale {}\n    println s.id\nend\n' >"$1/main.salam"
    printf 'package models\n\npub type Money: str\n    format = "decimal(%s)"\nend\n\npub struct Sale:\n    table = "sales"\n    pub id: int = 0\n%s\nend\n' "$3" "$4" >"$1/models/all.salam"
}
for dialect in sqlite postgres mysql; do
    echo "== exact $dialect"
    d="exact_$dialect"
    money "$d" "$dialect" "10,2" '    pub total: Money = "-0.50"'
    diff_run init "$d"
    show "$d"/migrations/001_init.sql
    money "$d" "$dialect" "12,2" '    pub total: Money = "-0.50"'
    diff_run wider "$d"
    show "$d"/migrations/002_wider.sql
    diff_run again "$d"
    money "$d" "$dialect" "12,2" '    pub total: Money = "2.50"'
    diff_run changed "$d"
    show "$d"/migrations/003_changed.sql
    diff_run same "$d"
    money "$d" "$dialect" "14,4" '    pub total: Money = "-0.5000"'
    diff_run scale "$d"
    money "$d" "$dialect" "12,2" '    pub total: i64 = 0'
    diff_run whole "$d"
    money "$d" "$dialect" "12,2" '    pub total: f64 = 0.0'
    diff_run float "$d"
    if [ "$dialect" = sqlite ]; then
        money "$d" "$dialect" "12,2" "    pub total: Money = \"-0.50\"${nl}    pub count: u64 = 0 as u64"
        diff_run unsigned "$d"
    else
        money "$d" "$dialect" "14,4" "    pub total: Money = \"-0.5000\"${nl}    pub count: u64 = 18446744073709551615 as u64"
        diff_run unsigned "$d"
        show "$d"/migrations/005_unsigned.sql
        diff_run again "$d"
    fi
done

for lang in en fa; do
    echo "== helpers $lang"
    cp -R "$root/tests/$lang/tools/_migrate_diff/helpers" "helpers_$lang"
    cd "helpers_$lang" || exit 1
    diff_run grow .
    show migrations/002_grow.sql
    sed -i.bak '/^pub func Later(/,/^end$/d; /^همگانی تابع بعدی(/,/^پایان$/d' models/all.salam
    "$salam" check main.salam --no-color --log-level=error 2>&1
    echo "check $?"
    diff_run again .
    cd .. || exit 1
done

echo "== new"
mkdir -p made
cd made || exit 1
printf 'func main:\n    println "x"\nend\n' >main.salam
printf '[db]\ndialect = "sqlite"\n' >salam.toml
"$salam" new model blog_post --no-color --log-level=error 2>&1
"$salam" new query blog_posts --no-color --log-level=error 2>&1
show models/blog_post.salam queries/blog_posts.sql
printf 'include blog_post_model "models/blog_post.salam"\n\nfunc main:\n    _p := blog_post_model.BlogPost {}\nend\n' >main.salam
diff_run create .
printf '[package]\nname = "x"\n' >salam.toml
"$salam" new query other --no-color --log-level=error 2>&1
echo "exit $?"
