#!/bin/sh
# Checks 'salam profile' against a real Linux perf: an English and a Persian
# program are built, sampled and drawn, and the recorded 'perf script' text is
# rendered again from the file.
#
# Usage: tools/bash/profile-check.sh <salam> [out-dir]
#
# Needs perf, python3 and an unprivileged kernel.perf_event_paranoid of 2 or less.

set -u
SALAM=$1
case "$SALAM" in /*) ;; */*) SALAM="$(pwd)/$SALAM" ;; esac
OUT=${2:-$(mktemp -d)}
mkdir -p "$OUT/en" "$OUT/fa"
OUT=$(cd "$OUT" && pwd)
fail=0

ok() { echo "ok   $1"; }
bad() {
    echo "FAIL $1"
    fail=1
}
has() {
    if grep -qF -- "$2" "$1"; then ok "$3"; else bad "$3"; fi
}
reaches() {
    share=$(awk -v root=";$2" '{ n = $NF; total += n; if (index($0, root ";") || index($0, root " ")) hit += n }
        END { if (total) printf "%d", 100 * hit / total; else printf "0" }' "$1")
    if [ "$share" -ge 90 ]; then ok "$3 ($share%)"; else bad "$3 (only $share%)"; fi
}

cat >"$OUT/en/util.salam" <<'SRC'
package util

pub func Fib(n: int): int:
    if n < 2:
        ret n
    end
    ret Fib(n - 1) + Fib(n - 2)
end
SRC
cat >"$OUT/en/app.salam" <<'SRC'
include util "util.salam"

struct Walker:
    pub total: int = 0

    pub func Walk(depth: int):
        if depth > 0:
            this.Walk(depth - 1)
        end
        this.total += util.Fib(24)
    end
end

func main:
    walker := Walker {}
    repeat 40:
        walker.Walk(20)
    end
    println walker.total, util.Fib(34)
end
SRC
cat >"$OUT/fa/app.salam" <<'SRC'
// زبان: فارسی
بسته ریشه

تابع جمع آوری(تعداد: صحیح): صحیح:
    اگر تعداد کوچکتر ۲:
        برگشت تعداد
    پایان
    برگشت جمع آوری(تعداد - ۱) + جمع آوری(تعداد - ۲)
پایان

تابع ریشه:
    سرچاپ جمع آوری(۳۷)
پایان
SRC

cd "$OUT/en" || exit 1
if "$SALAM" profile app.salam --keep-temp --folded=en.folded --top=0 >run.log 2>&1; then ok "en profile runs"; else bad "en profile runs"; fi
cat run.log
has en.folded "util.Fib;util.Fib;util.Fib" "en recursion has a deep stack"
has en.folded "Walker.Walk;Walker.Walk" "en method is named after its type"
reaches en.folded main "en stacks reach main"
has run.log "util.salam:3" "en table has file:line"
if python3 -I -c 'import sys, xml.dom.minidom; xml.dom.minidom.parse(sys.argv[1])' app.flame.svg; then ok "en svg is well formed"; else bad "en svg is well formed"; fi
kept=$(sed -n "s/.*the recording is kept in '\(.*\)'.*/\1/p" run.log)
if [ -n "$kept" ] && [ -s "$kept/perf.script" ]; then
    cp "$kept/perf.script" "$OUT/en/perf.txt"
    cp "$kept/symbols.tsv" "$OUT/en/symbols.tsv"
    rm -rf "$kept"
    if "$SALAM" profile perf.txt --svg=again.svg >again.log 2>&1; then ok "a perf script file renders"; else bad "a perf script file renders"; fi
    has again.svg "data-n=\"util.Fib" "the rendered file names the hot function"
    head -40 perf.txt
else
    bad "the recording is kept"
fi

if "$SALAM" profile app.salam --no-inline --folded=plain.folded --svg=plain.svg >plain.log 2>&1; then ok "--no-inline runs"; else bad "--no-inline runs"; fi
has plain.folded "util.Fib;util.Fib" "--no-inline keeps the recursion"
reaches plain.folded main "--no-inline stacks reach main"

cd "$OUT/fa" || exit 1
if "$SALAM" profile app.salam --folded=fa.folded >run.log 2>&1; then ok "fa profile runs"; else bad "fa profile runs"; fi
cat run.log
has fa.folded "جمع آوری;جمع آوری;جمع آوری" "fa recursion has a deep stack"
reaches fa.folded "ریشه" "fa stacks reach the entry function"
has run.log "app.salam:4" "fa table has file:line"
has app.flame.svg "data-n=\"جمع آوری\" data-r=\"1\"" "fa name is laid out right to left"

echo "results in $OUT"
exit "$fail"
