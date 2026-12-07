#!/bin/sh
set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
command -v git >/dev/null 2>&1 || {
    echo "skip: git is not installed"
    exit 0
}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
mkdir -p "$work/home" "$work/remote"
export HOME="$work/home"
export SALAM_STD="$root/std"
export SALAM_PKG="$work/pkg"
export SALAM_BIN="$work/bin"
export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="url.file://$work/remote/.insteadOf"
export GIT_CONFIG_VALUE_0="https://"
export GIT_AUTHOR_NAME=salam GIT_AUTHOR_EMAIL=salam@example.com
export GIT_COMMITTER_NAME=salam GIT_COMMITTER_EMAIL=salam@example.com
unset SALAM_NO_GIT SALAM_REGISTRY
: >"$work/sums.txt"
export SALAM_SUMDB="$work/sums.txt"
export SALAM_SIGDB=off

fails=0
check() {
    if [ "$2" = 0 ]; then
        echo "ok $1"
    else
        echo "FAIL $1"
        [ -f "$work/last.log" ] && sed 's/^/    /' "$work/last.log" | head -8
        fails=$((fails + 1))
    fi
}
run() {
    "$@" >"$work/last.log" 2>&1
}
has() {
    grep -q -- "$1" "$2" 2>/dev/null
}

repo() {
    d="$work/remote/$1"
    mkdir -p "$d"
    (cd "$d" && git init -q && git checkout -q -b main 2>/dev/null)
}
commit_tag() {
    (cd "$work/remote/$1" && git add -A && git commit -qm "$2" && git tag "$2")
}

repo github.com/fixture/dep
cat >"$work/remote/github.com/fixture/dep/dep.salam" <<'EOF'
package dep

pub func Mark(): str:
    ret "!"
end
EOF
printf '[package]\nname = "dep"\n' >"$work/remote/github.com/fixture/dep/salam.toml"
commit_tag github.com/fixture/dep v1.0.0

repo github.com/fixture/greet
g="$work/remote/github.com/fixture/greet"
printf '[package]\nname = "greet"\n' >"$g/salam.toml"
cat >"$g/greet.salam" <<'EOF'
package greet

pub func Hello(n: str): str:
    ret "hello " + n
end
EOF
commit_tag github.com/fixture/greet v1.0.0
printf '[package]\nname = "greet"\n\n[dependencies]\n"github.com/fixture/dep" = "v1.0.0"\n' >"$g/salam.toml"
cat >"$g/greet.salam" <<'EOF'
package greet

import "github.com/fixture/dep"

pub func Hello(n: str): str:
    ret "hi " + n + dep.Mark()
end
EOF
mkdir -p "$g/cmd/hello"
cat >"$g/cmd/hello/main.salam" <<'EOF'
func main:
    println "hello from a tool"
end
EOF
commit_tag github.com/fixture/greet v1.1.0
cat >"$g/greet.salam" <<'EOF'
package greet

pub func Hello(n: str): str:
    ret "hey " + n
end
EOF
cat >"$g/greet2.salam" <<'EOF'
package greet2

pub func Hello(n: str): str:
    ret "hey " + n
end
EOF
printf '[package]\nname = "greet"\n' >"$g/salam.toml"
commit_tag github.com/fixture/greet v2.0.0

repo github.com/fixture/future
printf '[package]\nname = "future"\nsalam = ">=99.0.0"\n' >"$work/remote/github.com/fixture/future/salam.toml"
printf 'package future\n\npub func X(): int:\n    ret 1\nend\n' >"$work/remote/github.com/fixture/future/future.salam"
commit_tag github.com/fixture/future v1.0.0

cd "$work" || exit 1
run "$salam" new app
check "new writes salam.toml with a salam version" "$(has 'salam = ">=' app/salam.toml && echo 0 || echo 1)"
cd app || exit 1
cat >main.salam <<'EOF'
import "github.com/fixture/greet"

func main:
    println greet.Hello("salam")
end
EOF

run "$salam" add github.com/fixture/greet@v1.0.0
check "add pins the asked version" "$(has '"github.com/fixture/greet" = "v1.0.0"' salam.toml && echo 0 || echo 1)"
check "lock records commit and sum" "$(has 'commit = ' salam.lock && has 'sum = "sha256:' salam.lock && echo 0 || echo 1)"
run "$salam" run --log-level=error
check "a program imports the package" "$(has '^hello salam$' "$work/last.log" && echo 0 || echo 1)"

