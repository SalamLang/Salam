#!/bin/sh

set -u

case "$0" in /* | [A-Za-z]:*) SELF="$0" ;; *) SELF="$(pwd)/$0" ;; esac
TOOLS_DIR=$(dirname "$SELF")
TAB=$(printf '\t')

file_flags() {
    grep -E '^[[:space:]]*//[[:space:]]*(FLAGS|پرچم):[[:space:]]' "$1" 2>/dev/null | head -1 | sed -E 's#^[[:space:]]*//[[:space:]]*(FLAGS|پرچم):[[:space:]]*##' | tr -d '\r'
}

directive() {
    grep -E "^[[:space:]]*//[[:space:]]*($2): " "$1" 2>/dev/null | sed -E "s#^[[:space:]]*//[[:space:]]*($2): ##" | tr -d '\r'
}

if [ "${1:-}" = "--worker" ]; then
    cd "$TOOLS_DIR/../.." || exit 1
    line="${2:-}"
    [ -n "$line" ] || exit 0
    oIFS=$IFS
    IFS=$TAB
    set -f
    # shellcheck disable=SC2086
    set -- $line
    set +f
    IFS=$oIFS
    [ "$#" -ge 6 ] || exit 0
    kind="$1"
    label="$2"
    f="$3"
    lang="$4"
    exp="$5"
    extra="$6"
    [ "$extra" = "-" ] && extra=""
    TOTAL="${TOTAL:-0}"
    jobid=$(printf '%s' "$label" | tr '/ .' '___')
    case "$f" in /* | [A-Za-z]:* | "") fabs="$f" ;; *) fabs="$(pwd)/$f" ;; esac
    case "$exp" in /* | [A-Za-z]:* | "" | -) expabs="$exp" ;; *) expabs="$(pwd)/$exp" ;; esac

    tmo() {
        if command -v timeout >/dev/null 2>&1; then timeout "$@"; else
            shift
            "$@"
        fi
    }
    wk_norm() {
        case "$1" in
        *'<meta name="generator" content="Salam/'*) printf '%s' "$1" | sed -E 's|(<meta name="generator" content="Salam/)[^"]*"|\1VERSION"|g' ;;
        *) printf '%s' "$1" ;;
        esac
    }
    wk_check() { # <expected-file> <got>
        want=$(tr -d '\r' <"$1")
        set -- "$1" "$(wk_norm "$2")"
        if [ "$2" = "$want" ]; then
            echo "PASS $label"
        else
            echo "FAIL $label"
            echo "  expected: $(printf '%s' "$want" | tr '\n' '|')"
            echo "  got:      $(printf '%s' "$2" | tr '\n' '|')"
        fi
    }
    wk_repl() {
        jobdir="$WORK/repljob_${jobid}_$$"
        mkdir -p "$jobdir"
        case "$fabs" in */page_*.in) rcmd=page ;; *) rcmd=cli ;; esac
        got=$( (cd "$jobdir" && tmo "${SALAM_TEST_TIMEOUT:-600}" "$SALAM_ABS" "$rcmd" --lang="$lang" --no-color --log-level=error <"$fabs" 2>&1) | tr -d '\r')
        [ "$rcmd" = page ] && got=$(printf '%s\n' "$got" | grep -vE '^(\*,::before|\[hidden\]|\[data-theme|:where|:root|body\{)')
        rm -rf "$jobdir"
        wk_check "$expabs" "$got"
    }

    chk_errors() { # <stderr-file> -> error lines, sorted and without timestamps
        sed -nE 's/^\[[^]]*\]\[DRIVER\]\[ERROR\] (.*)$/\1/p; /^(error|خطا)/p' "$1" | grep -vE '^(build aborted|ساخت متوقف)' | LC_ALL=C sort -u
    }
    wk_checkcmd() {
        jobdir="$WORK/chkjob_${jobid}_$$"
        mkdir -p "$jobdir"
        cp -R "$fabs/." "$jobdir/"
        entry=main.salam
        [ -f "$jobdir/ENTRY" ] && entry=$(tr -d '\r\n' <"$jobdir/ENTRY")
        cflags=$(file_flags "$jobdir/$entry")
        (cd "$jobdir" && "$SALAM_ABS" check "$entry" --backend=c --no-color --lang="$lang" $cflags) >"$jobdir/c.out" 2>"$jobdir/c.err"
        crc=$?
        (cd "$jobdir" && "$SALAM_ABS" check "$entry" --backend=c --error-format=json --lang="$lang" $cflags) >/dev/null 2>"$jobdir/j.err"
        jrc=$?
        got="exit $crc"
        cerrs=$(chk_errors "$jobdir/c.err")
        [ -z "$cerrs" ] || got="$got
$cerrs"
        case " $cflags " in
            *" --memory "*) got="$got
$(tr -d '\r' <"$jobdir/c.out")" ;;
        esac
        cfail=""
        jerrs=$(grep -c '"level":"error"' "$jobdir/j.err")
        if grep -q '\]\[CODEGEN\]\[ERROR\]' "$jobdir/c.err"; then
            cfail="a code generation error without a position"
        elif [ "$jrc" != "$crc" ]; then
            cfail="json mode exits $jrc, plain mode $crc"
        elif [ "$crc" = 0 ] && [ "$jerrs" != 0 ]; then
            cfail="exit 0 with $jerrs errors in json"
        elif [ "$crc" != 0 ] && [ "$jerrs" = 0 ]; then
            cfail="exit $crc with no error in json"
        elif [ ! -f "$jobdir/CHECK_ONLY" ]; then
            (cd "$jobdir" && "$SALAM_ABS" build "$entry" --backend=c --output="$jobdir/a.exe" --no-color --log-level=error --lang="$lang" $cflags) >"$jobdir/b.out" 2>"$jobdir/b.err"
            brc=$?
            if [ "$(chk_errors "$jobdir/b.err")" != "$(chk_errors "$jobdir/c.err")" ]; then
                cfail="build reports other errors: $(chk_errors "$jobdir/b.err" | tr '\n' '|')"
            elif { [ "$brc" = 0 ] && [ "$crc" != 0 ]; } || { [ "$brc" != 0 ] && [ "$crc" = 0 ]; }; then
                cfail="check exits $crc, build $brc"
            fi
        fi
        rm -rf "$jobdir"
        if [ -n "$cfail" ]; then
            echo "FAIL $label ($cfail)"
        else
            wk_check "$expabs" "$got"
        fi
    }

    wk_checkfix() {
        jobdir="$WORK/chkfixjob_${jobid}_$$"
        mkdir -p "$jobdir"
        name=$(basename "$fabs")
        cp "$fabs" "$jobdir/$name"
        log=$( (cd "$jobdir" && "$SALAM_ABS" check "$name" --fix --no-color --log-level=error --lang="$lang" 2>/dev/null) | tr -d '\r')
        golden="${fabs%.salam}.fixed"
        if [ ! -f "$golden" ]; then
            echo "FAIL $label (missing ${golden##*/})"
        elif [ "$(tr -d '\r' <"$jobdir/$name")" != "$(tr -d '\r' <"$golden")" ]; then
            echo "FAIL $label (rewritten file differs from ${golden##*/})"
            diff "$golden" "$jobdir/$name" | head -20 | sed 's/^/  /'
        else
            wk_check "$expabs" "$log"
        fi
        rm -rf "$jobdir"
    }

    wk_project() {
        jobdir="$WORK/projjob_${jobid}_$$"
        mkdir -p "$jobdir"
        cp -R "$fabs" "$jobdir/app"
        pkgdir="$(pwd)/tests/fixtures/pkgcache"
        got=$( (cd "$jobdir/app" && SALAM_PKG="$pkgdir" tmo "${SALAM_TEST_TIMEOUT:-600}" "$SALAM_ABS" run --lang="$lang" --no-color --log-level=error 2>&1) | tr -d '\r')
        rm -rf "$jobdir"
        wk_check "$expabs" "$got"
    }

    wk_apifix() {
        jobdir="$WORK/apifixjob_${jobid}_$$"
        mkdir -p "$jobdir/app"
        cp -R "$fabs/." "$jobdir/app/"
        first=$( (cd "$jobdir/app" && "$SALAM_ABS" fix --structure --no-color --lang="$lang") 2>&1 | tr -d '\r')
        again=$( (cd "$jobdir/app" && "$SALAM_ABS" fix --structure --no-color --lang="$lang") 2>&1 | tr -d '\r')
        if ! (cd "$jobdir/app" && "$SALAM_ABS" check . --no-color --lang="$lang") >"$jobdir/check.log" 2>&1; then
            echo "FAIL $label (salam check fails after the fix)"
            head -12 "$jobdir/check.log" | sed 's/^/  /'
            rm -rf "$jobdir"
            return
        fi
        files=$(cd "$jobdir/app" && find . -type f | LC_ALL=C sort | while IFS= read -r p; do
            printf '== %s\n' "${p#./}"
            cat "$p"
        done)
        rm -rf "$jobdir"
        wk_check "$expabs" "$(printf '%s\n--- again\n%s\n%s' "$first" "$again" "$files")"
    }

    wk_api() {
        jobdir="$WORK/apijob_${jobid}_$$"
        mkdir -p "$jobdir"
        cp -R "$fabs/." "$jobdir/"
        if [ "$exp" != - ]; then
            got=$( (cd "$jobdir" && "$SALAM_ABS" routes --no-color --lang="$lang") 2>&1 | tr -d '\r')
            if [ -d std/net/api ] && ! (cd "$jobdir" && "$SALAM_ABS" check . --no-color --lang="$lang") >"$jobdir/check.log" 2>&1; then
                echo "FAIL $label (salam check fails)"
                head -12 "$jobdir/check.log" | sed 's/^/  /'
                rm -rf "$jobdir"
                return
            fi
            if [ -f "${fabs}.use.salam" ]; then
                usedir="$jobdir.use"
                mkdir -p "$usedir"
                cp "${fabs}.use.salam" "$usedir/use.salam"
                if ! (cd "$jobdir" && "$SALAM_ABS" check . --no-color --lang="$lang" --client=salam:"$usedir/client" --client=ts:"$usedir/ts") >"$jobdir/client.log" 2>&1 ||
                    ! (cd "$usedir" && "$SALAM_ABS" check use.salam --no-color --lang="$lang") >>"$jobdir/client.log" 2>&1 ||
                    { command -v tsc >/dev/null 2>&1 && ! (cd "$usedir/ts" && tsc --noEmit --strict --target es2022 --module esnext client.ts) >>"$jobdir/client.log" 2>&1; }; then
                    echo "FAIL $label (the generated client does not compile)"
                    head -12 "$jobdir/client.log" | sed 's/^/  /'
                    rm -rf "$jobdir" "$usedir"
                    return
                fi
                bad=$( (cd "$jobdir" && "$SALAM_ABS" check . --no-color --lang="$lang" --client=bogus) 2>&1) && bad=""
                rm -rf "$usedir"
                case "$bad" in
                *bogus*salam:DIR* | *salam:DIR*bogus*) ;;
                *)
                    echo "FAIL $label (--client=bogus is not refused with its message)"
                    rm -rf "$jobdir"
                    return
                    ;;
                esac
            fi
            plain=$( (cd "$jobdir" && "$SALAM_ABS" routes --no-color) 2>&1 | tr -d '\r')
            if [ "$plain" != "$got" ]; then
                echo "FAIL $label (salam routes without --lang differs)"
                printf '%s\n' "$plain" | head -12 | sed 's/^/  /'
                rm -rf "$jobdir"
                return
            fi
            rm -rf "$jobdir"
            wk_check "$expabs" "$got"
            return
        fi
        acode=$(directive "$jobdir/main.salam" 'EXPECT|انتظار|توقع' | head -1 | cut -d' ' -f1)
        out=$( (
            cd "$jobdir" && "$SALAM_ABS" check main.salam --no-color --lang="$lang" 2>&1
            echo "salam-check-rc=$?"
        ) | tr -d '\r')
        arc=$(printf '%s\n' "$out" | sed -n 's/^salam-check-rc=//p' | tail -1)
        afail=""
        msgs=$(directive "$jobdir/main.salam" 'EXPECT-MSG|انتظار پیام')
        while IFS= read -r want_msg; do
            [ -n "$want_msg" ] || continue
            printf '%s\n' "$out" | grep -qF -- "$want_msg" || afail="want message '$want_msg'"
        done <<EOF_AMSGS
