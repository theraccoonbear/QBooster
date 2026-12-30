#!/usr/bin/env bash
# Build a program for the browser: a directory of static files that any web
# server, at any path, serves as one page (docs/adr/1066-*.md).
#
# usage: scripts/web-build.sh [options] FILE.bas OUT
#   --data DIR@PATH   package the files under DIR as PATH in the program's file
#                     system (Emscripten's file packager; one package, NAME.data,
#                     shared by both builds); may be repeated
#   --program PATH    the program's own path in that file system (default
#                     /app/NAME); its directory is the current one when it starts
#   --args 'A B'      the arguments the page passes (the page's ?args= overrides)
#   --title TEXT      the page's title
#   --credits         the page links to credits.html beside it (written by the caller:
#                     scripts/web-app.sh, for a third-party program)
#   --touch JSON      what a touch screen gives the program, config.js's touch
#                     (runtime/backends/browser/keyboard.js, controls()): "pad", with its quotes, for
#                     a game controller (docs/adr/1071-*.md), or on-screen keys,
#                     {"dpad": true, "buttons": [{"label": "Fire", "code": "Space"}]}
#                     (docs/adr/1668-*.md), each also with a button for the device's own keyboard
#                     ({"pad": true, "keyboard": true}). Default: that keyboard, with a bar of the
#                     keys it lacks; {"keyboard": {"actions": [{"label": "Run", "keys": ["F5"]}]}}
#                     puts more keys on the bar (docs/adr/1779-*.md)
#   --build-vars MANIFEST  an app's build-time variables (docs/adr/1486-*.md): before each
#                     mode's translation, scripts/app-build-vars.sh --platform writes the
#                     manifest's files into FILE.bas's directory with QBOOSTER_BUILD_TARGET
#                     web-jspi or web-asyncify, and FILE.bas is translated per mode
#   --runtime-dir URL  the page loads URL/page.js (a URL relative to the page; the
#                     shared copy at the site's /runtime/, docs/adr/1550-*.md)
#                     instead of its own page.js, which OUT then lacks. Default:
#                     the page's own copy, as a stand-alone build has it
#   --persist DIR     keep the files under DIR across visits (IndexedDB;
#                     docs/adr/1067-*.md); may be repeated. Always kept:
#                     /home/web_user, the program's $HOME. A --data PATH may
#                     not lie inside one, nor one inside it. Kept by default:
#                     --program's directory, when no --data PATH lies in it or
#                     holds it, no other kept directory does, and it is neither
#                     / nor in /tmp
#   --start-dir DIR   the directory the program is started from, its _STARTDIR$
#                     (default /home/web_user, which is kept; docs/adr/1067-*.md);
#                     the page makes it. The current directory is still --program's
#   --shell URL       a JavaScript module, by its URL relative to the page, whose exported
#                     function shell(command, nowait) serves the program's SHELL
#                     (runtime/backends/browser/browser.js; docs/adr/1711-*.md). The caller puts it
#                     there. Default: none, and SHELL has no effect
#   --qbasic-sound    translate with qbooster --qbasic-sound: after PLAY "MB", SOUND and PLAY wait while the
#                     queue is full, as in a DOS build (docs/adr/1914-*.md)
#   --fixed-args      the page's ?args= has no effect: a link cannot say what the program does
#                     (docs/adr/1767-*.md)
#   --watchdog        translate with qbooster --watchdog: a loop that waits for nothing lets the page's events in
#                     (docs/adr/1062-*.md)
#   --jspi-only       no Asyncify build: the page needs a browser with JSPI. For a program whose
#                     Asyncify link needs too much memory (#724)
#
# Runs where emcc is (QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh ...).
# qbooster translates FILE.bas from FILE's directory ($EMBED paths are
# relative to it) once (once per mode with --build-vars), writing its ASYNCIFY_ONLY list too; the C is then
# built with the browser backend twice, with make TARGET=wasm BACKEND=browser
# WASM=jspi and WASM=asyncify, each time through scripts/cc-program.sh (the
# parts of a split program compiled in parallel; docs/adr/1309-*.md). Every
# compile and link must print nothing.
#
# OUT gets:
#   index.html, page.js   the page (runtime/backends/browser/), which picks the
#                         build: jspi/ when the browser has JSPI, else asyncify/
#                         (page.js is left out with --runtime-dir)
#   config.js             the program's name, path, arguments, title, the
#                         directories kept across visits, the start directory
#                         and, with --touch,
#                         its touch controls (docs/adr/1779-*.md); with --shell and
#                         --jspi-only, those
#   jspi/NAME.js, jspi/NAME.wasm, asyncify/NAME.js, asyncify/NAME.wasm
#   NAME.data, NAME.data.js   the data package, when --data is given
#   sizes.txt             the size of each file in bytes
# and nothing else: OUT is emptied first. Intermediate files go to OUT.obj/.
#
# Environment: QBOOSTER_COMPILE_TIMEOUT (seconds per compile, default 900).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
COMPILE_TIMEOUT=${QBOOSTER_COMPILE_TIMEOUT:-900}
die() { echo "web-build: $*" >&2; exit 2; }

