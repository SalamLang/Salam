#!/bin/sh

set -eu

REPO="SalamLang/Salam"
RELEASES_URL="https://github.com/$REPO/releases"
ISSUES_URL="https://github.com/$REPO/issues"
RAW_URL="https://raw.githubusercontent.com/$REPO/refs/heads/main"
USER_AGENT="SalamInstaller/2.0 (sh)"

INSTALL_DIR="${SALAM_INSTALL_DIR:-}"
VERSION="${SALAM_VERSION:-}"
PLATFORM="${SALAM_PLATFORM:-}"
PLATFORM_FORCED=0
OS_OPT="${SALAM_OS:-}"
ARCH_OPT="${SALAM_ARCH:-}"
GLIBC_VER=""
GLIBC_FLOOR="2.38"

if [ -n "$PLATFORM" ]; then
    PLATFORM_FORCED=1
fi

API_TOKEN="${GITHUB_TOKEN:-${GH_TOKEN:-}}"

CDN_BASE="https://cdn.salamlang.ir"
if [ -n "${SALAM_CDN+x}" ]; then
    CDN_BASE="$SALAM_CDN"
fi
case "${SALAM_NO_CDN:-}" in
'' | 0) ;;
*) CDN_BASE="" ;;
esac
while :; do
    case "$CDN_BASE" in
    */) CDN_BASE="${CDN_BASE%/}" ;;
    *) break ;;
    esac
done
case "$CDN_BASE" in
https://* | http://127.0.0.1 | http://127.0.0.1:* | http://localhost | http://localhost:*) ;;
*) CDN_BASE="" ;;
esac
CDN_T="${SALAM_CDN_TIMEOUT:-8}"
case "$CDN_T" in
'' | *[!0-9]* | 0) CDN_T=8 ;;
esac
MIRROR_MODE=0
ARCHIVE_FROM="github"
SWAPPING=0
STAGE_DIR=""
BACKUP_DIR=""
MARKER=""
MIRROR_URL=""
MIRROR_WHY=""

MODIFY_PATH=1
if [ -n "${SALAM_NO_MODIFY_PATH:-}" ]; then
    MODIFY_PATH=0
fi

STEP=0
STEPS=7
BAR_SLOTS=24
MAX_TAGS=8
DL_PID=""
WORKDIR=""

if [ -z "${HOME:-}" ]; then
    HOME=$(cd ~ 2>/dev/null && pwd || printf '/tmp')
    export HOME
fi

IS_TTY=0
if [ -t 2 ]; then
    IS_TTY=1
fi

USE_COLOR=$IS_TTY
if [ -n "${NO_COLOR:-}" ] || [ "${TERM:-dumb}" = "dumb" ]; then
    USE_COLOR=0
fi

set_colors() {
    C_OFF=""
    C_STEP=""
    C_GOOD=""
    C_WARN=""
    C_ERR=""
    C_DIM=""
    C_BOLD=""

    if [ "$USE_COLOR" = 1 ]; then
        C_OFF=$(printf '\033[0m')
        C_STEP=$(printf '\033[1;36m')
        C_GOOD=$(printf '\033[1;32m')
        C_WARN=$(printf '\033[1;33m')
        C_ERR=$(printf '\033[1;31m')
        C_DIM=$(printf '\033[2m')
        C_BOLD=$(printf '\033[1m')
    fi
}
set_colors

term_width() {
    _w="${COLUMNS:-}"

    if [ -z "$_w" ] && command -v tput >/dev/null 2>&1; then
        _w=$(tput cols 2>/dev/null || true)
    fi

    if [ -z "$_w" ] && command -v stty >/dev/null 2>&1; then
        _w=$(stty size 2>/dev/null | cut -d' ' -f2 || true)
    fi

    case "$_w" in
    '' | *[!0-9]*) _w=80 ;;
    esac

    if [ "$_w" -lt 40 ] || [ "$_w" -gt 200 ]; then
        _w=80
    fi

    printf '%s' "$_w"
}
WIDTH=$(term_width)

step() {
    STEP=$((STEP + 1))
    printf '\n%s[%d/%d]%s %s\n' "$C_STEP" "$STEP" "$STEPS" "$C_OFF" "$*" >&2
}

info() {
    printf '      %s\n' "$*" >&2
}

field() {
    printf '      %s%-11s%s %s\n' "$C_DIM" "$1" "$C_OFF" "$2" >&2
}

warn() {
    printf '      %swarning:%s %s\n' "$C_WARN" "$C_OFF" "$*" >&2
}

die() {
    if [ "$IS_TTY" = 1 ]; then
        printf '\r' >&2
    fi

    printf '\n%serror:%s %s\n' "$C_ERR" "$C_OFF" "$1" >&2
    shift

    for _line in "$@"; do
        if [ -z "$_line" ]; then
            printf '\n' >&2
        else
            printf '       %s\n' "$_line" >&2
        fi
    done

    printf '\n' >&2
    exit 1
}

spaces() {
    _n=$1
    _s=''

    while [ "$_n" -gt 0 ]; do
        _s="$_s "
        _n=$((_n - 1))
    done

    printf '%s' "$_s"
}

status() {
    if [ "$IS_TTY" != 1 ]; then
        return 0
    fi

    _pad=$((WIDTH - ${#1} - 1))

    if [ "$_pad" -lt 0 ]; then
        _pad=0
    fi

    printf '\r%s%s' "$1" "$(spaces $_pad)" >&2
}

status_end() {
    if [ "$IS_TTY" = 1 ]; then
        printf '\n' >&2
    fi
}

usage() {
    cat >&2 <<'USAGE'

Salam installer for Linux, macOS and the BSDs

Usage:
    install.sh [--dir DIR] [--version X.Y.Z] [--os NAME] [--arch NAME]
        [--platform NAME] [--no-modify-path] [--no-color]

Options:
    -d, --dir DIR        install into DIR (default $HOME/.salam/bin)
    -v, --version X.Y.Z  install this exact release instead of the newest
    --os NAME            install the build for this system instead of the
        detected one: linux, mac, freebsd, openbsd, netbsd, dragonfly
    --arch NAME          install the build for this processor instead of the
        detected one: x86_64, i686, aarch64 (arm64), armhf (armv7),
        riscv64, ppc64le, s390x
    -p, --platform NAME  name the exact release asset (linux, linux-i686,
        linux-aarch64, linux-armhf, mac); overrides --os and --arch
    --no-modify-path     never touch your shell startup files
    --no-color           plain output, no colors
    -h, --help           show this help

Environment:
    SALAM_INSTALL_DIR, SALAM_VERSION, SALAM_OS, SALAM_ARCH, SALAM_PLATFORM,
    SALAM_NO_MODIFY_PATH, NO_COLOR, GITHUB_TOKEN
    SALAM_CDN            mirror tried before GitHub (default
        https://cdn.salamlang.ir; empty turns the mirror off)
    SALAM_NO_CDN=1       never use the mirror

USAGE
}

fmt_size() {
    _n=${1:-0}

    case "$_n" in
    '' | *[!0-9]*) _n=0 ;;
    esac

    if [ "$_n" -ge 1073741824 ]; then
        printf '%d.%d GB' "$((_n / 1073741824))" "$(((_n % 1073741824) * 10 / 1073741824))"
    elif [ "$_n" -ge 1048576 ]; then
        printf '%d.%d MB' "$((_n / 1048576))" "$(((_n % 1048576) * 10 / 1048576))"
    elif [ "$_n" -ge 1024 ]; then
        printf '%d KB' "$((_n / 1024))"
    else
        printf '%d B' "$_n"
    fi
}

fmt_duration() {
    _t=${1:-0}

    case "$_t" in
    '' | *[!0-9]*) _t=0 ;;
    esac

    if [ "$_t" -gt 359999 ]; then
        printf -- '--:--'
        return 0
    fi

    if [ "$_t" -ge 3600 ]; then
        printf '%d:%02d:%02d' "$((_t / 3600))" "$(((_t % 3600) / 60))" "$((_t % 60))"
    else
        printf '%02d:%02d' "$((_t / 60))" "$((_t % 60))"
    fi
}

now_seconds() {
    _s=$(date +%s 2>/dev/null || true)

    case "$_s" in
    '' | *[!0-9]*) _s=0 ;;
    esac

    printf '%s' "$_s"
}

file_size() {
    _b=0

    if [ -f "$1" ]; then
        _b=$(wc -c <"$1" 2>/dev/null | tr -d ' \011\012' || true)
    fi

    case "$_b" in
    '' | *[!0-9]*) _b=0 ;;
    esac

    printf '%s' "$_b"
}

count_files() {
    _c=$(find "$1" -type f 2>/dev/null | wc -l | tr -d ' \011\012' || true)

    case "$_c" in
    '' | *[!0-9]*) _c=0 ;;
    esac

    printf '%s' "$_c"
}