$msgs
EOF_AMSGS
        acode_fa=$(printf '%s' "${acode#?}" | sed 's/0/۰/g; s/1/۱/g; s/2/۲/g; s/3/۳/g; s/4/۴/g; s/5/۵/g; s/6/۶/g; s/7/۷/g; s/8/۸/g; s/9/۹/g')
        printf '%s\n' "$out" | grep -qF -e "$acode" -e "خطا$acode_fa" -e "هشدار$acode_fa" || afail="want $acode"
        if [ "${acode#W}" != "$acode" ]; then
            [ "$arc" = 0 ] || afail="salam check failed on the warning $acode"
        else
            (cd "$jobdir" && "$SALAM_ABS" routes --no-color --lang="$lang") >/dev/null 2>&1 && afail="salam routes exited 0 despite $acode"
        fi
        rm -rf "$jobdir"
        if [ -z "$acode" ]; then
            echo "FAIL $label (no // EXPECT: line in main.salam)"
        elif [ -n "$afail" ]; then
            echo "FAIL $label ($afail)"
            printf '%s\n' "$out" | head -8 | sed 's/^/  /'
        else
            echo "PASS $label ($acode)"
        fi
    }

    wk_lib() {
        name=$(basename "$fabs")
        jobdir="$WORK/libjob_${jobid}_$$"
        mkdir -p "$jobdir"
        cp -R "$fabs" "$jobdir/$name"
        buildlog="$jobdir/build.log"
        got=""
        for kind in shared static; do
            (cd "$jobdir/$name" && "$SALAM_ABS" build --lib="$kind" --no-color --log-level=error) >"$buildlog" 2>&1
            if [ "$kind" = shared ]; then
                cc "${fabs}.c" -I"$jobdir/$name" -L"$jobdir/$name" -l"$name" -Wl,-rpath,"$jobdir/$name" -o "$jobdir/host_$kind" >>"$buildlog" 2>&1
            else
                cc "${fabs}.c" -I"$jobdir/$name" "$jobdir/$name/lib$name.a" -lm -o "$jobdir/host_$kind" >>"$buildlog" 2>&1
            fi
            if [ ! -x "$jobdir/host_$kind" ]; then
                echo "FAIL $label ($kind library does not build or link)"
                sed 's/^/  /' "$buildlog" 2>/dev/null | head -20
                rm -rf "$jobdir"
                return
            fi
            out=$(tmo "${SALAM_TEST_TIMEOUT:-20}" "$jobdir/host_$kind" </dev/null 2>&1 | tr -d '\r')
            if [ "$kind" = shared ]; then got=$out; elif [ "$out" != "$got" ]; then got="static differs: $out"; fi
        done
        if [ -f "${fabs}.h" ] && ! diff -u "${fabs}.h" "$jobdir/$name/$name.h" >"$jobdir/h.diff" 2>&1; then
            echo "FAIL $label (generated $name.h differs)"
            sed 's/^/  /' "$jobdir/h.diff" | head -20
            rm -rf "$jobdir"
            return
        fi
        rm -rf "$jobdir"
        wk_check "$expabs" "$got"
    }

    wk_script() {
        got=$(SALAM_TEST_LANG="$lang" tmo "${SALAM_TEST_TIMEOUT:-900}" sh "$fabs" "$SALAM_ABS" 2>&1 | tr -d '\r')
        wk_check "$expabs" "$got"
    }

    wk_init() {
        name=$(basename "$f" .out)
        jobdir="$WORK/initjob_${jobid}_$$"
        mkdir -p "$jobdir"
        buildlog="$jobdir/build.log"
        case "$name" in
        cli) flags="--type=cli --platforms=all" ;;
        clidb) flags="--type=cli --db=sqlite --platforms=all" ;;
        http) flags="--type=http --platforms=linux,macos,windows" ;;
        api) flags="--type=api --platforms=linux,macos,windows" ;;
        apirpc) flags="--type=api --rpc --platforms=linux,macos,windows" ;;
        apidb) flags="--type=api --db=sqlite --platforms=linux,macos,windows" ;;
        static) flags="--type=dsl --platforms=web,linux --web=static --design=shadcn" ;;
        spa) flags="--type=dsl --platforms=web,android --web=spa --design=shadcn" ;;
        ssr) flags="--type=dsl --platforms=web --web=ssr --design=none" ;;
        fullstack) flags="--type=fullstack --design=shadcn" ;;
        fullssr) flags="--type=fullstack --web=ssr" ;;
        fulldb) flags="--type=fullstack --db=sqlite" ;;
        *) flags="" ;;
        esac
        (cd "$jobdir" && "$SALAM_ABS" init proj $flags --name=demo --description="a demo" --lang="$lang" --no-color) >"$buildlog" 2>&1 </dev/null
        proj="$jobdir/proj"
        case "$name" in
        full*) needs="salam.toml README.md .gitignore compose.yaml api/main.salam api/salam.toml web/main.salam web/salam.toml web/pages/users.salam web/Dockerfile" ;;
        *) needs="salam.toml README.md .gitignore main.salam" ;;
        esac
        for need in $needs; do
            if [ ! -f "$proj/$need" ]; then
                echo "FAIL $label (init wrote no $need)"
                sed 's/^/  /' "$buildlog" | head -20
                rm -rf "$jobdir"
                return
            fi
        done
        case "$name" in
        api | apirpc | apidb)
            for need in Dockerfile compose.yaml .dockerignore fly.toml deploy/api.service; do
                if [ ! -f "$proj/$need" ]; then
                    echo "FAIL $label (init wrote no $need)"
                    rm -rf "$jobdir"
                    return
                fi
            done
            if ! grep -q 'HOST=0.0.0.0' "$proj/Dockerfile" || ! grep -q 'SALAM_PKG=' "$proj/Dockerfile" || ! grep -q 'docker compose up' "$proj/README.md"; then
                echo "FAIL $label (Dockerfile does not bind 0.0.0.0 or set SALAM_PKG, or README does not name docker compose)"
                rm -rf "$jobdir"
                return
            fi
            ;;
        esac
        mkdir -p "$jobdir/kept/.git"
        : >"$jobdir/kept/readme.txt"
        : >"$jobdir/kept/LICENSE"
        : >"$jobdir/kept/.gitignore"
        : >"$jobdir/kept/.DS_Store"
        (cd "$jobdir/kept" && "$SALAM_ABS" init $flags --name=demo --lang="$lang" --no-color) >>"$buildlog" 2>&1 </dev/null
        if [ ! -f "$jobdir/kept/salam.toml" ] || [ -e "$jobdir/kept/demo" ]; then
            echo "FAIL $label (init did not use a folder holding only ignored files)"
            sed 's/^/  /' "$buildlog" | head -20
            rm -rf "$jobdir"
            return
        fi
        mkdir -p "$jobdir/used/.config"
        (cd "$jobdir/used" && "$SALAM_ABS" init $flags --name=demo --lang="$lang" --no-color) >>"$buildlog" 2>&1 </dev/null
        if [ ! -f "$jobdir/used/demo/salam.toml" ] || [ -e "$jobdir/used/salam.toml" ]; then
            echo "FAIL $label (init did not use a subfolder of a non-empty folder)"
            sed 's/^/  /' "$buildlog" | head -20
            rm -rf "$jobdir"
            return
        fi
        if ! grep -q 'description = "a demo"' "$proj/salam.toml"; then
            echo "FAIL $label (salam.toml has no description)"
            rm -rf "$jobdir"
            return
        fi
        case "$name" in
        cli | clidb)
            (cd "$proj" && "$SALAM_ABS" build --output="$jobdir/a.exe" --no-color) >>"$buildlog" 2>&1
            [ -x "$jobdir/a.exe" ] && (cd "$proj" && "$SALAM_ABS" test --no-color) >>"$buildlog" 2>&1
            ok=$?
            ;;
        http | api | apirpc | apidb)
            if [ -d std/net/api ] && [ "$name" != http ]; then
                (cd "$proj" && "$SALAM_ABS" check . --no-color) >"$jobdir/check.log" 2>&1
                ok=$?
                cat "$jobdir/check.log" >>"$buildlog"
                if grep -qE 'W3(6[0-9]|7[0-3])|هشدار۳۶|هشدار۳۷(۰|۱|۲|۳)' "$jobdir/check.log"; then
                    grep -E 'W3(6[0-9]|7[0-3])|هشدار۳۶|هشدار۳۷(۰|۱|۲|۳)' "$jobdir/check.log" >"$buildlog"
                    ok=1
                fi
                [ "$ok" = 0 ] && { (cd "$proj" && "$SALAM_ABS" test --no-color) >>"$buildlog" 2>&1 || ok=1; }
                if [ "$ok" = 0 ] && [ "$HOST_OS" = linux ]; then
                    (cd "$proj" && "$SALAM_ABS" build --output="$jobdir/api.exe" --no-color) >>"$buildlog" 2>&1
                    ok=$?
                    [ "$ok" = 0 ] && [ -x "$jobdir/api.exe" ] || ok=1
                fi
            elif [ -d std/net/api ]; then
                (cd "$proj" && "$SALAM_ABS" check main.salam --no-color) >>"$buildlog" 2>&1
                ok=$?
            else
                (cd "$proj" && "$SALAM_ABS" routes --no-color) >>"$buildlog" 2>&1
                ok=$?
            fi
            [ "$ok" = 0 ] && grep -q '^type = "api"' "$proj/salam.toml" && [ -d "$proj/routes" ] || ok=1
            ;;
        full*)
            (cd "$proj" && "$SALAM_ABS" check --no-color) >>"$buildlog" 2>&1
            ok=$?
            [ "$ok" = 0 ] && { (cd "$proj" && "$SALAM_ABS" test --no-color) >>"$buildlog" 2>&1 || ok=1; }
            if [ "$ok" = 0 ] && [ "$HOST_OS" = linux ]; then
                (cd "$proj" && "$SALAM_ABS" build --no-color) >>"$buildlog" 2>&1
                ok=$?
                case "$name" in
                fullssr) [ -x "$proj/web/dist/server" ] || ok=1 ;;
                *) [ -f "$proj/web/dist/index.html" ] || ok=1 ;;
                esac
            fi
            (cd "$proj" && "$SALAM_ABS" build --platform=web --no-color) >>"$buildlog" 2>&1 && ok=1
            ;;
        modes)
            ok=0
            for m in static spa ssr; do
                (cd "$jobdir" && "$SALAM_ABS" init "m_$m" --type=dsl --platforms=web --web="$m" --name=demo --lang="$lang" --no-color) >>"$buildlog" 2>&1 </dev/null || ok=1
            done
            for m in spa ssr; do
                diff -r -x salam.toml -x README.md -x server -x hello.salam "$jobdir/m_static" "$jobdir/m_$m" >>"$buildlog" 2>&1 || ok=1
            done
            for m in spa static; do
                sed "s/^web = .*/web = \"$m\"/" "$jobdir/m_spa/salam.toml" >"$jobdir/m_spa/salam.toml.new" && mv "$jobdir/m_spa/salam.toml.new" "$jobdir/m_spa/salam.toml"
                [ "$ok" = 0 ] && (cd "$jobdir/m_spa" && "$SALAM_ABS" build --platform=web --no-color --log-level=error) >>"$buildlog" 2>&1 || ok=1
                [ -f "$jobdir/m_spa/index.html" ] || ok=1
                rm -f "$jobdir/m_spa/index.html"
            done
            ;;
        ssr)
            if [ "$HOST_OS" = linux ]; then
                (cd "$proj" && "$SALAM_ABS" build --no-color) >>"$buildlog" 2>&1
                ok=$?
                [ "$ok" = 0 ] && [ -x "$proj/dist/server" ] || ok=1
            else
                (cd "$proj" && "$SALAM_ABS" check main.salam --no-color) >>"$buildlog" 2>&1
                ok=$?
            fi
            ;;
        *)
            (cd "$proj" && "$SALAM_ABS" build --platform=web --no-color) >>"$buildlog" 2>&1
            ok=$?
            [ "$ok" = 0 ] && [ -f "$proj/index.html" ] || ok=1
            ;;
        esac
        warned='W[0-9]{3}|هشدار[۰-۹]{3}|\[WARN\]|warning\['
        if [ "$ok" = 0 ] && [ "$name" != modes ]; then
            if grep -qE "$warned" "$buildlog"; then
                echo "FAIL $label (the generated project has warnings)"
                grep -E "$warned" "$buildlog" | head -20 | sed 's/^/  /'
                rm -rf "$jobdir"
                return
            fi
            if ! "$SALAM_ABS" format --check "$proj" >"$jobdir/format.log" 2>&1; then
                echo "FAIL $label (the generated project is not formatted)"
                sed 's/^/  /' "$jobdir/format.log" | head -20
                rm -rf "$jobdir"
                return
            fi
        fi
        if [ "$ok" != 0 ]; then
            echo "FAIL $label (generated project does not build)"
            sed 's/^/  /' "$buildlog" | head -20
            rm -rf "$jobdir"
            return
        fi
        rm -rf "$jobdir"
        wk_check "$expabs" "ok"
    }
    wk_new() {
        name=$(basename "$f" .out)
        jobdir="$WORK/newjob_${jobid}_$$"
        mkdir -p "$jobdir"
        buildlog="$jobdir/build.log"
        (cd "$jobdir" && "$SALAM_ABS" new "$name" --lang="$lang" --no-color) >"$buildlog" 2>&1
        (cd "$jobdir/$name" && "$SALAM_ABS" build --output="$jobdir/a.exe" --no-color --log-level=error) >>"$buildlog" 2>&1
        if [ ! -x "$jobdir/a.exe" ]; then
            echo "FAIL $label (generated project does not build)"
            sed 's/^/  /' "$buildlog" 2>/dev/null | head -20
            rm -rf "$jobdir"
            return
        fi
        got=$(tmo "${SALAM_TEST_TIMEOUT:-20}" "$jobdir/a.exe" </dev/null 2>&1 | tr -d '\r')
        if [ ! -f "$jobdir/$name/salam.toml" ]; then
            echo "FAIL $label (generated project has no salam.toml)"
            rm -rf "$jobdir"
            return
        fi
        mv "$jobdir/$name/main.salam" "$jobdir/$name/other.salam"
        if (cd "$jobdir/$name" && "$SALAM_ABS" build --output="$jobdir/b.exe" --no-color --log-level=error) >"$buildlog" 2>&1 ||
            ! grep -q 'main\.salam' "$buildlog"; then
            echo "FAIL $label (a project without main.salam must not build)"
            sed 's/^/  /' "$buildlog" 2>/dev/null | head -20
            rm -rf "$jobdir"
            return
        fi
        rm -rf "$jobdir"
        wk_check "$expabs" "$got"
    }

    wk_fmt() {
        name=$(basename "$f" .salam)
        jobdir="$WORK/fmtjob_${jobid}_$$"
        mkdir -p "$jobdir"
        cp "$f" "$jobdir/$name.salam"
        "$SALAM_ABS" format "$jobdir/$name.salam" --lang="$lang" --no-color --log-level=error >/dev/null 2>&1
        "$SALAM_ABS" format "$jobdir/$name.salam" --check --lang="$lang" --no-color --log-level=error >/dev/null 2>&1
        idem=$?
        golden=0
        if [ -f "${fabs%.salam}.golden" ] && ! cmp -s "$jobdir/$name.salam" "${fabs%.salam}.golden"; then
            golden=1
        fi
        exe="$jobdir/$name.exe"
        btry=1
        while [ ! -x "$exe" ] && [ "$btry" -le 2 ]; do
            [ "$btry" -gt 1 ] && sleep 1
            (cd "$jobdir" && "$SALAM_ABS" build "$jobdir/$name.salam" --output="$exe" --no-color --log-level=error --lang="$lang") >/dev/null 2>&1
            btry=$((btry + 1))
        done
        got=$([ -x "$exe" ] && "$exe" 2>&1 | tr -d '\r')

        cp "$f" "$jobdir/${name}_tab.salam"
        "$SALAM_ABS" format "$jobdir/${name}_tab.salam" --tabs --lang="$lang" --no-color --log-level=error >/dev/null 2>&1
        "$SALAM_ABS" format "$jobdir/${name}_tab.salam" --tabs --check --lang="$lang" --no-color --log-level=error >/dev/null 2>&1
        tabidem=$?
        hastab=1
        grep -q "$TAB" "$jobdir/${name}_tab.salam" && hastab=0
        texe="$jobdir/${name}_tab.exe"
        btry=1
        while [ ! -x "$texe" ] && [ "$btry" -le 2 ]; do
            [ "$btry" -gt 1 ] && sleep 1
            (cd "$jobdir" && "$SALAM_ABS" build "$jobdir/${name}_tab.salam" --output="$texe" --no-color --log-level=error --lang="$lang") >/dev/null 2>&1
            btry=$((btry + 1))
        done
        gottab=$([ -x "$texe" ] && "$texe" 2>&1 | tr -d '\r')

        want=$(tr -d '\r' <"$expabs")
        if [ "$idem" -eq 0 ] && [ "$golden" -eq 0 ] && [ "$got" = "$want" ] &&
            [ "$tabidem" -eq 0 ] && [ "$hastab" -eq 0 ] && [ "$gottab" = "$want" ]; then
            echo "PASS $label"
        else
            echo "FAIL $label (idempotent=$idem golden=$golden tab-idem=$tabidem has-tab=$hastab)"
            echo "  got: $(printf '%s' "$got" | tr '\n' '|')"
            echo "  tab: $(printf '%s' "$gottab" | tr '\n' '|')"
        fi
        rm -rf "$jobdir"
    }
    wk_expect() {
        case "$label" in
        port/*) exp_tmo="${SALAM_TEST_TIMEOUT:-300}" ;;
        *) exp_tmo="${SALAM_TEST_TIMEOUT:-20}" ;;
        esac
        jobdir="$WORK/exjob_${jobid}_$$"
        mkdir -p "$jobdir"
        exe="$jobdir/a.exe"
        buildlog="$jobdir/build.log"
        btry=1
        while [ ! -x "$exe" ] && [ "$btry" -le 3 ]; do
            [ "$btry" -gt 1 ] && sleep "$btry"
            # shellcheck disable=SC2046
            (cd "$jobdir" && "$SALAM_ABS" build "$fabs" --output="$exe" --no-color --log-level=error --lang="$lang" $(file_flags "$fabs")) >"$buildlog" 2>&1
            btry=$((btry + 1))
        done
        produced=0
        if [ -x "$exe" ]; then
            produced=1
            mkdir -p "$jobdir/tmp"
            got=$(TMPDIR="$jobdir/tmp" tmo "$exp_tmo" "$exe" </dev/null 2>&1 | tr -d '\r')
        else
            html="$jobdir/a.html"
            wtry=1
            while [ ! -f "$html" ] && [ "$wtry" -le 3 ]; do
                [ "$wtry" -gt 1 ] && sleep "$wtry"
                (cd "$jobdir" && "$SALAM_ABS" build "$fabs" --platform=web --output="$html" --no-color --log-level=error --lang="$lang") >"$buildlog" 2>&1
                wtry=$((wtry + 1))
            done
            if [ -f "$html" ]; then
                produced=1
                got=$(tr -d '\r' <"$html")
            else
                got=""
            fi
        fi
        if [ "$produced" -eq 0 ]; then
            echo "FAIL $label (build failed)"
            sed 's/^/  /' "$buildlog" 2>/dev/null | head -20
            rm -rf "$jobdir"
            return
        fi
        rm -rf "$jobdir"
        got=$(wk_norm "$got")
        ok=1
        missing=""
        while IFS= read -r l || [ -n "$l" ]; do
            [ -z "$l" ] && continue
            case "$got" in
            *"$l"*) ;;
            *)
                ok=0
                if [ -z "$missing" ]; then
                    missing="$l"
                else
                    missing="$missing | $l"
                fi
                ;;
            esac
        done <"$expabs"
        if [ "$ok" -eq 1 ]; then
            echo "PASS $label"
        else
            echo "FAIL $label (missing expected: $missing)"
        fi
    }
    wk_ssrbuild() {
        jobdir="$WORK/ssrjob_${jobid}_$$"
        mkdir -p "$jobdir"
        psrc="$(dirname "$fabs")"
        if (cd "$jobdir" && "$SALAM_ABS" build "$psrc" --platform=web --ssr="$jobdir/dist" --no-color --log-level=error --lang="$lang") >"$jobdir/build.log" 2>&1 && [ -x "$jobdir/dist/server" ]; then
            echo "PASS $label (ssr build)"
        else
            echo "FAIL $label (ssr build failed)"
            sed 's/^/  /' "$jobdir/build.log" 2>/dev/null | head -20
        fi
        rm -rf "$jobdir"
    }
    wk_buildonly() {
        jobdir="$WORK/bojob_${jobid}_$$"
        mkdir -p "$jobdir"
        exe="$jobdir/a.exe"
        buildlog="$jobdir/build.log"
        btry=1
        while [ ! -x "$exe" ] && [ "$btry" -le 3 ]; do
            [ "$btry" -gt 1 ] && sleep "$btry"
            # shellcheck disable=SC2046
            (cd "$jobdir" && "$SALAM_ABS" build "$fabs" --output="$exe" --no-color --log-level=error --lang="$lang" $(file_flags "$fabs")) >"$buildlog" 2>&1
            btry=$((btry + 1))
        done
        if [ -x "$exe" ]; then
            echo "PASS $label (build)"
        else
            echo "FAIL $label (build failed)"
            sed 's/^/  /' "$buildlog" 2>/dev/null | head -20
        fi
        rm -rf "$jobdir"
    }
    wk_jsbuildonly() {
        jobdir="$WORK/jsbojob_${jobid}_$$"
        mkdir -p "$jobdir"
        out="$jobdir/a.js"
        buildlog="$jobdir/build.log"
        # shellcheck disable=SC2046
        (cd "$jobdir" && "$SALAM_ABS" build "$fabs" --platform=js --output="$out" --no-color --log-level=error --lang="$lang" $(file_flags "$fabs")) >"$buildlog" 2>&1
        if [ -s "$out" ]; then
            echo "PASS $label (js build)"
        else
            echo "FAIL $label (js build failed)"
            sed 's/^/  /' "$buildlog" 2>/dev/null | head -20
        fi
        rm -rf "$jobdir"
    }
    wk_cross() {
        target="${extra%%:*}"
        runner="${extra#*:}"
        outbin="$WORK/cross_${jobid}_$$"
        case "$target" in *windows*) outbin="$outbin.exe" ;; esac
        crosslog="$WORK/cross_${jobid}_$$.log"
        if ! "$SALAM_ABS" build "$f" --output="$outbin" --no-color --log-level=info \
            --lang="$lang" --target="$target" >"$crosslog" 2>&1; then
            echo "SKIP $label (cross build unavailable for $target - no embedded static libs, or self-hosted/non-flagship salam)"
            rm -f "$crosslog"
            return
        fi
        if [ -z "$runner" ]; then
            hostos=$(uname -s 2>/dev/null || echo unknown)
            native=1
            case "$hostos" in
            MINGW* | MSYS* | CYGWIN*) case "$target" in *windows*) ;; *) native=0 ;; esac ;;
            Linux) case "$target" in *linux*) ;; *) native=0 ;; esac ;;
            Darwin) case "$target" in *darwin* | *apple* | *macos*) ;; *) native=0 ;; esac ;;
            esac
            if [ "$native" -eq 0 ]; then
                echo "SKIP $label (build OK; a $hostos host cannot run a $target binary and no emulator is configured for it)"
                rm -f "$outbin" "$crosslog"
                return
            fi
        fi
        if [ -n "$runner" ] && ! command -v "$runner" >/dev/null 2>&1; then
            alt="${runner%-static}"
            if [ "$alt" != "$runner" ] && command -v "$alt" >/dev/null 2>&1; then
                runner="$alt"
            else
                echo "SKIP $label (build OK; no $runner on this host to run the $target binary)"
                rm -f "$outbin" "$crosslog"
                return
            fi
        fi
        got=$($runner "$outbin" 2>&1 | tr -d '\r')
        case "$got" in
        *"Error loading shared library"* | *"error while loading shared libraries"* | \
            *"cannot open shared object file"*)
            if ! grep -q "static third-party libs" "$crosslog" 2>/dev/null; then
                missing_lib=$(printf '%s\n' "$got" | tr ' ' '\n' | grep '\.so' | sed 1q | tr -d ':')
                echo "SKIP $label (build OK; the $target binary wants ${missing_lib:-a shared library} at runtime - this salam carries no embedded static third-party libs for $target)"
                rm -f "$outbin" "$crosslog"
                return
            fi
            ;;
        esac
        wk_check "$expabs" "$got"
        rm -f "$outbin" "$crosslog"
    }
    wk_errors() {
        code=$(directive "$f" 'EXPECT|انتظار|توقع' | head -1 | cut -d' ' -f1)
        tflags=$(file_flags "$f")
        # shellcheck disable=SC2086
        out=$("$SALAM_ABS" inspect "$f" --emit-symbol --no-color --log-level=error --lang="$lang" $tflags 2>&1 >/dev/null)
        [ -z "${extra_out:-}" ] || out="$out
$extra_out"
        msg_missing=""
        msgs=$(directive "$f" 'EXPECT-MSG|انتظار پیام')
        if [ -n "$msgs" ]; then
            while IFS= read -r want_msg; do
                [ -n "$want_msg" ] || continue
                printf '%s\n' "$out" | grep -qF -- "$want_msg" || msg_missing="$want_msg"
            done <<EOF_MSGS
$msgs
EOF_MSGS
        fi
        msg_present=""
        nots=$(directive "$f" 'EXPECT-NOT|انتظار نه')
        if [ -n "$nots" ]; then
            while IFS= read -r bad_msg; do
                [ -n "$bad_msg" ] || continue
                printf '%s\n' "$out" | grep -qF -- "$bad_msg" && msg_present="$bad_msg"
            done <<EOF_NOTS
$nots
EOF_NOTS
        fi
        if [ -n "$code" ] && printf '%s\n' "$out" | grep -qF "$code" && [ -z "$msg_missing" ] && [ -z "$msg_present" ]; then
            echo "PASS $label ($code)"
        else
            if [ -n "$msg_present" ]; then
                echo "FAIL $label (unexpected '$msg_present')"
            elif [ -n "$msg_missing" ]; then
                echo "FAIL $label (want message '$msg_missing')"
            else
                echo "FAIL $label (want $code)"
            fi
            echo "  $out"
        fi
    }
    wk_lint() {
        largs=$(grep -oE '^// ARGS: .*' "$f" | head -1 | sed -E 's|^// ARGS: ||' | tr -d '\r')
        [ -n "$largs" ] || largs="--switch-lint=warn"
        # shellcheck disable=SC2086
        json=$("$SALAM_ABS" check "$f" $largs --error-format=json --lang="$lang" 2>&1 | tr -d '\r')
        # shellcheck disable=SC2086
        out=$("$SALAM_ABS" check "$f" $largs --no-color --log-level=warn --lang="$lang" 2>&1 | tr -d '\r')
        want_n=$(grep -oE '^// EXPECT-WARNINGS: [0-9]+' "$f" | head -1 | sed -E 's|^// EXPECT-WARNINGS: ||')
        want_fx=$(grep -oE '^// EXPECT-FIXES: [0-9]+' "$f" | head -1 | sed -E 's|^// EXPECT-FIXES: ||')
        lcode=$(grep -oE '^// EXPECT-CODE: [0-9]+' "$f" | head -1 | sed -E 's|^// EXPECT-CODE: ||')
        [ -n "$lcode" ] || lcode=145
        lcode_fa=$(printf '%s' "$lcode" | sed 's/0/۰/g; s/1/۱/g; s/2/۲/g; s/3/۳/g; s/4/۴/g; s/5/۵/g; s/6/۶/g; s/7/۷/g; s/8/۸/g; s/9/۹/g')
        lpat="\"code\":\"([WE]$lcode|[^\"]*$lcode_fa)\""
        got_n=$(printf '%s\n' "$json" | grep -cE "$lpat")
        got_fx=$(printf '%s\n' "$json" | grep -E "$lpat" | grep -c '"fixes":\[{')
        lfail=""
        stray=$(printf '%s\n' "$json" | grep '"level":"error"' | grep -vE "$lpat" | head -1)
        if [ -n "$stray" ]; then
            lfail="the program has its own error: $stray"
        elif [ -z "$want_n" ]; then
            lfail="missing // EXPECT-WARNINGS: N"
        elif [ "$got_n" != "$want_n" ]; then
            lfail="want $want_n W$lcode, got $got_n"
        elif [ -n "$want_fx" ] && [ "$got_fx" != "$want_fx" ]; then
            lfail="want $want_fx with a fix, got $got_fx"
        else
            msgs=$(grep -oE '^// EXPECT-MSG: .*' "$f" | sed -E 's|^// EXPECT-MSG: ||' | tr -d '\r')
            while IFS= read -r want_msg; do
                [ -n "$want_msg" ] || continue
                printf '%s\n' "$out" | grep -qF -- "$want_msg" || lfail="want message '$want_msg'"
            done <<EOF_LMSGS
$msgs
EOF_LMSGS
            nots=$(grep -oE '^// EXPECT-NOT: .*' "$f" | sed -E 's|^// EXPECT-NOT: ||' | tr -d '\r')
            while IFS= read -r bad_msg; do
                [ -n "$bad_msg" ] || continue
                if printf '%s\n' "$out" | grep -qF -- "$bad_msg"; then lfail="unexpected '$bad_msg'"; fi
            done <<EOF_LNOTS
$nots
EOF_LNOTS
        fi
        if [ -z "$lfail" ]; then
            echo "PASS $label ($got_n)"
        else
            echo "FAIL $label ($lfail)"
            echo "  $out"
        fi
    }
    lint_run() { # <source> <dir> -> program output on stdout, empty when it did not build
        lr_exe="$2/run.exe"
        rm -f "$lr_exe"
        (cd "$2" && "$SALAM_ABS" build "$1" --output="$lr_exe" --no-color --log-level=error --lang="$lang") >"$2/build.log" 2>&1
        [ -x "$lr_exe" ] || return 1
        tmo "${SALAM_TEST_TIMEOUT:-20}" "$lr_exe" </dev/null 2>&1 | tr -d '\r'
    }
    wk_lintfix() {
        jobdir="$WORK/lfjob_${jobid}_$$"
        mkdir -p "$jobdir"
        cp "$fabs" "$jobdir/orig.salam"
        cp "$fabs" "$jobdir/fixed.salam"
        lfail=""
        (cd "$jobdir" && "$SALAM_ABS" check fixed.salam --fix --switch-lint=fix --no-color --log-level=error --lang="$lang") >"$jobdir/fix.log" 2>&1
        golden="${fabs%.salam}.fixed"
        if [ ! -f "$golden" ]; then
            lfail="missing ${golden##*/}"
        elif [ "$(tr -d '\r' <"$jobdir/fixed.salam")" != "$(tr -d '\r' <"$golden")" ]; then
            lfail="rewritten file differs from ${golden##*/}"
            diff "$golden" "$jobdir/fixed.salam" | head -20 | sed 's/^/  /'
        else
            again=$(cd "$jobdir" && "$SALAM_ABS" check fixed.salam --switch-lint=warn --error-format=json --lang="$lang" 2>&1 | grep -cE '"code":"([WE]145|[^"]*۱۴۵)"')
            [ "$again" = 0 ] || lfail="$again W145 left after the rewrite"
        fi
        if [ -z "$lfail" ]; then
            got_orig=$(lint_run "$jobdir/orig.salam" "$jobdir") || got_orig="<build failed>"
            got_fixed=$(lint_run "$jobdir/fixed.salam" "$jobdir") || got_fixed="<build failed>"
            if [ "$got_orig" != "$got_fixed" ]; then
                lfail="output changed: before '$(printf '%s' "$got_orig" | tr '\n' '|')' after '$(printf '%s' "$got_fixed" | tr '\n' '|')'"
            elif [ -f "$expabs" ] && [ "$got_fixed" != "$(tr -d '\r' <"$expabs")" ]; then
                lfail="output is '$(printf '%s' "$got_fixed" | tr '\n' '|')', not the expected one"
            fi
        fi
        if [ -z "$lfail" ]; then echo "PASS $label"; else echo "FAIL $label ($lfail)"; fi
        rm -rf "$jobdir"
    }
    wk_uinative() {
        ujob="$WORK/ui_${jobid}_$$"
        mkdir -p "$ujob"
        (cd "$ujob" && "$SALAM_ABS" build "$fabs" --ui=native --output="$ujob/app" --no-color --log-level=error --lang="$lang") >"$ujob/build.log" 2>&1
        if [ -x "$ujob/app" ]; then
            TMPDIR="$ujob" TEMP="$ujob" TMP="$ujob" SALAM_WINDOW_BACKEND=headless SALAM_UI_SCRIPT="${fabs%.salam}.script" tmo 60 "$ujob/app" >"$ujob/run.out" 2>&1
            urc=$?
            got=$(tr -d '\r' <"$ujob/run.out")
            [ "$urc" = 124 ] && got="<timed out after 60 seconds> $got"
        else
            got="<build failed> $(head -5 "$ujob/build.log")"
        fi
        rm -rf "$ujob"
        wk_check "$expabs" "$got"
    }
    wk_page_errors() {
        lcode=$(directive "$f" 'EXPECT|انتظار|توقع' | head -1 | cut -d' ' -f1)
        ptflags=$(file_flags "$f")
        lfail=""
        extra_out=""
        case "$lcode" in
        E* | خطا*)
            html="$WORK/page_err_${jobid}_$$.html"
            rm -f "$html"
            # shellcheck disable=SC2086
            if extra_out=$("$SALAM_ABS" build "$f" --platform=web --inline --no-minify --output="$html" --no-color --log-level=error --lang="$lang" $ptflags 2>&1); then
                lfail="page build exited 0 despite $lcode"
            elif [ -e "$html" ]; then
                lfail="page build wrote output despite $lcode"
            fi
            rm -f "$html"
            ;;
        W*)
            html="$WORK/page_warn_${jobid}_$$.html"
            # shellcheck disable=SC2086
            extra_out=$("$SALAM_ABS" build "$f" --platform=web --inline --no-minify --output="$html" --no-color --log-level=warn --lang="$lang" $ptflags 2>&1)
            wrc=$?
            if grep -qE '^// BUILDS' "$f" && { [ "$wrc" != 0 ] || [ ! -s "$html" ]; }; then
                lfail="the page did not build, and $lcode is only a warning"
            fi
            rm -f "$html"
            ;;
        esac
        if [ -n "$lfail" ]; then
            echo "FAIL $label ($lfail)"
        else
            wk_errors
        fi
        extra_out=""
    }
    interp_flag() {
        if [ "${SALAM_VM:-}" = 0 ]; then
            echo --backend=tree
        else
            echo --backend=vm
        fi
    }

    run_worker() {
        case "$kind" in
        build)
            bflags=$(file_flags "$f")
            bx="${extra:+$extra }$bflags"
            # shellcheck disable=SC2086
            sh "$TOOLS_DIR/run-one-build.sh" "$SALAM_ABS" "$WORK" "$label" "$f" "$lang" "$exp" ${bx:--} 2>&1
            ;;
        js)
            # shellcheck disable=SC2046
            sh "$TOOLS_DIR/run-one-js.sh" "$SALAM_ABS" "$WORK" "$label" "$f" "$lang" "$exp" $(file_flags "$f") 2>&1
            ;;
        exec)
            owrap=$(file_flags "$f")
            # shellcheck disable=SC2086
            got=$("$SALAM_ABS" run "$f" "$(interp_flag)" $owrap --no-color --log-level=error --lang="$lang" 2>&1 | tr -d '\r' | sed -E 's/^\[[^]]*\]\[DRIVER\]\[ERROR\] //')
            wk_check "$expabs" "$got"
            ;;
        translate)
            other=en
            tflags=$(file_flags "$f")
            [ "$lang" = en ] && other=fa
            tdir="$WORK/tr_${jobid}_$$"
            mkdir -p "$tdir"
            tin=t.salam
            tlib="${f%.salam}_lib"
            trc=0
            if [ -d "$tlib" ]; then
                tin=$(basename "$f")
                tout=$("$SALAM_ABS" translate "$other" "$f" "$tlib" --lang="$lang" --output="$tdir" --no-color 2>&1) || trc=$?
            else
                tout=$("$SALAM_ABS" translate "$other" "$f" --lang="$lang" --output="$tdir/$tin" --no-color 2>&1) || trc=$?
            fi
            if grep -qE '^// TRANSLATE-PAGE' "$f"; then
                thtml="$tdir/t.html"
                got=$("$SALAM_ABS" build "$tdir/$tin" --platform=web --inline --no-minify --output="$thtml" --no-color --log-level=error --lang="$other" 2>&1 | tr -d '\r')
                tpat='animation: [^;}]+|@media [^{]*[^ {]|border:2px[^;}]+'
                tpat="$tpat|"'(cursor:not|justify-content:space|text-align:just|text-transform:upper|margin-inline-start:9|width:max)[^;}]*'
                tpat="$tpat|"'radial-gradient\([^)]*\)|<ol[^>]*>|<td[^>]*>|var __salam_hooks = [^;]*'
                [ -f "$thtml" ] && got=$(grep -oE "($tpat)" "$thtml" | grep -v 'no-preference')
            else
                # shellcheck disable=SC2086
                got=$("$SALAM_ABS" run "$tdir/$tin" "$(interp_flag)" $tflags --no-color --log-level=error --lang="$other" 2>&1 | tr -d '\r')
                case "$got" in
                *"'salam run'"*) got=$("$SALAM_ABS" run "$tdir/$tin" $tflags --no-color --log-level=error --lang="$other" 2>&1 | tr -d '\r') ;;
                esac
            fi
            rm -rf "$tdir"
            [ "$trc" = 0 ] || got="$tout"
            wk_check "$expabs" "$got"
            ;;
        errors)
            wk_errors
            ;;
        page_errors)
            wk_page_errors
            ;;
        page)
            html="$WORK/page_${jobid}_$$.html"
            buildlog="$WORK/page_${jobid}_$$.log"
            pflags=$(file_flags "$f")
            pmin=--no-minify
            grep -qE '^// MINIFIED' "$f" && pmin=
            prn=
            grep -qE '^// NO-RENAME' "$f" && prn=1
            # shellcheck disable=SC2086
            SALAM_NO_RENAME="$prn" "$SALAM_ABS" build "$f" --platform=web --inline $pmin --output="$html" --no-color --log-level=error --lang="$lang" $pflags >"$buildlog" 2>&1
            lmiss=""
            lbad=""
            lfirst=""
            if [ -f "$html" ]; then
                novel="$html.novel"
                if [ -z "$pmin" ]; then
                    : >"$novel"
                elif [ -f "$WORK/page_empty_$lang.html" ]; then
                    grep -vxFf "$WORK/page_empty_$lang.html" "$html" >"$novel"
                else
                    : >"$novel"
                    lmiss="(the empty baseline page failed to build)"
                fi
                while IFS= read -r want_txt; do
                    [ -n "$want_txt" ] || continue
                    [ -n "$lfirst" ] || lfirst="$want_txt"
                    grep -qF -- "$want_txt" "$novel" || lmiss="$want_txt"
                done <<EOF_LAYOUT
