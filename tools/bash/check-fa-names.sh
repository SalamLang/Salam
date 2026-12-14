#!/bin/sh
set -eu

root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"

salam=${SALAM:-./salam}
if [ ! -x "$salam" ] && command -v salam >/dev/null 2>&1; then
    salam=$(command -v salam)
fi
if [ ! -x "$salam" ]; then
    printf 'salam is not built; skipping the Persian name check.\n' >&2
    exit 0
fi

exec "$salam" run tools/salam/check-fa-names.salam --no-color --log-level=error
