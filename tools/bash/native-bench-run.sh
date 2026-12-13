#!/bin/sh
# Runs what tools/bash/native-bench-stage.sh built, on a machine of that
# target: for each benchmark the output with and without the vectorizers must
# be the same, and the wall times of both are printed with their ratio. Where
# a <name>.clang build is staged, it is timed too and compared with the
# vectorized native build (native / clang, lower is better). A differing
# output of any two builds or a failed build or run fails; the times are for
# reading. The work is done by tools/bash/native-bench-time.py, which runs
# on every host the gate has.
#
# Usage: tools/bash/native-bench-run.sh <dir> [runner]

set -u
for py in python3 python; do
    if "$py" -c 'import sys; sys.exit(sys.version_info < (3, 6))' >/dev/null 2>&1; then
        exec "$py" -I "$(dirname "$0")/native-bench-time.py" "$@"
    fi
done
echo "native bench run: no Python 3 on PATH" >&2
exit 1
