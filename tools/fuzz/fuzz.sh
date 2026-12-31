#!/bin/sh

set -u

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SALAM_BIN="${SALAM:-salam}"
SECONDS_TOTAL=60
SEED=1
KEEP=""
DIFF_COUNT=0
JOBS=2
SCALE_MAX="${FUZZ_SCALE_MAX:-3.0}"
KNOWN="$ROOT/tools/fuzz/known-failures.txt"

usage() {
    cat >&2 <<'USAGE'
usage: fuzz.sh [--salam BIN] [--seconds N] [--seed S] [--jobs N] [--keep DIR] [--diff-count N]

Four steps, each reported on its own line:

    regress   odd inputs from the frontend audit (unclosed brackets and
            strings, invisible and confusable Unicode in names, bad UTF-8, a
            NUL byte): `salam check` must exit 0 or 1 within 20 seconds and
            must not crash.
    scaling   a file with an unclosed `println (1` at 40000 and 80000 lines: the
            CPU time for 80000 divided by the time for 40000 must stay below
            FUZZ_SCALE_MAX (default 3.0). Linear is a ratio near 2, quadratic near 4, so this
            catches anything that grows faster than linear.
    mutate    tools/fuzz/frontfuzz.py mutates the programs under tests/ for
            --seconds seconds (default 60) and runs `salam check` on each.
            A crash, a hang, a bad exit status or an internal error fails.
    differ    --diff-count N (default 0, off) runs N programs of
            tools/fuzz/salamfuzz.salam, which builds each on the c and native
            backends and compares the output.

Failing inputs of the mutate step are copied to --keep DIR. Names listed in
tools/fuzz/known-failures.txt are reported as KNOWN and do not fail the run;
one of them that now passes is reported as FIXED and fails the run, so the
list does not go stale.
USAGE
    exit 2
}

while [ $# -gt 0 ]; do
    case "$1" in
        --salam) SALAM_BIN="$2"; shift 2 ;;
        --seconds) SECONDS_TOTAL="$2"; shift 2 ;;
        --seed) SEED="$2"; shift 2 ;;
        --jobs) JOBS="$2"; shift 2 ;;
        --keep) KEEP="$2"; shift 2 ;;
        --diff-count) DIFF_COUNT="$2"; shift 2 ;;
        *) usage ;;
    esac
done

