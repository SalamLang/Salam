#!/bin/sh

set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root"
: "${SALAM:=$root/salam}"
export SALAM
if [ "$#" -eq 0 ]; then
    set -- docs/*.md
fi
exec sh website/check-blog-code.sh "$@"
