#!/bin/sh
# Compiles the std packages that pages and page servers use once and stores the
# result in <std>/.ready, so the first build after an install does not compile
# them.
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

mkdir -p "$work/plain" "$work/site/pages" "$work/site/server"
cat >"$work/plain/main.salam" <<'PAGE'
mut name := ""

server func Greeting(who: str): str:
    ret "Hello, " + who + "."
end

page:
    button:
        content = "Name " + name
        click = ():
            name = Greeting("Salam")
        end
    end
end
PAGE

cat >"$work/site/salam.toml" <<'PAGE'
[project]
type = "dsl"
platforms = ["web"]
web = "ssr"

[app]
name = "site"
version = "0.1.0"
PAGE
cat >"$work/site/main.salam" <<'PAGE'
page:
    title = "Site"
    box:
        Outlet: end
    end
end
PAGE
cat >"$work/site/server/greeting.salam" <<'PAGE'
server func Greeting(name: str): str:
    ret "Hello, " + name + "."
end
PAGE
cat >"$work/site/pages/index.salam" <<'PAGE'
pub component Home:
    title = "Home"
    reply := load(Greeting("Salam"))
    if reply.loading:
        paragraph: content = "Loading" end
    end
    if reply.ready:
        paragraph: content = reply.value end
    end
    if reply.error != "":
        paragraph: content = reply.error end
    end
end
PAGE

rm -rf "$std/.ready"
unset SALAM_DESIGN SALAM_NO_JS_CACHE SALAM_PKG_CACHE
for lang in en fa; do
    (cd "$work/$lang" && SALAM_STD="$std" SALAM_CACHE="$work/cache" \
        SALAM_READY_CACHE_OUT="$work/ready" "$salam" build main.salam --platform=web \
        --output="$work/$lang/out.html" --lang="$lang" --no-color --log-level=error)
done
for project in plain site; do
    if ! (cd "$work/$project" && SALAM_STD="$std" SALAM_CACHE="$work/cache" \
        SALAM_READY_CACHE_OUT="$work/ready" "$salam" build main.salam --platform=web \
        --ssr="$work/$project/dist" --no-color --log-level=error); then
        echo "ready cache: the page server of '$project' did not build, its std code is left out"
    fi
done
mv "$work/ready" "$std/.ready"
chmod -R a+rX "$std/.ready"
echo "ready cache: $(find "$std/.ready" -type f | wc -l | tr -d ' ') entries in $std/.ready"