make_bar() {
    _filled=$1
    _i=0
    _bar=''

    while [ "$_i" -lt "$BAR_SLOTS" ]; do
        if [ "$_i" -lt "$_filled" ]; then
            _bar="$_bar#"
        else
            _bar="$_bar."
        fi

        _i=$((_i + 1))
    done

    printf '%s' "$_bar"
}

progress_line() {
    _done=${1:-0}
    _total=${2:-0}
    _tenths=${3:-0}

    _rate='--'
    _speed=0

    if [ "$_tenths" -ge 1 ]; then
        # shellcheck disable=SC2017  # the lost precision is under a byte/s
        _speed=$((_done / _tenths * 10))
        _rate="$(fmt_size $_speed)/s"
    fi

    if [ "$_total" -le 0 ]; then
        printf '      %s  %s' "$(fmt_size $_done)" "$_rate"
        return 0
    fi

    _pct=$((_done * 100 / _total))

    if [ "$_pct" -gt 100 ]; then
        _pct=100
    fi

    _eta='--:--'

    if [ "$_speed" -gt 0 ] && [ "$_done" -le "$_total" ]; then
        _eta=$(fmt_duration $(((_total - _done) / _speed)))
    fi

    printf '      [%s] %3d%%  %s / %s  %s  ETA %s' \
        "$(make_bar $((_pct * BAR_SLOTS / 100)))" "$_pct" \
        "$(fmt_size $_done)" "$(fmt_size $_total)" "$_rate" "$_eta"
}

undo_swap() {
    if [ -z "$BACKUP_DIR" ] || [ ! -d "$BACKUP_DIR" ]; then
        return 0
    fi

    for _old in "$BACKUP_DIR"/*; do
        if [ ! -e "$_old" ]; then
            continue
        fi

        _back="$INSTALL_DIR/$(basename "$_old")"

        if [ -d "$_old" ] || [ -d "$_back" ]; then
            rm -rf "$_back" || return 1
        fi

        mv -f "$_old" "$_back" || return 1
    done

    rm -f "$MARKER"
}

# shellcheck disable=SC2329  # invoked from the traps below
cleanup() {
    if [ -n "$DL_PID" ]; then
        kill "$DL_PID" 2>/dev/null || true
        DL_PID=""
    fi

    if [ "$SWAPPING" = 1 ]; then
        SWAPPING=0
        undo_swap || warn "could not put everything back; run the installer again to finish that"
    fi

    if [ -n "$STAGE_DIR" ] && [ -d "$STAGE_DIR" ]; then
        rm -rf "$STAGE_DIR" || true
    fi

    if [ -n "$WORKDIR" ] && [ -d "$WORKDIR" ]; then
        rm -rf "$WORKDIR" || true
    fi
}

trap cleanup EXIT
trap 'status_end; cleanup; exit 130' INT
trap 'status_end; cleanup; exit 143' TERM
trap 'status_end; cleanup; exit 129' HUP

while [ $# -gt 0 ]; do
    case "$1" in
    --dir | -d)
        if [ $# -lt 2 ]; then
            die "$1 requires a directory"
        fi
        INSTALL_DIR="$2"
        shift 2
        ;;
    --dir=*)
        INSTALL_DIR="${1#--dir=}"
        shift
        ;;
    --version | -v)
        if [ $# -lt 2 ]; then
            die "$1 requires a version"
        fi
        VERSION="$2"
        shift 2
        ;;
    --version=*)
        VERSION="${1#--version=}"
        shift
        ;;
    --os)
        if [ $# -lt 2 ]; then
            die "$1 requires a system name"
        fi
        OS_OPT="$2"
        shift 2
        ;;
    --os=*)
        OS_OPT="${1#--os=}"
        shift
        ;;
    --arch)
        if [ $# -lt 2 ]; then
            die "$1 requires a processor name"
        fi
        ARCH_OPT="$2"
        shift 2
        ;;
    --arch=*)
        ARCH_OPT="${1#--arch=}"
        shift
        ;;
    --platform | -p)
        if [ $# -lt 2 ]; then
            die "$1 requires a platform name"
        fi
        PLATFORM="$2"
        PLATFORM_FORCED=1
        shift 2
        ;;
    --platform=*)
        PLATFORM="${1#--platform=}"
        PLATFORM_FORCED=1
        shift
        ;;
    --no-modify-path)
        MODIFY_PATH=0
        shift
        ;;
    --no-color)
        USE_COLOR=0
        set_colors
        shift
        ;;
    -h | --help | help)
        usage
        exit 0
        ;;
    *)
        usage
        die "unknown option: $1" "run with --help to see what this accepts"
        ;;
    esac
done

VERSION="${VERSION#v}"

DL_TOOL=""
UNAME_S=$(uname -s 2>/dev/null || printf 'unknown')

NET_ERR=""
DL_STATUS=0

net_err_reset() {
    if [ -n "$NET_ERR" ]; then
        : >"$NET_ERR" 2>/dev/null || true
    fi
}

net_error() {
    if [ -z "$NET_ERR" ] || [ ! -s "$NET_ERR" ]; then
        return 1
    fi

    tr -d '\015' <"$NET_ERR" |
        sed -e 's/^[[:space:]]*//' -e '/^$/d' |
        awk '!seen[$0]++' |
        tail -n 3
}

if command -v curl >/dev/null 2>&1; then
    DL_TOOL="curl"
elif command -v wget >/dev/null 2>&1; then
    DL_TOOL="wget"
elif [ "$UNAME_S" = "FreeBSD" ] && command -v fetch >/dev/null 2>&1; then
    DL_TOOL="fetch"
elif command -v ftp >/dev/null 2>&1; then
    case "$UNAME_S" in
    OpenBSD | NetBSD | DragonFly)
        DL_TOOL="ftp"
        ;;
    esac
fi

WGET_FLAGS="--tries=3 --timeout=20"
WGET_MIRROR_FLAGS="--tries=1 --timeout=$CDN_T"

if [ "$DL_TOOL" = "wget" ]; then
    case "$(wget --help 2>&1 | head -n 5 || true)" in
    *BusyBox* | *busybox*)
        WGET_FLAGS="-T 20"
        WGET_MIRROR_FLAGS="-T $CDN_T"
        ;;
    esac
fi

curl_net() {
    if [ "$MIRROR_MODE" = 1 ]; then
        printf '%s' "--retry 0 --proto-redir =https --connect-timeout $CDN_T -y $((CDN_T * 2)) -Y 1024"
    else
        printf '%s' "--retry 3 --retry-delay 2 --connect-timeout 20"
    fi
}

wget_net() {
    if [ "$MIRROR_MODE" = 1 ]; then
        printf '%s' "$WGET_MIRROR_FLAGS"
    else
        printf '%s' "$WGET_FLAGS"
    fi
}

mirror_usable() {
    if [ -z "$CDN_BASE" ]; then
        return 1
    fi

    case "$DL_TOOL" in
    curl | wget) return 0 ;;
    esac

    return 1
}

