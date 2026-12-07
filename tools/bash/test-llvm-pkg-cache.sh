#!/bin/sh
# Runs the package object cache test with the LLVM backend.

BACKEND=llvm exec sh "$(dirname -- "$0")/test-native-pkg-cache.sh" "$@"
