#!/bin/bash
# Publishes the release this script came with, on the server:
#
#   bash /opt/salam-site/incoming/server-deploy.sh          # English
#   SITES="en fa" bash /opt/salam-site/incoming/server-deploy.sh
#
# For each language it builds the image, updates the static fallback files,
# starts the container and checks that the ported pages render. A release that
# fails the check is replaced by the image that ran before.
#
# Env:
#   SITES            languages to publish (default: SITES in
#                    /opt/salam-site/env, else "en")
#   SITE_EN_ROOT     static fallback of English (default /hosts/en.salamlang.ir)
#   SITE_FA_ROOT     static fallback of Persian (default /hosts/www.salamlang.ir-site)
#   SITE_NETWORK     Docker network of nginx (default nginx_default)
#   SITE_MEMORY      memory limit of each container (default 768m)

set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
base=${SITE_BASE:-/opt/salam-site}
given_sites=${SITES-}
if [ -f "$base/env" ]; then
    set -a
    # shellcheck disable=SC1091 # written by hand on the server
    . "$base/env"
    set +a
fi
sites=${given_sites:-${SITES:-en}}

say() {
    printf '==> %s\n' "$1"
}

die() {
    echo "site deploy: $1" >&2
    exit 1
}

[ -f "$here/RELEASE" ] || die "no release next to this script"
tag=$(cat "$here/RELEASE")
command -v docker >/dev/null 2>&1 || die "docker is not available to this user"
command -v rsync >/dev/null 2>&1 || die "rsync is not installed"
docker network inspect "${SITE_NETWORK:-nginx_default}" >/dev/null 2>&1 ||
    die "Docker network '${SITE_NETWORK:-nginx_default}' does not exist"

mkdir -p "$base"
exec 9>"$base/deploy.lock"
flock 9

cp "$here/compose.yml" "$base/compose.yml"

compose() {
    SITE_RELEASE=$1 docker compose -f "$base/compose.yml" up -d --no-deps "site-$2"
}

wait_healthy() {
    for _ in $(seq 60); do
        state=$(docker inspect -f '{{.State.Health.Status}}' "$1" 2>/dev/null || echo missing)
        [ "$state" = healthy ] && return 0
        sleep 2
    done
    return 1
}

renders() {
    docker exec "$1" bash -c '
        exec 3<>/dev/tcp/127.0.0.1/8080
        printf "GET %s HTTP/1.0\r\nHost: localhost\r\n\r\n" "$1" >&3
        answer=$(cat <&3)
        case $answer in
        "HTTP/"*" 200 "*"id=\"__salam\""*) exit 0 ;;
        esac
        exit 1' bash "$2"
}

check() {
    wait_healthy "$1" || {
        echo "site deploy: $1 did not become healthy" >&2
        return 1
    }
    while read -r path; do
        renders "$1" "$path" </dev/null || {
            echo "site deploy: $1 does not render $path" >&2
            return 1
        }
    done <"$here/routes"
}

for lang in $sites; do
    case $lang in
    en) root=${SITE_EN_ROOT:-/hosts/en.salamlang.ir} ;;
    fa) root=${SITE_FA_ROOT:-/hosts/www.salamlang.ir-site} ;;
    *) die "unknown language '$lang'" ;;
    esac
    name=salam-site-$lang

    say "building $name:$tag"
    docker build --build-arg "SITE_LANG=$lang" -t "$name:$tag" "$here"

    say "updating the static fallback in $root"
    mkdir -p "$root"
    rsync -rlt --delete --delay-updates --chmod=D755,F644 --exclude='.well-known/' "$here/static/$lang/" "$root/"

    previous=$(docker inspect -f '{{.Config.Image}}' "$name" 2>/dev/null || true)
    previous=${previous#"$name":}

    say "starting $name"
    if compose "$tag" "$lang" && check "$name"; then
        docker tag "$name:$tag" "$name:latest"
        say "$name serves release $tag"
    else
        docker logs --tail 40 "$name" >&2 || true
        if [ -n "$previous" ] && [ "$previous" != "$tag" ]; then
            say "going back to $name:$previous"
            compose "$previous" "$lang"
        else
            docker rm -f "$name" >/dev/null 2>&1 || true
        fi
        die "release $tag of $lang failed; nginx serves the static files for it"
    fi

    docker images "$name" --format '{{.Tag}}' | grep -vx latest | tail -n +4 | while read -r old; do
        docker rmi "$name:$old" >/dev/null 2>&1 || true
    done
done
