#!/usr/bin/env bash
# Check a desktop download of a program: one executable that needs nothing but the
# operating system's own libraries, and that runs on its own (docs/adr/1462-*.md).
#
# usage: scripts/single-binary-check.sh --os macos|linux|windows [--same-as BUILT] [--no-run] ARTIFACT
#
#   ARTIFACT    the .zip or .tar.gz uploaded as the workflow artifact, or a
#               directory holding what is uploaded
#   --same-as   a build of the program whose --version output the download's must equal
#   --no-run    check the files and libraries only (a cross build)
#
# ARTIFACT is unpacked or copied into a new directory outside the repository
# (mktemp -d), so no checkout or build tree is reachable from it. Then:
#   1. it holds exactly one file, and that file is an executable of the platform;
#   2. the libraries it names are the system's only:
#      macos    otool -L: /usr/lib/ and /System/Library/ only, and no LC_RPATH;
#      linux    objdump -p NEEDED: glibc's libc, libm, libdl, libpthread, librt and
#               the loader only, and no RPATH or RUNPATH;
#      windows  objdump -p DLL Name: Windows' own DLLs only (the list below);
#      and on macOS and Windows the list holds the HTTP backend's library
#      (/usr/lib/libcurl.4.dylib, winhttp.dll; ADR-1509);
#   3. unless --no-run: from an empty directory, EXE --version exits 0 (and prints
#      what --same-as prints), and EXE --no-telem --frames 300 under SDL's dummy
#      drivers, with a window and an audio device required, exits 0; on macOS, every
#      image dyld loads for it (DYLD_PRINT_LIBRARIES) is the program or under
#      /usr/lib/ or /System/Library/; afterwards the directory is still empty.
# Every run has a time limit and stdin from /dev/null. The listing goes to the
# step summary. The directory is removed when every check passes.
set -uo pipefail

die() { echo "single-binary-check: $*" >&2; exit 2; }
ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
OS= SAME= RUN=1
while [ $# -gt 1 ]; do
    case $1 in
    --os) OS=${2:?}; shift ;;
    --same-as) SAME=${2:?}; shift ;;
    --no-run) RUN= ;;
    *) die "unknown option $1" ;;
    esac
    shift
