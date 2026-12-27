#!/usr/bin/env bash
# Run a command in the reproducible dev container (docs/adr/1083-*.md).
#
# usage: scripts/dev.sh CMD [ARGS...]   build the image if needed, run CMD in it
#        scripts/dev.sh --build         build the image if needed, run nothing
#        scripts/dev.sh --tag           print the image tag (no engine needed)
#
# Examples: scripts/dev.sh make test; scripts/dev.sh scripts/bless.sh --check
#
# The image (tools/container/Containerfile) holds the C toolchain, qb64pe in
# /opt/qb64pe (QB64PE is set), Xvfb, SDL2 and libcurl headers, git and gh. Its
# tag is localhost/qbooster-dev:<hash> where the hash covers every file the
# build reads, so the image is rebuilt exactly when one of them changes.
#
# CMD runs with the worktree mounted at its own path (and the git common
# directory, so git works in linked worktrees), in the current directory, as
# the caller's uid, with no network, stdin from /dev/null, no DISPLAY, and a
# wall-clock limit. Each container has its own copy-on-write copy of the qb64pe
# install and its own /tmp, so scripts/with-qb64pe-lock.sh serialises compiles
# within one container and containers never collide with each other or with a
# qb64pe on the host. build/ is shared with native builds; the Makefile rebuilds
# objects when the compiler changes (build/cc-id).
#
# Environment:
#   QBOOSTER_ENGINE        podman or docker (default: podman if found, else docker)
#   QBOOSTER_DEV_NET=1     give the container network access (scripts/fetch-sss.sh, gh)
#   QBOOSTER_DEV_STDIN=keep  pass stdin through (and a terminal, if there is one)
#   QBOOSTER_DEV_TIMEOUT   seconds CMD may run (default 3600; 0 = no limit)
#   QBOOSTER_DEV_TARGET    Containerfile stage to build and run (default: dev), or
#                          an image used unchanged, pulled by the digest in its
#                          ref file:
#                            switch     devkitPro's devkitA64, tools/switch/devkita64.ref
#                                       (docs/adr/1382-*.md)
#                            steamrt    Valve's Steam Runtime SDK, tools/steamdeck/steamrt.ref
#                                       (docs/adr/1380-*.md)
#                            archlinux  Arch Linux's base, tools/steamdeck/archlinux.ref
#                                       (docs/adr/1380-*.md)
#                            vita       vitasdk's image, tools/vita/vitasdk.ref
#                                       (docs/adr/1430-*.md)
#                            wiiu       devkitPro's devkitPPC, tools/wiiu/devkitppc.ref
#                                       (docs/adr/1431-*.md)
#   QBOOSTER_PULL_REGISTRIES  registries tried in order for such an image
#                          (default: mirror.gcr.io docker.io for switch, archlinux,
#                          vita and wiiu, registry.gitlab.steamos.cloud for steamrt)
#   QBOOSTER_SWITCH_REGISTRIES  the same for switch only, when
#                          QBOOSTER_PULL_REGISTRIES is unset
#   QBOOSTER_DEV_KVM=1     pass /dev/kvm into the container (the Android emulator)
#   QBOOSTER_BASE_REGISTRIES  registries tried in order for the base image, by
#                          its pinned digest (default: public.ecr.aws/docker
#                          mirror.gcr.io; docker.io also serves it)
#   GH_TOKEN              used for the qb64pe download while building; passed
#                          into the container only with QBOOSTER_DEV_NET=1
# Set in the container, for the Containerfile's stages: QBOOSTER_DEV_IMAGE (the stage), by which
# scripts/hang-diag-test.sh knows that eu-stack must be there.
# Passed through when set: CC, SSS_DIR, QBOOSTER_RUN_TIMEOUT, QBOOSTER_RENDER_TIMEOUT,
# QBOOSTER_COMPILE_TIMEOUT, QBOOSTER_LOCK_TIMEOUT, QBOOSTER_CC_CACHE, and the apps' build-time
# variables (SSS_DB_URL, SSS_DB_KEY, QBOOSTER_BUILD_TARGET and the other QBOOSTER_BUILD_* platform
# lines; tools/apps/*/build-vars), passed by name; QBOOSTER_BUILD_CC is worked out on the host.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
INPUTS=(tools/container/Containerfile tools/container/pinned-packages.txt scripts/install-qb64pe.sh
    tools/container/install-qb64pe-image.sh tools/container/warm.bas tools/container/install-emscripten-image.sh
    tools/container/install-android-image.sh tools/container/install-test-ca.sh)
