#!/bin/sh

set -u
SALAM="${SALAM:-salam}"
PORT="${1:-49320}"
BACK="${2:-49321}"
T=$(mktemp -d)
PID=""
BPID=""
fail=0

# shellcheck disable=SC2329
cleanup() {
    [ -n "$PID" ] && kill "$PID" 2>/dev/null
    [ -n "$BPID" ] && kill "$BPID" 2>/dev/null
    rm -rf "$T"
}
trap cleanup EXIT

check() {
    if [ "$2" != "$3" ]; then
        echo "FAIL $1: got '$2', want '$3'"
        fail=1
    else
        echo "ok   $1"
    fi
}

mkdir -p "$T/site/pages" "$T/api"
printf 'pong' >"$T/api/ping"
cat >"$T/site/salam.toml" <<'TOML'
[project]
type = "dsl"
platforms = ["web"]
web = "ssr"

[app]
name = "t"
version = "0.1.0"
TOML
cat >"$T/site/main.salam" <<'SAL'
page:
    title = "t"
    box:
        Outlet: end
    end
end
SAL
cat >"$T/site/pages/index.salam" <<'SAL'
pub component Home:
    title = "home"
    box:
        content = "hi"
    end
end
SAL

python3 -m http.server "$BACK" --bind 127.0.0.1 --directory "$T" >"$T/back.log" 2>&1 &
BPID=$!
"$SALAM" serve "$T/site" --render --port="$PORT" --proxy="/api=http://127.0.0.1:$BACK" >"$T/serve.log" 2>&1 &
PID=$!
i=0
while [ $i -lt 300 ]; do
    curl -s -o /dev/null "http://127.0.0.1:$PORT/" 2>/dev/null && break
    sleep 0.5
    i=$((i + 1))
done

check "proxied path reaches the backend" "$(curl -s "http://127.0.0.1:$PORT/api/ping")" "pong"
check "proxied status" "$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PORT/api/ping")" "200"
case "$(curl -s "http://127.0.0.1:$PORT/api/none")" in *'Error response'*) r=backend ;; *) r=page ;; esac
check "missing backend path is answered by the backend" "$r" "backend"
check "pages still render" "$(curl -s "http://127.0.0.1:$PORT/" | grep -c 'hi')" "1"
check "unrelated path is still the page 404" "$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PORT/apix")" "404"

exit "$fail"
