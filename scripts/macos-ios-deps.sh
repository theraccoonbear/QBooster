#!/usr/bin/env bash
# The macOS CI runner's tools for the iOS job (docs/adr/1073-*.md).
#
# usage: scripts/macos-ios-deps.sh   (on a GitHub Actions macOS runner)
#
# Installs GNU coreutils (timeout, nproc) and bash 4 or later from Homebrew,
# without updating Homebrew first, as the portability job does, and puts them
# first on the job's PATH. CMake and jq come with the runner image and Xcode is
# its default one. Writes "xcode=<version and build>" to the step's outputs
# (the SDL2 cache key) and the versions to the job's step summary.
set -euo pipefail

export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
brew install coreutils bash
echo "$(brew --prefix coreutils)/libexec/gnubin" >>"$GITHUB_PATH"
echo "$(brew --prefix)/bin" >>"$GITHUB_PATH"
command -v cmake >/dev/null || { echo "macos-ios-deps: no cmake on this runner" >&2; exit 2; }
command -v jq >/dev/null || { echo "macos-ios-deps: no jq on this runner" >&2; exit 2; }

xcode=$(xcodebuild -version </dev/null | tr -s '\n ' '-' | sed 's/-$//')
echo "xcode=$xcode" >>"${GITHUB_OUTPUT:-/dev/null}"
{
    echo "### iOS toolchain"
    echo
    echo '```'
    sw_vers
    xcodebuild -version </dev/null
    echo "iphonesimulator SDK $(xcrun --sdk iphonesimulator --show-sdk-version </dev/null), iphoneos SDK $(xcrun --sdk iphoneos --show-sdk-version </dev/null)"
    cmake --version | sed -n 1p
    echo '```'
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
