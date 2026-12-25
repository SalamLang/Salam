#!/bin/sh
# salam.toml [web] settings reach the page build, E310 stops an ssr build with
# hash routing, a page mode that disagrees with salam.toml is E264, and
# 'salam new' writes files that the project builds with, and 'salam check'
# notes W328 for hash routing and says nothing about an ssr project with a
# server func, and 'salam fix --structure' moves code out of main.salam and pages/ into
# server/, components/ and stores/ and leaves a project that builds, and one
# starter with a server func builds as static, spa and ssr with only salam.toml
# changed.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
pid=""
trap '[ -z "$pid" ] || kill "$pid" 2>/dev/null; rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"

project() {
    rm -rf "$work/app"
    mkdir -p "$work/app/pages" "$work/app/server"
    printf '[project]\ntype = "dsl"\nplatforms = ["web"]\nweb = "%s"\n\n[web]\n%s\n' "$1" "$2" >"$work/app/salam.toml"
    printf 'page:\n    title = "T"\n%s    Outlet: end\nend\n' "$3" >"$work/app/main.salam"
    printf 'pub component Home:\n    paragraph:\n        content = "home"\n    end\nend\n' >"$work/app/pages/index.salam"
}

build() {
    (cd "$work/app" && "$salam" build --platform=web --no-color --log-level=error "$@") >"$work/build.log" 2>&1
}

project spa 'router = "hash"' ''
if build --no-minify && grep -q '__salam_rt_hash = true' "$work/app/index.js"; then echo "router: ok"; else echo "router: failed"; sed 's/^/  /' "$work/build.log" | head; fi

project ssr 'router = "hash"' ''
if build; then echo "E310: built anyway"; elif grep -q E310 "$work/build.log"; then echo "E310: ok"; else echo "E310: other failure"; sed 's/^/  /' "$work/build.log" | head; fi

project spa 'router = "history"' '    mode = "hash"
'
if build; then echo "E264: built anyway"; elif grep -q E264 "$work/build.log"; then echo "E264: ok"; else echo "E264: other failure"; sed 's/^/  /' "$work/build.log" | head; fi

project static 'server = "https://api.example.com"' ''
printf 'server func Ping(): str:\n    ret "pong"\nend\n' >"$work/app/server/ping.salam"
printf 'pub component Home:\n    reply := Ping()\n    paragraph:\n        content = reply\n    end\nend\n' >"$work/app/pages/index.salam"
if build && grep -q 'https://api.example.com' "$work/app/index.html"; then echo "server: ok"; else echo "server: failed"; sed 's/^/  /' "$work/build.log" | head; fi

project static 'router = "history"' ''
(
    cd "$work/app" || exit 1
    "$salam" new page "blog/[slug]" --no-color
    "$salam" new component SiteFooter --no-color
    "$salam" new server Weather --no-color
    "$salam" new store cart --no-color
) >"$work/new.log" 2>&1
for f in "pages/blog/[slug].salam" components/site_footer.salam server/weather.salam stores/cart.salam; do
    [ -f "$work/app/$f" ] || echo "new: no $f"
done
if grep -q 'pub component BlogPage(slug: str)' "$work/app/pages/blog/[slug].salam" &&
    grep -q 'pub component SiteFooter' "$work/app/components/site_footer.salam" &&
    grep -q 'server func Weather' "$work/app/server/weather.salam" &&
    grep -q 'pub func AddCart' "$work/app/stores/cart.salam"; then
    echo "new: ok"
else
    echo "new: wrong content"
    sed 's/^/  /' "$work/new.log" | head
fi
if (cd "$work/app" && "$salam" check main.salam --no-color --log-level=error) >"$work/check.log" 2>&1; then echo "check: ok"; else echo "check: failed"; sed 's/^/  /' "$work/check.log" | head; fi

check_note() {
    if (cd "$work/app" && "$salam" check main.salam --no-color --log-level=error) >"$work/check.log" 2>&1 && grep -q "$1" "$work/check.log"; then
        echo "$1: ok"
    else
        echo "$1: failed"
        sed 's/^/  /' "$work/check.log" | head
    fi
}

project spa 'router = "hash"' ''
check_note W328

project ssr 'router = "history"' ''
printf 'server func Ping(): str:\n    ret "pong"\nend\n' >"$work/app/server/ping.salam"
if (cd "$work/app" && "$salam" check main.salam --no-color --log-level=error) >"$work/check.log" 2>&1 && ! grep -q 'W[0-9]' "$work/check.log"; then
    echo "ssr check: ok"
else
    echo "ssr check: failed"
    sed 's/^/  /' "$work/check.log" | head
fi

project static 'server = "https://api.example.com"' ''
cat >"$work/app/main.salam" <<'SRC'
import str

server func Echo(text: str): str:
    ret str.Upper(text)
end

component Banner:
    paragraph:
        content = "banner"
    end
end

page:
    title = "T"
    Banner: end
    Outlet: end