run "$salam" update
check "update stays on major 1" "$(has '"github.com/fixture/greet" = "v1.1.0"' salam.toml && echo 0 || echo 1)"
check "update says a new major is out" "$(has 'v2.0.0 is out' "$work/last.log" && echo 0 || echo 1)"
check "a dependency's dependency is locked" "$(has 'github.com/fixture/dep' salam.lock && echo 0 || echo 1)"
run "$salam" run --log-level=error
check "the transitive import works" "$(has '^hi salam!$' "$work/last.log" && echo 0 || echo 1)"

run "$salam" update github.com/fixture/greet@latest
check "update @latest crosses the major" "$(has '"github.com/fixture/greet" = "v2.0.0"' salam.toml && echo 0 || echo 1)"
run "$salam" run --log-level=error
check "the new major builds" "$(has '^hey salam$' "$work/last.log" && echo 0 || echo 1)"

rm -rf "$SALAM_PKG"
run "$salam" deps
check "deps downloads into an empty cache" "$(has 'github.com/fixture/greet v2.0.0' "$work/last.log" && echo 0 || echo 1)"
echo "// changed" >>"$SALAM_PKG/github.com/fixture/greet@v2.0.0/greet.salam"
run "$salam" deps
check "deps notices a changed download" "$(has 'checksum mismatch' "$work/last.log" && echo 0 || echo 1)"
rm -rf "$SALAM_PKG/github.com/fixture/greet@v2.0.0"
run "$salam" deps

run "$salam" add github.com/fixture/future
check "add refuses a package that needs a newer Salam" "$(has 'needs Salam 99.0.0' "$work/last.log" && echo 0 || echo 1)"
run "$salam" remove github.com/fixture/future

run "$salam" remove github.com/fixture/greet
run "$salam" check main.salam
check "remove takes the package out" "$(has 'not a dependency of this project' "$work/last.log" && echo 0 || echo 1)"

run "$salam" install github.com/fixture/greet/cmd/hello@v1.1.0 --log-level=error
check "install builds a program into SALAM_BIN" "$([ -x "$SALAM_BIN/hello" ] && "$SALAM_BIN/hello" | grep -q 'hello from a tool' && echo 0 || echo 1)"
run "$salam" uninstall
check "uninstall lists installed programs" "$(has 'hello  github.com/fixture/greet/cmd/hello v1.1.0' "$work/last.log" && echo 0 || echo 1)"
run "$salam" uninstall hello
check "uninstall removes the program" "$([ ! -e "$SALAM_BIN/hello" ] && echo 0 || echo 1)"

printf '[[package]]\nname = "github.com/fixture/greet"\ndescription = "Says hello"\ntags = ["greeting"]\n' >"$work/registry.toml"
SALAM_REGISTRY="$work/registry.toml" run "$salam" search greeting
check "search reads the registry" "$(has 'github.com/fixture/greet  Says hello' "$work/last.log" && echo 0 || echo 1)"

mkdir -p "$work/app2"
cd "$work/app2" || exit 1
printf '[package]\nname = "app2"\n' >salam.toml
run "$salam" add 'github.com/fixture/greet@^1.0'
check "add records a version range" "$(has '"github.com/fixture/greet" = "^1.0"' salam.toml && echo 0 || echo 1)"
check "the lock takes the newest release in the range" "$(has 'version = "v1.1.0"' salam.lock && echo 0 || echo 1)"
run "$salam" add github.com/fixture/greet/v2
check "a /v2 path picks major 2" "$(has '"github.com/fixture/greet/v2" = "v2.0.0"' salam.toml && echo 0 || echo 1)"
cat >main.salam <<'EOF'
import "github.com/fixture/greet"
import g2 "github.com/fixture/greet/v2"

func main:
    println greet.Hello("one")
    println g2.Hello("two")
end
EOF
run "$salam" run --log-level=error
check "major 1 and major 2 build side by side" "$(has '^hi one!$' "$work/last.log" && has '^hey two$' "$work/last.log" && echo 0 || echo 1)"