$(directive "$f" 'EXPECT|انتظار|توقع')
EOF_LAYOUT
                while IFS= read -r want_txt; do
                    [ -n "$want_txt" ] || continue
                    [ -n "$lfirst" ] || lfirst="$want_txt"
                    grep -qF -- "$want_txt" "$html" || lmiss="$want_txt"
                done <<EOF_LAYOUT_BASE
$(directive "$f" 'EXPECT-BASE|انتظار پایه')
EOF_LAYOUT_BASE
                rm -f "$novel"
                while IFS= read -r bad_txt; do
                    [ -n "$bad_txt" ] || continue
                    grep -qF -- "$bad_txt" "$html" && lbad="$bad_txt"
                done <<EOF_LAYOUT_NOT
$(directive "$f" 'EXPECT-NOT|انتظار نه')
EOF_LAYOUT_NOT
                while IFS= read -r want_txt; do
                    [ -n "$want_txt" ] || continue
                    grep -qF -- "$want_txt" "$buildlog" || lmiss="$want_txt"
                done <<EOF_LAYOUT_MSG
$(directive "$f" 'EXPECT-MSG|انتظار پیام')
EOF_LAYOUT_MSG
                while IFS= read -r bad_txt; do
                    [ -n "$bad_txt" ] || continue
                    grep -qF -- "$bad_txt" "$buildlog" && lbad="$bad_txt"
                done <<EOF_LAYOUT_MSG_NOT