case "$SALAM_BIN" in
    */*) case "$SALAM_BIN" in /*) ;; *) SALAM_BIN="$(pwd)/$SALAM_BIN" ;; esac ;;
    *) SALAM_BIN=$(command -v "$SALAM_BIN" 2>/dev/null || echo "$SALAM_BIN") ;;
esac
[ -x "$SALAM_BIN" ] || {
    echo "fuzz: '$SALAM_BIN' is not executable" >&2
    exit 2
}

W=${TMPDIR:-/tmp}/salam-fuzz.$$
mkdir -p "$W/regress"
trap 'rm -rf "$W"' EXIT INT TERM
status=0

is_known() {
    [ -f "$KNOWN" ] && awk -v n="$1" '$1 == n { found = 1 } END { exit !found }' "$KNOWN"
}

report_case() {
    name=$1
    ok=$2
    if [ "$ok" = 1 ]; then
        if is_known "$name"; then
            echo "FIXED $name: listed in known-failures.txt but passes now"
            status=1
        else
            echo "ok    $name"
        fi
    elif is_known "$name"; then
        echo "KNOWN $name"
    else
        echo "FAIL  $name"
        status=1
    fi
}

check_case() {
    name=$1
    rc=0
    timeout 20 "$SALAM_BIN" check "$W/regress/$name.salam" --no-color --log-level=error >/dev/null 2>&1 || rc=$?
    case "$rc" in
        0 | 1) report_case "$name" 1 ;;
        *) report_case "$name" 0 ;;
    esac
}

gen() {
    # shellcheck disable=SC2059
    printf "$2" >"$W/regress/$1.salam"
}

gen nbsp_in_name 'func main:\n    a\302\240b := 1\n    println a\302\240b\nend\n'
gen zero_width_space_name 'func main:\n    a\342\200\213b := 1\n    println a\342\200\213b\n    println ab\nend\n'
gen zero_width_joiner_name 'func main:\n    x\342\200\215 := 1\n    y\342\201\240z := 2\n    println x, y\nend\n'
gen arabic_semicolon_name 'func main:\n    x\330\233 := 1\n    println x\330\233\nend\n'
gen bom_mid_file 'func main:\n    x := 1\n\357\273\277    println x\nend\n'
gen smart_quotes 'func main:\n    s := \342\200\234hello\342\200\235\n    println s\nend\n'
gen bidi_control 'func main:\n    a := 1\n    println a \342\200\256+ 1\nend\n'
gen tatweel_and_persian_digit_names 'func main:\n    \330\263\331\200\331\204\330\247\331\205 := 1\n    x\333\261 := 2\n    println x\333\261, \330\263\331\200\331\204\330\247\331\205\nend\n'
gen harakat_keyword 'func main:\n    x := 1\n    \330\247\332\257\331\216\330\261 x == 1:\n        println x\n    end\nend\n'
gen harakat_alone '\331\216\n'
gen harakat_three '\331\216\331\217\331\220\n'
gen harakat_name_in_func 'func main:\n    \331\216 := 1\n    println \331\216\nend\n'
gen tatweel_alone '\331\200\n'
gen zwnj_alone '\342\200\214\n'
gen combining_madda_alone '\331\223\n'
gen persian_digits_alone '\333\261\333\262\n'
gen arabic_decimal_sep_alone '\331\253\n'
gen invalid_utf8 'func main:\n    x := 1\377\376\n    println x\303\nend\n'
gen nul_byte 'func main:\n    x := 1\n\000    println x\nend\n'
gen unclosed_triple_quote 'func main:\n    s := """never closed\n    println s\nend\n'
gen unclosed_backtick 'func main:\n    s := `never closed\n    println s\nend\n'
gen text_block_no_indent_at_end 'func main:\n    s := ```\nend\n        ```\nx'
gen unclosed_paren 'func main:\n    println (1\n    x := 2\n    println x\nend\n\nfunc other():\n    ret 1\nend\n'
gen unclosed_bracket 'func main:\n    v := [1, 2\n    println v\nend\n'
gen missing_end 'func main:\n    if true:\n        println 1\nend\n'
gen layout_stray_quote_decl 'page:\n    \342\200\235 n := 0\nend\n'
gen layout_stray_quote_in_decl_name 'page:\n    x \342\200\235 := 0\nend\n'
gen component_stray_quote_decl 'component Other:\n  \342\200\235  n := 0\n    p   paragraph:\n        id = "other"\n    end\nend\n\npage:\n    title = "x"\nend\n'
back=$(for i in 1 2 3 4 5 6 7 8 9; do printf '    pub r%s: A\\n' "$i"; done)
gen mutually_recursive_structs "struct A:\n    pub front: B\nend\nstruct B:\n${back}end\nstruct C:\n    pub b: B\nend\nfunc main:\nend\n"
gen zero_of_recursive_struct 'struct P:\n    pub inner: P\nend\n\nstruct Box<V>:\n    pub x: int = 0\n    pub func zero(): V:\n        ret V {}\n    end\nend\n\nfunc main:\n    println (Box {} as Box<P>).zero()\nend\n'
gen zero_of_recursive_generic_struct 'struct G<T>:\n    pub inner: G<T>\nend\n\nstruct Box<V>:\n    pub x: int = 0\n    pub func zero(): V:\n        ret V {}\n    end\nend\n\nfunc main:\n    println (Box {} as Box<G<int>>).zero()\nend\n'

echo "fuzz: regress"
for f in "$W"/regress/*.salam; do
    check_case "$(basename "$f" .salam)"
done

echo "fuzz: scaling"
python3 -I "$ROOT/tools/fuzz/frontfuzz.py" "$SALAM_BIN" --scale "$SCALE_MAX" || {
    echo "FAIL  scaling"
    status=1
}

echo "fuzz: mutate for ${SECONDS_TOTAL}s"
python3 -I "$ROOT/tools/fuzz/frontfuzz.py" "$SALAM_BIN" --seconds "$SECONDS_TOTAL" --seed "$SEED" --jobs "$JOBS" \
    ${KEEP:+--keep "$KEEP"} --corpus "$ROOT/tests/en" "$ROOT/tests/fa" "$ROOT/tests/conformance" || status=1

if [ "$DIFF_COUNT" -gt 0 ]; then
    echo "fuzz: differ $DIFF_COUNT programs"
    (cd "$W" && "$SALAM_BIN" run "$ROOT/tools/fuzz/salamfuzz.salam" --log-level=error -- \
        "$SALAM_BIN" --count "$DIFF_COUNT" --seed "$SEED" ${KEEP:+--keep "$KEEP"}) || status=1
fi

[ "$status" -eq 0 ] && echo "fuzz: clean" || echo "fuzz: failures"
exit "$status"
