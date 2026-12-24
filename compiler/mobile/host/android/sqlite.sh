#!/bin/sh
# Shared by build-android-app.sh and stage-android-sysroot.sh: the SQLite
# amalgamation an Android app is built with, and how it is compiled.
#
# fetch_sqlite downloads it once into the user cache, checks its checksum and
# prints the folder that holds sqlite3.c.

# shellcheck disable=SC2034
SQLITE_VERSION=3530400
SQLITE_SHA256=1e71ddf93849c6a6ecf58b827c0692073d2dd7ee40196158068f7b29f422e87d
SQLITE_CFLAGS="-DSQLITE_THREADSAFE=1 -DSQLITE_OMIT_LOAD_EXTENSION"

sqlite_sha256() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | cut -d' ' -f1
    else
        shasum -a 256 "$1" | cut -d' ' -f1
    fi
}

fetch_sqlite() {
    cache=${XDG_CACHE_HOME:-$HOME/.cache}/salam/sqlite-$SQLITE_VERSION
    if [ ! -f "$cache/sqlite3.c" ]; then
        mkdir -p "$cache"
        zip=$cache/sqlite.zip
        curl -fsSL -o "$zip" "https://www.sqlite.org/2026/sqlite-amalgamation-$SQLITE_VERSION.zip" || {
            echo "$1: could not download SQLite" >&2
            rm -f "$zip"
            return 1
        }
        [ "$(sqlite_sha256 "$zip")" = "$SQLITE_SHA256" ] || {
            echo "$1: sqlite download does not match its checksum" >&2
            rm -f "$zip"
            return 1
        }
        unzip -q -o -j "$zip" "sqlite-amalgamation-$SQLITE_VERSION/sqlite3.c" "sqlite-amalgamation-$SQLITE_VERSION/sqlite3.h" -d "$cache"
        rm -f "$zip"
    fi
    echo "$cache"
}