$(directive "$f" 'EXPECT-MSG-NOT|انتظار پیام نه')
EOF_LAYOUT_MSG_NOT
            else
                lmiss="(no html produced)"
            fi
            if [ -z "$lmiss" ] && [ -z "$lbad" ]; then
                echo "PASS $label (has '$lfirst')"
            elif [ -n "$lbad" ]; then
                echo "FAIL $label (unwanted '$lbad')"
            else
                echo "FAIL $label (want '$lmiss')"
                sed 's/^/  /' "$buildlog" 2>/dev/null | head -20
            fi
            rm -f "$html" "$buildlog"
            ;;
        llvm)
            jobdir="$WORK/llvmjob_${jobid}_$$"
            mkdir -p "$jobdir"
            owrap=$(file_flags "$f")
            (
                cd "$jobdir" && "$SALAM_ABS" llvm "$fabs" --jit $owrap --no-color --log-level=error >"$jobdir/.stdout" 2>"$jobdir/.stderr"
                echo "$?" >"$jobdir/.rc"
            )
            got=$(tr -d '\r' <"$jobdir/.stdout")
            rc=$(cat "$jobdir/.rc")
            if [ "$HOST_OS" = windows ] && [ -z "$got" ]; then
                echo "NOTE $label: the in-process JIT died with exit $rc, running the AOT build instead" >&2
                (
                    cd "$jobdir" && "$SALAM_ABS" llvm "$fabs" --exec -o "$jobdir/prog.exe" --no-color --log-level=error >"$jobdir/.stdout" 2>"$jobdir/.stderr" &&
                        "$jobdir/prog.exe" >"$jobdir/.stdout" 2>"$jobdir/.stderr"
                    echo "$?" >"$jobdir/.rc"
                )
                got=$(tr -d '\r' <"$jobdir/.stdout")
                rc=$(cat "$jobdir/.rc")
            fi
            why=$(tr -d '\r' <"$jobdir/.stderr" | grep -v '^$' | head -3 | tr '\n' ' ')
            rm -rf "$jobdir"
            want_rc_file="${fabs%.salam}.exit"
            if [ -f "$want_rc_file" ] && [ "$rc" != "$(tr -d '\r\n' <"$want_rc_file")" ]; then
                echo "FAIL $label (exit $rc, want $(tr -d '\r\n' <"$want_rc_file"))${why:+ - $why}"
            elif [ -z "$got" ] && [ -n "$why" ]; then
                echo "FAIL $label (no output, exit $rc) - $why"
            else
                wk_check "$expabs" "$got"
            fi
            ;;
        fmt) wk_fmt ;;
        repl) wk_repl ;;
        new) wk_new ;;
        init) wk_init ;;
        project) wk_project ;;
        api) wk_api ;;
        apifix) wk_apifix ;;
        checkcmd) wk_checkcmd ;;
        checkfix) wk_checkfix ;;
        lib) wk_lib ;;
        script) wk_script ;;
        expect) wk_expect ;;
        lint) wk_lint ;;
        lintfix) wk_lintfix ;;
        buildonly) wk_buildonly ;;
        ssrbuild) wk_ssrbuild ;;
        jsbuildonly) wk_jsbuildonly ;;
        cross) wk_cross ;;
        uinative) wk_uinative ;;
        esac
    }

    block=$(run_worker)
    [ -n "$block" ] || block="FAIL $label (worker produced no output)"
    spins=0
    while ! (set -C && : >"$WORK/.counter.lock") 2>/dev/null; do
        spins=$((spins + 1))
        case "$spins" in
        500 | 1000 | 1500 | 2000 | 2500) sleep 1 ;;
        3000) break ;;
        esac
    done
    idx=0
    [ -f "$WORK/.counter" ] && read -r idx <"$WORK/.counter"
    idx=$((idx + 1))
    printf '%s\n' "$idx" >"$WORK/.counter"
    rm -f "$WORK/.counter.lock"
    printf '%s\n' "$block" >"$WORK/results/$(printf 'r%06d' "$idx").$$"
    first=$(printf '%s\n' "$block" | sed 1q)
    rest=$(printf '%s\n' "$block" | sed 1d)
    status="${first%% *}"
    detail="${first#* }"
    W=${#TOTAL}
    head_line=$(printf '%s [%'"$W"'d/%s] %s' "$status" "$idx" "$TOTAL" "$detail")
    if [ -n "$rest" ]; then
        printf '%s\n%s\n' "$head_line" "$rest"
    else
        printf '%s\n' "$head_line"
    fi
    exit 0
fi

. "$TOOLS_DIR/lib.sh"
salam_ensure_compiler --quiet
WORK="${WORK:-${TMPDIR:-/tmp}/salam-run-tests-work.$$}"
mkdir -p "$WORK/results"
printf '0\n' >"$WORK/.counter"
trap 'rm -rf "$WORK"' EXIT
LANGS="${LANGS:-en fa}"
NPROC="${NPROC:-}"
if [ -z "$NPROC" ]; then
    command -v nproc >/dev/null 2>&1 && NPROC=$(nproc 2>/dev/null)
    [ -z "$NPROC" ] && command -v getconf >/dev/null 2>&1 && NPROC=$(getconf _NPROCESSORS_ONLN 2>/dev/null)
    [ -z "$NPROC" ] && command -v sysctl >/dev/null 2>&1 && NPROC=$(sysctl -n hw.ncpu 2>/dev/null)
    [ -z "$NPROC" ] && [ -n "${NUMBER_OF_PROCESSORS:-}" ] && NPROC="$NUMBER_OF_PROCESSORS"
    [ -z "$NPROC" ] && [ -r /proc/cpuinfo ] && NPROC=$(grep -c '^processor' /proc/cpuinfo 2>/dev/null)
    NPROC="${NPROC:-4}"
fi
SHARD_I=1
SHARD_N=1
while [ $# -gt 0 ]; do
    case "$1" in
    --shard=*)
        SHARD_SPEC="${1#--shard=}"
        SHARD_I="${SHARD_SPEC%%/*}"
        SHARD_N="${SHARD_SPEC##*/}"
        shift
        ;;
    --shard)
        SHARD_I="${2%%/*}"
        SHARD_N="${2##*/}"
        shift 2
        ;;
    -j)
        NPROC="$2"
        shift 2
        ;;
    -j*)
        NPROC="${1#-j}"
        shift
        ;;
    --jobs=*)
        NPROC="${1#--jobs=}"
        shift
        ;;
    *) break ;;
    esac
done
case "$SALAM" in
/* | [A-Za-z]:*) SALAM_ABS="$SALAM" ;;
*) SALAM_ABS="$(pwd)/$SALAM" ;;
esac

# Programs that `import llvm` link libsalam_llvm.a. Putting the archive on
# LIBRARY_PATH here is what lets the llvmapi examples build; without it that
# section probes false and skips.
case "${SALAM_LLVM_LIBDIR:-}" in
"") ;;
*)
    LIBRARY_PATH="$SALAM_LLVM_LIBDIR${LIBRARY_PATH:+:$LIBRARY_PATH}"
    export LIBRARY_PATH
    ;;
esac

if [ -z "${SALAM_STD:-}" ] && [ -d "$(pwd)/std" ]; then
    SALAM_STD="$(pwd)/std"
    export SALAM_STD
fi

: "${SALAM_C_STRICT:=1}"
export SALAM_C_STRICT
: "${SALAM_NATIVE:=system-first}"
export SALAM_NATIVE
: "${SALAM_EXEC_TIMEOUT_MS:=120000}"
export SALAM_EXEC_TIMEOUT_MS
# No test may reach the real system bus (Bluetooth, network, power) of this machine.
DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent/salam-system-bus
export DBUS_SYSTEM_BUS_ADDRESS

case "$(uname -s 2>/dev/null)" in
Linux) HOST_OS=linux ;;
Darwin) HOST_OS=mac ;;
MINGW* | MSYS* | CYGWIN*) HOST_OS=windows ;;
*) HOST_OS="" ;;
esac
[ "${OS:-}" = "Windows_NT" ] && HOST_OS=windows
case "$(uname -m 2>/dev/null)" in
x86_64 | amd64) HOST_ARCH=x64 ;;
aarch64 | arm64) HOST_ARCH=arm64 ;;
i386 | i486 | i586 | i686 | x86) HOST_ARCH=x86 ;;
armv6l | armv7l | armv7 | arm) HOST_ARCH=arm ;;
*) HOST_ARCH="" ;;
esac
pick_expect() {
    if [ -n "$HOST_OS" ] && [ -n "$HOST_ARCH" ] && [ -f "$1.$HOST_OS.$HOST_ARCH.out" ]; then
        printf '%s\n' "$1.$HOST_OS.$HOST_ARCH.out"
    elif [ -n "$HOST_OS" ] && [ -f "$1.$HOST_OS.out" ]; then
        printf '%s\n' "$1.$HOST_OS.out"
    else
        printf '%s\n' "$1.out"
    fi
}

JOBS="$WORK/jobs.tsv"
: >"$JOBS"
add_job() {
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5" "${6:--}" >>"$JOBS"
}
note_result() {
    printf '%s\n' "$1" >"$WORK/results/s_$(printf '%s' "$2" | tr '/ .*' '____')"
    printf '%s\n' "$1"
}

SECTIONS="$*"

MOCK_AR=${AR:-ar}
if [ -z "${AR:-}" ] && [ "$(uname -s 2>/dev/null)" = Darwin ] && [ -x /usr/bin/ar ]; then
    MOCK_AR=/usr/bin/ar
fi

want() {
    [ -z "$SECTIONS" ] && return 0
    for s in $SECTIONS; do
        case "$s" in c | codegen) s=general ;; interp | interpreter) s="exec" ;; esac
        case "$s" in web | web_errors | layout | layout_errors) s=page ;; esac
        case "$s" in layout/*) s="page/${s#layout/}" ;; esac
        [ "${s%%/*}" = "$1" ] && return 0
    done
    return 1
}

want_sub() {
    [ -z "$SECTIONS" ] && return 0
    for s in $SECTIONS; do
        case "$s" in
        web) s=page/elements ;;
        web_errors | layout_errors) s=page/errors ;;
        layout) s=page ;;
        layout/*) s="page/${s#layout/}" ;;
        esac
        [ "$s" = "$1" ] && return 0
        case "$s" in
        */*) ;;
        *) [ "$s" = "${1%%/*}" ] && return 0 ;;
        esac
    done
    return 1
}