mirror_url() {
    case "$1" in
    "$RELEASES_URL"/download/*)
        if mirror_usable; then
            printf '%s/releases/%s' "$CDN_BASE" "${1#"$RELEASES_URL"/download/}"
        fi
        ;;
    esac
}

fetch_to_stdout() {
    _auth=""

    case "$1" in
    https://api.github.com/*)
        if [ -n "$API_TOKEN" ]; then
            _auth="Authorization: Bearer $API_TOKEN"
        fi
        ;;
    esac

    case "$DL_TOOL" in
    curl)
        if [ -n "$_auth" ]; then
            curl -fsSL $(curl_net) \
                -A "$USER_AGENT" -H "$_auth" "$1"
        else
            curl -fsSL $(curl_net) \
                -A "$USER_AGENT" "$1"
        fi
        ;;
    wget)
        if [ -n "$_auth" ]; then
            wget $(wget_net) -qO- -U "$USER_AGENT" \
                --header="$_auth" "$1"
        else
            wget $(wget_net) -qO- -U "$USER_AGENT" "$1"
        fi
        ;;
    fetch)
        fetch -q -o - "$1" 2>/dev/null
        ;;
    *)
        ftp -V -o - "$1" 2>/dev/null
        ;;
    esac
}

fetch_to_file() {
    case "$DL_TOOL" in
    curl)
        curl -fsSL $(curl_net) \
            -A "$USER_AGENT" -o "$2" "$1"
        ;;
    wget)
        wget $(wget_net) -q -U "$USER_AGENT" -O "$2" "$1"
        ;;
    fetch)
        fetch -q -o "$2" "$1"
        ;;
    *)
        ftp -V -o "$2" "$1"
        ;;
    esac
}

PROBE_SIZE=0

probe_url() {
    PROBE_SIZE=0
    _headers=""

    case "$DL_TOOL" in
    curl)
        net_err_reset
        if [ "$MIRROR_MODE" = 1 ]; then
            _headers=$(curl -sSL -I --connect-timeout "$CDN_T" --max-time $((CDN_T * 3)) \
                -A "$USER_AGENT" "$1" 2>"${NET_ERR:-/dev/null}" || true)
        else
            _headers=$(curl -sSL -I --connect-timeout 20 --max-time 60 \
                -A "$USER_AGENT" "$1" 2>"${NET_ERR:-/dev/null}" || true)
        fi
        ;;
    wget)
        _headers=$(wget $(wget_net) --spider -S -U "$USER_AGENT" "$1" 2>&1 || true)
        ;;
    fetch)
        _len=$(fetch -s "$1" 2>/dev/null || true)

        case "$_len" in
        '' | *[!0-9]*) return 1 ;;
        esac

        PROBE_SIZE=$_len
        return 0
        ;;
    *)
        return 2
        ;;
    esac

    if [ -z "$_headers" ]; then
        return 2
    fi

    _headers=$(printf '%s\n' "$_headers" | tr -d '\015')

    _code=$(printf '%s\n' "$_headers" |
        sed -n 's#^ *HTTP/[0-9.]* *\([0-9][0-9][0-9]\).*#\1#p' | tail -n 1)

    if [ -z "$_code" ]; then
        return 2
    fi

    case "$_code" in
    2??) ;;
    *) return 1 ;;
    esac

    _len=$(printf '%s\n' "$_headers" |
        sed -n 's/^ *[Cc]ontent-[Ll]ength: *\([0-9][0-9]*\).*/\1/p' | tail -n 1)

    case "$_len" in
    '' | *[!0-9]*) _len=0 ;;
    esac

    PROBE_SIZE=$_len
    return 0
}

NAP="1"
NAP_TENTHS=10

pick_nap() {
    if sleep 0.25 2>/dev/null; then
        NAP="0.25"
        NAP_TENTHS=2
    else
        NAP="1"
        NAP_TENTHS=10
    fi
}

nap() {
    sleep "$NAP" 2>/dev/null || sleep 1
}

elapsed_tenths() {
    _wall=$((($(now_seconds) - $1) * 10))

    if [ "$_wall" -gt "$2" ]; then
        printf '%s' "$_wall"
    else
        printf '%s' "$2"
    fi
}

fetch_resume() {
    case "$DL_TOOL" in
    curl)
        if [ "$MIRROR_MODE" = 1 ]; then
            curl -fsSL --proto-redir =https --connect-timeout "$CDN_T" -y $((CDN_T * 2)) -Y 1024 \
                -C - -A "$USER_AGENT" -o "$2" "$1"
        else
            curl -fsSL --connect-timeout 20 -y 60 -Y 1 -C - -A "$USER_AGENT" -o "$2" "$1"
        fi
        ;;
    wget)
        # shellcheck disable=SC2046  # the flags are meant to split
        wget $(wget_net) -c -q -U "$USER_AGENT" -O "$2" "$1"
        ;;
    *)
        rm -f "$2"
        fetch_to_file "$1" "$2"
        ;;
    esac
}

download_file() {
    _stalls=0
    _limit=4

    if [ "$MIRROR_MODE" = 1 ]; then
        _limit=1
    fi

    while :; do
        _before=0

        if [ -f "$2" ]; then
            _before=$(file_size "$2")
        fi

        if [ "$_before" -gt 0 ]; then
            info "resuming after $(fmt_size "$_before")"
        fi

        if download_once "$1" "$2" "${3:-0}"; then
            return 0
        fi

        case "$(net_error || true)" in
        *416*)
            if [ -s "$2" ]; then
                return 0
            fi
            ;;
        *404*)
            return 1
            ;;
        esac

        if [ "$DL_STATUS" = 33 ] || [ "$DL_STATUS" = 36 ]; then
            rm -f "$2"
        fi

        _after=0

        if [ -f "$2" ]; then
            _after=$(file_size "$2")
        fi

        if [ "$_after" -gt "$_before" ]; then
            _stalls=0
        else
            _stalls=$((_stalls + 1))

            if [ "$_stalls" -ge "$_limit" ]; then
                return 1
            fi

            sleep $((_stalls * 2))
        fi

        warn "the download was interrupted; trying again"
    done
}

download_once() {
    _url=$1
    _dest=$2
    _total=${3:-0}

    _start=$(now_seconds)
    _tenths=0

    net_err_reset
    DL_STATUS=0

    fetch_resume "$_url" "$_dest" >/dev/null 2>"${NET_ERR:-/dev/null}" &
    DL_PID=$!

    if [ "$IS_TTY" = 1 ]; then
        while kill -0 "$DL_PID" 2>/dev/null; do
            status "$(progress_line "$(file_size "$_dest")" "$_total" \
                "$(elapsed_tenths "$_start" "$_tenths")")"
            nap
            _tenths=$((_tenths + NAP_TENTHS))
        done
    fi

    if wait "$DL_PID"; then
        _rc=0
    else
        _rc=$?
    fi

    DL_STATUS=$_rc
    DL_PID=""

    if [ "$_rc" != 0 ] || [ ! -s "$_dest" ]; then
        status_end
        return 1
    fi

    _got=$(file_size "$_dest")

    if [ "$IS_TTY" = 1 ]; then
        status "$(progress_line "$_got" "$_total" "$(elapsed_tenths "$_start" "$_tenths")")"
        status_end
    else
        info "downloaded $(fmt_size "$_got")"
    fi

    return 0
}

spin_wait() {
    _pid=$1
    _label=$2
    _dir=${3:-}
    _start=$(now_seconds)
    _frame=0

    if [ "$IS_TTY" = 1 ]; then
        while kill -0 "$_pid" 2>/dev/null; do
            case $((_frame % 4)) in
            0) _mark='-' ;;
            1) _mark="\\" ;;
            2) _mark='|' ;;
            *) _mark='/' ;;
            esac

            _detail=""

            if [ -n "$_dir" ] && [ -d "$_dir" ]; then
                _detail=", $(count_files "$_dir") files"
            fi

            status "      $_mark $_label ($(fmt_duration $(($(now_seconds) - _start)))$_detail)"

            _frame=$((_frame + 1))
            nap
        done

        status_end
    fi

    if wait "$_pid"; then
        return 0
    fi

    return 1
}

latest_tag_via_redirect() {
    _location=""

    case "$DL_TOOL" in
    curl)
        _location=$(curl -fsS -o /dev/null -A "$USER_AGENT" \
            -w '%{redirect_url}' --connect-timeout 20 --max-time 30 \
            "$RELEASES_URL/latest" 2>/dev/null || true)
        ;;
    wget)
        _location=$(wget $WGET_FLAGS --max-redirect=0 -S --spider \
            -U "$USER_AGENT" "$RELEASES_URL/latest" 2>&1 |
            tr -d '\015' | sed -n 's/^ *[Ll]ocation: *//p' | tail -n 1 || true)
        ;;
    esac

    printf '%s\n' "$_location" |
        sed -n 's#.*/releases/tag/\([^/?#[:space:]]*\).*#\1#p'
}

tags_via_atom() {
    fetch_to_stdout "$RELEASES_URL.atom" 2>/dev/null |
        tr '<' '\012' |
        sed -n 's#.*/releases/tag/\([^"]*\)".*#\1#p' || true
}

tags_via_api() {
    fetch_to_stdout "https://api.github.com/repos/$REPO/releases?per_page=10" 2>/dev/null |
        tr ',' '\012' |
        sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' || true
}

mirror_tags() {
    MIRROR_MODE=1

    _mt=$(fetch_to_stdout "$CDN_BASE/releases/tags.txt" 2>/dev/null |
        tr -d '\015' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -n "$MAX_TAGS" || true)

    if [ -z "$_mt" ]; then
        _mt=$(fetch_to_stdout "$CDN_BASE/releases/latest" 2>/dev/null |
            tr -d '\015' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -n 1 || true)
    fi

    MIRROR_MODE=0
    printf '%s\n' "$_mt"
}

candidate_tags() {
    if mirror_usable; then
        _tags=$(mirror_tags)

        if [ -n "$(printf '%s' "$_tags" | tr -d ' \011\012')" ]; then
            printf '%s\n' "$_tags"
            return 0
        fi
    fi

    _tags=$({
        latest_tag_via_redirect
        tags_via_atom
    } 2>/dev/null || true)

    if [ -z "$(printf '%s' "$_tags" | tr -d ' \011\012')" ]; then
        _tags=$(tags_via_api || true)
    fi

    printf '%s\n' "$_tags" |
        tr -d ' \011\015' |
        grep -v 'nightly' |
        grep -E '^v?[0-9]+\.[0-9]+\.[0-9]+' |
        awk '!seen[$0]++' |
        head -n "$MAX_TAGS" || true
}

