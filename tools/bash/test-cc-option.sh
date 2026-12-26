#!/bin/sh
# Tests that the C compiler named with --cc is the one that runs, and that a
# name or path that cannot be found stops the build.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

real=""
for c in ${CC:-} cc gcc clang; do
    if command -v "$c" >/dev/null 2>&1; then
        real=$(command -v "$c")
        break
    fi
done

mkdir tools "with space"
for w in tools/mycc "with space/mycc"; do
    printf '#!/bin/sh\necho used >>"%s/used"\nexec "%s" "$@"\n' "$work" "$real" >"$w"
    chmod +x "$w"
done
printf 'func main:\n    println "ok"\nend\n' >main.salam

try() {
    rm -f used app
    if "$salam" build main.salam --backend=c --force -o app "--cc=$1" --no-color >log 2>&1; then
        echo "built: $(./app)"
    else
        grep -o "salam: the C compiler .*" log | sed "s|$work|WORK|"
    fi
    [ -f used ] && echo "wrapper ran" || echo "wrapper not run"
}

echo "== absolute path"
try "$work/tools/mycc"
echo "== relative path"
try tools/mycc
echo "== path with a space"
try "$work/with space/mycc"
echo "== missing path"
try "$work/tools/nocc"
echo "== missing name"
try no-such-compiler