EXAMPLE_DIRS="apps basics data editor-selected features games interop stdlib types switch match"

want_example() {
    want "$1" && return 0
    for s in $SECTIONS; do [ "$s" = examples ] && return 0; done
    return 1
}

redis_listening() {
    if command -v nc >/dev/null 2>&1 && nc -z 127.0.0.1 6379 >/dev/null 2>&1; then
        return 0
    fi
    if command -v redis-cli >/dev/null 2>&1 &&
        redis-cli -h 127.0.0.1 -p 6379 ping >/dev/null 2>&1; then
        return 0
    fi
    [ -n "${BASH_VERSION:-}" ] || return 1
    # shellcheck disable=SC3025
    (exec 3<>/dev/tcp/127.0.0.1/6379) 2>/dev/null
}
REDIS_OK=0
if redis_listening; then
    REDIS_OK=1
fi
export REDIS_OK

ipv6_loopback() {
    if [ -r /proc/net/if_inet6 ]; then
        grep -q '^00000000000000000000000000000001 ' /proc/net/if_inet6
        return $?
    fi
    if command -v ifconfig >/dev/null 2>&1; then
        ifconfig lo0 2>/dev/null | grep -q 'inet6 ::1'
        return $?
    fi
    return 0
}
IPV6_OK=0
if ipv6_loopback; then
    IPV6_OK=1
fi
export IPV6_OK
REDIS_SKIP_MSG="requires a Redis server on 127.0.0.1:6379"

if want fmt; then
    for lang in $LANGS; do
        for f in tests/"$lang"/fmt/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            exp="$(pick_expect "tests/$lang/fmt/$name")"
            [ -f "$exp" ] || continue
            add_job fmt "fmt/$lang/$name" "$f" "$lang" "$exp"
        done
    done
fi

if want repl; then
    for lang in $LANGS; do
        for f in tests/"$lang"/repl/*.in; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .in)
            exp="tests/$lang/repl/$name.out"
            [ -f "$exp" ] || continue
            add_job repl "repl/$lang/$name" "$f" "$lang" "$exp"
        done
    done
fi

if want project; then
    for lang in $LANGS; do
        for f in tests/"$lang"/project/*.out; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .out)
            [ -d "tests/$lang/project/$name" ] || continue
            add_job project "project/$lang/$name" "tests/$lang/project/$name" "$lang" "$f"
        done
    done
fi

if want api; then
    for lang in $LANGS; do
        for d in tests/"$lang"/api/*/; do
            [ -f "${d}salam.toml" ] || continue
            name=$(basename "$d")
            case "$name" in _*) continue ;; esac
            exp=-
            [ -f "tests/$lang/api/$name.out" ] && exp="tests/$lang/api/$name.out"
            add_job api "api/$lang/$name" "tests/$lang/api/$name" "$lang" "$exp"
        done
        if command -v curl >/dev/null 2>&1; then
            case "$(uname -s 2>/dev/null)" in
            Linux | Darwin)
                add_job script "api/$lang/public-flow" "tools/bash/test-api-public.sh" "$lang" "tests/$lang/api/public_flow.out"
                add_job script "api/$lang/protobuf-flow" "tools/bash/test-api-protobuf.sh" "$lang" "tests/$lang/api/protobuf_flow.out"
                add_job script "api/$lang/public-guard" "tools/bash/test-api-public-guard.sh" "$lang" "tests/$lang/api/public_guard_flow.out"
                [ -d std/net/api ] && add_job script "api/$lang/programs" "tools/bash/test-api-programs.sh" "$lang" "tests/$lang/api/programs.out"
                ;;
            esac
        fi
        if command -v curl >/dev/null 2>&1 && [ -d /proc/self ]; then
            add_job script "api/$lang/memory" "tools/bash/test-api-rss.sh" "$lang" "tests/$lang/api/memory.out"
        fi
        if [ "$(uname -s 2>/dev/null)" = Linux ] && [ -d std/net/api ]; then
            add_job script "api/$lang/lists" "tools/bash/test-api-lists.sh" "$lang" "tests/$lang/api/lists.out"
            add_job script "api/$lang/rows" "tools/bash/test-api-rows.sh" "$lang" "tests/$lang/api/rows.out"
        fi
        [ -d std/net/api ] && add_job script "api/$lang/tools" "tools/bash/test-api-tools.sh" "$lang" "tests/$lang/api/tools.out"
        [ -d std/net/api ] && add_job script "api/$lang/fields" "tools/bash/test-api-fields.sh" "$lang" "tests/$lang/api/fields.out"
        for f in tests/"$lang"/api/fix/*.out; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .out)
            [ -d "tests/$lang/api/fix/$name" ] || continue
            add_job apifix "api/fix/$lang/$name" "tests/$lang/api/fix/$name" "$lang" "$f"
        done
    done
fi

if want check; then
    for lang in $LANGS; do
        for f in tests/"$lang"/check/*.out; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .out)
            [ -d "tests/$lang/check/$name" ] || continue
            add_job checkcmd "check/$lang/$name" "tests/$lang/check/$name" "$lang" "$f"
        done
        for f in tests/"$lang"/check/fix/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            add_job checkfix "check/$lang/fix/$name" "$f" "$lang" "tests/$lang/check/fix/$name.out"
        done
    done
fi

if want lib && command -v cc >/dev/null 2>&1 && { [ "$(uname -s 2>/dev/null)" = Linux ] || [ "$(uname -s 2>/dev/null)" = Darwin ]; }; then
    for lang in $LANGS; do
        for f in tests/"$lang"/lib/*.out; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .out)
            [ -d "tests/$lang/lib/$name" ] || continue
            add_job lib "lib/$lang/$name" "tests/$lang/lib/$name" "$lang" "$f"
        done
    done
fi

if want testcmd; then
    add_job script "testcmd/en/flow" "tools/bash/test-salam-test.sh" "en" "tests/en/testcmd/flow.out"
fi

if want tools; then
    add_job script "tools/en/authsession-web" "tools/bash/test-authsession-web.sh" "en" "tests/en/webauth/flow.out"
    add_job script "tools/fa/authsession-web" "tools/bash/test-authsession-web.sh" "fa" "tests/fa/webauth/flow.out"
    add_job script "tools/en/migrate-style" "tools/bash/test-migrate-style.sh" "en" "tests/en/tools/migrate.out"
    add_job script "tools/en/include-package" "tools/bash/test-include-package.sh" "en" "tests/en/tools/include_package.out"
    add_job script "tools/en/npm" "tools/bash/test-npm.sh" "en" "tests/en/npm/flow.out"
    add_job script "tools/fa/npm" "tools/bash/test-npm.sh" "fa" "tests/fa/npm/flow.out"
    add_job script "tools/en/migrate-diff" "tools/bash/test-migrate-diff.sh" "en" "tests/en/tools/migrate_diff.out"
    add_job script "tools/en/project-web" "tools/bash/test-project-web.sh" "en" "tests/en/tools/project_web.out"
    add_job script "tools/en/project-check" "tools/bash/test-project-check.sh" "en" "tests/en/tools/project_check.out"
    add_job script "tools/fa/project-check" "tools/bash/test-project-check.sh" "fa" "tests/fa/tools/project_check.out"
    add_job script "tools/en/diag-hints" "tools/bash/test-diag-hints.sh" "en" "tests/en/tools/diag_hints.out"
    add_job script "tools/fa/diag-hints" "tools/bash/test-diag-hints.sh" "fa" "tests/fa/tools/diag_hints.out"
    add_job script "tools/en/many-locals" "tools/bash/test-many-locals.sh" "en" "tests/en/tools/many_locals.out"
    add_job script "tools/fa/many-locals" "tools/bash/test-many-locals.sh" "fa" "tests/fa/tools/many_locals.out"
    add_job script "tools/en/many-arms" "tools/bash/test-many-arms.sh" "en" "tests/en/tools/many_arms.out"
    add_job script "tools/fa/many-arms" "tools/bash/test-many-arms.sh" "fa" "tests/fa/tools/many_arms.out"
    add_job script "tools/en/generator-error" "tools/bash/test-generator-error.sh" "en" "tests/en/tools/generator_error.out"
    add_job script "tools/en/generate-authors" "tools/bash/test-generate-authors.sh" "en" "tests/en/tools/generate_authors.out"
    add_job script "tools/en/js-std-lints" "tools/bash/test-js-std-lints.sh" "en" "tests/en/tools/js_std_lints.out"
    add_job script "tools/en/source-bytes" "tools/bash/test-source-bytes.sh" "en" "tests/en/tools/source_bytes.out"
    add_job script "tools/en/diag-bytes" "tools/bash/test-diag-bytes.sh" "en" "tests/en/tools/diag_bytes.out"
    add_job script "tools/en/diag-render" "tools/bash/test-diag-render.sh" "en" "tests/en/tools/diag_render.out"
    add_job script "tools/fa/diag-render" "tools/bash/test-diag-render.sh" "fa" "tests/fa/tools/diag_render.out"
    add_job script "tools/en/diag-labels" "tools/bash/test-diag-labels.sh" "en" "tests/en/tools/diag_labels.out"
    add_job script "tools/fa/diag-labels" "tools/bash/test-diag-labels.sh" "fa" "tests/fa/tools/diag_labels.out"
    add_job script "tools/en/null-check-loop" "tools/bash/test-null-check-loop.sh" "en" "tests/en/tools/null_check_loop.out"
    add_job script "tools/en/panic-location" "tools/bash/test-panic-location.sh" "en" "tests/en/tools/panic_location.out"
    add_job script "tools/fa/panic-location" "tools/bash/test-panic-location.sh" "fa" "tests/fa/tools/panic_location.out"
    add_job script "tools/en/diag-clean" "tools/bash/test-diag-clean.sh" "en" "tests/en/tools/diag_clean.out"
    add_job script "tools/fa/diag-clean" "tools/bash/test-diag-clean.sh" "fa" "tests/fa/tools/diag_clean.out"
    add_job script "tools/en/fp-contract" "tools/bash/test-fp-contract.sh" "en" "tests/en/tools/fp_contract.out"
    add_job script "tools/en/explain" "tools/bash/test-explain.sh" "en" "tests/en/tools/explain.out"
    add_job script "tools/fa/explain" "tools/bash/test-explain.sh" "fa" "tests/fa/tools/explain.out"
    add_job script "tools/en/help" "tools/bash/test-help.sh" "en" "tests/en/tools/help.out"
    add_job script "tools/fa/help" "tools/bash/test-help.sh" "fa" "tests/fa/tools/help.out"
    [ "$(uname -s 2>/dev/null)" = Linux ] && add_job script "tools/en/ice" "tools/bash/test-ice.sh" "en" "tests/en/tools/ice.out"
    [ "$(uname -s 2>/dev/null)" = Linux ] && add_job script "tools/fa/ice" "tools/bash/test-ice.sh" "fa" "tests/fa/tools/ice.out"
    [ "$(uname -s 2>/dev/null)" = Linux ] && add_job script "tools/en/no-toolchain" "tools/bash/test-no-toolchain.sh" "en" "tests/en/tools/no_toolchain.out"
    [ "$(uname -s 2>/dev/null)" = Linux ] && add_job script "tools/en/signing" "tools/bash/test-signing.sh" "en" "tests/en/tools/signing.out"
    add_job script "tools/en/build-dir" "tools/bash/test-build-dir.sh" "en" "tests/en/tools/build_dir.out"
    case "$(uname -s 2>/dev/null)" in Linux | Darwin) add_job script "tools/en/cc-option" "tools/bash/test-cc-option.sh" "en" "tests/en/tools/cc_option.out" ;; esac
    add_job script "tools/en/std-folder" "tools/bash/test-std-folder.sh" "en" "tests/en/tools/std_folder.out"
    case "$(uname -s 2>/dev/null)" in Linux | Darwin) add_job script "tools/en/relative-compiler" "tools/bash/test-relative-compiler.sh" "en" "tests/en/tools/relative_compiler.out" ;; esac
    [ "$(uname -sm 2>/dev/null)" = "Linux x86_64" ] && add_job script "tools/en/build-busy" "tools/bash/test-build-busy.sh" "en" "tests/en/tools/build_busy.out"
    [ "$(uname -sm 2>/dev/null)" = "Linux x86_64" ] && add_job script "tools/fa/build-busy" "tools/bash/test-build-busy.sh" "fa" "tests/fa/tools/build_busy.out"
    add_job script "tools/en/time-report" "tools/bash/test-time-report.sh" "en" "tests/en/tools/time_report.out"
    add_job script "tools/en/bind" "tools/bash/test-bind.sh" "en" "tests/en/tools/bind.out"
    [ "$(uname -s 2>/dev/null)" = Darwin ] && add_job script "tools/en/mac-undefined" "tools/bash/test-mac-undefined.sh" "en" "tests/en/tools/mac_undefined.out"
    add_job script "tools/en/build-cache" "tools/bash/test-build-cache.sh" "en" "tests/en/tools/build_cache.out"
    [ "$(uname -s 2>/dev/null)" = Linux ] && add_job script "tools/en/pkg-cache" "tools/bash/test-pkg-cache.sh" "en" "tests/en/tools/pkg_cache.out"
    [ "$(uname -sm 2>/dev/null)" = "Linux x86_64" ] && add_job script "tools/en/native-pkg-cache" "tools/bash/test-native-pkg-cache.sh" "en" "tests/en/tools/native_pkg_cache.out"
    [ "$(uname -sm 2>/dev/null)" = "Linux x86_64" ] && add_job script "tools/en/native-options" "tools/bash/test-native-options.sh" "en" "tests/en/tools/native_options.out"
    [ "$(uname -sm 2>/dev/null)" = "Linux x86_64" ] && add_job script "tools/en/salam-libc" "tools/bash/test-salam-libc.sh" "en" "tests/en/tools/salam_libc.out"
    if [ "$(uname -sm 2>/dev/null)" = "Linux x86_64" ] && command -v valgrind >/dev/null 2>&1; then
        add_job script "tools/en/native-leaks" "tools/bash/test-native-leaks.sh" "en" "tests/en/tools/native_leaks.out"
    fi
    if [ "$(uname -sm 2>/dev/null)" = "Linux x86_64" ] && command -v clang >/dev/null 2>&1; then
        add_job script "tools/en/llvm-pkg-cache" "tools/bash/test-llvm-pkg-cache.sh" "en" "tests/en/tools/llvm_pkg_cache.out"
    fi
    add_job script "tools/en/platform-entry" "tools/bash/test-platform-entry.sh" "en" "tests/en/tools/platform_entry.out"
    add_job script "tools/en/project-file" "tools/bash/test-project-file.sh" "en" "tests/en/tools/project_file.out"
    add_job script "tools/en/project-features" "tools/bash/test-project-features.sh" "en" "tests/en/tools/project_features.out"
    add_job script "tools/fa/project-features" "tools/bash/test-project-features.sh" "fa" "tests/fa/tools/project_features.out"
    add_job script "tools/en/project-feature-files" "tools/bash/test-project-feature-files.sh" "en" "tests/en/tools/project_feature_files.out"
    add_job script "tools/fa/project-feature-files" "tools/bash/test-project-feature-files.sh" "fa" "tests/fa/tools/project_feature_files.out"
    add_job script "tools/en/optional-deps" "tools/bash/test-optional-deps.sh" "en" "tests/en/tools/optional_deps.out"
    add_job script "tools/fa/optional-deps" "tools/bash/test-optional-deps.sh" "fa" "tests/fa/tools/optional_deps.out"
    add_job script "tools/en/check-page" "tools/bash/test-check-page.sh" "en" "tests/en/tools/check_page.out"
    case "$(uname -s 2>/dev/null)" in
    Linux | Darwin) add_job script "tools/en/std-layout-warnings" "tools/bash/test-std-layout-warnings.sh" "en" "tests/en/tools/std_layout_warnings.out" ;;
    esac
    if command -v curl >/dev/null 2>&1; then
        case "$(uname -s 2>/dev/null)" in
        Linux | Darwin) add_job script "tools/en/exec-page" "tools/bash/test-exec-page.sh" "en" "tests/en/tools/exec_page.out" ;;
        esac
    fi
    add_job script "ssr/en/workers" "tools/bash/test-ssr-workers.sh" "en" "tests/en/ssr/workers.out"
    if command -v python3 >/dev/null 2>&1 && command -v curl >/dev/null 2>&1; then
        add_job script "tools/en/installer-mirror" "tools/bash/test-installer-mirror.sh" "en" "tests/en/tools/installer_mirror.out"
        if [ "$(uname -s 2>/dev/null)" = Linux ]; then
            add_job script "tools/en/upgrade-mirror" "tools/bash/test-upgrade-mirror.sh" "en" "tests/en/tools/upgrade_mirror.out"
        fi
    fi
fi

if want crash && [ "$(uname -s 2>/dev/null)" = Linux ] && command -v python3 >/dev/null 2>&1; then
    case "$(uname -m 2>/dev/null)" in
    x86_64 | aarch64) add_job script "crash/en/flow" "tools/bash/test-crash-flush.sh" "en" "tests/en/crash/flow.out" ;;
    esac
fi

if want ssr; then
    for lang in $LANGS; do
        add_job script "ssr/$lang/browser-only" "tools/bash/test-ssr-browser-only.sh" "$lang" "tests/$lang/ssr/browser_only.out"
    done
fi

if want ssr && command -v curl >/dev/null 2>&1; then
    for lang in $LANGS; do
        add_job script "ssr/$lang/flow" "tools/bash/test-ssr.sh" "$lang" "tests/$lang/ssr/flow.out"
        add_job script "ssr/$lang/lazy" "tools/bash/test-ssr-lazy.sh" "$lang" "tests/$lang/ssr/lazy.out"
        add_job script "ssr/$lang/static" "tools/bash/test-ssr-static.sh" "$lang" "tests/$lang/ssr/static.out"
        add_job script "ssr/$lang/head" "tools/bash/test-ssr-head.sh" "$lang" "tests/$lang/ssr/head.out"
        add_job script "ssr/$lang/forms" "tools/bash/test-ssr-forms.sh" "$lang" "tests/$lang/ssr/forms.out"
        add_job script "ssr/$lang/sitemap" "tools/bash/test-ssr-sitemap.sh" "$lang" "tests/$lang/ssr/sitemap.out"
        add_job script "ssr/$lang/routes" "tools/bash/test-ssr-routes.sh" "$lang" "tests/$lang/ssr/routes.out"
        add_job script "ssr/$lang/assets" "tools/bash/test-ssr-assets.sh" "$lang" "tests/$lang/ssr/assets.out"
        add_job script "ssr/$lang/headers" "tools/bash/test-ssr-headers.sh" "$lang" "tests/$lang/ssr/headers.out"
        add_job script "ssr/$lang/csp" "tools/bash/test-ssr-csp.sh" "$lang" "tests/$lang/ssr/csp.out"
        add_job script "ssr/$lang/cache" "tools/bash/test-ssr-cache.sh" "$lang" "tests/$lang/ssr/cache.out"
        add_job script "ssr/$lang/stream" "tools/bash/test-ssr-stream.sh" "$lang" "tests/$lang/ssr/stream.out"
        add_job script "ssr/$lang/early" "tools/bash/test-ssr-early.sh" "$lang" "tests/$lang/ssr/early.out"
        add_job script "ssr/$lang/regions" "tools/bash/test-ssr-regions.sh" "$lang" "tests/$lang/ssr/regions.out"
        if [ -n "${SALAM_PW:-}" ] && [ -x "${SALAM_CHROME:-}" ] && command -v node >/dev/null 2>&1; then
            add_job script "ssr/$lang/csp-browser" "tools/bash/test-ssr-csp-browser.sh" "$lang" "tests/$lang/ssr/csp_browser.out"
        fi
        add_job script "ssr/$lang/split-names" "tools/bash/test-page-split-names.sh" "$lang" "tests/$lang/ssr/split_names.out"
        add_job script "ssr/$lang/spa-assets" "tools/bash/test-spa-assets.sh" "$lang" "tests/$lang/ssr/spa_assets.out"
        add_job script "ssr/$lang/js-cache" "tools/bash/test-js-cache.sh" "$lang" "tests/$lang/ssr/js_cache.out"
        add_job script "ssr/$lang/ready-cache" "tools/bash/test-ready-cache.sh" "$lang" "tests/$lang/ssr/ready_cache.out"
        add_job script "ssr/$lang/page-cache" "tools/bash/test-page-cache.sh" "$lang" "tests/$lang/ssr/page_cache.out"
        add_job script "ssr/$lang/server-reuse" "tools/bash/test-server-reuse.sh" "$lang" "tests/$lang/ssr/server_reuse.out"
        add_job script "ssr/$lang/std-kept" "tools/bash/test-std-kept.sh" "$lang" "tests/$lang/ssr/std_kept.out"
        add_job script "ssr/$lang/dev-warm" "tools/bash/test-dev-warm.sh" "$lang" "tests/$lang/ssr/dev_warm.out"
        add_job script "ssr/$lang/relative-compiler" "tools/bash/test-ssr-relative-compiler.sh" "$lang" "tests/$lang/ssr/relative_compiler.out"
        add_job script "ssr/$lang/build-overlap" "tools/bash/test-ssr-build-overlap.sh" "$lang" "tests/$lang/ssr/build_overlap.out"
        add_job script "ssr/$lang/layout-value-memory" "tools/bash/test-layout-value-memory.sh" "$lang" "tests/$lang/ssr/layout_value_memory.out"
        if [ "$HOST_OS" = linux ]; then
            add_job script "ssr/$lang/layout-native-memory" "tools/bash/test-layout-native-memory.sh" "$lang" "tests/$lang/ssr/layout_native_memory.out"
        fi
        if command -v python3 >/dev/null 2>&1; then
            add_job script "ssr/$lang/serve-render-relative" "tools/bash/test-serve-render-relative.sh" "$lang" "tests/$lang/ssr/serve_render_relative.out"
            add_job script "ssr/$lang/serve-render-public" "tools/bash/test-serve-render-public.sh" "$lang" "tests/$lang/ssr/serve_render_public.out"
        fi
    done
    add_job script "ssr/en/gzip" "tools/bash/test-ssr-gzip.sh" "en" "tests/en/ssr/gzip.out"
    add_job script "ssr/en/range" "tools/bash/test-ssr-range.sh" "en" "tests/en/ssr/range.out"
    if command -v python3 >/dev/null 2>&1; then
        add_job script "ssr/en/concurrency" "tools/bash/test-ssr-concurrency.sh" "en" "tests/en/ssr/concurrency.out"
    fi
    for lang in $LANGS; do
        for d in tests/"$lang"/ssr/projects/*/; do
            [ -f "${d}main.salam" ] || continue
            add_job ssrbuild "ssr/$lang/projects/$(basename "$d")" "${d}main.salam" "$lang" -
        done
    done