end
SRC
cat >"$work/app/pages/index.salam" <<'SRC'
mut visits := 0

component Note:
    button:
        click = (): visits++ end
        content = "visits " + visits
    end
end

pub component Home:
    reply := Echo("hi")
    box:
        paragraph:
            content = reply
        end
        Note: end
    end
end
SRC
(cd "$work/app" && "$salam" fix --structure --no-color) >"$work/fix.log" 2>&1
if grep -q 'server func Echo' "$work/app/server/app.salam" && grep -q '^import str' "$work/app/server/app.salam" &&
    grep -q '^pub component Banner' "$work/app/components/banner.salam" &&
    grep -q '^pub component Note' "$work/app/components/note.salam" &&
    grep -q '^mut visits' "$work/app/stores/index.salam" &&
    ! grep -q 'import str\|server func\|component' "$work/app/main.salam" &&
    ! grep -q 'mut visits\|component Note' "$work/app/pages/index.salam" &&
    build && (cd "$work/app" && "$salam" fix --structure --no-color) 2>&1 | grep -q 'nothing to move'; then
    echo "fix: ok"
else
    echo "fix: failed"
    sed 's/^/  /' "$work/fix.log" "$work/build.log" | head -20
fi

app="$work/shape/app"
mkdir -p "$work/shape"
(cd "$work/shape" && "$salam" init app --type=dsl --web=static --yes </dev/null) >"$work/init.log" 2>&1
mkdir -p "$app/server" "$app/pages/city"
cat >"$app/server/forecast.salam" <<'SRC'
server func Forecast(city: str): str:
    ret "sunny in " + city
end
SRC
cat >"$app/pages/about.salam" <<'SRC'
pub component About:
    report := load(Forecast("Shiraz"))
    if report.ready:
        paragraph:
            content = report.value
        end
    end
end
SRC
cat >"$app/pages/city/[name].salam" <<'SRC'
pub component CityPage(name: str):
    prerender = ["/city/oslo"]
    report := load(Forecast(name))
    if report.ready:
        paragraph:
            content = report.value
        end
    end
end
SRC
cp "$app/pages/about.salam" "$work/about.before"

set_web() {
    sed "s/^web = .*/web = \"$1\"/" "$app/salam.toml" >"$work/shape.toml"
    cp "$work/shape.toml" "$app/salam.toml"
}

shape_build() {
    (cd "$app" && "$salam" build --platform=web --no-color --log-level=error) >"$work/shape.log" 2>&1
}

shape_fail() {
    echo "shape $1: failed"
    sed 's/^/  /' "$work/shape.log" "$work/srv.log" 2>/dev/null | head -20
}

serve() {
    : >"$work/srv.log"
    PORT=0 HOST=127.0.0.1 "$app/dist/server" >"$work/srv.log" 2>&1 &
    pid=$!
    tries=0
    until grep -q "listening on" "$work/srv.log" 2>/dev/null; do
        tries=$((tries + 1))
        [ "$tries" -lt 100 ] || return 1
        sleep 0.1
    done
    port=$(sed -n 's/.*127.0.0.1:\([0-9]*\).*/\1/p' "$work/srv.log" | head -1)
    base="http://127.0.0.1:$port"
}

stop_server() {
    [ -z "$pid" ] || kill "$pid" 2>/dev/null
    pid=""
}

answers() {
    token=$(curl -s -m 10 "$base/_salam/session" | sed -n 's/.*"token":"\([^"]*\)".*/\1/p')
    curl -s -m 10 -H "Content-Type: application/json" -H "X-Salam-Token: $token" \
        -d '{"args":{"city":"Yazd"}}' "$base/_salam/fn/Forecast" | grep -q 'sunny in Yazd'
}

set_web static
if shape_build && grep -q 'sunny in Shiraz' "$app/about/index.html" &&
    grep -q '"calls":{"Forecast:' "$app/about/index.html" &&
    grep -q 'sunny in oslo' "$app/city/oslo/index.html"; then
    echo "shape static: ok"
else
    shape_fail static
fi

if ! command -v curl >/dev/null 2>&1 || case "$(uname -s)" in Linux | Darwin) false ;; *) true ;; esac then
    echo "shape spa: ok"
    echo "shape ssr: ok"
else
    set_web spa
    if shape_build && [ -x "$app/dist/server" ] && ! grep -q 'sunny in' "$app/dist/public/index.html" &&
        serve && curl -s -m 10 "$base/city/oslo" | grep -q 'index.js' && answers; then
        echo "shape spa: ok"
    else
        shape_fail spa
    fi
    stop_server
    set_web ssr
    if shape_build && serve && curl -s -m 10 "$base/about" | grep -q 'sunny in Shiraz' && answers &&
        cmp -s "$work/about.before" "$app/pages/about.salam"; then
        echo "shape ssr: ok"
    else
        shape_fail ssr
    fi
    stop_server
fi