asset_url() {
    printf '%s/download/v%s/salam-%s-%s.%s' "$RELEASES_URL" "$1" "$1" "$2" "$3"
}

# unpack_xz TOOL ARCHIVE DIR
unpack_xz() {
    case "$1" in
    tar | bsdtar) "$1" -xf "$2" -C "$3" ;;
    xz) xz -dc "$2" | tar -xf - -C "$3" ;;
    salam) "$INSTALL_DIR/salam" unpack "$2" "$3" ;;
    *) "$1" -c 'import sys,tarfile; tarfile.open(sys.argv[1], "r:xz").extractall(sys.argv[2])' "$2" "$3" ;;
    esac
}

# The .tar.xz release is about 40% smaller than the .zip, but tar often
# comes without xz. Each tool has to unpack a 128 byte sample made the same way
# as the releases (x86 filter, 64 MiB dictionary) before it is trusted.
pick_xz_tool() {
    XZ_TOOL=""
    _sample="$WORKDIR/sample.tar.xz"

    {
        printf '\375\067\172\130\132\000\000\001\151\042\336\066\004\301\102\200'
        printf '\020\004\000\041\001\034\000\000\000\000\000\000\015\277\057\100'
        printf '\340\007\377\000\072\135\000\067\232\274\033\240\242\121\067\257'
        printf '\301\025\153\037\106\174\105\350\300\151\015\106\126\342\264\370'
        printf '\253\021\311\255\336\175\013\164\122\347\304\274\010\131\334\137'
        printf '\116\071\277\354\143\246\025\253\143\131\153\065\222\063\260\000'
        printf '\000\000\000\000\023\037\153\167\000\001\132\200\020\000\000\000'
        printf '\101\030\277\217\076\060\015\213\002\000\000\000\000\001\131\132'
    } >"$_sample"

    for _tool in tar bsdtar xz salam python3 python; do
        if [ "$_tool" = "salam" ]; then
            [ -x "$INSTALL_DIR/salam" ] || continue
        elif ! command -v "$_tool" >/dev/null 2>&1; then
            continue
        fi

        rm -rf "$WORKDIR/sample"
        mkdir -p "$WORKDIR/sample"

        if unpack_xz "$_tool" "$_sample" "$WORKDIR/sample" >/dev/null 2>&1 &&
            [ "$(cat "$WORKDIR/sample/ok" 2>/dev/null || true)" = "ok" ]; then
            XZ_TOOL="$_tool"
            break
        fi
    done

    rm -rf "$WORKDIR/sample" "$_sample"
}

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{print $1}'
    elif command -v sha256 >/dev/null 2>&1; then
        sha256 -q "$1"
    elif command -v openssl >/dev/null 2>&1; then
        openssl dgst -sha256 "$1" | awk '{print $NF}'
    else
        return 1
    fi
}

is_archive() {
    [ "$(file_size "$1")" -ge 1024 ] || return 1

    case "$ASSET" in
    *.tar.xz) [ "$(dd if="$1" bs=1 skip=1 count=4 2>/dev/null || true)" = "7zXZ" ] ;;
    *) [ "$(dd if="$1" bs=1 count=2 2>/dev/null || true)" = "PK" ] ;;
    esac
}

published_checksum() {
    WANT=""
    _try=1

    while [ "$_try" -le 5 ]; do
        _unpublished=0

        for _src in "$URL.sha256" "$(mirror_url "$URL.sha256")"; do
            if [ -z "$_src" ]; then
                continue
            fi

            if [ "$_src" != "$URL.sha256" ]; then
                MIRROR_MODE=1
            fi

            net_err_reset
            _body=$(fetch_to_stdout "$_src" 2>"${NET_ERR:-/dev/null}" || true)
            MIRROR_MODE=0
            _sum=$(printf '%s\n' "$_body" | awk 'NF {print $1; exit}' | tr 'A-F' 'a-f')

            case "$_sum" in
            *[!0-9a-f]* | "") ;;
            *)
                if [ "${#_sum}" = 64 ]; then
                    WANT=$_sum
                    return 0
                fi
                ;;
            esac

            if [ "$_src" = "$URL.sha256" ]; then
                case "$DL_TOOL" in
                curl)
                    case "$(net_error || true)" in
                    *404*) _unpublished=1 ;;
                    esac
                    ;;
                wget)
                    # shellcheck disable=SC2046  # the flags are meant to split
                    if wget $(wget_net) -S --spider -U "$USER_AGENT" "$_src" 2>&1 | grep -q ' 404 '; then
                        _unpublished=1
                    fi
                    ;;
                fetch)
                    if fetch -o /dev/null "$_src" 2>&1 | grep -qi 'not found'; then
                        _unpublished=1
                    fi
                    ;;
                *)
                    if ftp -V -o /dev/null "$_src" 2>&1 | grep -qiE '404|not found'; then
                        _unpublished=1
                    fi
                    ;;
                esac
            fi
        done

        if [ "$_unpublished" = 1 ]; then
            return 1
        fi

        sleep "$_try"
        _try=$((_try + 1))
    done

    return 2
}

need_sha_tool() {
    die "could not compute the checksum of $ASSET, so it cannot be verified" \
        "install sha256sum, shasum or openssl and run the installer again" \
        "or set SALAM_SKIP_CHECKSUM=1 to install without verifying; nothing was changed"
}

mirror_archive_ok() {
    if [ -n "${SALAM_SKIP_CHECKSUM:-}" ]; then
        return 0
    fi

    _msum=""

    for _try in 1 2 3; do
        MIRROR_MODE=1
        _msum=$(fetch_to_stdout "$1.sha256" 2>/dev/null | awk 'NF {print $1; exit}' | tr 'A-F' 'a-f' || true)
        MIRROR_MODE=0

        if [ "${#_msum}" = 64 ]; then
            break
        fi

        sleep "$_try"
    done

    case "$_msum" in
    *[!0-9a-f]* | "") return 2 ;;
    esac

    if [ "${#_msum}" != 64 ]; then
        return 2
    fi

    if ! _got=$(sha256_of "$ARCHIVE") || [ -z "$_got" ]; then
        need_sha_tool
    fi

    if [ "$_msum" != "$(printf '%s' "$_got" | tr 'A-F' 'a-f')" ]; then
        return 1
    fi

    info "sha256 verified: $_msum (mirror)"
}

check_archive() {
    if [ -n "${SALAM_SKIP_CHECKSUM:-}" ]; then
        warn "SALAM_SKIP_CHECKSUM is set; the archive was not verified"
        return 0
    fi

    if published_checksum; then
        _found=0
    else
        _found=$?
    fi

    if [ "$_found" = 1 ]; then
        warn "no checksum is published for $ASSET; the archive was not verified"
        return 0
    fi

    if [ "$_found" != 0 ]; then
        die "could not download the checksum of $ASSET, so it cannot be verified" \
            "nothing was changed; run the installer again, the download is kept"
    fi

    if ! _got=$(sha256_of "$ARCHIVE") || [ -z "$_got" ]; then
        need_sha_tool
    fi

    _got=$(printf '%s' "$_got" | tr 'A-F' 'a-f')

    if [ "$WANT" != "$_got" ]; then
        MISMATCH="expected $WANT, got $_got"
        return 1
    fi

    info "sha256 verified: $_got"
}

printf '\n' >&2
printf '  %sSalam Programming Language installer%s\n' "$C_GOOD" "$C_OFF" >&2
printf '  https://github.com/%s\n' "$REPO" >&2
printf '  ------------------------------------\n' >&2

step "Checking this machine"

if [ -z "$DL_TOOL" ]; then
    die "neither curl nor wget is installed, and the installer needs one of them" \
        "  Debian/Ubuntu : apt install curl" \
        "  Fedora/RHEL   : dnf install curl" \
        "  Alpine        : apk add curl" \
        "  FreeBSD       : pkg install curl" \
        "  macOS         : curl is already there; check your PATH" \
        "or download a release archive by hand from $RELEASES_URL"
fi

OS_NAME=$(uname -s 2>/dev/null || printf 'unknown')
ARCH=$(uname -m 2>/dev/null || printf 'unknown')
OS_LABEL="$OS_NAME"
LIBC=""

