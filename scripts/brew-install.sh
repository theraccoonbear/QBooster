#!/usr/bin/env bash
# Install Homebrew formulae on a GitHub Actions macOS runner, retrying a failed
# install after 10, 30 and 90 s (ADR-1083, addendum for #353).
#
# usage: scripts/brew-install.sh FORMULA...
#
# Homebrew is not updated first, so the formulae, and the bottle checksums they
# carry, are those of the runner image. macOS has no timeout(1) until
# coreutils is installed, so the job's time limit bounds each attempt.
set -euo pipefail

[ $# -gt 0 ] || { echo "usage: brew-install.sh FORMULA..." >&2; exit 2; }
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
for delay in 10 30 90 none; do
    brew install "$@" </dev/null && exit 0
    [ "$delay" = none ] && break
    echo "brew-install: install failed; retrying in ${delay}s" >&2
    sleep "$delay"
done
exit 1
