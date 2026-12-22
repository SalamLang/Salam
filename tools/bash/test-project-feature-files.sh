#!/bin/sh
# [feature_files] of salam.toml: a route file and a migration that belong to a
# feature are part of the project only while the feature is on.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
lang=${SALAM_TEST_LANG:-en}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"

app="$work/app"
mkdir -p "$app/routes/shop" "$app/migrations"
cd "$app" || exit 1

if [ "$lang" = fa ]; then
    feat='فروشگاه'
    hdr='// زبان: فارسی'
    printf '%s\nهمگانی تابع دریافت(_ری: درخواست): رشته:\n    برگشت "خانه"\nپایان\n' "$hdr" >routes/home.salam
    printf '%s\nهمگانی تابع دریافت(_ری: درخواست): رشته:\n    برگشت "سبد"\nپایان\n' "$hdr" >routes/shop/cart.salam
    printf '%s\nتابع ریشه:\n    سرچاپ "سلام"\nپایان\n' "$hdr" >main.salam
else
    feat=commerce
    printf 'pub func Get(_req: Request): str:\n    ret "home"\nend\n' >routes/home.salam
    printf 'pub func Get(_req: Request): str:\n    ret "cart"\nend\n' >routes/shop/cart.salam
    printf 'func main:\n    println "hi"\nend\n' >main.salam
fi
printf 'CREATE TABLE users (id INTEGER);\n' >migrations/001_init.sql
printf 'CREATE TABLE orders (id INTEGER);\n' >migrations/002_orders.sql

cat >salam.toml <<TOML
[package]
name = "shop"
version = "0.1.0"

[project]
type = "api"

[features]
default = []
"$feat" = []

[feature_files]
"$feat" = ["routes/shop/", "migrations/002_orders.sql"]
TOML

run() {
    "$salam" "$@" --lang="$lang" --no-color --log-level=error 2>&1 | tr -d '\r'
}

echo "== routes with the feature off"
run routes
echo "== routes with the feature on"
run routes --features="$feat"
echo "== a profile turns it on"
printf '\n[profile.full]\nfeatures = ["%s"]\n' "$feat" >>salam.toml
run routes --profile=full
echo "== migrations with the feature off"
run migrate status --database=sqlite:off.db
echo "== migrations with the feature on"
run migrate status --database=sqlite:on.db --features="$feat"

echo "== a key that is not a feature"
printf '[features]\n"%s" = []\n[feature_files]\nnothere = ["routes/"]\n' "$feat" >salam.toml
run routes
echo "== a path that does not exist"
printf '[features]\n"%s" = []\n[feature_files]\n"%s" = ["routes/missing/"]\n' "$feat" "$feat" >salam.toml
run routes
echo "== a path outside the project"
printf '[features]\n"%s" = []\n[feature_files]\n"%s" = ["../x"]\n' "$feat" "$feat" >salam.toml
run routes

echo "== an include of a file that is off"
printf '[features]\n"%s" = []\n[feature_files]\n"%s" = ["util.salam"]\n' "$feat" "$feat" >salam.toml
if [ "$lang" = fa ]; then
    printf '%s\nهمگانی تابع کمک(): رشته:\n    برگشت "ک"\nپایان\n' "$hdr" >util.salam
    printf '%s\nفراخوانی ابزار "util.salam"\nتابع ریشه:\n    سرچاپ ابزار.کمک()\nپایان\n' "$hdr" >main.salam
else
    printf 'pub func Help(): str:\n    ret "h"\nend\n' >util.salam
    printf 'include util "util.salam"\nfunc main:\n    println util.Help()\nend\n' >main.salam
fi
run check main.salam | grep -E "^(error|خطا)\\[.*(E008|۰۰۸)"
echo "== the same include with the feature on"
run check main.salam --features="$feat"