case "$OS_NAME" in
Linux)
    KERNEL="linux"

    if [ -r /etc/os-release ]; then
        OS_LABEL=$(
            . /etc/os-release 2>/dev/null || true
            printf '%s' "${PRETTY_NAME:-${NAME:-Linux}}"
        )
    elif [ -r /etc/alpine-release ]; then
        OS_LABEL="Alpine Linux $(cat /etc/alpine-release 2>/dev/null || true)"
    fi

    if [ -z "$OS_LABEL" ]; then
        OS_LABEL="Linux"
    fi

    LIBC=""

    if command -v ldd >/dev/null 2>&1; then
        case "$(ldd --version 2>&1 | head -n 1 || true)" in
        *musl*) LIBC="musl" ;;
        *GLIBC* | *GNU* | *glibc*) LIBC="glibc" ;;
        esac
    fi

    if [ -z "$LIBC" ] && [ -r /etc/alpine-release ]; then
        LIBC="musl"
    fi

    if [ -z "$LIBC" ]; then
        for _loader in /lib64/ld-linux-*.so.* /lib/ld-linux*.so.*; do
            if [ -e "$_loader" ]; then
                LIBC="glibc"
                break
            fi
        done
    fi

    if [ -z "$LIBC" ]; then
        for _loader in /lib/ld-musl-*.so.*; do
            if [ -e "$_loader" ]; then
                LIBC="musl"
                break
            fi
        done
    fi

    case "$(uname -o 2>/dev/null || true)" in
    Android) LIBC="bionic" ;;
    esac

    if [ -n "${TERMUX_VERSION:-}" ]; then
        LIBC="bionic"
        OS_LABEL="Android (Termux ${TERMUX_VERSION})"
    fi

    if [ -z "$LIBC" ]; then
        LIBC="unknown"
    fi

    if [ "$LIBC" = "glibc" ] && command -v ldd >/dev/null 2>&1; then
        GLIBC_VER=$(ldd --version 2>&1 | head -n 1 |
            grep -oE '[0-9]+\.[0-9]+' | tail -n 1 || true)
    fi
    ;;
Darwin)
    KERNEL="mac"

    if command -v sw_vers >/dev/null 2>&1; then
        OS_LABEL="macOS $(sw_vers -productVersion 2>/dev/null || true)"
    else
        OS_LABEL="macOS $(uname -r 2>/dev/null || true)"
    fi
    ;;
FreeBSD)
    KERNEL="bsd"
    BSD_KIND="freebsd"

    if command -v freebsd-version >/dev/null 2>&1; then
        OS_LABEL="FreeBSD $(freebsd-version 2>/dev/null || true)"
    else
        OS_LABEL="FreeBSD $(uname -r 2>/dev/null || true)"
    fi
    ;;
OpenBSD | NetBSD | DragonFly)
    KERNEL="bsd"
    BSD_KIND=$(printf '%s' "$OS_NAME" | tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz')
    OS_LABEL="$OS_NAME $(uname -r 2>/dev/null || true)"
    ;;
SunOS | AIX | Haiku | GNU | *)
    case "$OS_NAME" in
    MINGW* | MSYS* | CYGWIN* | Windows_NT)
        die "this is a Windows shell, and Windows has its own installer" \
            "run install.bat, or from Command Prompt or PowerShell:" \
            "  powershell -NoProfile -ExecutionPolicy Bypass -Command \"irm $RAW_URL/install.ps1 | iex\""
        ;;
    esac

    KERNEL="other"
    OS_LABEL="$OS_NAME $(uname -r 2>/dev/null || true)"
    ;;
esac

if [ -n "$OS_OPT" ]; then
    _want=$(printf '%s' "$OS_OPT" | tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz')
    _kernel_before="$KERNEL"
    case "$_want" in
    linux)
        KERNEL="linux"
        ;;
    mac | macos | darwin | osx)
        KERNEL="mac"
        ;;
    freebsd | openbsd | netbsd | dragonfly)
        KERNEL="bsd"
        BSD_KIND="$_want"
        ;;
    *)
        die "unknown --os value: $OS_OPT" \
            "use one of: linux, mac, freebsd, openbsd, netbsd, dragonfly"
        ;;
    esac

    if [ "$KERNEL" != "$_kernel_before" ] || [ "$KERNEL" = "bsd" ]; then
        OS_LABEL="$_want (chosen with --os, this machine runs $OS_NAME)"
        if [ "$KERNEL" = "linux" ] && [ -z "$LIBC" ]; then
            LIBC="unknown"
        fi
    fi
fi

if [ -n "$ARCH_OPT" ]; then
    _want=$(printf '%s' "$ARCH_OPT" | tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz')
    case "$_want" in
    x86_64 | x86-64 | x64 | amd64) ARCH="x86_64" ;;
    i686 | i386 | x86 | ia32) ARCH="i686" ;;
    aarch64 | arm64) ARCH="aarch64" ;;
    armhf | armv7 | armv7l | arm) ARCH="armv7l" ;;
    riscv64) ARCH="riscv64" ;;
    ppc64le) ARCH="ppc64le" ;;
    s390x) ARCH="s390x" ;;
    *)
        die "unknown --arch value: $ARCH_OPT" \
            "use one of: x86_64, i686, aarch64 (arm64), armhf (armv7), riscv64, ppc64le, s390x"
        ;;
    esac
fi

if [ "$KERNEL" = "mac" ]; then
    case "$ARCH" in
    x86_64 | aarch64 | arm64) ;;
    *)
        if [ -n "$ARCH_OPT" ] || [ -n "$OS_OPT" ]; then
            die "macOS builds exist for x86_64 and arm64 only, not $ARCH" \
                "pick one with --arch x86_64 or --arch arm64"
        fi
        ;;
    esac
fi

glibc_below_floor() {
    [ "$LIBC" = "glibc" ] || return 1
    [ -n "$GLIBC_VER" ] || return 1
    case "$GLIBC_VER" in
    *.*) ;;
    *) return 1 ;;
    esac
    _need_maj=${GLIBC_FLOOR%%.*}
    _need_min=${GLIBC_FLOOR#*.}
    _have_maj=${GLIBC_VER%%.*}
    _have_min=${GLIBC_VER#*.}
    [ "$_have_maj" -lt "$_need_maj" ] && return 0
    [ "$_have_maj" -gt "$_need_maj" ] && return 1
    [ "$_have_min" -lt "$_need_min" ]
}

if [ -n "$PLATFORM" ]; then
    PLATFORMS="$PLATFORM"
else
    case "$KERNEL" in
    linux)
        case "$ARCH" in
        x86_64 | amd64)
            if [ "$LIBC" = "musl" ] || [ "$LIBC" = "unknown" ] ||
                glibc_below_floor; then
                PLATFORMS="linux-x86_64-musl linux-musl linux-x86_64 linux"
            else
                PLATFORMS="linux-x86_64 linux linux-x86_64-musl linux-musl"
            fi
            ;;
        i386 | i486 | i586 | i686 | x86) PLATFORMS="linux-i686" ;;
        aarch64 | arm64 | armv8*) PLATFORMS="linux-aarch64 linux-arm64" ;;
        armv7* | armv6* | arm) PLATFORMS="linux-armhf linux-arm" ;;
        riscv64) PLATFORMS="linux-riscv64" ;;
        ppc64le) PLATFORMS="linux-ppc64le" ;;
        s390x) PLATFORMS="linux-s390x" ;;
        *) PLATFORMS="" ;;
        esac
        ;;
    mac)
        case "$ARCH" in
        arm64 | aarch64) PLATFORMS="macos-arm64 mac mac-aarch64 mac-arm64" ;;
        *) PLATFORMS="macos-x86_64 mac mac-x86_64" ;;
        esac
        ;;
    bsd)
        case "$ARCH" in
        amd64 | x86_64) PLATFORMS="$BSD_KIND $BSD_KIND-x86_64" ;;
        aarch64 | arm64) PLATFORMS="$BSD_KIND-aarch64 $BSD_KIND-arm64" ;;
        i386 | i686) PLATFORMS="$BSD_KIND-i686 $BSD_KIND-i386" ;;
        *) PLATFORMS="$BSD_KIND" ;;
        esac
        ;;
    *)
        PLATFORMS=""
        ;;
    esac
fi

field "system" "$OS_LABEL"
if [ -n "$ARCH_OPT" ]; then
    field "machine" "$ARCH (chosen with --arch)"
else
    field "machine" "$ARCH"
fi

if [ -n "$LIBC" ]; then
    if [ -n "$GLIBC_VER" ]; then
        field "libc" "$LIBC $GLIBC_VER"
    else
        field "libc" "$LIBC"
    fi
fi

field "downloader" "$DL_TOOL"

if [ -z "$PLATFORMS" ]; then
    die "no Salam build is published for $OS_NAME on $ARCH" \
        "if a build exists under another name, point at it directly:" \
        "  install.sh --os NAME --arch NAME" \
        "  install.sh --platform NAME" \
        "otherwise please open an issue so we know it is wanted: $ISSUES_URL"
fi