done
[ $# -eq 1 ] || die "usage: $0 --os macos|linux|windows [--same-as BUILT] [--no-run] ARTIFACT"
case $OS in macos | linux | windows) ;; *) die "--os must be macos, linux or windows" ;; esac
ART=$1
[ -e "$ART" ] || die "no $ART"
if [ -n "$SAME" ]; then
    [ -x "$SAME" ] || die "no $SAME"
    SAME=$(cd "$(dirname "$SAME")" && pwd -P)/$(basename "$SAME")
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/single-binary.XXXXXX") || die "mktemp failed"
WORK=$(cd "$WORK" && pwd -P)
case $WORK in "$ROOT"/*) die "$WORK is inside the repository" ;; esac
mkdir -p "$WORK/got" "$WORK/run" "$WORK/log"
case $ART in
*.zip) timeout 120 unzip -q "$ART" -d "$WORK/got" </dev/null || die "cannot unpack $ART" ;;
*.tar.gz) timeout 120 tar -xzf "$ART" -C "$WORK/got" </dev/null || die "cannot unpack $ART" ;;
*) [ -d "$ART" ] || die "$ART is not a .zip, a .tar.gz or a directory"
   cp -Rp "$ART"/. "$WORK/got/" ;;
esac

fail=0
check() { echo "single-binary-check: FAIL $*" >&2; fail=1; }

# 1
files=$(cd "$WORK/got" && find . -mindepth 1 | sed 's|^\./||' | sort)
[ "$(wc -l <<<"$files" | tr -d ' ')" = 1 ] && [ -n "$files" ] || die "$ART holds $(wc -l <<<"$files" | tr -d ' ') entries, not one file: $(tr '\n' ' ' <<<"$files")"
EXE=$WORK/got/$files
[ -f "$EXE" ] || die "$files is not a file"
case $OS in
windows) case $files in *.exe) ;; *) check "$files does not end in .exe" ;; esac ;;
*) [ -x "$EXE" ] || check "$files is not executable" ;;
esac
magic=$(od -A n -t x1 -N 4 "$EXE" | tr -d ' \n')
case $OS:$magic in
macos:cffaedfe | macos:cafebabe | linux:7f454c46 | windows:4d5a*) ;;
*) check "$files is not an executable for $OS (starts with $magic)" ;;
esac

# 2
case $OS in
macos)
    libs=$(otool -L "$EXE" | awk 'NR > 1 { print $1 }')
    bad=$(grep -v -e '^/usr/lib/' -e '^/System/Library/' <<<"$libs")
    rpaths=$(otool -l "$EXE" | awk '/cmd LC_RPATH/ { getline; getline; print $2 }')
    [ -z "$rpaths" ] || check "rpaths: $rpaths"
    ;;
linux)
    libs=$(objdump -p "$EXE" | awk '$1 == "NEEDED" { print $2 }')
    bad=$(grep -v -x -E 'libc\.so\.6|libm\.so\.6|libdl\.so\.2|libpthread\.so\.0|librt\.so\.1|ld-linux-x86-64\.so\.2|ld-linux-aarch64\.so\.1' <<<"$libs")
    rpaths=$(objdump -p "$EXE" | awk '$1 == "RPATH" || $1 == "RUNPATH" { print $2 }')
    [ -z "$rpaths" ] || check "rpaths: $rpaths"
    ;;
windows)
    libs=$(objdump -p "$EXE" | awk '/DLL Name:/ { print $3 }')
    bad=$(tr 'A-Z' 'a-z' <<<"$libs" | grep -v -x -E 'api-ms-win-[a-z0-9-]+\.dll|(kernel32|kernelbase|user32|gdi32|winmm|imm32|ole32|oleaut32|version|setupapi|shell32|shlwapi|advapi32|ws2_32|cfgmgr32|hid|dinput8|xinput1_4|msvcrt|ucrtbase|bcrypt|rpcrt4|dwmapi|uxtheme|comdlg32|winspool|winhttp)\.dll')
    ;;
esac
[ -n "$libs" ] || check "no libraries listed for $files (the listing failed?)"
[ -z "$bad" ] || check "$files needs libraries outside the system's: $(tr '\n' ' ' <<<"$bad")"
# the download has HTTP(S) for SSS's telemetry and leaderboard (docs/adr/1509-*.md)
case $OS in
macos) grep -qx '/usr/lib/libcurl.4.dylib' <<<"$libs" || check "$files does not name /usr/lib/libcurl.4.dylib: it has no HTTP" ;;
windows) tr 'A-Z' 'a-z' <<<"$libs" | grep -qx 'winhttp.dll' || check "$files does not name winhttp.dll: it has no HTTP" ;;
esac
{
    echo "### $files ($OS): the libraries it names"
    echo
    echo '```'
    printf '%s\n' "$libs"
    echo '```'
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"

# 3
if [ -n "$RUN" ]; then
    got=$(cd "$WORK/run" && timeout 30 "$EXE" --version </dev/null 2>"$WORK/log/version.err")
    status=$?
    [ "$status" = 0 ] || check "--version exited $status: $(head -n 5 "$WORK/log/version.err")"
    if [ -n "$SAME" ]; then
        want=$(cd "$WORK/run" && timeout 30 "$SAME" --version </dev/null 2>/dev/null)
        [ -n "$want" ] && [ "$got" = "$want" ] || check "--version printed '$got', $SAME printed '$want'"
    fi
    dyld=()
    [ "$OS" != macos ] || dyld=(DYLD_PRINT_LIBRARIES=1)
    (cd "$WORK/run" && env ${dyld[@]+"${dyld[@]}"} SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy QBRT_WINDOW_REQUIRED=1 \
        QBRT_AUDIO_REQUIRED=1 timeout 120 "$EXE" --no-telem --frames 300 </dev/null >"$WORK/log/frames.out" 2>"$WORK/log/frames.err")
    status=$?
    [ "$status" = 0 ] || check "--frames 300 exited $status: $(grep -v '^dyld' "$WORK/log/frames.err" | head -n 5)"
    if [ "$OS" = macos ]; then
        # timeout inherits DYLD_PRINT_LIBRARIES too: keep the images listed from the
        # program's own line on, in its process
        loaded=$(awk -v exe="$EXE" '
            match($0, /^dyld\[[0-9]+\]: <[^>]*> /) {
                pid = substr($1, 6, length($1) - 7); path = substr($0, RLENGTH + 1)
                if (path == exe) want = pid
                if (want != "" && pid == want) print path
            }' "$WORK/log/frames.err")
        grep -q -F -x "$EXE" <<<"$loaded" || check "DYLD_PRINT_LIBRARIES did not list the program"
        [ -n "$loaded" ] || check "DYLD_PRINT_LIBRARIES listed nothing: $(head -n 3 "$WORK/log/frames.err")"
        outside=$(grep -v -F -x "$EXE" <<<"$loaded" | grep -v -e '^/usr/lib/' -e '^/System/Library/')
        [ -z "$outside" ] || check "loaded from outside the system: $(head -n 5 <<<"$outside")"
        echo "single-binary-check: dyld loaded $(wc -l <<<"$loaded" | tr -d ' ') images, all the program's or the system's"
    fi
    left=$(ls -A "$WORK/run")
    [ -z "$left" ] || check "the run directory holds: $left"
fi

if [ "$fail" = 0 ]; then
    rm -rf "$WORK"
    echo "single-binary-check: $ART: one executable, $files, needing only the system's libraries"
else
    echo "single-binary-check: files in $WORK" >&2
fi
exit "$fail"
