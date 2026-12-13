#!/bin/sh
# Checks that the native backend's x86-64 and i686 objects keep small inner
# loops inside one 64-byte line. The encoder places a loop by its offset in
# the text section, so removing unused functions must not move the functions
# behind them to another offset within a line.
#
# Only inner loops of 17 to 32 bytes are checked: the encoder always finds a
# place for those, and shorter ones cannot straddle once their head is on a
# 16-byte boundary.
#
# Usage: tools/bash/native-loop-align-check.sh <salam> [file.salam...]

set -u
SALAM=$1
case "$SALAM" in /*) ;; */*) SALAM="$(pwd)/$SALAM" ;; esac
shift
if [ $# -eq 0 ]; then
    set -- benchmark/programs/*/prog.salam
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fail=0
for target in x86_64-linux-gnu i686-linux-musl x86_64-w64-windows-gnu i686-w64-windows-gnu; do
    n=0
    for f in "$@"; do
        case "$f" in /*) ;; *) f="$(pwd)/$f" ;; esac
        n=$((n + 1))
        d="$work/$target/$n"
        mkdir -p "$d"
        if ! (cd "$d" && "$SALAM" obj "$f" --backend=native --release --target="$target" --output="$d/n.o" --log-level=error >"$d/log" 2>&1); then
            echo "FAIL $target $f (native build failed)"
            head -3 "$d/log"
            fail=1
            continue
        fi
        if ! objdump -d -M intel --no-show-raw-insn "$d/n.o" >"$d/n.dis"; then
            echo "FAIL $target $f (objdump failed)"
            rm -f "$d/n.dis"
            fail=1
            continue
        fi
        echo "$f" >"$d/name"
    done
    python3 -I - "$work/$target" "$target" <<'PY' || fail=1
import glob
import os
import re
import sys

root, target = sys.argv[1], sys.argv[2]
checked = 0
bad = 0
for dis in sorted(glob.glob(os.path.join(root, "*", "n.dis"))):
    with open(os.path.join(os.path.dirname(dis), "name")) as fh:
        name = fh.read().strip()
    insns = []
    func = ""
    with open(dis) as fh:
        for line in fh:
            head = re.match(r"^[0-9a-f]+ <(.*)>:", line)
            if head:
                func = head.group(1)
                continue
            m = re.match(r"^\s*([0-9a-f]+):\t(\S+)\s*(\S*)", line)
            if m:
                insns.append((int(m.group(1), 16), m.group(2), m.group(3), func))
    loops = {}
    for k in range(len(insns) - 1):
        addr, op, arg, func = insns[k]
        if op.startswith("j") and re.match(r"^[0-9a-f]+$", arg):
            to = int(arg, 16)
            if to < addr:
                end = max(insns[k + 1][0], loops.get(to, (0, ""))[0])
                loops[to] = (end, func)
    for start, (end, func) in sorted(loops.items()):
        size = end - start
        if size <= 16 or size > 32:
            continue
        if any(start < s and e <= end for s, (e, _) in loops.items()):
            continue
        checked += 1
        if start // 64 != (end - 1) // 64:
            bad += 1
            if bad <= 5:
                print(f"FAIL {target} {name}: {size}-byte loop at {start:#x} in {func}")
print(f"{target}: {checked} loops checked, {bad} straddle a 64-byte line")
sys.exit(1 if bad or not checked else 0)
PY
done
exit $fail