mkdir -p "$work/app3"
cd "$work/app3" || exit 1
printf '[package]\nname = "app3"\n' >salam.toml
run "$salam" add github.com/fixture/greet@v1.0.0
(cd "$g" && git tag -d v1.0.0 >/dev/null && echo '// moved' >>greet.salam && git commit -qam moved && git tag v1.0.0)
rm -rf "$SALAM_PKG/github.com/fixture/greet@v1.0.0" salam.lock
run "$salam" add github.com/fixture/greet@v1.0.0
check "a moved tag does not match the first download" "$(has 'does not match the copy this machine downloaded first' "$work/last.log" && echo 0 || echo 1)"
cd "$work" || exit 1

mkdir -p "$work/app4"
cd "$work/app4" || exit 1
printf '[package]\nname = "app4"\n' >salam.toml
printf 'github.com/fixture/dep@v1.0.0 sha256:%s\n' "0000000000000000000000000000000000000000000000000000000000000000" >"$work/sums.txt"
run "$salam" add github.com/fixture/dep@v1.0.0
check "a sum that differs from the published one is refused" "$(has 'published in the Salam registry' "$work/last.log" && echo 0 || echo 1)"
: >"$work/sums.txt"
run "$salam" add github.com/fixture/dep@v1.0.0
run "$salam" deps sums
check "deps sums prints the lines to publish" "$(grep -q '^github.com/fixture/dep@v1.0.0 sha256:[0-9a-f]\{64\}$' "$work/last.log" && echo 0 || echo 1)"
run "$salam" deps audit
audit_warn=1
if has 'has no checksum in the Salam registry list' "$work/last.log" && has '1 package(s) checked, 0 problem(s), 2 warning(s)' "$work/last.log"; then
    audit_warn=0
fi
check "audit warns about a package missing from the registry list" "$audit_warn"
run "$salam" deps audit --error-lang=fa
check "audit speaks Persian with --error-lang=fa" "$(grep -q 'بازرسی' "$work/last.log" && echo 0 || echo 1)"
"$salam" deps sums | tr -d '\r' >"$work/sums.txt"
run "$salam" deps audit
check "audit accepts a package whose checksum is published and warns it is unsigned" "$(has 'is not signed' "$work/last.log" && has '0 problem(s), 1 warning(s)' "$work/last.log" && echo 0 || echo 1)"
echo "// tampered" >>"$SALAM_PKG/github.com/fixture/dep@v1.0.0/dep.salam"
run "$salam" deps audit
audit_rc=$?
check "audit fails when a locked package changed" "$(has 'changed after it was locked' "$work/last.log" && [ "$audit_rc" = 1 ] && echo 0 || echo 1)"
cd "$work" || exit 1

repo github.com/fixture/signed
printf 'package signed\n\npub func Mark(): str:\n    ret "signed"\nend\n' >"$work/remote/github.com/fixture/signed/signed.salam"
commit_tag github.com/fixture/signed v1.0.0