fi

if want protect; then
    add_job script "protect/en/flow" "tools/bash/test-protect.sh" "en" "tests/en/protect/flow.out"
fi

if want packages && command -v git >/dev/null 2>&1; then
    add_job script "packages/en/flow" "tools/bash/test-packages.sh" "en" "tests/en/packages/flow.out"
fi

if want ui; then
    for lang in $LANGS; do
        for f in tests/"$lang"/ui/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            [ -f "${f%.salam}.out" ] && [ -f "${f%.salam}.script" ] || continue
            add_job uinative "ui/$lang/$name" "$f" "$lang" "${f%.salam}.out"
        done
        for d in tests/"$lang"/ui/*/; do
            [ -f "${d}main.salam" ] && [ -f "${d}main.out" ] && [ -f "${d}main.script" ] || continue
            name=$(basename "$d")
            case "$name" in _*) continue ;; esac
            add_job uinative "ui/$lang/$name" "${d}main.salam" "$lang" "${d}main.out"
        done
    done
fi

if want ui && [ "$HOST_OS" = linux ]; then
    case "$HOST_ARCH:$LANGS" in
    x64:*en*)
        add_job script "ui/en/web_diag_source" "tools/bash/test-web-diag-source.sh" "en" "tests/en/ui/web_diag_source.out"
        add_job script "ui/en/web_build_time" "tools/bash/test-web-build-time.sh" "en" "tests/en/ui/web_build_time.out"
        add_job script "ui/en/web_output_dir" "tools/bash/test-web-output-dir.sh" "en" "tests/en/ui/web_output_dir.out"
        ;;
    esac
fi

if want uiexamples; then
    for lang in en fa; do
        dirx=examples/ui
        [ "$lang" = fa ] && dirx=examples/ui/fa
        if [ "$lang" = fa ]; then
            printf 'صفحه:\nپایان\n' >"$WORK/page_empty_fa.salam"
        else
            printf 'page:\nend\n' >"$WORK/page_empty_en.salam"
        fi
        "$SALAM_ABS" build "$WORK/page_empty_$lang.salam" --platform=web --inline --no-minify --output="$WORK/page_empty_$lang.html" \
            --no-color --log-level=error --lang="$lang" >/dev/null 2>&1 || rm -f "$WORK/page_empty_$lang.html"
        for f in "$dirx"/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            add_job page "uiexamples/web/$lang/$name" "$f" "$lang" -
            [ -f "${f%.salam}.out" ] && [ -f "${f%.salam}.script" ] || continue
            add_job uinative "uiexamples/native/$lang/$name" "$f" "$lang" "${f%.salam}.out"
        done
    done
    for f in examples/mobile/*/main.salam; do
        [ -f "${f%.salam}.out" ] && [ -f "${f%.salam}.script" ] || continue
        name=$(basename "$(dirname "$f")")
        add_job uinative "uiexamples/native/mobile/$name" "$f" en "${f%.salam}.out"
    done
    for f in examples/*.salam; do
        [ -e "$f" ] || continue
        add_job page "uiexamples/web/root/$(basename "$f" .salam)" "$f" en -
    done
fi

if want new; then
    for lang in $LANGS; do
        for f in tests/"$lang"/new/*.out; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .out)
            add_job new "new/$lang/$name" "$f" "$lang" "$f"
        done
    done
fi

if want init; then
    for lang in $LANGS; do
        for f in tests/"$lang"/init/*.out; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .out)
            add_job init "init/$lang/$name" "$f" "$lang" "$f"
        done
    done
fi

x11_available() {
    [ "$HOST_OS" = linux ] || return 1
    [ -n "${DISPLAY:-}" ] && return 0
    command -v xvfb-run >/dev/null 2>&1
}

alsa_available() {
    [ "$HOST_OS" = linux ] || return 1
    for ldir in /sbin /usr/sbin ""; do
        "${ldir:+$ldir/}ldconfig" -p 2>/dev/null | grep -q 'libasound\.so\.2' && return 0
    done
    return 1
}

gles_available() {
    [ "$HOST_OS" = linux ] || return 1
    libs=$(for ldir in /sbin /usr/sbin ""; do "${ldir:+$ldir/}ldconfig" -p 2>/dev/null; done)
    echo "$libs" | grep -q 'libEGL\.so\.1' || return 1
    echo "$libs" | grep -q 'libGLESv2\.so\.2' || return 1
    echo "$libs" | grep -q 'libEGL_mesa\.so\.0'
}

collect_example_dir() {
    dir="$1"
    for lang in $LANGS; do
        [ -d "tests/$lang/$dir" ] || continue
        find "tests/$lang/$dir" -name '*.salam' | sort | while IFS= read -r f; do
            case "$(basename "$f")" in _*) continue ;; esac
            rel="${f#tests/"$lang"/"$dir"/}"
            name="${rel%.salam}"
            base="tests/$lang/$dir/$name"
            exp="$(pick_expect "$base")"
            skip=""
            if [ -f "$base.redis" ] && [ "${REDIS_OK:-0}" != "1" ]; then
                skip="requires a Redis server on 127.0.0.1:6379"
            elif [ -f "$base.ipv6" ] && [ "${IPV6_OK:-0}" != "1" ]; then
                skip="requires IPv6 loopback (::1) on this host"
            elif [ -f "$base.network" ] && [ "${SALAM_TEST_NETWORK:-0}" != "1" ]; then
                skip="requires live network; set SALAM_TEST_NETWORK=1"
            elif [ -f "$base.interactive" ] && [ "${SALAM_TEST_INTERACTIVE:-0}" != "1" ]; then
                skip="opens a modal window; set SALAM_TEST_INTERACTIVE=1 on a desktop session"
            elif [ -f "$base.posix" ] && [ "$HOST_OS" = windows ]; then
                skip="needs a POSIX host"
            elif [ -f "$base.linux" ] && [ "$HOST_OS" != linux ]; then
                skip="needs a Linux host"
            elif [ -f "$base.x11" ] && ! x11_available; then
                skip="needs an X server: set DISPLAY or install xvfb-run"
            elif [ -f "$base.alsa" ] && ! alsa_available; then
                skip="needs a Linux host with libasound.so.2"
            elif [ -f "$base.gles" ] && ! gles_available; then
                skip="needs a Linux host with libEGL, libGLESv2 and the Mesa EGL driver"
            fi
            if [ -f "$exp" ]; then
                if [ -n "$skip" ]; then
                    note_result "SKIP $dir/$lang/$name ($skip)" "$dir/$lang/$name"
                else
                    add_job build "$dir/$lang/$name" "$f" "$lang" "$exp"
                fi
            fi
            if [ -f "$base.expect" ]; then
                if [ -n "$skip" ]; then
                    note_result "SKIP $dir/$lang/$name ($skip)" "$dir/$lang/$name"
                else
                    add_job expect "$dir/$lang/$name" "$f" "$lang" "$base.expect"
                fi
            fi
            if [ -f "$base.buildonly" ]; then
                add_job buildonly "$dir/$lang/${name}#build" "$f" "$lang" -
            fi
            if [ -f "$base.jsbuildonly" ]; then
                add_job jsbuildonly "$dir/$lang/${name}#js" "$f" "$lang" -
            fi
        done
    done
}
for dir in $EXAMPLE_DIRS; do
    want_example "$dir" && collect_example_dir "$dir"
done

if want general; then
    add_job script "general/en/serial-codegen" "tools/bash/test-serial-codegen.sh" "en" "tests/en/general/lambda_default_modules.out"
    for lang in $LANGS; do
        for f in tests/"$lang"/general/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            case "$name" in _*) continue ;; esac
            exp="$(pick_expect "tests/$lang/general/$name")"
            [ -f "$exp" ] || continue
            def=$(grep -o 'DEFINE: [A-Za-z0-9_]*' "$f" | sed 's/DEFINE: /-D/' | tr '\n' ' ')
            def="$def$(grep -o 'CONST: [!-~]*' "$f" | sed 's/CONST: /-d/' | tr '\n' ' ')"
            if [ -f "tests/$lang/general/$name.c" ]; then
                if [ -f "tests/$lang/general/$name.notcc" ]; then
                    case "${SALAM_BACKEND:-c}:${SALAM_CC:-}:$HOST_ARCH:$HOST_OS" in
                    c:*tcc*:x64:linux | c:*tcc*:x64:mac)
                        note_result "SKIP general/$lang/$name ($(head -1 "tests/$lang/general/$name.notcc"))" "general/$lang/$name"
                        continue
                        ;;
                    esac
                fi
                hcc=""
                for c in ${CC:-} cc gcc clang; do
                    command -v "$c" >/dev/null 2>&1 && {
                        hcc=$c
                        break
                    }
                done
                if [ -z "$hcc" ]; then
                    note_result "SKIP general/$lang/$name (no C compiler for its C helper)" "general/$lang/$name"
                    continue
                fi
                clib="$WORK/clib_${lang}_$name"
                mkdir -p "$clib"
                if ! { "$hcc" -c "tests/$lang/general/$name.c" -o "$clib/$name.o" &&
                    "$MOCK_AR" rcs "$clib/lib$name.a" "$clib/$name.o"; } >/dev/null 2>&1; then
                    note_result "FAIL general/$lang/$name (its C helper does not build)" "general/$lang/$name"
                    continue
                fi
                def="--libpath=$clib $def"
            fi
            add_job build "general/$lang/$name" "$f" "$lang" "$exp" "${def:--}"
            case "$HOST_OS:$name" in
            linux:operand_order* | linux:zeroed_str* | linux:pkg_array_const* | linux:pkg_name_shadow*)
                if command -v clang >/dev/null 2>&1; then
                    add_job build "general/$lang/$name/clang" "$f" "$lang" "$exp" "${def:+$def }--backend=c --cc=clang"
                fi
                ;;
            esac
            case "$name" in
            ref_field_place | vector_ref_nested | param_shadow_local | call_receiver_order)
                add_job build "general/$lang/$name/c" "$f" "$lang" "$exp" "--backend=c"
                add_job exec "general/$lang/$name/interp" "$f" "$lang" "$exp"
                if command -v node >/dev/null 2>&1; then
                    add_job js "general/$lang/$name/js" "$f" "$lang" "$exp"
                fi
                ;;
            esac
        done
    done
fi

if want db; then
    DBCC=""
    for c in tcc gcc cc clang; do
        command -v "$c" >/dev/null 2>&1 && {
            DBCC="$c"
            break
        }
    done
    mockc=""
    pgmockc=""
    for lang in $LANGS; do
        [ -f "tests/$lang/db/mysql_mock.c" ] && {
            mockc="tests/$lang/db/mysql_mock.c"
            break
        }
    done
    for lang in $LANGS; do
        [ -f "tests/$lang/db/postgres_mock.c" ] && {
            pgmockc="tests/$lang/db/postgres_mock.c"
            break
        }
    done
    dbok=0
    if [ -n "$DBCC" ] && [ -n "$mockc" ] && command -v "$MOCK_AR" >/dev/null 2>&1; then
        mkdir -p "$WORK/dbwork/.work"
        mockobjs="$WORK/dbwork/.work/mysql_mock.o"
        if "$DBCC" -c "$mockc" -o "$WORK/dbwork/.work/mysql_mock.o" >/dev/null 2>&1; then
            if [ -n "$pgmockc" ] &&
                "$DBCC" -c "$pgmockc" -o "$WORK/dbwork/.work/postgres_mock.o" \
                    >/dev/null 2>&1; then
                mockobjs="$mockobjs $WORK/dbwork/.work/postgres_mock.o"
            fi
            # shellcheck disable=SC2086
            if "$MOCK_AR" rcs "$WORK/dbwork/.work/libsalammock.a" $mockobjs >/dev/null 2>&1; then
                dbok=1
            fi
        fi
    fi
    for lang in $LANGS; do
        [ -d "tests/$lang/db" ] || continue
        if [ "$dbok" = "1" ]; then
            for f in tests/"$lang"/db/*.salam; do
                [ -e "$f" ] || continue
                name=$(basename "$f" .salam)
                case "$name" in _*) continue ;; esac
                exp="$(pick_expect "tests/$lang/db/$name")"
                [ -f "$exp" ] || continue
                case "$name" in
                redis_*)
                    if [ "$REDIS_OK" != "1" ]; then
                        note_result "SKIP db/$lang/$name ($REDIS_SKIP_MSG)" "db/$lang/$name"
                        continue
                    fi
                    ;;
                mylive_*)
                    if [ -z "${SALAM_TEST_MYSQL:-}" ]; then
                        note_result "SKIP db/$lang/$name (set SALAM_TEST_MYSQL to \"host port user password db\")" "db/$lang/$name"
                    else
                        add_job build "db/$lang/$name" "$f" "$lang" "$exp"
                    fi
                    continue
                    ;;
                pglive_*)
                    if [ -z "${SALAM_TEST_PG:-}" ]; then
                        note_result "SKIP db/$lang/$name (set SALAM_TEST_PG to a PostgreSQL connection string)" "db/$lang/$name"
                    else
                        add_job build "db/$lang/$name" "$f" "$lang" "$exp"
                    fi
                    continue
                    ;;
                mongolive_balanced)
                    if [ -z "${SALAM_TEST_MONGODB_BALANCED:-}" ]; then
                        note_result "SKIP db/$lang/$name (set SALAM_TEST_MONGODB_BALANCED to the loadBalanced=true connection string of a load balancer in front of mongos)" "db/$lang/$name"
                    else
                        add_job build "db/$lang/$name" "$f" "$lang" "$exp"
                    fi
                    continue
                    ;;
                mongolive_auth)
                    if [ -z "${SALAM_TEST_MONGODB_AUTH:-}" ]; then
                        note_result "SKIP db/$lang/$name (set SALAM_TEST_MONGODB_AUTH to the connection string of an administrator of a MongoDB server with authentication)" "db/$lang/$name"
                    else
                        add_job build "db/$lang/$name" "$f" "$lang" "$exp"
                    fi
                    continue
                    ;;
                mongolive_transaction | mongolive_replica)
                    if [ -z "${SALAM_TEST_MONGODB_REPLICA:-}" ]; then
                        note_result "SKIP db/$lang/$name (set SALAM_TEST_MONGODB_REPLICA to the connection string of a MongoDB replica set started with enableTestCommands=1)" "db/$lang/$name"
                    else
                        add_job build "db/$lang/$name" "$f" "$lang" "$exp"
                    fi
                    continue
                    ;;
                mongolive_*)
                    if [ -z "${SALAM_TEST_MONGODB:-}" ]; then
                        note_result "SKIP db/$lang/$name (set SALAM_TEST_MONGODB to a MongoDB connection string)" "db/$lang/$name"
                    else
                        add_job build "db/$lang/$name" "$f" "$lang" "$exp"
                    fi
                    continue
                    ;;
                tslive_*)
                    if [ -z "${SALAM_TEST_TYPESENSE:-}" ]; then
                        note_result "SKIP db/$lang/$name (set SALAM_TEST_TYPESENSE to \"url api-key\")" "db/$lang/$name"
                    else
                        add_job build "db/$lang/$name" "$f" "$lang" "$exp"
                    fi
                    continue
                    ;;
                oslivesec_*)
                    if [ -z "${SALAM_TEST_OPENSEARCH_SECURE:-}" ]; then
                        note_result "SKIP db/$lang/$name (set SALAM_TEST_OPENSEARCH_SECURE to \"https-url admin password\" for a server with the security plugin)" "db/$lang/$name"
                    else
                        add_job build "db/$lang/$name" "$f" "$lang" "$exp"
                    fi
                    continue
                    ;;
                eslive_secure*)
                    if [ -z "${SALAM_TEST_ES_SECURE:-}" ]; then
                        note_result "SKIP db/$lang/$name (set SALAM_TEST_ES_SECURE to \"url user password ca_file\")" "db/$lang/$name"
                    else
                        add_job build "db/$lang/$name" "$f" "$lang" "$exp"
                    fi
                    continue
                    ;;
                eslive_*)
                    if [ -z "${SALAM_TEST_ES:-}" ]; then
                        note_result "SKIP db/$lang/$name (set SALAM_TEST_ES to an Elasticsearch URL)" "db/$lang/$name"
                    else
                        add_job build "db/$lang/$name" "$f" "$lang" "$exp"
                    fi
                    continue
                    ;;
                meililive_*)
                    if [ -z "${SALAM_TEST_MEILI:-}" ]; then
                        note_result "SKIP db/$lang/$name (set SALAM_TEST_MEILI to \"url master-key\")" "db/$lang/$name"
                    else
                        add_job build "db/$lang/$name" "$f" "$lang" "$exp"
                    fi
                    continue
                    ;;
                oslive_*)
                    if [ -z "${SALAM_TEST_OPENSEARCH:-}" ]; then
                        note_result "SKIP db/$lang/$name (set SALAM_TEST_OPENSEARCH to \"url [user password [insecure]]\")" "db/$lang/$name"
                    else
                        add_job build "db/$lang/$name" "$f" "$lang" "$exp"
                    fi
                    continue
                    ;;
                esac
                # a test that links the mock includes _linkmock, the others talk to a server of their own
                dbflags="--cc=$DBCC"
                grep -q '_linkmock' "$f" && dbflags="$dbflags -DSALAM_DB_MOCK"
                add_job build "db/$lang/$name" "$f" "$lang" "$exp" "$dbflags"
            done
        else
            note_result "SKIP db/$lang/* (no C compiler/ar to build the mysql mock)" "db/$lang/all"
        fi
    done
fi

if want raylib; then
    RLCC=""
    for c in tcc gcc cc clang; do
        command -v "$c" >/dev/null 2>&1 && {
            RLCC="$c"
            break
        }
    done
    rlok=0
    rlmockc="tests/en/raylib/mock/raylib_mock.c"
    if [ -n "$RLCC" ] && [ -f "$rlmockc" ] && command -v "$MOCK_AR" >/dev/null 2>&1; then
        mkdir -p "$WORK/raylibwork"
        if "$RLCC" -c -std=c11 "$rlmockc" -o "$WORK/raylibwork/raylib_mock.o" >/dev/null 2>&1 &&
            "$MOCK_AR" rcs "$WORK/raylibwork/libraylib.a" "$WORK/raylibwork/raylib_mock.o" >/dev/null 2>&1; then
            rlok=1
        fi
    fi
    for lang in $LANGS; do
        [ -d "tests/$lang/raylib" ] || continue
        if [ "$rlok" = "1" ]; then
            for f in tests/"$lang"/raylib/*.salam; do
                [ -e "$f" ] || continue
                name=$(basename "$f" .salam)
                case "$name" in _*) continue ;; esac
                exp="$(pick_expect "tests/$lang/raylib/$name")"
                [ -f "$exp" ] || continue
                add_job build "raylib/$lang/$name" "$f" "$lang" "$exp" "--libpath=$WORK/raylibwork"
            done
        else
            note_result "SKIP raylib/$lang/* (no C compiler/ar to build the raylib mock)" "raylib/$lang/all"
        fi
    done
fi

if want opencv; then
    OCVCC=""
    for c in tcc gcc cc clang; do
        command -v "$c" >/dev/null 2>&1 && {
            OCVCC="$c"
            break
        }
    done
    ocvmockc=""
    for lang in $LANGS; do
        [ -f "std/opencv/native/mock/opencv_mock.c" ] && {
            ocvmockc="std/opencv/native/mock/opencv_mock.c"
            break
        }
    done
    ocvok=0
    if [ -n "$OCVCC" ] && [ -n "$ocvmockc" ] && command -v "$MOCK_AR" >/dev/null 2>&1; then
        mkdir -p "$WORK/opencvwork/.work"
        if "$OCVCC" -c -std=c11 "$ocvmockc" -o "$WORK/opencvwork/.work/opencv_mock.o" >/dev/null 2>&1 &&
            "$MOCK_AR" rcs "$WORK/opencvwork/.work/libsalam_opencv_mock.a" "$WORK/opencvwork/.work/opencv_mock.o" >/dev/null 2>&1; then
            ocvok=1
        fi
    fi
    for lang in $LANGS; do
        [ -d "tests/$lang/opencv" ] || continue
        if [ "$ocvok" = "1" ]; then
            for f in tests/"$lang"/opencv/*.salam; do
                [ -e "$f" ] || continue
                name=$(basename "$f" .salam)
                case "$name" in _*) continue ;; esac
                exp="$(pick_expect "tests/$lang/opencv/$name")"
                [ -f "$exp" ] || continue
                add_job build "opencv/$lang/$name" "$f" "$lang" "$exp" "--cc=$OCVCC -DSALAM_OPENCV_MOCK"
            done
        else
            note_result "SKIP opencv/$lang/* (no C compiler/ar to build the OpenCV mock shim)" "opencv/$lang/all"
        fi
    done
fi

if want webview_cef; then
    CEFCC=""
    for c in tcc gcc cc clang; do
        command -v "$c" >/dev/null 2>&1 && {
            CEFCC="$c"
            break
        }
    done
    cefmockc=""
    [ -f "std/gui/webview/native/mock/cef_mock.c" ] && cefmockc="std/gui/webview/native/mock/cef_mock.c"
    cefok=0
    if [ -n "$CEFCC" ] && [ -n "$cefmockc" ] && command -v "$MOCK_AR" >/dev/null 2>&1; then
        mkdir -p "$WORK/cefwork/.work"
        if "$CEFCC" -c -std=c11 "$cefmockc" -o "$WORK/cefwork/.work/cef_mock.o" >/dev/null 2>&1 &&
            "$MOCK_AR" rcs "$WORK/cefwork/.work/libsalam_webview_cef_mock.a" "$WORK/cefwork/.work/cef_mock.o" >/dev/null 2>&1; then
            cefok=1
        fi
    fi
    for lang in $LANGS; do
        [ -d "tests/$lang/webview_cef" ] || continue
        if [ "$cefok" = "1" ]; then
            for f in tests/"$lang"/webview_cef/*.salam; do
                [ -e "$f" ] || continue
                name=$(basename "$f" .salam)
                case "$name" in _*) continue ;; esac
                exp="$(pick_expect "tests/$lang/webview_cef/$name")"
                [ -f "$exp" ] || continue
                add_job build "webview_cef/$lang/$name" "$f" "$lang" "$exp" "--cc=$CEFCC -DSALAM_WEBVIEW_CEF -DSALAM_WEBVIEW_CEF_MOCK"
            done
        else
            note_result "SKIP webview_cef/$lang/* (no C compiler/ar to build the CEF mock shim)" "webview_cef/$lang/all"
        fi
    done
fi

if want ssl; then
    for lang in $LANGS; do
        [ -d "tests/$lang/ssl" ] || continue
        for f in tests/"$lang"/ssl/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            case "$name" in _*) continue ;; esac
            exp="$(pick_expect "tests/$lang/ssl/$name")"
            [ -f "$exp" ] || continue
            add_job build "ssl/$lang/$name" "$f" "$lang" "$exp"
        done
    done
fi

if want js; then
    for lang in $LANGS; do
        for f in tests/"$lang"/js/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            case "$name" in _*) continue ;; esac
            exp="$(pick_expect "tests/$lang/js/$name")"
            [ -f "$exp" ] || continue
            add_job js "js/$lang/$name" "$f" "$lang" "$exp"
        done
    done
fi

if want cross; then
    for lang in $LANGS; do
        [ -d "tests/$lang/cross" ] || continue
        for f in tests/"$lang"/cross/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            case "$name" in _*) continue ;; esac
            exp="$(pick_expect "tests/$lang/cross/$name")"
            [ -f "$exp" ] || continue
            for pair in x86_64-linux-musl: aarch64-linux-musl:qemu-aarch64-static \
                i686-linux-musl:qemu-i386-static arm-linux-musleabihf:qemu-arm-static \
                x86_64-w64-windows-gnu:wine; do
                target="${pair%%:*}"
                add_job cross "cross/$lang/$name/$target" "$f" "$lang" "$exp" "$pair"
            done
        done
    done
fi

if want llvm; then
    for lang in $LANGS; do
        [ -d "tests/$lang/llvm" ] || continue
        probe_err="$WORK/llvm_probe_$lang.err"
        probe_raw=$("$SALAM" llvm "tests/$lang/llvm/_probe.salam" --jit --no-color --log-level=error 2>"$probe_err")
        prc=$?
        probe=$(printf '%s' "$probe_raw" | tr -d '\r')
        rm -f _probe.ll _probe.ll.run.sh 2>/dev/null
        if [ "$probe" = "OK" ]; then
            for f in tests/"$lang"/llvm/*.salam; do
                [ -e "$f" ] || continue
                name=$(basename "$f" .salam)
                case "$name" in _*) continue ;; esac
                exp="$(pick_expect "tests/$lang/llvm/$name")"
                [ -f "$exp" ] || continue
                add_job llvm "llvm/$lang/$name" "$f" "$lang" "$exp"
            done
        elif [ "$prc" -ge 128 ]; then
            note_result "FAIL llvm/$lang/* (salam crashed on probe, signal $((prc - 128)); rebuild salam via tools/bash/build-selfhost.sh)" "llvm/$lang/all"
        else
            why=$(tr -d '\r' <"$probe_err" 2>/dev/null | grep -i 'error' | head -1)
            [ -n "$why" ] || why="no error output; got '$probe'"
            note_result "SKIP llvm/$lang/* ('salam llvm --jit' probe failed: $why)" "llvm/$lang/all"
        fi
    done
fi

if want llvmapi; then
    for lang in $LANGS; do
        [ -d "tests/$lang/llvmapi" ] || continue
        probe_dir="$WORK/llvmapi_probe_$lang"
        mkdir -p "$probe_dir"
        probe_exe="$probe_dir/probe"
        probe_err="$probe_dir/probe.err"
        probe_src="$(pwd)/tests/$lang/llvmapi/_probe.salam"
        (cd "$probe_dir" && "$SALAM_ABS" build "$probe_src" \
            --output="$probe_exe" --no-color --log-level=error) >"$probe_err" 2>&1
        probe=""
        [ -x "$probe_exe" ] && probe=$("$probe_exe" 2>/dev/null | tr -d '\r')
        if [ "$probe" = "OK" ]; then
            for f in tests/"$lang"/llvmapi/*.salam; do
                [ -e "$f" ] || continue
                name=$(basename "$f" .salam)
                case "$name" in _*) continue ;; esac
                exp="$(pick_expect "tests/$lang/llvmapi/$name")"
                [ -f "$exp" ] || continue
                add_job expect "llvmapi/$lang/$name" "$f" "$lang" "$exp"
            done
        else
            why=$(grep -i 'error\|not found' "$probe_err" 2>/dev/null | head -1)
            [ -n "$why" ] || why="probe produced '$probe'"
            note_result "SKIP llvmapi/$lang/* (needs libsalam_llvm.a on the link path; set SALAM_LLVM_LIBDIR: $why)" "llvmapi/$lang/all"
        fi
        rm -rf "$probe_dir"
    done
fi

if want translate; then
    for lang in $LANGS; do
        for f in tests/"$lang"/translate/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            case "$name" in _*) continue ;; esac
            exp="$(pick_expect "tests/$lang/translate/$name")"
            [ -f "$exp" ] || continue
            add_job translate "translate/$lang/$name" "$f" "$lang" "$exp"
        done
    done
fi

if want exec; then
    for lang in $LANGS; do
        for f in tests/"$lang"/exec/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            case "$name" in _*) continue ;; esac
            exp="$(pick_expect "tests/$lang/exec/$name")"
            [ -f "$exp" ] || continue
            add_job exec "exec/$lang/$name" "$f" "$lang" "$exp"
        done
    done
fi

if want errors; then
    for lang in $LANGS; do
        for f in tests/"$lang"/errors/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            case "$name" in _*) continue ;; esac
            add_job errors "errors/$lang/$name" "$f" "$lang" -
        done
    done
fi

if want lint; then
    for lang in $LANGS; do
        for f in tests/"$lang"/lint/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            case "$name" in _*) continue ;; esac
            add_job lint "lint/$lang/$name" "$f" "$lang" -
        done
        for f in tests/"$lang"/lint/fix/*.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            case "$name" in _*) continue ;; esac
            add_job lintfix "lint/$lang/fix/$name" "$f" "$lang" "$(pick_expect "tests/$lang/lint/fix/$name")"
        done
    done
fi

if want port; then
    if [ -z "$SECTIONS" ] && [ "${SALAM_TEST_PORT:-0}" != "1" ]; then
        note_result "SKIP port/* (heavy; set SALAM_TEST_PORT=1 or run the 'port' section)" "port/all"
    else
        port_expect="$WORK/port.expect"
        printf '0 failed\n' >"$port_expect"
        for f in compiler/tests_port/*_test.salam; do
            [ -e "$f" ] || continue
            name=$(basename "$f" .salam)
            add_job expect "port/$name" "$f" en "$port_expect"
        done
    fi
fi

if want page; then
    printf 'page:\nend\n' >"$WORK/page_empty_en.salam"
    printf 'صفحه:\nپایان\n' >"$WORK/page_empty_fa.salam"
    for lang in $LANGS; do
        "$SALAM_ABS" build "$WORK/page_empty_$lang.salam" --platform=web --inline --no-minify --output="$WORK/page_empty_$lang.html" \
            --no-color --log-level=error --lang="$lang" >/dev/null 2>&1 || rm -f "$WORK/page_empty_$lang.html"
    done
    for lang in $LANGS; do
        for stray in tests/"$lang"/page/*.salam tests/"$lang"/web/*.salam \
            tests/"$lang"/web_errors/*.salam; do
            [ -e "$stray" ] || continue
            subs="elements/, style/, components/, pages/, projects/, design/ or errors/"
            note_result \
                "FAIL page/$lang ($stray is in no page subdirectory, so nothing runs it; move it into $subs)" \
                "page/$lang/stray/$(basename "$stray" .salam)"
        done
        for sub in elements style components pages projects design errors; do
            [ -d "tests/$lang/page/$sub" ] || continue
            want_sub "page/$sub" || continue
            for f in tests/"$lang"/page/"$sub"/*.salam; do
                [ -e "$f" ] || continue
                name=$(basename "$f" .salam)
                case "$name" in _*) continue ;; esac
                runner=page
                [ "$sub" = errors ] && runner=page_errors
                add_job "$runner" "page/$lang/$sub/$name" "$f" "$lang" -
            done
            for d in tests/"$lang"/page/"$sub"/*/; do
                [ -f "${d}main.salam" ] || continue
                name=$(basename "$d")
                case "$name" in _*) continue ;; esac
                runner=page
                [ "$sub" = errors ] && runner=page_errors
                add_job "$runner" "page/$lang/$sub/$name" "${d}main.salam" "$lang" -
            done
        done
    done
