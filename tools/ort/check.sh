#!/bin/sh
set -eu

root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"

salam=${SALAM:-salam}
python=${ORT_PYTHON:-python3}
lib=${SALAM_ONNXRUNTIME:-}

if [ -z "$lib" ]; then
    for c in /usr/lib/libonnxruntime.so /usr/lib/x86_64-linux-gnu/libonnxruntime.so /usr/local/lib/libonnxruntime.so /opt/homebrew/lib/libonnxruntime.dylib /usr/local/lib/libonnxruntime.dylib; do
        [ -e "$c" ] && lib=$c && break
    done
fi
if [ -z "$lib" ]; then
    echo "SKIP ort live check: set SALAM_ONNXRUNTIME to the path of libonnxruntime"
    exit 0
fi
if ! "$python" -I -c 'import numpy, onnxruntime' >/dev/null 2>&1; then
    echo "SKIP ort live check: $python has no numpy and onnxruntime (set ORT_PYTHON)"
    exit 0
fi

std=${SALAM_STD:-$root/std}
exec "$python" -I tools/ort/compare.py "$salam" "$std" tests/fixtures/ort "$lib" "${1:-cpu}"