mkdir -p "$work/app5"
cd "$work/app5" || exit 1
printf '[package]\nname = "app5"\n' >salam.toml
run "$salam" add github.com/fixture/signed@v1.0.0
check "an unsigned package is a warning, not an error" "$(has 'warning: github.com/fixture/signed v1.0.0 is not signed' "$work/last.log" && echo 0 || echo 1)"
run "$salam" deps keygen fixture --key="$work/fixture.key"
seed=$(sed -n 's/^seed = //p' "$work/fixture.key")
check "keygen writes a key file and never prints the seed" "$(has '^\[\[publisher\]\]$' "$work/last.log" && ! has "$seed" "$work/last.log" && [ -n "$seed" ] && echo 0 || echo 1)"
mode=$(stat -c %a "$work/fixture.key" 2>/dev/null || echo 600)
check "the key file is private to its owner" "$([ "$mode" = 600 ] && echo 0 || echo 1)"
run "$salam" deps keygen fixture --key="$work/fixture.key"
check "keygen never overwrites a key file" "$(has 'already exists' "$work/last.log" && echo 0 || echo 1)"
"$salam" deps keygen fixture --key="$work/fixture2.key" >"$work/pub1.txt" 2>&1
publine=$(sed -n 's/^key = //p' "$work/pub1.txt")
"$salam" deps keygen fixture --key="$work/other.key" >"$work/pub2.txt" 2>&1
otherline=$(sed -n 's/^key = //p' "$work/pub2.txt")
printf '[[publisher]]\nname = "fixture"\nkey = %s\nmodules = ["github.com/fixture/"]\n' "$publine" >"$work/reg.toml"
printf '[[publisher]]\nname = "fixture"\nkey = %s\nmodules = ["github.com/fixture/"]\n' "$otherline" >"$work/reg_wrong.toml"
"$salam" deps sign github.com/fixture/signed@v1.0.0 --key="$work/fixture2.key" >"$work/sigs.txt" 2>"$work/sign.err"
check "sign prints one registry line" "$(grep -q '^github.com/fixture/signed@v1.0.0 fixture [0-9a-f]\{40\} ed25519:[0-9a-f]\{128\}$' "$work/sigs.txt" && echo 0 || echo 1)"
export SALAM_REGISTRY="$work/reg.toml" SALAM_SIGDB="$work/sigs.txt"
run "$salam" remove github.com/fixture/signed
run "$salam" add github.com/fixture/signed@v1.0.0
check "a valid signature is recorded in salam.lock" "$(has 'signer = "fixture"' salam.lock && has 'signature = "ed25519:' salam.lock && ! has 'is not signed' "$work/last.log" && echo 0 || echo 1)"
run "$salam" deps audit
check "audit names the signer and the trust" "$(has 'is signed by fixture, a publisher listed in the Salam registry' "$work/last.log" && has '0 problem(s)' "$work/last.log" && echo 0 || echo 1)"
run "$salam" deps audit --error-lang=fa
check "audit reports signatures in Persian" "$(grep -q 'امضا' "$work/last.log" && echo 0 || echo 1)"
export SALAM_SIGDB=off SALAM_REGISTRY="$work/missing.toml"
run "$salam" deps audit
check "offline, audit verifies from the lock and the cached tree" "$(has 'is signed by fixture' "$work/last.log" && has 'pinned by salam.lock' "$work/last.log" && echo 0 || echo 1)"
run "$salam" deps
rc=$?
check "offline, deps verifies the signature from the lock" "$([ $rc = 0 ] && ! has 'not signed' "$work/last.log" && echo 0 || echo 1)"
export SALAM_REGISTRY="$work/reg.toml" SALAM_SIGDB="$work/sigs.txt"
echo "// tampered" >>"$SALAM_PKG/github.com/fixture/signed@v1.0.0/signed.salam"
run "$salam" deps audit
audit_rc=$?
check "a tampered tree fails the signature check" "$(has 'does not verify' "$work/last.log" && [ "$audit_rc" = 1 ] && echo 0 || echo 1)"
rm -rf "$SALAM_PKG/github.com/fixture/signed@v1.0.0"
run "$salam" deps
rc=$?
check "a fresh download of the signed tag passes" "$([ $rc = 0 ] && has 'signer = "fixture"' salam.lock && echo 0 || echo 1)"
export SALAM_REGISTRY="$work/reg_wrong.toml"
run "$salam" deps audit
audit_rc=$?
check "a signature made with another key fails" "$(has 'does not verify' "$work/last.log" && [ "$audit_rc" = 1 ] && echo 0 || echo 1)"
run "$salam" deps
rc=$?
check "deps refuses a package signed with another key" "$([ $rc != 0 ] && has 'signature of fixture' "$work/last.log" && echo 0 || echo 1)"
export SALAM_REGISTRY="$work/reg.toml" SALAM_SIGDB=off
cd "$work" || exit 1

mkdir -p "$work/app6" "$work/app7"
: >"$work/sums.txt"
cd "$work/app6" || exit 1
printf '[package]\nname = "app6"\n' >salam.toml
run "$salam" add github.com/fixture/greet@v1.1.0 --require-signatures
rc=$?
check "--require-signatures makes an unsigned package an error" "$([ $rc != 0 ] && has 'signatures are required' "$work/last.log" && echo 0 || echo 1)"
cd "$work/app7" || exit 1
printf '[package]\nname = "app7"\n\n[build]\nrequire-signatures = true\n' >salam.toml
run "$salam" add github.com/fixture/greet@v1.1.0
rc=$?
check "require-signatures in salam.toml does the same" "$([ $rc != 0 ] && has 'signatures are required' "$work/last.log" && echo 0 || echo 1)"
unset SALAM_REGISTRY
export SALAM_SIGDB=off
cd "$work" || exit 1

