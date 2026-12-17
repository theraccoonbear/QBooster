# Shared by the scripts that package a program as a native console app
# (scripts/switch-app.sh, docs/adr/1383-*.md; scripts/vita-app.sh,
# docs/adr/1442-*.md). Sourced, not run.
#
# The app's name and the arguments baked into it reach the program through an
# object the script compiles for each app, which runtime/backends/sdl2/
# native_main.h declares (qbrt_app_name, qbrt_app_args).

# A C string literal of $1: backslashes and quotes escaped, other bytes as they are.
native_c_string() {
    local s=${1//\\/\\\\}
    s=${s//\"/\\\"}
    printf '"%s"' "$s"
}

# native_write_app_c FILE NAME [ARG...]: the C source of that object. Prints
# the reason and returns 1 when an ARG holds a line break.
native_write_app_c() {
    local file=$1 name=$2 a
    shift 2
    for a in "$@"; do
        case $a in *[$'\n\r']*) echo "an --arg holds a line break" >&2; return 1 ;; esac
    done
    {
        echo "/* written by the app's packaging script: the app's name and arguments (native_main.h) */"
        echo "const char qbrt_app_name[] = $(native_c_string "$name");"
        printf 'const char *const qbrt_app_args[] = {'
        for a in "$@"; do
            printf '%s, ' "$(native_c_string "$a")"
        done
        echo '0};'
    } >"$file"
}
