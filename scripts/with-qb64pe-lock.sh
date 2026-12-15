#!/usr/bin/env bash
# Run a command while holding the lock for one qb64pe install.
#
# usage: scripts/with-qb64pe-lock.sh CMD [ARGS...]
#        scripts/with-qb64pe-lock.sh --print-path
#
# qb64pe compiles inside its own install directory and has no lock of its own,
# so two compiles on one install must not overlap, whichever worktree or
# checkout they come from. The lock is therefore keyed on the install, not on
# the caller: ${XDG_RUNTIME_DIR:-/tmp}/qbooster-qb64pe-<uid>-<hash>.lock, where
# the hash is of the directory holding the resolved qb64pe binary.
#
# Environment:
#   QB64PE                    qb64pe binary (default: qb64pe on PATH)
#   QBOOSTER_QB64PE_LOCK      lock file to use instead of the derived one;
#                             "none" runs CMD without locking
#   QBOOSTER_LOCK_TIMEOUT     seconds to wait for the lock (default 900)
#   QBOOSTER_LOCK_FORCE_MKDIR use the mkdir fallback even where flock exists
#                             (for testing)
#
# Nesting: the lock path is exported to CMD as QBOOSTER_QB64PE_LOCK_HELD. A
# nested call for the same path runs CMD directly, so wrapping a script that
# locks internally (scripts/bless.sh) in this helper does not deadlock.
#
# Outside callers: use this script as the wrapper, or call flock on the path
# printed by --print-path (a raw flock on the same file around bless.sh would
# deadlock, because the helper cannot see a lock it did not take: set
# QBOOSTER_QB64PE_LOCK=none for that inner call). A raw flock on any other file
# is harmless but does not exclude the helper.
#
# Without flock (macOS has none by default) a mkdir lock "<lock>.d" is used.
# Removing a stale one left by a killed run is safe once no compile is running.
set -euo pipefail

lock_path() {
    if [ -n "${QBOOSTER_QB64PE_LOCK:-}" ]; then
        printf '%s\n' "$QBOOSTER_QB64PE_LOCK"
        return
    fi
    local bin real dir key
    bin=${QB64PE:-$(command -v qb64pe || true)}
    [ -n "$bin" ] || { echo "with-qb64pe-lock: qb64pe not found; set QB64PE=/path/to/qb64pe" >&2; exit 2; }
    bin=$(command -v "$bin" || printf '%s' "$bin")
    real=$(realpath "$bin" 2>/dev/null || printf '%s' "$bin")
    dir=$(dirname "$real")
    key=$(printf '%s' "$dir" | cksum | cut -d' ' -f1)
    printf '%s/qbooster-qb64pe-%s-%s.lock\n' "${XDG_RUNTIME_DIR:-/tmp}" "$(id -u)" "$key"
}

if [ "${1:-}" = "--print-path" ]; then
    lock_path
    exit 0
fi
[ $# -gt 0 ] || { echo "usage: with-qb64pe-lock.sh CMD [ARGS...] | --print-path" >&2; exit 2; }

if [ "${QBOOSTER_QB64PE_LOCK:-}" = "none" ]; then
    exec "$@"
fi
LOCK=$(lock_path)
if [ "${QBOOSTER_QB64PE_LOCK_HELD:-}" = "$LOCK" ]; then
    exec "$@"
fi
export QBOOSTER_QB64PE_LOCK_HELD=$LOCK
WAIT=${QBOOSTER_LOCK_TIMEOUT:-900}

if command -v flock >/dev/null 2>&1 && [ -z "${QBOOSTER_LOCK_FORCE_MKDIR:-}" ]; then
    exec flock -w "$WAIT" "$LOCK" "$@"
fi

dir="$LOCK.d"
waited=0
until mkdir "$dir" 2>/dev/null; do
    if [ "$waited" -ge "$WAIT" ]; then
        echo "with-qb64pe-lock: timed out after ${WAIT}s waiting for $dir" >&2
        exit 1
    fi
    sleep 1
    waited=$((waited + 1))
done
trap 'rmdir "$dir" 2>/dev/null || true' EXIT
trap 'exit 130' INT TERM
"$@"
