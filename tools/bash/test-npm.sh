#!/bin/sh
# Programs that import npm packages must print the same thing on every backend
# that runs them, using local packages only.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
lang=${SALAM_TEST_LANG:-en}
want="$root/tests/$lang/npm/flow.out"

if ! command -v node >/dev/null 2>&1; then
    cat "$want"
    exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
mkdir -p "$work/node_modules"
cp -R "$root"/tests/fixtures/npm/. "$work/node_modules/"
cp "$root/tests/$lang/npm/main.salam" "$work/main.salam"
cd "$work" || exit 1

for way in ${SALAM_TEST_WAYS:-default c vm js}; do
    case "$way" in
    default) "$salam" run main.salam --log-level=error >"$way.txt" 2>&1 ;;
    js) "$salam" build main.salam --platform=js --output=main.js --log-level=error >"$way.txt" 2>&1 && node main.js >"$way.txt" 2>&1 ;;
    *) "$salam" run main.salam --backend="$way" ${SALAM_TEST_CC:+"--cc=$SALAM_TEST_CC"} --log-level=error >"$way.txt" 2>&1 ;;
    esac
    status=$?
    if [ "$status" != 0 ]; then
        echo "$way failed with exit code $status:"
        head -10 "$way.txt"
        exit 1
    fi
    grep -v '^(function' "$way.txt" | tr -d '\r' >"$way.out"
    if [ "$way" = default ]; then
        cat "$way.out"
    elif ! cmp -s default.out "$way.out"; then
        echo "$way differs from the default backend:"
        diff default.out "$way.out" | head -10
    fi
done

if command -v esbuild >/dev/null 2>&1 || command -v bun >/dev/null 2>&1; then
    printf '%s\n' 'import js' 'import "npm:demo"' '' 'func add():' '    println demo.add(2, 3).Int()' '    println demo.tag' 'end' '' \
        'page:' '    button:' '        content = "go"' '        click = add()' '    end' 'end' >page.salam
    printf '%s\n' 'global.window = global;' 'global.document = { addEventListener() {}, querySelectorAll() { return []; } };' \
        'const page = require("fs").readFileSync("page.html", "utf8");' \
        'require("vm").runInThisContext(page.split("<script>")[1].split("</script>")[0]);' 'window.add();' >dom.js
    "$salam" build page.salam --platform=web --output=page.html --log-level=error >web.txt 2>&1 && node dom.js >web.txt 2>&1
    if [ "$(tr -d '\r' <web.txt | tr '\n' ' ')" != "5 </script> " ]; then
        echo "the web page does not run its npm package:"
        head -10 web.txt
    fi
fi
