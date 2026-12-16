#!/usr/bin/env bash
# Prints what a build of SSS's game writes for "sss --version" and "sss --help":
# for each, the command, its exit status and its standard output.
# scripts/sss-game-oracle.sh --bless records this for the qb64pe build in
# conformance/sss-game/cli.txt; scripts/sss-game.sh compares the qbooster build's
# with it.
#
# usage: scripts/sss-cli.sh SSS_BINARY WORK_DIR
#
# Each run starts in WORK_DIR (emptied first), with stdin from /dev/null and a
# 30 s limit; standard error is not compared.
set -uo pipefail

[ $# -eq 2 ] || { echo "usage: $0 SSS_BINARY WORK_DIR" >&2; exit 2; }
BIN=$1 WORK=$2
rm -rf "$WORK"
mkdir -p "$WORK"
for arg in --version --help; do
    out=$(cd "$WORK" && timeout 30 "$BIN" "$arg" </dev/null 2>/dev/null | head -c 65536; exit "${PIPESTATUS[0]}")
    status=$?
    printf '$ sss %s (exit %s)\n%s\n' "$arg" "$status" "$out"
done