field "asset" "$(printf '%s' "$PLATFORMS" | cut -d' ' -f1)"

if [ "$KERNEL" = "bsd" ] && [ "$PLATFORM_FORCED" = 0 ]; then
    warn "no native $OS_NAME build is published yet"
    info "checking anyway, in case one has been added since"
fi

if [ "$KERNEL" = "linux" ] && [ "$LIBC" = "musl" ]; then
    info "this system uses musl, so the fully static build is preferred"
    info "if this release predates it, install a glibc shim (apk add gcompat) or"
    info "use the Docker image: docker run --rm -it salamlang/salam"
fi

if [ "$KERNEL" = "linux" ] && glibc_below_floor; then
    info "glibc $GLIBC_VER is older than the $GLIBC_FLOOR the glibc bundles need"
    info "preferring the fully static build, which loads no libc at all"
fi

if [ "$KERNEL" = "linux" ] && [ "$LIBC" = "bionic" ]; then
    warn "this looks like Android/Termux, whose libc is bionic, not glibc"
    info "the published Linux builds may refuse to start here"
fi

if [ -z "$INSTALL_DIR" ]; then
    INSTALL_DIR="$HOME/.salam/bin"
fi

TILDE='~'

tidy_path() {
    printf '%s' "$1" | sed \
        -e 's#//*#/#g' -e 's#/\./#/#g' \
        -e 's#//*#/#g' -e 's#/\./#/#g' \
        -e 's#/\.$##' -e 's#\(.\)/*$#\1#'
}

