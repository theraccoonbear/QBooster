#!/usr/bin/env bash
# Stands in for SSS's game binary (SSS_BIN) when SSS's own runners start the
# libretro core: scripts/sss-playthrough.sh --libretro points SSS_BIN here. The
# arguments go one per line into sss.args in the current directory (the
# runner's launch folder), which is the content the test frontend
# (runtime/tests/libretro/frontend.c) gives the core. The frontend gives no
# save directory, so the program starts in the content's directory, where the
# runner's relative paths (--settings-dir ., SSS_MILESTONE_LOG) resolve as for
# the executable. No controller is attached (no-pad.input), as the headless
# build has none. The exit status is the program's, which the core logs when
# the program ends (--program-status), or 1 when the frontend found a fault or
# the program did not end and ask to shut down.
#
# usage: QBOOSTER_RETRO_FRONTEND=FRONTEND QBOOSTER_RETRO_CORE=CORE scripts/libretro-sss.sh [SSS ARGS ...]
#
# Environment: QBOOSTER_RETRO_FRONTEND, QBOOSTER_RETRO_CORE (required),
# QBOOSTER_RETRO_RUNS (retro_run calls at most, default 1000000).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
die() { echo "libretro-sss: $*" >&2; exit 2; }

[ -x "${QBOOSTER_RETRO_FRONTEND:-}" ] || die "QBOOSTER_RETRO_FRONTEND names no executable"
[ -f "${QBOOSTER_RETRO_CORE:-}" ] || die "QBOOSTER_RETRO_CORE names no core"
for a in "$@"; do
    case $a in '' | *$'\n'*) die "an argument that is empty or holds a line end cannot go into sss.args" ;; esac
done

printf '%s\n' "$@" >sss.args || die "cannot write $PWD/sss.args"
exec "$QBOOSTER_RETRO_FRONTEND" --shutdown --program-status --no-save-dir --runs "${QBOOSTER_RETRO_RUNS:-1000000}" \
    --input "$ROOT/runtime/tests/libretro/no-pad.input" "$QBOOSTER_RETRO_CORE" "$PWD/sss.args"