TARGET=${QBOOSTER_DEV_TARGET:-dev}

# Targets that are not Containerfile stages: an image used unchanged, pulled by
# the digest in its ref file and tagged localhost/qbooster-dev:TARGET-<digest>.
PULL_REF= PULL_REGISTRIES=
case $TARGET in
switch) PULL_REF=tools/switch/devkita64.ref PULL_REGISTRIES=${QBOOSTER_SWITCH_REGISTRIES:-mirror.gcr.io docker.io} ;;
steamrt) PULL_REF=tools/steamdeck/steamrt.ref PULL_REGISTRIES=registry.gitlab.steamos.cloud ;;
archlinux) PULL_REF=tools/steamdeck/archlinux.ref PULL_REGISTRIES="mirror.gcr.io docker.io" ;;
vita) PULL_REF=tools/vita/vitasdk.ref PULL_REGISTRIES="mirror.gcr.io docker.io" ;;
wiiu) PULL_REF=tools/wiiu/devkitppc.ref PULL_REGISTRIES="mirror.gcr.io docker.io" ;;
esac
PULL_REGISTRIES=${QBOOSTER_PULL_REGISTRIES:-$PULL_REGISTRIES}
pull_ref() {
    grep -v '^#' "$ROOT/$PULL_REF" | tr -d '[:space:]'
}

image_tag() {
    local f sum
    if [ -n "$PULL_REF" ]; then
        sum=$(pull_ref)
        sum=${sum#*@sha256:}
        printf 'localhost/qbooster-dev:%s-%s\n' "$TARGET" "${sum:0:16}"
        return
    fi
    sum=$(cd "$ROOT" && for f in "${INPUTS[@]}"; do printf '%s\n' "$f"; cat "$f"; done |
        { sha256sum 2>/dev/null || shasum -a 256; } | cut -c1-16)
    if [ "$TARGET" = dev ]; then
        printf 'localhost/qbooster-dev:%s\n' "$sum"
    else
        printf 'localhost/qbooster-dev:%s-%s\n' "$sum" "$TARGET"
    fi
}
IMAGE=$(image_tag)

if [ "${1:-}" = --tag ]; then
    echo "$IMAGE"
    exit 0
fi
[ $# -gt 0 ] || { sed -n '3,6p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }

if [ -n "${QBOOSTER_ENGINE:-}" ]; then
    ENGINE=$QBOOSTER_ENGINE
elif command -v podman >/dev/null 2>&1; then
    ENGINE=podman
elif command -v docker >/dev/null 2>&1; then
    ENGINE=docker
else
    echo "dev.sh: no container engine (podman or docker) found" >&2
    exit 2
fi

# Pull the base image by digest before building, so the build finds it locally:
# each registry in turn, each pull retried after 5, 15 and 45 s. Sets
# BASE_REGISTRY to the one that served it.
pull_base() {
    local from repo digest reg delay
    from=$(sed -n 's/^FROM \${BASE_REGISTRY}\/\([^ ]*\).*/\1/p' "$ROOT/tools/container/Containerfile")
    repo=${from%%[:@]*} digest=${from#*@}
    case "$digest" in sha256:*) ;; *) echo "dev.sh: no base digest in the Containerfile" >&2; return 1 ;; esac
    for reg in ${QBOOSTER_BASE_REGISTRIES:-public.ecr.aws/docker mirror.gcr.io}; do
        BASE_REGISTRY=$reg
        "$ENGINE" image inspect "$reg/$repo@$digest" >/dev/null 2>&1 && return 0
        for delay in 5 15 45 none; do
            echo "dev.sh: pulling base $reg/$repo@$digest" >&2
            timeout 900 "$ENGINE" pull "$reg/$repo@$digest" </dev/null >&2 && return 0
            [ "$delay" = none ] && break
            echo "dev.sh: pull failed; retrying in ${delay}s" >&2
            sleep "$delay"
        done
    done
    echo "dev.sh: could not pull the base image from any of: ${QBOOSTER_BASE_REGISTRIES:-public.ecr.aws/docker mirror.gcr.io}" >&2
    return 1
}

build_image() {
    local ctx f status=0
    pull_base || return 1
    ctx=$(mktemp -d)
    for f in "${INPUTS[@]}"; do cp "$ROOT/$f" "$ctx/"; done
    local args=(build -t "$IMAGE" -f "$ctx/Containerfile" --target "$TARGET" --build-arg "BASE_REGISTRY=$BASE_REGISTRY")
    [ -n "${GH_TOKEN:-}" ] && args+=(--secret id=gh_token,env=GH_TOKEN)
    echo "dev.sh: building $IMAGE with $ENGINE" >&2
    "$ENGINE" "${args[@]}" "$ctx" </dev/null >&2 || status=$?
    rm -rf "$ctx"
    return "$status"
}

# A pulled target: each registry in turn, each pull retried after 5, 15 and 45 s,
# then tagged as IMAGE.
pull_image() {
    local ref repo digest reg delay
    ref=$(pull_ref)
    repo=${ref%%[:@]*} digest=${ref#*@}
    case "$digest" in sha256:*) ;; *) echo "dev.sh: no digest in $PULL_REF" >&2; return 1 ;; esac
    for reg in $PULL_REGISTRIES; do
        for delay in 5 15 45 none; do
            echo "dev.sh: pulling $reg/$repo@$digest" >&2
            if timeout 1800 "$ENGINE" pull "$reg/$repo@$digest" </dev/null >&2; then
                "$ENGINE" tag "$reg/$repo@$digest" "$IMAGE" >&2
                return
            fi
            [ "$delay" = none ] && break
            echo "dev.sh: pull failed; retrying in ${delay}s" >&2
            sleep "$delay"
        done
    done
    echo "dev.sh: could not pull $repo@$digest from any of: $PULL_REGISTRIES" >&2
    return 1
}