case "$INSTALL_DIR" in
/*) ;;
"$TILDE") INSTALL_DIR="$HOME" ;;
"$TILDE"/*) INSTALL_DIR="$HOME/${INSTALL_DIR#"$TILDE"/}" ;;
*) INSTALL_DIR="$PWD/$INSTALL_DIR" ;;
esac

INSTALL_DIR=$(tidy_path "$INSTALL_DIR")
DEFAULT_DIR=$(tidy_path "$HOME/.salam/bin")

field "install to" "$INSTALL_DIR"

STAGE_DIR="$INSTALL_DIR/.salam-new"
BACKUP_DIR="$INSTALL_DIR/.salam-old"
MARKER="$BACKUP_DIR/.swapping"

if [ -f "$MARKER" ]; then
    if ! undo_swap; then
        die "could not put back the version an interrupted update was replacing" \
            "its files are kept in $BACKUP_DIR" \
            "close anything using $INSTALL_DIR and run the installer again"
    fi

    info "put back the version an interrupted update was replacing"
fi

PREVIOUS=""

if [ -x "$INSTALL_DIR/salam" ]; then
    PREVIOUS=$("$INSTALL_DIR/salam" version --short 2>/dev/null | head -n 1 | tr -d '\015' || true)
fi

if [ -n "$PREVIOUS" ]; then
    field "installed" "$PREVIOUS (will be replaced)"
fi

if [ "$IS_TTY" = 1 ]; then
    pick_nap
fi

WORKDIR=$(mktemp -d 2>/dev/null || mktemp -d -t salam 2>/dev/null || true)

if [ -z "$WORKDIR" ]; then
    WORKDIR="${TMPDIR:-/tmp}/salam-install-$$"
    mkdir -p "$WORKDIR" || die "could not create a temporary directory in ${TMPDIR:-/tmp}"
fi

ARCHIVE=""
EXTRACT_DIR="$WORKDIR/extracted"
NET_ERR="$WORKDIR/net.err"

step "Choosing the release to install"

TAG=""
ASSET=""
URL=""
TOTAL=0
PROBE_BLOCKED=0

pick_xz_tool

FORMATS="zip"

if [ -n "$XZ_TOOL" ]; then
    FORMATS="tar.xz zip"
fi

try_platforms() {
    for _plat in $PLATFORMS; do
        # Both formats are asked of the mirror before GitHub: where GitHub is
        # blocked, a .zip from the mirror beats waiting for a .tar.xz.
        for _ext in $FORMATS; do
            _try=$(asset_url "$1" "$_plat" "$_ext")
            _mtry=$(mirror_url "$_try")

            if [ -z "$_mtry" ]; then
                break
            fi

            MIRROR_MODE=1

            if probe_url "$_mtry"; then
                MIRROR_MODE=0
                PLATFORM="$_plat"
                ASSET="salam-$1-$_plat.$_ext"
                URL="$_try"
                TOTAL=$PROBE_SIZE
                return 0
            else
                _probe=$?
            fi

            MIRROR_MODE=0

            if [ "$_probe" = 2 ]; then
                break
            fi
        done

        for _ext in $FORMATS; do
            _try=$(asset_url "$1" "$_plat" "$_ext")

            if probe_url "$_try"; then
                PLATFORM="$_plat"
                ASSET="salam-$1-$_plat.$_ext"
                URL="$_try"
                TOTAL=$PROBE_SIZE
                return 0
            elif [ "$?" = 2 ]; then
                PROBE_BLOCKED=1
                break
            fi
        done
    done

    return 1
}

if [ -n "$VERSION" ]; then
    info "requested version: $VERSION"

    if ! try_platforms "$VERSION"; then
        PLATFORM=$(printf '%s' "$PLATFORMS" | cut -d' ' -f1)
        ASSET="salam-$VERSION-$PLATFORM.zip"
        URL=$(asset_url "$VERSION" "$PLATFORM" zip)
        TOTAL=0
    fi

    TAG="v$VERSION"
else
    info "asking GitHub for the newest release with a matching asset"

    TAGS=$(candidate_tags)

    if [ -z "$TAGS" ]; then
        die "could not reach GitHub to list releases" \
            "check your internet connection and any proxy settings," \
            "or pass --version X.Y.Z to skip the lookup entirely"
    fi

    SHOWN=$(printf '%s\n' "$TAGS" | head -n 4 | tr '\012' ' ')

    if [ "$(printf '%s\n' "$TAGS" | wc -l | tr -d ' \011\012')" -gt 4 ]; then
        SHOWN="$SHOWN..."
    fi

    info "recent releases: $SHOWN"

    for _tag in $TAGS; do
        _version="${_tag#v}"

        status "      checking $_tag..."

        if try_platforms "$_version"; then
            status_end
            info "$_tag publishes $ASSET"

            TAG="$_tag"
            VERSION="$_version"
            break
        fi

        status_end

        if [ "$PROBE_BLOCKED" = 1 ]; then
            break
        fi

        info "$_tag has nothing for this platform, trying the one before it"
    done

    if [ -z "$URL" ] && [ "$PLATFORM_FORCED" = 0 ] && [ "$PROBE_BLOCKED" = 0 ]; then
        if [ "$KERNEL" = "bsd" ] || [ "$KERNEL" = "other" ]; then
            NO_BUILD="no release publishes a build for $OS_NAME"
            PUBLISHED="Salam publishes Linux, macOS and Windows builds today."

            case "${BSD_KIND:-}" in
            freebsd)
                die "$NO_BUILD" \
                    "$PUBLISHED" \
                    "" \
                    "FreeBSD can run the Linux build through its compatibility layer:" \
                    "  1. enable it once, as root:  sysrc linux_enable=YES && service linux start" \
                    "  2. add a Linux userland:     pkg install linux_base-rl9  (or linux_base-c7)" \
                    "  3. run this installer again: sh install.sh --platform linux" \
                    "" \
                    "Want a native build? Say so at $ISSUES_URL"
                ;;
            netbsd | dragonfly)
                die "$NO_BUILD" \
                    "$PUBLISHED" \
                    "" \
                    "With COMPAT_LINUX in your kernel and a Linux userland installed," \
                    "the Linux build works here: sh install.sh --platform linux" \
                    "" \
                    "Want a native build? Say so at $ISSUES_URL"
                ;;
            openbsd)
                die "$NO_BUILD" \
                    "$PUBLISHED" \
                    "" \
                    "OpenBSD dropped Linux emulation in 5.8, so there is nothing to" \
                    "fall back to here - a native build is the only way." \
                    "" \
                    "Want one? Say so at $ISSUES_URL"
                ;;
            *)
                die "$NO_BUILD" \
                    "$PUBLISHED" \
                    "if this system can run Linux binaries: sh install.sh --platform linux" \
                    "otherwise please open an issue so we know it is wanted: $ISSUES_URL"
                ;;
            esac
        fi
    fi

    if [ -z "$URL" ]; then
        TAG=$(printf '%s\n' "$TAGS" | head -n 1)
        VERSION="${TAG#v}"
        PLATFORM=$(printf '%s' "$PLATFORMS" | cut -d' ' -f1)
        ASSET="salam-$VERSION-$PLATFORM.zip"
        URL=$(asset_url "$VERSION" "$PLATFORM" zip)
        TOTAL=0

        if [ "$PROBE_BLOCKED" = 1 ]; then
            info "the header check got no answer; trying $TAG directly"
        else
            info "no recent release advertised one; trying $TAG directly anyway"
        fi
    fi
fi

step "Downloading $ASSET"

CACHE_DIR="$INSTALL_DIR/.salam-download"

if ! mkdir -p "$CACHE_DIR" 2>/dev/null || [ ! -w "$CACHE_DIR" ]; then
    CACHE_DIR="$WORKDIR"
fi

ARCHIVE="$CACHE_DIR/$ASSET"

MIRROR_URL=$(mirror_url "$URL")
MIRROR_TRIED=0

if [ -n "$MIRROR_URL" ]; then
    MIRROR_TRIED=1
    info "mirror: $MIRROR_URL"

    if [ "$TOTAL" -gt 0 ]; then
        info "size: $(fmt_size "$TOTAL")"
    fi

    MIRROR_MODE=1
    ARCHIVE="$CACHE_DIR/$ASSET.mirror"

    if download_file "$MIRROR_URL" "$ARCHIVE" "$TOTAL"; then
        MIRROR_MODE=0

        if ! is_archive "$ARCHIVE"; then
            warn "the mirror did not send a release archive; trying GitHub instead"
            rm -f "$ARCHIVE"
        elif mirror_archive_ok "$MIRROR_URL"; then
            ARCHIVE_FROM="mirror"
        elif [ "$?" = 1 ]; then
            warn "the mirror copy does not match its checksum; trying GitHub instead"
            rm -f "$ARCHIVE"
        else
            warn "the mirror sent no usable checksum; trying GitHub instead"
        fi
    else
        MIRROR_MODE=0
        MIRROR_WHY=$(net_error | head -n 1 || true)
        warn "the mirror at $CDN_BASE did not answer${MIRROR_WHY:+ ($MIRROR_WHY)}; trying GitHub instead"
    fi

    MIRROR_MODE=0
fi

if [ "$ARCHIVE_FROM" != "mirror" ]; then
    ARCHIVE="$CACHE_DIR/$ASSET"
    info "$URL"

    if [ "$TOTAL" -gt 0 ]; then
        info "size: $(fmt_size "$TOTAL")"
    fi
fi

if [ "$ARCHIVE_FROM" != "mirror" ] && ! download_file "$URL" "$ARCHIVE" "$TOTAL"; then
    NET_WHY=$(net_error || true)

    if [ -n "$NET_WHY" ]; then
        warn "$DL_TOOL said:"

        printf '%s\n' "$NET_WHY" | while IFS= read -r _line; do
            info "  $_line"
        done
    elif [ "$DL_STATUS" != 0 ]; then
        warn "$DL_TOOL exited with status $DL_STATUS"
    fi

    TRIED="$URL"

    if [ "$MIRROR_TRIED" = 1 ]; then
        TRIED="$MIRROR_URL (mirror) and $URL (GitHub)"
    fi

    case "$NET_WHY" in
    *404*)
        die "could not download $ASSET" \
            "tried $TRIED" \
            "that release publishes no $PLATFORM asset" \
            "browse what is available at $RELEASES_URL"
        ;;
    esac

    die "could not download $ASSET" \
        "tried $TRIED" \
        "" \
        "release downloads redirect to release-assets.githubusercontent.com," \
        "a different host from github.com - networks that block or proxy it" \
        "fail exactly like this while the rest of the script works" \
        "" \
        "otherwise that release may publish no $PLATFORM asset;" \
        "download it by hand from $RELEASES_URL or ${CDN_BASE:-the mirror}/releases/," \
        "then run this installer again, or unzip it into the install folder"
fi

SIZE=$(file_size "$ARCHIVE")

if ! is_archive "$ARCHIVE"; then
    rm -f "$ARCHIVE"
    die "the downloaded file is not a release archive" \
        "something between here and GitHub replaced it - usually a proxy or a captive portal" \
        "download it by hand from $RELEASES_URL"
fi

if [ "$ARCHIVE_FROM" != "mirror" ] && ! check_archive; then
    rm -f "$ARCHIVE"
    die "the checksum of $ASSET does not match the published one" \
        "$MISMATCH" \
        "the download is corrupt or was replaced on the way; nothing was changed" \
        "try again, or download it by hand from $RELEASES_URL"
fi

step "Extracting $ASSET"

info "archive size: $(fmt_size "$SIZE")"

mkdir -p "$EXTRACT_DIR"

UNPACK=""
ZIP_TOOLS="unzip bsdtar tar python3 python"

case "$ASSET" in
*.tar.xz)
    UNPACK="$XZ_TOOL"
    ZIP_TOOLS=""
    ;;
esac

for _tool in $ZIP_TOOLS; do
    if command -v "$_tool" >/dev/null 2>&1; then
        if [ "$_tool" = "tar" ]; then
            case "$(tar --version 2>&1 | head -n 1 || true)" in
            *bsdtar* | *libarchive*) ;;
            *) continue ;;
            esac
        fi

        UNPACK="$_tool"
        break
    fi
done

if [ -z "$UNPACK" ]; then
    die "no tool on this machine can unpack a zip archive" \
        "  Debian/Ubuntu : apt install unzip" \
        "  Fedora/RHEL   : dnf install unzip" \
        "  Alpine        : apk add unzip" \
        "  FreeBSD       : pkg install unzip   (or use the base bsdtar)" \
        "the archive is a plain zip and is waiting at $RELEASES_URL"
fi

info "using $UNPACK"

extract_archive() {
    case "$ASSET" in
    *.tar.xz)
        unpack_xz "$UNPACK" "$ARCHIVE" "$EXTRACT_DIR"
        return
        ;;
    esac

    case "$UNPACK" in
    unzip) unzip -q -o "$ARCHIVE" -d "$EXTRACT_DIR" ;;
    bsdtar | tar) "$UNPACK" -xf "$ARCHIVE" -C "$EXTRACT_DIR" ;;
    *) "$UNPACK" -c 'import sys,zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' "$ARCHIVE" "$EXTRACT_DIR" ;;
    esac
}

extract_archive >/dev/null 2>&1 &
EXTRACT_PID=$!

if ! spin_wait "$EXTRACT_PID" "unpacking" "$EXTRACT_DIR"; then
    die "could not unpack $ASSET with $UNPACK" \
        "the download may have been truncated; run the installer again"
fi

info "unpacked $(count_files "$EXTRACT_DIR") files"

BUNDLE="$EXTRACT_DIR/salam-$PLATFORM"

if [ ! -f "$BUNDLE/salam" ]; then
    FOUND=$(find "$EXTRACT_DIR" -type f -name salam 2>/dev/null | head -n 1 || true)

    if [ -z "$FOUND" ]; then
        die "no 'salam' binary inside $ASSET" \
            "this release archive looks broken; please report it at $ISSUES_URL"
    fi

    BUNDLE=$(dirname "$FOUND")
fi

step "Installing into $INSTALL_DIR"

if ! mkdir -p "$INSTALL_DIR" 2>/dev/null; then
    die "cannot create $INSTALL_DIR" \
        "choose a directory you own with --dir DIR, or re-run this under sudo"
fi

if [ ! -w "$INSTALL_DIR" ]; then
    die "cannot write to $INSTALL_DIR" \
        "choose a directory you own with --dir DIR, or re-run this under sudo"
fi

{
    rm -rf "$STAGE_DIR"
    mkdir -p "$STAGE_DIR" || die "cannot create $STAGE_DIR"

    for _entry in "$BUNDLE"/*; do
        if [ ! -e "$_entry" ]; then
            continue
        fi

        _name=$(basename "$_entry")
        info "copying $_name"

        if ! cp -R "$_entry" "$STAGE_DIR/$_name" 2>/dev/null; then
            die "could not copy $_name" \
                "nothing was changed; check the free disk space and run the installer again"
        fi
    done

    chmod +x "$STAGE_DIR/salam" 2>/dev/null || true

    if [ "$KERNEL" = "mac" ] && command -v xattr >/dev/null 2>&1; then
        xattr -dr com.apple.quarantine "$STAGE_DIR" >/dev/null 2>&1 || true
    fi

    if [ -e "$INSTALL_DIR/salam" ]; then
        info "checking that the new salam runs"

        if ! NEW_OUT=$("$STAGE_DIR/salam" version 2>&1); then
            die "the downloaded salam does not run on this machine; nothing was changed" \
                "$NEW_OUT"
        fi

        if ! printf '%s\n' "$NEW_OUT" | tr ' \t\015' '\n\n\n' | grep -qxF "$VERSION"; then
            die "the downloaded salam does not report version $VERSION; nothing was changed" \
                "$NEW_OUT"
        fi
    fi

    put_in_place() {
        _target="$INSTALL_DIR/$(basename "$1")"

        if [ -d "$1" ]; then
            if [ -e "$_target" ]; then
                mv "$_target" "$BACKUP_DIR/" || die "could not replace $_target"
            fi
        elif [ -e "$_target" ]; then
            cp -p "$_target" "$BACKUP_DIR/.partial" &&
                mv -f "$BACKUP_DIR/.partial" "$BACKUP_DIR/$(basename "$1")" ||
                die "could not back up $_target"
        fi

        mv -f "$1" "$_target" || die "could not replace $_target" \
            "the previous version is still installed"
    }

    rm -rf "$BACKUP_DIR"
    mkdir -p "$BACKUP_DIR" || die "cannot create $BACKUP_DIR"
    : >"$MARKER"
    SWAPPING=1

    for _entry in "$STAGE_DIR"/*; do
        if [ -d "$_entry" ]; then
            put_in_place "$_entry"
        fi
    done

    for _entry in "$STAGE_DIR"/*; do
        if [ -f "$_entry" ] && [ "$(basename "$_entry")" != "salam" ]; then
            put_in_place "$_entry"
        fi
    done

    put_in_place "$STAGE_DIR/salam"

    SWAPPING=0
    rm -f "$MARKER"
    rm -rf "$STAGE_DIR" "$BACKUP_DIR" "$INSTALL_DIR/.salam-download"
}

{
    printf 'channel=release\n'
    printf 'tag=%s\n' "$TAG"
    printf 'version=%s\n' "$VERSION"
    printf 'platform=%s\n' "$PLATFORM"
    printf 'installed_at=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || echo unknown)"
    printf 'installer=install.sh\n'
} >"$INSTALL_DIR/.salam-release" 2>/dev/null || true

if [ -d "$INSTALL_DIR/std" ]; then
    info "standard library: $INSTALL_DIR/std"
else
    warn "no std/ directory in this release - imports will not resolve"
fi

INSTALLED_SIZE=$(du -sh "$INSTALL_DIR" 2>/dev/null | cut -f1 || true)

if [ -n "$INSTALLED_SIZE" ]; then
    info "installed size: $INSTALLED_SIZE"
fi

on_path() {
    case ":$PATH:" in
    *":$1:"*) return 0 ;;
    esac

    return 1
}

PATH_CHANGED=0
PATH_RC=""
PATH_LINE="export PATH=\"$INSTALL_DIR:\$PATH\""

if on_path "$INSTALL_DIR"; then
    step "Checking your PATH"
    info "$INSTALL_DIR is already on it"
elif [ "$MODIFY_PATH" != 1 ]; then
    step "Leaving your PATH alone"
    info "--no-modify-path was given"
    info "run salam as $INSTALL_DIR/salam, or add that directory to PATH yourself"
elif [ "$INSTALL_DIR" != "$DEFAULT_DIR" ]; then
    step "Leaving your PATH alone"
    info "PATH is only updated for the default directory, $DEFAULT_DIR"
    info "to use salam by name from here, add this to your shell startup file:"
    info "  $PATH_LINE"
else
    step "Updating your PATH"

    case "${SHELL:-}" in
    */zsh)
        PATH_RC="${ZDOTDIR:-$HOME}/.zshrc"
        ;;
    */bash)
        if [ -f "$HOME/.bash_profile" ]; then
            PATH_RC="$HOME/.bash_profile"
        elif [ "$KERNEL" = "mac" ]; then
            PATH_RC="$HOME/.bash_profile"
        else
            PATH_RC="$HOME/.bashrc"
        fi
        ;;
    */fish)
        PATH_RC="${XDG_CONFIG_HOME:-$HOME/.config}/fish/config.fish"
        PATH_LINE="fish_add_path \"$INSTALL_DIR\""
        mkdir -p "$(dirname "$PATH_RC")" 2>/dev/null || true
        ;;
    */ksh | */ksh93 | */mksh | */pdksh)
        PATH_RC="$HOME/.kshrc"
        ;;
    */tcsh | */csh)
        PATH_RC="$HOME/.cshrc"
        PATH_LINE="setenv PATH \"$INSTALL_DIR:\$PATH\""
        ;;
    *)
        PATH_RC="$HOME/.profile"
        ;;
    esac

    if [ -f "$PATH_RC" ] && grep -F "$INSTALL_DIR" "$PATH_RC" >/dev/null 2>&1; then
        info "$PATH_RC already mentions $INSTALL_DIR"
        PATH_CHANGED=1
    elif printf '\n# added by the Salam installer\n%s\n' "$PATH_LINE" >>"$PATH_RC" 2>/dev/null; then
        info "added it to $PATH_RC:"
        info "  $PATH_LINE"
        PATH_CHANGED=1
    else
        warn "could not write to $PATH_RC"
        info "add this line to your shell startup file by hand:"
        info "  $PATH_LINE"
    fi
