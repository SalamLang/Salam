#!/bin/sh

set -u
SALAM_BIN="$1"
WORK="$2"
label="$3"
f="$4"
lang="$5"
exp="$6"
shift 6
if [ "$#" -eq 1 ] && [ "$1" = "-" ]; then shift; fi

frel=""
case "$f" in
/* | [A-Za-z]:*) : ;;
*)
    frel="$f"
    f="$(pwd)/$f"
    ;;
esac
case "$WORK" in /* | [A-Za-z]:*) : ;; *) WORK="$(pwd)/$WORK" ;; esac

jobid=$(echo "$label" | tr '/ ' '__')
jobdir="$WORK/job_${jobid}_$$"
mkdir -p "$jobdir"
case "$label" in
db/*) [ -d "$WORK/dbwork" ] && ln -s "$WORK/dbwork" "$jobdir/tests" 2>/dev/null ;;
esac
[ -d "$WORK/opencvwork" ] && ln -s "$WORK/opencvwork" "$jobdir/ocvtests" 2>/dev/null
[ -d "$WORK/cefwork" ] && ln -s "$WORK/cefwork" "$jobdir/ceftests" 2>/dev/null
exe="$WORK/exe_$jobid.exe"
rm -f "$exe"

if [ -n "$frel" ]; then
    top="${frel%%/*}"
    root="${f%"/$frel"}"
    if [ ! -e "$jobdir/$top" ] && ln -s "$root/$top" "$jobdir/$top" 2>/dev/null; then
        f="$frel"
        for entry in "$root"/*; do
            name="${entry##*/}"
            [ -e "$jobdir/$name" ] || ln -s "$entry" "$jobdir/$name" 2>/dev/null
        done
    fi
fi
buildlog="$jobdir/build.log"
build_once() {
    if [ -n "${SALAM_CC:-}" ]; then
        set -- --cc="$SALAM_CC" "$@"
    fi
    if [ -n "${SALAM_BACKEND:-}" ]; then
        set -- --backend="$SALAM_BACKEND" "$@"
    fi
    (cd "$jobdir" && "$SALAM_BIN" build "$f" --output="$exe" \
        --no-color --log-level=error --lang="$lang" "$@") >"$buildlog" 2>&1
}

build_once "$@"
_btry=1
while [ ! -x "$exe" ] && [ "$_btry" -le 3 ]; do
    sleep "$_btry"
    build_once "$@"
    _btry=$((_btry + 1))
done
if [ ! -x "$exe" ]; then
    echo "FAIL $label (build failed)"
    sed 's/^/  /' "$buildlog" 2>/dev/null | head -20
    rm -rf "$jobdir"
    exit 0
fi

want=$(tr -d '\r' <"$exp")
limit=30
if [ -f "${f%.salam}.timeout" ]; then
    limit=$(tr -d '\r\n' <"${f%.salam}.timeout")
fi
limit=${SALAM_TEST_TIMEOUT:-$limit}
got=""
_timedout=0
_try=1
_runout="$jobdir/run.out"
# shellcheck disable=SC3045
ulimit -c 0 2>/dev/null
while [ "$_try" -le 4 ]; do
    exec 3>&2 2>/dev/null
    if [ -f "${f%.salam}.x11" ] && [ -z "${DISPLAY:-}" ]; then
        (timeout "$limit" xvfb-run -a "$exe" 2>&1 3>&-) >"$_runout"
    else
        (timeout "$limit" "$exe" 2>&1 3>&-) >"$_runout"
    fi
    _rc=$?
    exec 2>&3 3>&-
    got=$(tr -d '\r' <"$_runout" 2>/dev/null | sed -E 's|(<meta name="generator" content="Salam/)[^"]*"|\1VERSION"|g;/^timeout: the monitored command dumped core$/d;/^Aborted( \(core dumped\))?$/d')
    _timedout=0
    [ "$_rc" -eq 124 ] && _timedout=1
    if [ "$got" = "$want" ]; then break; fi
    case "$got" in *"Permission denied"* | "") sleep 1 ;; *) break ;; esac
    _try=$((_try + 1))
done
_rcok=1
_rcfile="${f%.salam}.exit"
if [ -f "$_rcfile" ] && [ "$_rc" != "$(tr -d '\r\n' <"$_rcfile")" ]; then
    _rcok=0
fi
if [ "$got" = "$want" ] && [ "$_rcok" -eq 1 ]; then
    echo "PASS $label"
else
    echo "FAIL $label"
    if [ "$_rcok" -eq 0 ]; then
        echo "  exit $_rc, want $(tr -d '\r\n' <"$_rcfile")"
    fi
    if [ "$_timedout" -eq 1 ]; then
        echo "  timed out after ${limit}s on attempt $_try of 4 - it hung, it did not finish and print this"
        echo "  anything it had not flushed died with it, so the text below may be short"
    fi
    echo "  expected: $(echo "$want" | tr '\n' '|')"
    echo "  got:      $(echo "$got" | tr '\n' '|')"
fi
rm -rf "$jobdir"
rm -f "$exe"
