#!/usr/bin/env bash
# The macOS CI runner's tools for the sdl2 backend (docs/adr/1304-*.md).
#
# usage: scripts/macos-sdl2-deps.sh   (on a GitHub Actions macOS runner)
#
# Installs from Homebrew, without updating Homebrew first (so the formulae are
# those of the runner image): GNU coreutils (timeout, nproc) and bash 4 or
# later, as the portability job does, plus pkgconf and sdl2. Homebrew's sdl2
# is an alias of sdl2-compat, SDL2's API over SDL3. Puts coreutils' unprefixed
# commands and Homebrew's bash first on the job's PATH and writes the
# versions it got to the job's step summary.
set -euo pipefail

export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
brew install coreutils bash pkgconf sdl2
prefix=$(brew --prefix)
echo "$(brew --prefix coreutils)/libexec/gnubin" >>"$GITHUB_PATH"
echo "$prefix/bin" >>"$GITHUB_PATH"

{
    echo "### macOS SDL2 toolchain"
    echo
    echo '```'
    sw_vers
    cc --version | sed -n 1p
    brew --version | sed -n 1p
    brew list --versions | grep -E '^(sdl2|sdl2-compat|sdl3|pkgconf|coreutils|bash) '
    echo "pkg-config sdl2: $("$prefix/bin/pkg-config" --modversion sdl2) $("$prefix/bin/pkg-config" --libs sdl2)"
    echo '```'
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