if [ -n "$PULL_REF" ]; then
    "$ENGINE" image inspect "$IMAGE" >/dev/null 2>&1 || pull_image
else
    "$ENGINE" image inspect "$IMAGE" >/dev/null 2>&1 || build_image
fi

[ "$1" = --build ] && exit 0

args=(run --rm --init -e HOME=/tmp/home)
[ "${QBOOSTER_DEV_NET:-}" = 1 ] || args+=(--network=none)
[ "${QBOOSTER_DEV_KVM:-}" = 1 ] && args+=(--device /dev/kvm)
if [ "$ENGINE" = podman ]; then
    args+=(--userns=keep-id)
    # an image whose config names a user (vitasdk's says root) would run as it
    [ -n "$PULL_REF" ] && args+=(--user "$(id -u):$(id -g)")
elif ! grep -q rootless <<<"$("$ENGINE" info --format '{{.SecurityOptions}}' 2>/dev/null)"; then
    args+=(--user "$(id -u):$(id -g)")
fi
args+=(-v "$ROOT:$ROOT:z")
common=$(git -C "$ROOT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)
case "$common" in
"" | "$ROOT"/*) ;;
*) args+=(-v "$common:$common:z") ;;
esac
wd=$(pwd -P)
case "$wd" in "$ROOT" | "$ROOT"/*) ;; *) wd=$ROOT ;; esac
args+=(-w "$wd")
# the Containerfile's stages only: a pulled image has its own tools
[ -n "$PULL_REF" ] || args+=(-e "QBOOSTER_DEV_IMAGE=$TARGET")
for v in CC SSS_DIR QBOOSTER_RUN_TIMEOUT QBOOSTER_RENDER_TIMEOUT QBOOSTER_COMPILE_TIMEOUT QBOOSTER_LOCK_TIMEOUT QBOOSTER_CC_CACHE; do
    [ -n "${!v:-}" ] && args+=(-e "$v=${!v}")
done
[ "${QBOOSTER_DEV_NET:-}" = 1 ] && [ -n "${GH_TOKEN:-}" ] && args+=(-e GH_TOKEN)
# the apps' build-time variables (tools/apps/*/build-vars; ADR-1486), by name so that a value
# never appears in the engine's command line
# and the non-secret platform lines (QBOOSTER_BUILD_TARGET and the like), with BUILD_CC worked out
# here, where the checkout's git is
QBOOSTER_BUILD_CC=$("$ROOT/scripts/build-platform.sh" --cc) && export QBOOSTER_BUILD_CC
for v in $("$ROOT/scripts/app-build-vars.sh" --names); do
    [ -n "${!v:-}" ] && args+=(-e "$v")
done

limit=${QBOOSTER_DEV_TIMEOUT:-3600}
cmd=("$@")
[ "$limit" != 0 ] && cmd=(timeout "$limit" "$@")

if [ "${QBOOSTER_DEV_STDIN:-}" = keep ]; then
    args+=(-i)
    [ -t 0 ] && [ -t 1 ] && args+=(-t)
    exec "$ENGINE" "${args[@]}" "$IMAGE" "${cmd[@]}"
fi
exec "$ENGINE" "${args[@]}" "$IMAGE" "${cmd[@]}" </dev/null
