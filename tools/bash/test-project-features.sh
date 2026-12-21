#!/bin/sh
# [features] of salam.toml: the default set, --features, --no-default-features,
# a feature that needs another one, unknown names, and that the text and the
# functions of a feature that is off are not in the program. Also the feature
# names at run time and check --all-profiles.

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
mkdir -p "$app"
cd "$app" || exit 1

if [ "$lang" = fa ]; then
    f1='فهرست'
    f2='فروش'
    f3='پیامک'
    f4='سفارش_پیامکی'
    p1='فروشگاه'
    p2='سبک'
    cat >salam.toml <<EOF
[package]
name = "feat"
version = "0.1.0"

[features]
default = ["$f1"]
"$f1" = []
"$f2" = ["$f1"]
"$f3" = []
"$f4" = ["$f2", "$f3"]

[profile."$p1"]
features = ["$f2", "$f3"]
default_features = false

[profile."$p2"]
features = ["$f3"]
debug = false
optimize = "s"
backend = "c"

[profile.broken]
colour = 1
EOF
    {
        echo '// زبان: فارسی'
        for f in "$f1" "$f2" "$f3" "$f4"; do
            printf 'اگر %s:\n    تابع یادداشت_%s(): رشته:\n        برگشت "%s روشن"\n    پایان\n' "$f" "$f" "$f"
            printf 'وگرنه:\n    تابع یادداشت_%s(): رشته:\n        برگشت "%s خاموش"\n    پایان\nپایان\n\n' "$f" "$f"
        done
        printf 'اگر سلام ایمن:\n    تابع حالت(): رشته:\n        برگشت "اشکال‌زدایی"\n    پایان\n'
        printf 'وگرنه:\n    تابع حالت(): رشته:\n        برگشت "انتشار"\n    پایان\nپایان\n\n'
        echo 'تابع ریشه:'
        for f in "$f1" "$f2" "$f3" "$f4"; do
            printf '    سرچاپ یادداشت_%s()\n' "$f"
        done
        echo '    سرچاپ حالت()'
        echo 'پایان'
    } >main.salam
else
    f1=catalog
    f2=commerce
    f3=sms
    f4=order_sms
    p1=shop
    p2=lean
    cat >salam.toml <<EOF
[package]
name = "feat"
version = "0.1.0"

[features]
default = ["$f1"]
$f1 = []
$f2 = ["$f1"]
$f3 = []
$f4 = ["$f2", "$f3"]

[profile.$p1]
features = ["$f2", "$f3"]
default_features = false

[profile.$p2]
features = ["$f3"]
debug = false
optimize = "s"
backend = "c"

[profile.broken]
colour = 1
EOF
    {
        for f in "$f1" "$f2" "$f3" "$f4"; do
            printf 'if %s:\n    func note_%s(): str:\n        ret "%s on"\n    end\nelse:\n    func note_%s(): str:\n        ret "%s off"\n    end\nend\n\n' "$f" "$f" "$f" "$f" "$f"
        done
        printf 'if SALAM_SAFE:\n    func mode(): str:\n        ret "debug"\n    end\nelse:\n    func mode(): str:\n        ret "release"\n    end\nend\n\n'
        echo 'func main:'
        for f in "$f1" "$f2" "$f3" "$f4"; do
            printf '    println note_%s()\n' "$f"
        done
        echo '    println mode()'
        echo 'end'
    } >main.salam
fi

run() {
    "$salam" "$@" --lang="$lang" --no-color --log-level=error 2>&1 | tr -d '\r'
}

echo "== default features"
run run
echo "== no default features"
run run --no-default-features
echo "== one feature on top of the default"
run run --features="$f3"
echo "== a feature turns on what it needs"
run run --no-default-features --features="$f4"
echo "== several features"
run run --features="$f2,$f3"
echo "== check takes the same flags"
run check main.salam --features="$f4"
echo "== unknown feature"
run run --features=bogus
echo "== default is not a feature"
run run --features=default
echo "== flags of other commands"
run format --features="$f3" main.salam

echo "== a profile is a named set of options"
run run --profile="$p1"
run run --profile="$p2"
run run --profile="$p2" --release
run run --profile="$p1" --features="$f1"
echo "== unknown profile and unknown profile key"
run run --profile=nothere
run run --profile=broken
echo "== profile of other commands"
run format --profile="$p1" main.salam

