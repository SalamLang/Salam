#!/bin/sh
# Prints the build flags a test asks for in its "// FLAGS:", "// DEFINE:" and
# "// CONST:" comment lines, on one line, the way tools/bash/run-tests.sh
# reads them. The native check scripts pass these to every build of a test.
# A test's own --backend flag is dropped: the script that runs the test picks
# the backend under test.
#
# Usage: tools/bash/native-test-flags.sh <file.salam>

set -u
tr -d '\r' <"$1" | sed -n -E \
    -e 's#^[[:space:]]*//[[:space:]]*(FLAGS|پرچم):[[:space:]]+(.*)$#\2#p' \
    -e 's#^[[:space:]]*//[[:space:]]*DEFINE:[[:space:]]+([A-Za-z0-9_]+).*$#-D\1#p' \
    -e 's#^[[:space:]]*//[[:space:]]*CONST:[[:space:]]+([!-~]+).*$#-d\1#p' |
    sed -E 's#(^|[[:space:]])--backend=[^[:space:]]+##g' |
    tr '\n' ' '
