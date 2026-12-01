#!/bin/sh
# A two file program whose included file has no 'package' line must build on
# every backend, equal private names in the two files must stay apart, and the
# globals of an included package must be usable from outside it.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cp -R "$root/tests/en/project/include_unit" "$work/app"
cd "$work/app" || exit 1

expect() {
    got=$(tr -d '\r' <out.txt | tr '\n' ' ')
    if [ "$got" = "8 3 " ]; then
        return 0
    fi
    echo "$1: wrong output: $got"
    return 1
}

for backend in c llvm native; do
    if [ "$backend" = native ] && [ "$(uname -s)-$(uname -m)" != Linux-x86_64 ]; then
        continue
    fi
    if "$salam" build main.salam --backend="$backend" --output="app_$backend" --no-color --log-level=error >build.log 2>&1; then
        "./app_$backend" >out.txt 2>&1
        if expect "$backend" && [ "$backend" != native ]; then
            echo "$backend: ok"
        fi
    else
        echo "$backend: build failed"
        sed 's/^/  /' build.log | head -20
    fi
done

want='35 30 label fixed 5 b 40 current 7 z '
for lang in en fa; do
    cp -R "$root/tests/$lang/project/include_global" "$work/global_$lang"
    cd "$work/global_$lang" || exit 1
    for backend in c llvm native; do
        if [ "$backend" = native ] && [ "$(uname -s)-$(uname -m)" != Linux-x86_64 ]; then
            continue
        fi
        if "$salam" build main.salam --backend="$backend" --lang="$lang" --output="app_$backend" --no-color --log-level=error >build.log 2>&1; then
            got=$("./app_$backend" 2>&1 | tr -d '\r' | tr '\n' ' ')
            if [ "$got" != "$want" ]; then
                echo "globals $lang $backend: wrong output: $got"
            elif [ "$backend" != native ]; then
                echo "globals $lang $backend: ok"
            fi
        else
            echo "globals $lang $backend: build failed"
            sed 's/^/  /' build.log | head -20
        fi
    done
done
cd "$work/app" || exit 1

"$salam" run main.salam --backend=vm --no-color --log-level=error >out.txt 2>&1
expect interp && echo "interp: ok"

if command -v node >/dev/null 2>&1; then
    if "$salam" build main.salam --platform=js --output=app.js --no-color --log-level=error >build.log 2>&1; then
        node app.js >out.txt 2>&1
        expect js
    else
        echo "js: build failed"
        sed 's/^/  /' build.log | head -20
    fi
fi

if "$salam" check main.salam --backend=c --no-color --log-level=error >out.txt 2>&1; then
    echo "check: ok"
else
    echo "check: failed"
    sed 's/^/  /' out.txt
fi