DATA=()
PROGRAM= ARGS= TITLE= VARS= RUNTIME= CREDITS= TOUCH= FIXED= SHELL_URL= WATCHDOG= QBASIC_SOUND= START=/home/web_user
MODES=(jspi asyncify)
PERSIST=(/home/web_user)
while [ $# -gt 0 ]; do
    case "$1" in
    --persist)
        [ $# -ge 2 ] || die "--persist needs a directory"
        case "$2" in /*) ;; *) die "--persist $2: not an absolute path" ;; esac
        PERSIST+=("${2%/}"); shift 2 ;;
    --start-dir)
        [ $# -ge 2 ] || die "--start-dir needs a directory"
        case "$2" in /*) ;; *) die "--start-dir $2: not an absolute path" ;; esac
        START=$2; shift 2 ;;
    --data) [ $# -ge 2 ] || die "--data needs DIR@PATH"; DATA+=("$2"); shift 2 ;;
    --runtime-dir) [ $# -ge 2 ] || die "--runtime-dir needs a URL"; RUNTIME=$2; shift 2 ;;
    --program) [ $# -ge 2 ] || die "--program needs a path"; PROGRAM=$2; shift 2 ;;
    --args) [ $# -ge 2 ] || die "--args needs a value"; ARGS=$2; shift 2 ;;
    --title) [ $# -ge 2 ] || die "--title needs a value"; TITLE=$2; shift 2 ;;
    --shell) [ $# -ge 2 ] && [ -n "$2" ] || die "--shell needs a URL"; SHELL_URL=$2; shift 2 ;;
    --jspi-only) MODES=(jspi); shift ;;
    --watchdog) WATCHDOG=--watchdog; shift ;;
    --qbasic-sound) QBASIC_SOUND=--qbasic-sound; shift ;;
    --fixed-args) FIXED=1; shift ;;
    --credits) CREDITS=1; shift ;;
    --touch) [ $# -ge 2 ] || die "--touch needs a JSON value"; TOUCH=$2; shift 2 ;;
    --build-vars) [ $# -ge 2 ] && [ -f "$2" ] || die "--build-vars needs a manifest file"; VARS=$(realpath "$2"); shift 2 ;;
    -*) die "unknown option $1" ;;
    *) break ;;
    esac
done
[ $# -eq 2 ] || die "usage: $0 [--data DIR@PATH]... [--program PATH] [--args 'A B'] [--title TEXT] [--credits] [--touch JSON] [--persist DIR]... [--start-dir DIR] [--shell URL] [--fixed-args] [--watchdog] [--qbasic-sound] [--jspi-only] [--runtime-dir URL] FILE.bas OUT"
# a kept directory is mounted over what is there when the program starts, so
# it would hide packaged files inside it; and one is never inside another
for p in "${PERSIST[@]}"; do
    [ -n "$p" ] || die "--persist /: not a directory the page can keep"
    for q in "${PERSIST[@]}"; do
        [ "$p" = "$q" ] && continue
        case "$p/" in "$q"/*) die "--persist $p: inside the kept directory $q" ;; esac
    done
done
for d in ${DATA[@]+"${DATA[@]}"}; do
    at=${d##*@}
    at=${at%/}
    for p in "${PERSIST[@]}"; do
        case "$at/" in "$p"/*) die "--data $d: inside the kept directory $p" ;; esac
        case "$p/" in "$at"/*) die "--data $d: the kept directory $p is inside it" ;; esac
    done
done
SRC=$1 OUT=$2
[ -f "$SRC" ] || die "no $SRC"
command -v emcc >/dev/null 2>&1 || die "no emcc here; run it with QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh"
SRC=$(cd "$(dirname "$SRC")" && pwd -P)/$(basename "$SRC")
mkdir -p "$OUT" || die "cannot make $OUT"
OUT=$(cd "$OUT" && pwd -P)
OBJ=$OUT.obj
NAME=$(basename "$SRC")
NAME=${NAME%.[bB][aA][sS]}
[ -n "$PROGRAM" ] || PROGRAM=/app/$NAME
[ -n "$TITLE" ] || TITLE=$NAME
# the program's directory, where a file saved with a bare name goes, is kept
# too, unless a mount there would hide packaged files or meet another mount
keep=$(dirname "$PROGRAM")
case "$keep" in /tmp | /tmp/* | / | [!/]*) keep= ;; esac
for p in "${PERSIST[@]}" ${DATA[@]+"${DATA[@]##*@}"}; do
    p=${p%/}
    case "$p/" in "$keep"/*) keep= ;; esac
    case "$keep/" in "$p"/*) keep= ;; esac
done
[ -z "$keep" ] || PERSIST+=("$keep")

cd "$ROOT" || exit 2
if [ -n "$TOUCH" ]; then
    said=$(TOUCH=$TOUCH timeout 30 node -e '
const dir = process.cwd() + "/runtime/backends/browser/", keys = require(dir + "keys.js");
try { require(dir + "keyboard.js").controls(JSON.parse(process.env.TOUCH), (c) => keys.usage(c) !== 0); } catch (e) { console.log(e.message); }
' 2>&1 </dev/null) && [ -z "$said" ] || die "--touch: $said"
fi
rm -rf "$OUT" "$OBJ"
mkdir -p "${MODES[@]/#/$OUT/}" "$OBJ" || exit 2

# one line of output, or none, from each step: anything else fails the build
quiet() { # LOG CMD...
    local log=$1 status
    shift
    timeout "$COMPILE_TIMEOUT" "$@" </dev/null >"$log" 2>&1
    status=$?
    if [ "$status" -ne 0 ] || [ -s "$log" ]; then
        head -n 30 "$log" >&2
        die "$* failed or printed output (status $status)"
    fi
}

for m in "${MODES[@]}"; do
    quiet "$OBJ/make-$m.log" make --no-print-directory -s TARGET=wasm BACKEND=browser WASM="$m" all
done
# translate DIR: FILE.bas to DIR/NAME.c and DIR/NAME.only
translate() {
    mkdir -p "$1" || exit 2
    (cd "$(dirname "$SRC")" && timeout 300 "$ROOT/build/qbooster" $WATCHDOG $QBASIC_SOUND "$(basename "$SRC")" -o "$1/$NAME.c" \
        --asyncify-list "$1/$NAME.only") </dev/null >"$1/qbooster.log" 2>&1
    [ $? -eq 0 ] && [ ! -s "$1/qbooster.log" ] || { head -n 20 "$1/qbooster.log" >&2; die "qbooster failed for $SRC"; }
}
[ -n "$VARS" ] || translate "$OBJ"

CFLAGS=$(make --no-print-directory -s TARGET=wasm BACKEND=browser print-cflags)
for m in "${MODES[@]}"; do
    cdir=$OBJ
    if [ -n "$VARS" ]; then
        # the build's own lines in the app's generated files, so the C and the page differ by mode
        cdir=$OBJ/c-$m
        QBOOSTER_BUILD_TARGET=web-$m scripts/app-build-vars.sh --platform "$VARS" "$(dirname "$SRC")" ||
            die "scripts/app-build-vars.sh failed for $m"
        # the platform lines are not secrets: logged, so a build's values can be read from its log
        echo "web-build: $m: $(grep -h '^BUILD_' "$(dirname "$SRC")/assets/.env" 2>/dev/null | tr '\n' ' ')"
        translate "$cdir"
    fi
    LIBS=$(make --no-print-directory -s TARGET=wasm BACKEND=browser WASM="$m" print-libs)
    wrap=()
    [ "$m" = jspi ] || wrap=(--wrap-link scripts/asyncify-link.sh --wrap-link "$cdir/$NAME.only")
    mkdir -p "$OBJ/obj-$m" || exit 2
    # shellcheck disable=SC2086
    quiet "$OBJ/emcc-$m.log" scripts/cc-program.sh --objdir "$OBJ/obj-$m" ${wrap[@]+"${wrap[@]}"} "$OUT/$m/$NAME.js" \
        "$cdir/$NAME.c" emcc $CFLAGS -Iruntime/core -- $LIBS
done

if [ ${#DATA[@]} -gt 0 ]; then
    pk=(--js-output="$OUT/$NAME.data.js" --no-node --quiet --preload)
    for d in "${DATA[@]}"; do
        dir=${d%@*} at=${d##*@}
        [ "$dir" != "$d" ] && [ -d "$dir" ] || die "--data $d: no directory $dir"
        # a copy with links resolved, so the package holds the files themselves
        mkdir -p "$OBJ/data$at" && cp -rL "$dir/." "$OBJ/data$at/" || die "cannot copy $dir"
        pk+=("$OBJ/data$at@$at")
    done
    quiet "$OBJ/pack.log" python3 "$(dirname "$(command -v emcc)")/tools/file_packager.py" "$OUT/$NAME.data" "${pk[@]}"
fi

cp runtime/backends/browser/index.html runtime/backends/browser/page.js "$OUT/" || exit 2
# config.js: JSON is JavaScript, and node (beside emcc) writes it
PERSIST_LIST=$(printf '%s\n' "${PERSIST[@]}" | sort -u)
NAME=$NAME PROGRAM=$PROGRAM ARGS=$ARGS TITLE=$TITLE DATA=${#DATA[@]} CREDITS=$CREDITS TOUCH=$TOUCH FIXED=$FIXED PERSIST=$PERSIST_LIST START=$START SHELL_URL=$SHELL_URL MODES="${MODES[*]}" timeout 30 node -e '
const e = process.env;
const cfg = { name: e.NAME, program: e.PROGRAM, args: e.ARGS.split(" ").filter(Boolean),
              title: e.TITLE, data: e.DATA !== "0", persist: e.PERSIST.split("\n").filter(Boolean),
              startDir: e.START };
if (e.CREDITS) cfg.credits = true;
if (e.TOUCH) cfg.touch = JSON.parse(e.TOUCH);
if (e.SHELL_URL) cfg.shell = e.SHELL_URL;
if (e.FIXED) cfg.fixedArgs = true;
if (e.MODES === "jspi") cfg.jspiOnly = true;
process.stdout.write("// written by scripts/web-build.sh\nvar qbrtConfig = " + JSON.stringify(cfg, null, 2) + ";\n");
' >"$OUT/config.js" </dev/null || die "cannot write config.js"

if [ -n "$RUNTIME" ]; then
    scripts/web-runtime-link.sh "$OUT" "$RUNTIME" || die "cannot link $OUT to $RUNTIME"
fi

(cd "$OUT" && find . -type f ! -name sizes.txt -printf '%s %P\n' | sort -k2 >sizes.txt)
total=$(awk '{ s += $1 } END { print s }' "$OUT/sizes.txt")
echo "web-build: $OUT: $NAME for the browser, $total bytes in all (sizes.txt)"
