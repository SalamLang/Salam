#!/bin/sh
# Tests tools/generate_authors.salam on a temporary repository: bots are left
# out, no clear address reaches the cache, a second run changes nothing, a
# symlink loop under --repos-dir ends, an empty --repos-dir is an error, and a
# failed write leaves no half-written file.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
tool="$root/tools/generate_authors.salam"

repo="$work/tree/app"
mkdir -p "$repo"
git -C "$repo" init -q
git -C "$repo" config commit.gpgsign false

commit() {
    GIT_AUTHOR_NAME=$1 GIT_AUTHOR_EMAIL=$2 GIT_COMMITTER_NAME=$1 GIT_COMMITTER_EMAIL=$2 \
        git -C "$repo" commit -q --allow-empty -m "$3"
}

commit "Alice Smith" "alice.smith@example.com" a1
commit "Alice Smith" "alice.smith@example.com" a2
commit "Alice Smith" "alice.smith@example.com" a3
commit "Bob Jones" "12345+bobjones@users.noreply.github.com" b1
commit "Bob Jones" "12345+bobjones@users.noreply.github.com" b2
commit "dependabot[bot]" "49699333+dependabot[bot]@users.noreply.github.com" d1
commit "Updater" "updates@example.net[bot]" d2
commit "Carol White" "carol@example.org" c1

cd "$work" || exit 1
if ! "$salam" build "$tool" --output="$work/authors-tool" --no-color --log-level=error >build.log 2>&1; then
    echo "build failed"
    head -20 build.log
    exit 1
fi

run() {
    "$work/authors-tool" "$@"
}

hash_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        printf '%s' "$1" | sha256sum | cut -d' ' -f1
    else
        printf '%s' "$1" | shasum -a 256 | cut -d' ' -f1
    fi
}

printf '%s\t777\n' "$(hash_of alice.smith@example.com)" >"$work/cache"

run --repo="$repo" -o "$work/AUTHORS" --identities="$work/cache" >run1.txt 2>&1
echo "run: $?"
cat "$work/AUTHORS"

echo "== cache"
if grep -q "example" "$work/cache"; then echo "clear address in cache"; else echo "no clear address"; fi
grep -c "users.noreply.github.com" "$work/cache" | sed 's/^/noreply lines: /'
grep -c -E "^[0-9a-f]{64}	" "$work/cache" | sed 's/^/hashed lines: /'

echo "== second run changes nothing"
cp "$work/AUTHORS" "$work/AUTHORS.1"
cp "$work/cache" "$work/cache.1"
run --repo="$repo" -o "$work/AUTHORS" --identities="$work/cache" >run2.txt 2>&1
cmp -s "$work/AUTHORS" "$work/AUTHORS.1" && echo "AUTHORS same"
cmp -s "$work/cache" "$work/cache.1" && echo "cache same"
grep "no known account" run2.txt

echo "== bots"
run --repo="$repo" --include-bots -o "$work/AUTHORS.bots" --identities="$work/cache" >/dev/null 2>&1
wc -l <"$work/AUTHORS.bots" | tr -d ' ' | sed 's/^/rows with bots: /'
wc -l <"$work/AUTHORS" | tr -d ' ' | sed 's/^/rows without bots: /'

echo "== repos-dir"
mkdir -p "$work/tree/links"
ln -s .. "$work/tree/links/loop"
ln -s "$work/tree" "$work/tree/links/self"
run --repos-dir="$work/tree" -o "$work/AUTHORS.dir" --identities="$work/cache" >dir.txt 2>&1
echo "loop run: $?"
cmp -s "$work/AUTHORS.dir" "$work/AUTHORS" && echo "same authors"
mkdir -p "$work/empty"
run --repos-dir="$work/empty" -o "$work/AUTHORS.none" --identities="$work/cache" >none.txt 2>&1
echo "empty run: $?"
sed "s#$work#DIR#" none.txt | grep Error
[ -e "$work/AUTHORS.none" ] || echo "no file written"

echo "== other branches"
git -C "$repo" checkout -q -b side
commit "Dan Black" "dan@example.org" e1
git -C "$repo" checkout -q -
run --repo="$repo" -o "$work/AUTHORS.head" --identities="$work/cache" >/dev/null 2>&1
grep -c "Dan Black" "$work/AUTHORS.head" | sed 's/^/rows from HEAD: /'
run --repo="$repo" --all-refs -o "$work/AUTHORS.all" --identities="$work/cache" >/dev/null 2>&1
grep -c "Dan Black" "$work/AUTHORS.all" | sed 's/^/rows from all refs: /'

echo "== options"
run --repo="$repo" --offline --online -o "$work/x" --identities="$work/cache" >opt.txt 2>&1
echo "offline and online: $?"
grep Error opt.txt
run --nonsense >opt.txt 2>&1
echo "unknown option: $?"

echo "== failed write"
run --repo="$repo" -o "$work/missing/AUTHORS" --identities="$work/cache" >fail.txt 2>&1
echo "missing directory: $?"
[ -e "$work/missing" ] && echo "directory appeared"
[ -e "$work/missing/AUTHORS.tmp" ] || echo "no temporary left"