fi

SHADOW=$(command -v salam 2>/dev/null || true)

if [ -n "$SHADOW" ] && [ "$SHADOW" != "$INSTALL_DIR/salam" ]; then
    warn "another salam sits earlier on your PATH: $SHADOW"
    info "that one keeps winning until you remove it or reorder PATH"
fi

step "Verifying the installation"

if [ ! -x "$INSTALL_DIR/salam" ]; then
    die "salam is not executable at $INSTALL_DIR/salam after installing"
fi

info "$INSTALL_DIR/salam"

VERIFY_OK=1

if VERIFY_OUT=$("$INSTALL_DIR/salam" version 2>&1); then
    printf '%s\n' "$VERIFY_OUT" | sed 's/^/      /' >&2
else
    VERIFY_OK=0
    warn "the installed binary did not run"
    printf '%s\n' "$VERIFY_OUT" | head -n 5 | sed 's/^/      /' >&2

    MISSING_LIB=$(printf '%s\n' "$VERIFY_OUT" |
        sed -n 's/.*error while loading shared libraries: \([^:]*\):.*/\1/p' |
        head -n 1)

    case "$VERIFY_OUT" in
    *"cannot execute binary file"* | *"Exec format error"*)
        info "this archive is built for a different architecture than $ARCH"
        info "pick another one with --os and --arch (or --platform NAME); see $RELEASES_URL"
        ;;
    *"Permission denied"*)
        info "the filesystem may be mounted noexec; install elsewhere with --dir DIR"
        ;;
    *)
        if [ "$LIBC" = "musl" ] || [ "$LIBC" = "bionic" ]; then
            info "these builds are linked against glibc, and this system uses $LIBC"
            info "on Alpine a shim usually does it: apk add gcompat"
        elif [ -n "$MISSING_LIB" ]; then
            info "one shared library is missing: $MISSING_LIB"

            case "$MISSING_LIB" in
            libxml2*)
                info "  Debian/Ubuntu : apt install libxml2"
                info "  Fedora/RHEL   : dnf install libxml2"
                info "  Arch          : pacman -S libxml2"
                ;;
            libtinfo* | libncurses*)
                info "  Debian/Ubuntu : apt install libtinfo6"
                info "  Fedora/RHEL   : dnf install ncurses-libs"
                info "  Arch          : pacman -S ncurses"
                ;;
            *)
                info "install it with your package manager, then run salam again"
                ;;
            esac
        else
            info "please report this at $ISSUES_URL, with the message above"
        fi
        ;;
    esac
fi

SALAM_CMD="salam"

if [ "$PATH_CHANGED" = 0 ] && ! on_path "$INSTALL_DIR"; then
    SALAM_CMD="$INSTALL_DIR/salam"
fi

printf '\n' >&2

if [ "$VERIFY_OK" = 1 ]; then
    printf '  %sSalam %s is installed.%s\n' "$C_GOOD" "$VERSION" "$C_OFF" >&2
else
    printf '  %sSalam %s is in place, but it did not run here.%s\n' \
        "$C_WARN" "$VERSION" "$C_OFF" >&2
fi

printf '\n' >&2

if [ "$VERIFY_OK" = 1 ] && [ "$PATH_CHANGED" = 1 ] && ! on_path "$INSTALL_DIR"; then
    printf '  Start a new shell (or run %ssource %s%s), then try:\n' \
        "$C_BOLD" "$PATH_RC" "$C_OFF" >&2
elif [ "$VERIFY_OK" = 1 ]; then
    printf '  Try it:\n' >&2
else
    printf '  Once that is sorted:\n' >&2
fi

printf '\n' >&2
printf '      %s version\n' "$SALAM_CMD" >&2
printf '      %s new hello\n' "$SALAM_CMD" >&2
printf '      %s run hello/salam.salam\n' "$SALAM_CMD" >&2
printf '\n' >&2
printf '  Docs and examples: https://github.com/%s\n' "$REPO" >&2
printf '\n' >&2

exit 0
