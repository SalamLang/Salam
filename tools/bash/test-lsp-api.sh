#!/bin/sh
# 'salam lsp --analyze' of any file of an api project answers like
# 'salam check .': no unknown types or functions from other folders, and a
# real error in a file is still reported.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
export SALAM_STD="$root/std"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
fail=0

count() {
    dir=$1
    rel=$2
    out="$work/out.json"
    python3 - "$dir/$rel" "$out" "$SALAM_STD" >"$work/req.json" <<'PY'
import json, sys
path, out, std = sys.argv[1:4]
print(json.dumps({"path": path, "text": open(path, encoding="utf-8").read(), "lang": "en", "stdlib": std, "out": out}))
PY
    "$salam" lsp --analyze "$work/req.json" >/dev/null 2>&1
    python3 - "$out" <<'PY'
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
for x in d.get("diags", []):
    print(x["message"])
PY
}

for lang in en fa; do
    src="$root/tests/$lang/api/blog"
    copy="$work/$lang"
    cp -R "$src" "$copy"
    for f in $(cd "$copy" && find . -name '*.salam' | sort); do
        got=$(count "$copy" "${f#./}")
        if [ -n "$got" ]; then
            echo "FAIL $lang ${f#./}: $got"
            fail=1
        fi
    done
    store=$(cd "$copy" && find store -name "*.salam" | sort | head -1)
    if [ "$lang" = fa ]; then
        printf '\nتابع زز_بد(): صحیح:\n    برگشت زز_ناشناس\nپایان\n' >>"$copy/$store"
    else
        printf '\nfunc zz_bad(): int:\n    ret zz_unknown_name\nend\n' >>"$copy/$store"
    fi
    got=$(count "$copy" "$store")
    case "$got" in
    *zz_unknown_name* | *زز_ناشناس*) ;;
    *)
        echo "FAIL $lang $store: a real error was not reported"
        fail=1
        ;;
    esac
done

# a function compiled from queries/*.sql has a signature to show
cp -R "$root/tests/en/api/placement_queries" "$work/queries"
count "$work/queries" services/peek.salam >/dev/null
if ! grep -qF 'func AllItems(c: orm.Session): Vector<Item> throw' "$work/out.json"; then
    echo "FAIL queries: AllItems has no signature"
    fail=1
fi

[ "$fail" = 0 ] && echo "lsp api: ok"
exit "$fail"