echo "== text and functions of a feature that is off are not in the program"
run build --features="$f3" -o on.out >/dev/null
run build --no-default-features -o off.out >/dev/null
if LC_ALL=C grep -aqw "$f3 روشن\|$f3 on" on.out && ! LC_ALL=C grep -aqw "$f3 خاموش\|$f3 off" on.out; then
    echo "on build: ok"
else
    echo "on build: wrong"
fi
if LC_ALL=C grep -aqw "$f3 خاموش\|$f3 off" off.out && ! LC_ALL=C grep -aqw "$f3 روشن\|$f3 on" off.out; then
    echo "off build: ok"
else
    echo "off build: wrong"
fi

if [ "$lang" = fa ]; then
    printf '// زبان: فارسی\nتابع ریشه:\n    سرچاپ "[" + سلام ویژگی‌ها + "]"\n    سرچاپ "[" + سلام همه ویژگی‌ها + "]"\nپایان\n' >list.salam
else
    printf 'func main:\n    println "[" + SALAM_FEATURES + "]"\n    println "[" + SALAM_KNOWN_FEATURES + "]"\nend\n' >list.salam
fi
echo "== the feature names at run time"
run run list.salam
run run list.salam --no-default-features --features="$f4"
run run list.salam --no-default-features
echo "== check every profile"
run check main.salam --all-profiles
echo "status of a failing profile: $("$salam" check main.salam --all-profiles --lang="$lang" >/dev/null 2>&1; echo $?)"
run check main.salam --all-profiles --profile="$p1"
run build main.salam --all-profiles
cp salam.toml full.toml
sed -e '/broken/,$d' full.toml >salam.toml
run check main.salam --all-profiles
echo "status when every profile passes: $("$salam" check main.salam --all-profiles --lang="$lang" >/dev/null 2>&1; echo $?)"

echo "== the language server uses the chosen profile"
printf '[package]\nname = "feat"\n\n[features]\ndefault = ["%s"]\n"%s" = []\n"%s" = []\n\n[profile.lsp]\nfeatures = ["%s"]\n' "$f1" "$f1" "$f3" "$f3" >salam.toml
dir=$(cygpath -m "$app" 2>/dev/null || echo "$app")
std=$(cygpath -m "$SALAM_STD" 2>/dev/null || echo "$SALAM_STD")
if [ "$lang" = fa ]; then
    body="// زبان: فارسی\\nاگر $f1:\\n    تابع قفسه(): صحیح:\\n        برگشت 1\\n    پایان\\nپایان\\n"
    body="$bodyاگر $f3:\\n    تابع زنگ(): صحیح:\\n        برگشت 2\\n    پایان\\nپایان\\nتابع ریشه:\\n    سرچاپ قفسه() + زنگ()\\nپایان\\n"
    missing='زنگ'
else
    body="if $f1:\\n    func shelf(): int:\\n        ret 1\\n    end\\nend\\nif $f3:\\n    func ring(): int:\\n        ret 2\\n    end\\nend\\nfunc main:\\n    println shelf() + ring()\\nend\\n"
    missing=ring
fi
analyze() {
    printf '{"path":"%s/edit.salam","text":"%s","lang":"%s","stdlib":"%s","out":"%s/out.json",%s}' \
        "$dir" "$body" "$lang" "$std" "$dir" "$1" >req.json
    printf '%b' "$body" >edit.salam
    rm -f out.json
    "$salam" lsp --analyze "$dir/req.json" >/dev/null 2>&1
    if [ ! -f out.json ]; then
        echo "$2: no answer"
    elif grep -q "$missing" out.json && grep -q '"severity":1' out.json; then
        echo "$2: the function of the feature is unknown"
    elif grep -q '"severity":1' out.json; then
        echo "$2: another error"
    else
        echo "$2: no errors"
    fi
}
analyze '"profile":""' "default features"
analyze '"profile":"lsp"' "profile"
analyze '"features":["'"$f3"'"]' "feature option"
analyze '"profile":"nothere"' "unknown profile"

echo "== a feature that lists an unknown one"
cat >salam.toml <<EOF
[features]
"$f1" = ["nothere"]
EOF
run run
echo "== a name that cannot be tested with if"
cat >salam.toml <<EOF
[features]
"a-b" = []
EOF
run run
echo "== no [features] table"
printf '[package]\nname = "feat"\n' >salam.toml
run run --features="$f1"
run run
echo "== no names without a [features] table"
run run list.salam
echo "== no profiles to check"
run check main.salam --all-profiles