fi

case "$SHARD_N" in
'' | *[!0-9]*) SHARD_N=1 ;;
esac
case "$SHARD_I" in
'' | *[!0-9]*) SHARD_I=1 ;;
esac
[ "$SHARD_N" -lt 1 ] && SHARD_N=1
[ "$SHARD_I" -lt 1 ] && SHARD_I=1
[ "$SHARD_I" -gt "$SHARD_N" ] && SHARD_I="$SHARD_N"
SHARD_NOTE=""
if [ "$SHARD_N" -gt 1 ]; then
    ALL=$(wc -l <"$JOBS")
    ALL=$((ALL + 0))
    awk -v i="$SHARD_I" -v n="$SHARD_N" 'NR % n == i % n' "$JOBS" >"$JOBS.shard"
    mv "$JOBS.shard" "$JOBS"
    SHARD_NOTE=" (shard $SHARD_I of $SHARD_N, from $ALL total)"
fi

TOTAL=$(wc -l <"$JOBS")
TOTAL=$((TOTAL + 0))
START=$(date +%s 2>/dev/null || echo 0)
if [ "$TOTAL" -gt 0 ]; then
    echo "== running $TOTAL tests on $NPROC parallel workers$SHARD_NOTE =="
    export SALAM SALAM_ABS WORK TOTAL HOST_OS
    if printf 'x\0' | xargs -0 -n 1 -P 2 sh -c ':' probe >/dev/null 2>&1; then
        tr '\n' '\000' <"$JOBS" | xargs -0 -n 1 -P "$NPROC" sh "$SELF" --worker
    else
        pids=""
        n=0
        while IFS= read -r line; do
            [ -n "$line" ] || continue
            sh "$SELF" --worker "$line" &
            pids="$pids $!"
            n=$((n + 1))
            if [ "$n" -ge "$NPROC" ]; then
                # shellcheck disable=SC2046
                set -- $pids
                wait "$1" 2>/dev/null
                shift
                pids="$*"
                n=$#
            fi
        done <"$JOBS"
        wait
    fi
