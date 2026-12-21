#!/bin/sh
# Elements are drawn by small programs that run while a page is built. When the
# program of one view stops with an error, that view is reported once and the
# other views of the same build are drawn as usual.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM

cp -R "$root/std" "$work/std"
awk '{ print }
/^pub func gen_line\(n: Node\): Output:/ {
    print "    if str.Contains(n.class_name, \"broken\"):"
    print "        none := Vector {} as Vector<int>"
    print "        println none.Get(str.Len(n.class_name))"
    print "    end"
}' "$root/std/layoutgen/ds_display.salam" >"$work/std/layoutgen/ds_display.salam"
export SALAM_STD="$work/std"

mkdir -p "$work/app/pages"
cat >"$work/app/main.salam" <<'SRC'
page:
    title = "t"
    design = "shadcn"
    Outlet: end
end
SRC

view() {
    cat >"$work/app/pages/$1.salam" <<SRC
pub component $2:
    count := 0
    line: class = "$3" end
    button:
        click = (): count++ end
        content = "$2 " + count
    end
end
SRC
}

build() {
    (cd "$work/app" && "$salam" build main.salam --platform=web --inline --no-minify --output="$work/out.html" --no-color --log-level=error </dev/null) >"$work/out.log" 2>&1
}

count() {
    name=$1
    want=$2
    shift 2
    got=$(grep -c "$@" "$work/out.log")
    if [ "$got" = "$want" ]; then
        echo "$name: ok"
    else
        echo "$name: $got, want $want"
        sed 's/^/  /' "$work/out.log" | head -20
    fi
}

view index Home plain
view about About broken
view third Third plain
if build; then
    echo "the build stops: it did not"
else
    echo "the build stops: ok"
fi
count "the broken view is reported once" 1 'pages/about.salam:3:5'
count "the other views are not reported" 0 -e 'pages/index.salam' -e 'pages/third.salam'

view about About plain
if build && grep -q 'Third' "$work/out.html"; then
    echo "a build without the error: ok"
else
    echo "a build without the error: failed"
    sed 's/^/  /' "$work/out.log" | head -20
fi