run "$salam" deps clean
check "deps clean empties the cache" "$([ ! -d "$SALAM_PKG/github.com" ] && echo 0 || echo 1)"

platform=""
case "$(uname -s 2>/dev/null)-$(uname -m 2>/dev/null)" in
Linux-x86_64) platform=linux-x86_64 ;;
Linux-aarch64) platform=linux-aarch64 ;;
Darwin-arm64) platform=macos-aarch64 ;;
Darwin-x86_64) platform=macos-x86_64 ;;
esac
if [ -n "$platform" ] && { command -v sha256sum >/dev/null 2>&1 || command -v shasum >/dev/null 2>&1; } && command -v cc >/dev/null 2>&1 && command -v ar >/dev/null 2>&1; then
    mkdir -p "$work/nat/lib" "$work/natsrv"
    printf 'int fastc_twice(int x) { return 2 * x; }\n' >"$work/nat/fastc.c"
    cc -c -fPIC "$work/nat/fastc.c" -o "$work/nat/fastc.o" && ar rcs "$work/nat/lib/libfastc.a" "$work/nat/fastc.o"
    (cd "$work/nat" && tar -czf "$work/natsrv/libfastc.tar.gz" lib)
    if command -v sha256sum >/dev/null 2>&1; then
        nsum=$(sha256sum "$work/natsrv/libfastc.tar.gz" | cut -d" " -f1)
    else
        nsum=$(shasum -a 256 "$work/natsrv/libfastc.tar.gz" | cut -d" " -f1)
    fi
    nport=$("$salam" run "$root/tools/salam/freeport.salam" --log-level=error)
    "$salam" serve "$work/natsrv" --port="$nport" --host=127.0.0.1 >/dev/null 2>&1 &
    nserver=$!
    sleep 1
    repo github.com/fixture/fast
    f="$work/remote/github.com/fixture/fast"
    printf '[package]\nname = "fast"\n\n[native.fastc.prebuilt.%s]\nurl = "http://127.0.0.1:%s/libfastc.tar.gz"\nsha256 = "%s"\nlib = "lib/libfastc.a"\n' "$platform" "$nport" "$nsum" >"$f/salam.toml"
    cat >"$f/fast.salam" <<'EOF'
package fast

link static "fastc"

extern:
    func fastc_twice(x: int): int
end

pub func Twice(x: int): int:
    ret fastc_twice(x)
end
EOF
    commit_tag github.com/fixture/fast v1.0.0
    mkdir -p "$work/natapp"
    cd "$work/natapp" || exit 1
    printf '[package]\nname = "natapp"\n' >salam.toml
    printf 'import "github.com/fixture/fast"\n\nfunc main:\n    println fast.Twice(21)\nend\n' >main.salam
    run "$salam" add github.com/fixture/fast
    run "$salam" run --backend=c --log-level=error
    check "a prebuilt native library is downloaded and linked" "$(has '^42$' "$work/last.log" && echo 0 || echo 1)"
    kill "$nserver" 2>/dev/null
    cd "$work" || exit 1
fi

mkdir -p "$work/builtin"
cd "$work/builtin" || exit 1
printf '[package]\nname = "builtin"\n' >salam.toml
printf 'import db.redis\n\nfunc main:\n    println redis.Ok(redis.Client {})\nend\n' >main.salam
run "$salam" run --log-level=error
check "a standard library package imports without salam add" "$(has '^false$' "$work/last.log" && echo 0 || echo 1)"
run "$salam" add db.redis
check "add says a standard library package needs no download" "$(has 'part of the standard library' "$work/last.log" && ! has 'db.redis' salam.toml && echo 0 || echo 1)"
printf '[package]\nname = "builtin"\n\n[dependencies]\n"db.redis" = "v0.5.9"\n' >salam.toml
run "$salam" deps
check "deps skips a standard library package an old manifest lists" "$(! has 'db.redis' salam.lock && echo 0 || echo 1)"
run "$salam" run --log-level=error
check "a manifest that still lists a standard library package builds" "$(has '^false$' "$work/last.log" && echo 0 || echo 1)"
run "$salam" search redis
check "search finds a standard library package" "$(has 'db.redis  (standard library' "$work/last.log" && echo 0 || echo 1)"
cd "$work" || exit 1

[ "$fails" -eq 0 ]