fi

if want timereport; then
    tr_dir="$WORK/timereport"
    mkdir -p "$tr_dir"
    cat >"$tr_dir/tiny.salam" <<'TIMEREPORT_EOF'
func main:
    mut i := 0
    mut s := 0
    until i < 10:
        s += i
        i++
    end
    println s
    ret 0
end
TIMEREPORT_EOF

    tr_field() {
        tr -d ' ' <"$1" | grep -o "\"$2\":[0-9]*" | head -1 | cut -d: -f2
    }

    tr_json="$tr_dir/report.json"
    (cd "$tr_dir" && "$SALAM_ABS" build --time-report=json tiny.salam >/dev/null 2>"$tr_json")
    tr_rc=$?
    tr_line=$(grep '"schema":"salam.timereport.v1"' "$tr_json" | head -1)
    if [ "$tr_rc" -ne 0 ]; then
        note_result "FAIL timereport/json (build exited $tr_rc)" "timereport/json"
    elif [ -z "$tr_line" ]; then
        note_result "FAIL timereport/json (no salam.timereport.v1 object on stderr)" "timereport/json"
    else
        printf '%s\n' "$tr_line" >"$tr_json"
        tr_wall=$(tr_field "$tr_json" wall_ns)
        tr_bad=""
        [ -n "$tr_wall" ] && [ "$tr_wall" -gt 0 ] || tr_bad="wall_ns not positive"
        for k in source lexer parser semantic codegen; do
            grep -q "\"$k\":{" "$tr_json" || tr_bad="missing phase '$k'"
        done
        tr_sum=$(tr -d ' ' <"$tr_json" | grep -o '"self_ns":[0-9]*' | cut -d: -f2 |
            awk '{ t += $1 } END { print t + 0 }')
        [ -n "$tr_wall" ] && [ "$tr_sum" -le $((tr_wall + tr_wall / 20)) ] ||
            tr_bad="self_ns sum $tr_sum exceeds wall $tr_wall"
        if [ -n "$tr_bad" ]; then
            note_result "FAIL timereport/json ($tr_bad)" "timereport/json"
        else
            note_result "PASS timereport/json" "timereport/json"
        fi
    fi

    rm -rf "$tr_dir/.salam-build"
    (cd "$tr_dir" && "$SALAM_ABS" build --time-trace=trace.json tiny.salam >/dev/null 2>&1)
    tr_trc=$?
    if [ "$tr_trc" -ne 0 ]; then
        note_result "FAIL timereport/trace (build exited $tr_trc)" "timereport/trace"
    elif [ -s "$tr_dir/trace.json" ] && grep -q '"ph":"X"' "$tr_dir/trace.json"; then
        note_result "PASS timereport/trace" "timereport/trace"
    else
        note_result "FAIL timereport/trace (no trace events written)" "timereport/trace"
    fi

    if [ -n "${SALAM_SELFHOST:-}" ] && [ -x "$SALAM_SELFHOST" ]; then
        rm -rf "$tr_dir/.salam-build"
        (cd "$tr_dir" && "$SALAM_SELFHOST" build --time-report=json tiny.salam >/dev/null 2>"$tr_dir/self.json")
        grep '"schema":"salam.timereport.v1"' "$tr_dir/self.json" | head -1 >"$tr_dir/self1.json"
        if [ ! -s "$tr_dir/self1.json" ]; then
            note_result "FAIL timereport/parity (self-hosted emitted no report)" "timereport/parity"
        else
            keys_c=$(grep -o '"[a-z]*":{"self_ns"' "$tr_json" | sort | tr -d '
')
            keys_s=$(grep -o '"[a-z]*":{"self_ns"' "$tr_dir/self1.json" | sort | tr -d '
')
            if [ "$keys_c" = "$keys_s" ]; then
                note_result "PASS timereport/parity" "timereport/parity"
            else
                note_result "FAIL timereport/parity (C phases [$keys_c] vs Salam [$keys_s])" "timereport/parity"
            fi
        fi
    else
        note_result "SKIP timereport/parity (set SALAM_SELFHOST to the self-hosted binary)" "timereport/parity"
    fi
fi

ALL="$WORK/all-results.txt"
cat "$WORK/results"/* >"$ALL" 2>/dev/null || true
pass=$(grep -c '^PASS' "$ALL")
fail=$(grep -c '^FAIL' "$ALL")
skip=$(grep -c '^SKIP' "$ALL")

njobs=$(wc -l <"$JOBS" 2>/dev/null | tr -d ' ')
ngot=$(find "$WORK/results" -name 'r*' -type f 2>/dev/null | wc -l | tr -d ' ')
: "${njobs:=0}"
: "${ngot:=0}"
if [ "$njobs" -gt 0 ] && [ "$ngot" -lt "$njobs" ]; then
    missing=$((njobs - ngot))
    echo ""
    echo "FAIL harness/incomplete ($missing of $njobs jobs produced no result)"
    echo "  A worker that cannot start writes nothing, so those tests were"
    echo "  neither run nor reported. Counting them as failures rather than"
    echo "  omitting them keeps the summary honest."
    fail=$((fail + missing))
fi
if [ "$fail" -gt 0 ]; then
    echo ""
    echo "==== failed tests ===="
    awk '/^FAIL/ { p = 1 } /^(PASS|SKIP)/ { p = 0 } p' "$ALL"
fi
END=$(date +%s 2>/dev/null || echo 0)
echo "----------------------------------------"
if [ "$START" -gt 0 ] && [ "$END" -ge "$START" ]; then
    echo "RESULT: $pass passed, $fail failed, $skip skipped in $((END - START))s"
else
    echo "RESULT: $pass passed, $fail failed, $skip skipped"
fi
[ "$fail" -eq 0 ]
