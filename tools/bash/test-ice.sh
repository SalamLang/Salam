#!/bin/sh
# Tests the internal compiler error report: a crash of the compiler prints a
# short message with the version and command line and writes a report bundle.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
lang=${SALAM_TEST_LANG:-en}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"
export TMPDIR="$work"
cd "$work" || exit 1

printf 'func main:\n    println 1\nend\n' >hello.salam

cat >run.py <<'PY'
import re
import subprocess
import sys

p = subprocess.run(sys.argv[1:], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
for line in p.stderr.decode("utf-8", "replace").splitlines():
    line = re.sub(r"(version: |نسخه: ).*", r"\1VERSION", line)
    line = re.sub(r"salam-ice-[0-9]+", "salam-ice-PID", line)
    line = re.sub(r"(report bundle: |بسته‌ی گزارش: ).*", r"\1BUNDLE", line)
    print(line)
print("signal" if p.returncode < 0 else "code %d" % p.returncode)
PY

echo "== crash"
SALAM_ICE_TEST=1 python3 -I run.py "$salam" check hello.salam --lang="$lang" --no-color
echo "== bundle"
dir=$(find "$work" -maxdepth 1 -name "salam-ice-*" | head -n 1)
if [ -n "$dir" ]; then
    ls "$dir" | sort
    cat "$dir/files.txt"
    head -n 1 "$dir/command.txt" | sed -e 's|/[^ ]*salam |salam |'
fi
echo "== no crash"
python3 -I run.py "$salam" check hello.salam --no-color
echo "== a program that is run is not reported as a compiler crash"
SALAM_ICE_TEST=1 python3 -I run.py "$salam" run hello.salam
