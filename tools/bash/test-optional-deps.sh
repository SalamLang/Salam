#!/bin/sh
# Optional dependencies of salam.toml: "optional = true" with "dep:PATH" in a
# feature. salam.lock records them all; salam deps downloads the ones whose
# feature is on; an import of one that is off names the feature.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
lang=${SALAM_TEST_LANG:-en}
command -v git >/dev/null 2>&1 || {
    echo "skip: git is not installed"
    exit 0
}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
mkdir -p "$work/home" "$work/remote"
export HOME="$work/home"
export SALAM_STD="$root/std"
export SALAM_PKG="$work/pkg"
export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="url.file://$work/remote/.insteadOf"
export GIT_CONFIG_VALUE_0="https://"
export GIT_AUTHOR_NAME=salam GIT_AUTHOR_EMAIL=salam@example.com
export GIT_COMMITTER_NAME=salam GIT_COMMITTER_EMAIL=salam@example.com
unset SALAM_NO_GIT SALAM_REGISTRY
: >"$work/sums.txt"
export SALAM_SUMDB="$work/sums.txt"
export SALAM_SIGDB=off

if [ "$lang" = fa ]; then
    feat='فروشگاه'
else
    feat=commerce
fi

fixture() {
    d="$work/remote/github.com/fixture/$1"
    mkdir -p "$d"
    (cd "$d" && git init -q && git checkout -q -b main 2>/dev/null)
    printf '[package]\nname = "%s"\n' "$1" >"$d/salam.toml"
    printf 'package %s\n\npub func Mark(): str:\n    ret "%s"\nend\n' "$1" "$2" >"$d/$1.salam"
    (cd "$d" && git add -A && git commit -qm v1.0.0 && git tag v1.0.0)
}
fixture pay paid
fixture log logged

run() {
    "$salam" "$@" --lang="$lang" --no-color --log-level=error 2>&1 | tr -d '\r'
}
quiet() {
    grep -v -e 'not signed' -e 'no checksum' -e 'warning' -e 'هشدار'
}
have() {
    if [ -d "$SALAM_PKG/$1" ] || find "$SALAM_PKG" -type d -path "*$1*" 2>/dev/null | grep -q .; then
        echo "downloaded: $1"
    else
        echo "not downloaded: $1"
    fi
}

app="$work/app"
mkdir -p "$app"
cd "$app" || exit 1
if [ "$lang" = fa ]; then
    printf '// زبان: فارسی\nواردسازی "github.com/fixture/pay"\nواردسازی "github.com/fixture/log"\n\nتابع ریشه:\n    سرچاپ log.Mark() + pay.Mark()\nپایان\n' >main.salam
else
    printf 'import "github.com/fixture/pay"\nimport "github.com/fixture/log"\n\nfunc main:\n    println log.Mark() + pay.Mark()\nend\n' >main.salam
fi
printf '[package]\nname = "app"\nversion = "0.1.0"\n' >salam.toml

echo "== add both"
run add github.com/fixture/log@v1.0.0 >/dev/null
run add github.com/fixture/pay@v1.0.0 >/dev/null
cat >salam.toml <<TOML
[package]
name = "app"
version = "0.1.0"

[dependencies]
"github.com/fixture/log" = "v1.0.0"
"github.com/fixture/pay" = { version = "v1.0.0", optional = true }

[features]
default = []
"$feat" = ["dep:github.com/fixture/pay"]
TOML
echo "== the lock records the optional one"
run update >/dev/null
grep '^path = ' salam.lock

echo "== deps with the feature off"
rm -rf "$SALAM_PKG"
run deps | quiet
have fixture/log
have fixture/pay
echo "== check with the feature off"
run check main.salam | grep -e 'E008' -e '۰۰۸' | head -1
echo "== deps with the feature on"
run deps --features="$feat" | quiet
have fixture/pay
echo "== check and run with the feature on"
run check main.salam --features="$feat"
run run main.salam --features="$feat"
echo "== a profile turns it on"
printf '\n[profile.full]\nfeatures = ["%s"]\n' "$feat" >>salam.toml
rm -rf "$SALAM_PKG"
run deps --profile=full | quiet
have fixture/pay
echo "== deps --all-features"
rm -rf "$SALAM_PKG"
run deps --all-features | quiet
have fixture/log
have fixture/pay
echo "== audit skips an optional one that is off"
rm -rf "$SALAM_PKG"
run deps >/dev/null
run deps audit | grep -c 'fixture/pay'

echo "== dep: of a dependency that is not optional"
printf '[dependencies]\n"github.com/fixture/log" = "v1.0.0"\n[features]\n"%s" = ["dep:github.com/fixture/log"]\n' "$feat" >salam.toml
run deps
echo "== optional but no feature lists it"
printf '[dependencies]\n"github.com/fixture/pay" = { version = "v1.0.0", optional = true }\n[features]\n"%s" = []\n' "$feat" >salam.toml
run deps
