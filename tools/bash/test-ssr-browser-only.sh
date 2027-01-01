#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/ssr/browser_only (en by default) with --ssr.
# The page reads the browser window in a global that the server runs, so the
# build must stop with an error at that call, not with a linker message.
# ssr/browser_unreached has browser calls in a method, a lambda and a generic
# that the server never runs, and must build.
#   usage: test-ssr-browser-only.sh [salam]

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

# Raw JavaScript calls are allowed only inside the repository.
mkdir -p "$root/build"
work=$(mktemp -d "$root/build/ssr-browser.XXXXXX")
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

cp -R "$root/tests/$lang/ssr/browser_only" site
line=$(grep -n 'GetStr\|دریافت خاصیت رشته ای' site/main.salam | head -1 | cut -d: -f1)
if "$salam" build site --platform=web --ssr="$work/dist" --no-color --log-level=error --lang="$lang" >build.log 2>&1; then
    echo "the build did not fail"
    exit 1
fi
if [ "$lang" = fa ]; then
    want="فقط در مرورگر کار می‌کند"
else
    want="only works in the browser"
fi
if grep -q "$want" build.log; then
    echo "error says the call is browser only"
else
    echo "no browser only error"
    cat build.log
fi
if grep -q "main.salam:$line:" build.log; then
    echo "error points at the call"
else
    echo "error has no location"
fi
if grep -q "undefined symbol\|cannot link" build.log; then
    echo "linker message shown"
else
    echo "no linker message"
fi

cp -R "$root/tests/$lang/ssr/browser_server_func" served
if "$salam" build served --platform=web --ssr="$work/dist3" --no-color --log-level=error --lang="$lang" >served.log 2>&1; then
    echo "the server func build did not fail"
elif grep -q "$want" served.log; then
    echo "a browser call in a server func is reported"
else
    cat served.log
fi

cp -R "$root/tests/$lang/ssr/browser_unreached" unreached
if "$salam" build unreached --platform=web --ssr="$work/dist2" --no-color --log-level=error --lang="$lang" >unreached.log 2>&1; then
    echo "browser calls the server never runs are allowed"
else
    cat unreached.log
fi
