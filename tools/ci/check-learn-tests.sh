#!/bin/sh
# Replays the `salam test` runs shown in the testing lessons of the website.
#
# An example website/content/<lang>/examples/test-NAME_test.salam has a file
# test-NAME_test.sample next to it, which the page shows as its output. Every
# line of it that starts with "$ salam " is a command; the lines after it are
# what the command printed. This script runs the commands again and compares.
# Times and the numbers of a benchmark differ on every run, so only their
# place is compared.
#
# Usage: SALAM=./salam sh tools/ci/check-learn-tests.sh [--update] [sample...]
#   --update  write what the commands print now into the samples

set -u
root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root" || exit 1
: "${SALAM:=$root/salam}"
case "$SALAM" in /*) ;; *) SALAM="$root/$SALAM" ;; esac
: "${SALAM_STD:=$root/std}"
export SALAM SALAM_STD
update=0
if [ "${1:-}" = --update ]; then
    update=1
    shift
fi
[ "$#" -gt 0 ] || set -- website/content/*/examples/test-*_test.sample

work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
printf '#!/bin/sh\nexec "$SALAM" "$@"\n' >"$work/bin/salam"
chmod +x "$work/bin/salam"
PATH="$work/bin:$PATH"
export PATH

normal() {
    sed -e 's/([0-9][0-9.]*m\{0,1\}s)/(T)/g' \
        -e 's/: [0-9.]* ns\/op ([0-9]* runs)/: N ns\/op (R runs)/' "$1"
}

bad=0
for sample in "$@"; do
    stem=${sample%.sample}
    dir="$work/run"
    rm -rf "$dir"
    mkdir "$dir"
    cp "$stem.salam" "$dir/" || exit 1
    grep '^\$ salam ' "$sample" | sed 's/^\$ //' >"$work/commands"
    if [ ! -s "$work/commands" ]; then
        echo "FAIL $sample: no line starts with '\$ salam '"
        bad=1
        continue
    fi
    : >"$work/got"
    first=1
    while IFS= read -r command; do
        [ "$first" = 1 ] || echo >>"$work/got"
        first=0
        printf '$ %s\n' "$command" >>"$work/got"
        (cd "$dir" && sh -c "$command") >>"$work/got" 2>&1 </dev/null
    done <"$work/commands"
    if [ "$update" = 1 ]; then
        normal "$sample" >"$work/a"
        normal "$work/got" >"$work/b"
        cmp -s "$work/a" "$work/b" || cp "$work/got" "$sample"
        continue
    fi
    normal "$sample" >"$work/a"
    normal "$work/got" >"$work/b"
    if diff -u "$work/a" "$work/b" >"$work/diff"; then
        echo "ok   $sample"
    else
        echo "FAIL $sample"
        cat "$work/diff"
        bad=1
    fi
done
exit "$bad"
