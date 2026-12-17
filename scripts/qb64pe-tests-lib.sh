# Shared by scripts/qb64pe-tests-oracle.sh and scripts/qb64pe-tests.sh (sourced,
# not run): how a test of QB64-PE's tests/compile_tests is found, compiled and
# launched, the same way for the qb64pe build and the qbooster build (ADR-1374).
# These follow tests/compile_tests.sh at the pinned commit.

# The tests: every CATEGORY/NAME whose NAME.bas has a NAME.output beside it
# (compile_tests.sh runs only those; the others are compile-only or expect a
# compile error). Sorted, one per line.
qt_list() { # SRC
    (cd "$1/tests/compile_tests" && find . -name '*.output' -print) |
        sed -e 's|^\./||' -e 's|\.output$||' |
        while IFS= read -r t; do [ -f "$1/tests/compile_tests/$t.bas" ] && printf '%s\n' "$t"; done |
        LC_ALL=C sort
}

# Tests that cannot be run honestly here, with the reason; neither the qb64pe
# build nor the qbooster build runs them (ADR-1374). CI's container and the dev
# container have no network.
QT_EXCLUDED=(
    "http/read_example	needs the network (reads https://www.example.com)"
    "audio_sound_test/sound_test	the qb64pe build gives no stable result here (passed, past 120 s, aborted with heap corruption)"
)

# Prints the reason test ID is excluded; fails if it is not.
qt_excluded() { # ID
    local e
    for e in "${QT_EXCLUDED[@]}"; do
        [ "${e%%	*}" = "$1" ] && { printf '%s\n' "${e#*	}"; return 0; }
    done
    return 1
}

# A file-name-safe form of test ID.
qt_flat() { # ID
    local f=${1//\//__}
    f=${f// /_}
    printf '%s\n' "${f//[^A-Za-z0-9_.-]/_}"
}

# Sets qt_cwd and qt_src: the directory a compiler runs in and the source path
# it is given, as compile_tests.sh does (a .compile-from-base test compiles from
# the checkout root, the others from their category directory).
qt_compile_args() { # SRC ID
    local cat=${2%/*} name=${2##*/}
    if [ -f "$1/tests/compile_tests/$2.compile-from-base" ]; then
        qt_cwd=$1
        qt_src=./tests/compile_tests/$2.bas
    else
        qt_cwd=$1/tests/compile_tests/$cat
        qt_src=$name.bas
    fi
}

# Makes DIR/tree, a copy of tests/compile_tests made of symlinks, in which the
# test's category is a real directory of symlinks to its entries, so files the
# program writes where it is launched (DIR/tree/CATEGORY) stay out of the
# checkout. DIR/results is the results directory given as COMMAND$(1).
qt_launch_tree() { # SRC ID DIR
    local base=$1/tests/compile_tests cat=${2%/*} p
    rm -rf "$3" && mkdir -p "$3/tree/$cat" "$3/results" "$3/bin"
    for p in "$base"/*; do
        [ "${p##*/}" = "$cat" ] || ln -s "$p" "$3/tree/${p##*/}"
    done
    for p in "$base/$cat"/* "$base/$cat"/.[!.]*; do
        [ -e "$p" ] && ln -s "$p" "$3/tree/$cat/${p##*/}"
    done
    return 0
}

# Runs EXE as compile_tests.sh does: launched from the category directory of
# the launch tree, with the results directory and CATEGORY-NAME as arguments and
# qb64pe's logging environment, stdout and stderr together, at most 1 MiB, under
# a wall-clock limit on the program. PREFIX (may be empty) goes before the
# limit: xvfb-run for the qb64pe build. Sets qt_status to the program's exit status.
qt_run() { # ID DIR EXE LIMIT OUTFILE [PREFIX...]
    local id=$1 dir=$2 exe=$3 limit=$4 out=$5
    shift 5
    (
        cd "$dir/tree/${id%/*}" || exit 2
        ulimit -c 0
        QB64PE_LOG_HANDLERS=file QB64PE_LOG_SCOPES=qb64,libqb,libqb-image,libqb-audio \
            QB64PE_LOG_FILE_PATH="$dir/results/log.txt" \
            "$@" timeout -k 5 "$limit" "$exe" "$dir/results" "${id%/*}-${id##*/}" </dev/null 2>&1 |
            head -c 1048576 >"$out"
        exit "${PIPESTATUS[0]}"
    )
    qt_status=$?
}
