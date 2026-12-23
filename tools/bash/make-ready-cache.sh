#!/bin/sh
# Compiles the std packages that pages use once and stores the result in
# <std>/.ready, so the first page build after an install does not compile them.
#
# Usage: make-ready-cache.sh <salam> <std folder>
#
# Run it as the last step that touches the std folder: an entry is used only by
# a compiler of the same version and commit, on the same platform, with exactly
# the same std sources.

set -eu

salam=$1
std=$2
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$(pwd)/$salam" ;; esac
std=$(CDPATH='' cd -- "$std" && pwd)

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
if command -v cygpath >/dev/null 2>&1; then
    work=$(cygpath -m "$work")
    std=$(cygpath -m "$std")
fi
mkdir "$work/ready" "$work/en" "$work/fa"

cat >"$work/en/main.salam" <<'PAGE'
import gui.ui
import gui.window
import encoding.json

page:
    count := 0
    button:
        content = "Count"
        click = ():
            count++
            println json.Minify("{ }"), count + ui.ScopeRuns()
            window.SetPalmRejection(true, 0)
        end
    end
end
PAGE

cat >"$work/fa/main.salam" <<'PAGE'
// زبان: فارسی
واردسازی رابط گرافیکی.رابط کاربری
واردسازی رابط گرافیکی.پنجره ها
واردسازی کدگذاری.جیسون

صفحه:
    تعداد := 0
    دکمه:
        محتوا = "شمارش"
        کلیک = ():
            تعداد++
            سرچاپ جیسون.فشرده سازی("{ }")، تعداد
            پنجره ها.تنظیم رد کف دست(درست، 0)
        پایان
    پایان
پایان
PAGE

rm -rf "$std/.ready"
unset SALAM_DESIGN SALAM_NO_JS_CACHE SALAM_PKG_CACHE
for lang in en fa; do
    (cd "$work/$lang" && SALAM_STD="$std" SALAM_CACHE="$work/cache" \
        SALAM_READY_CACHE_OUT="$work/ready" "$salam" build main.salam --platform=web \
        --output="$work/$lang/out.html" --lang="$lang" --no-color --log-level=error)
done
mv "$work/ready" "$std/.ready"
chmod -R a+rX "$std/.ready"
echo "ready cache: $(find "$std/.ready" -type f | wc -l | tr -d ' ') entries in $std/.ready"
