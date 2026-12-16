#!/usr/bin/env bash
# Conformance suite: qbooster output must match qb64pe output byte for byte.
#
# For each conformance/NAME.bas (or only the NAMEs given as arguments):
# translate with qbooster, compile the C with the project CFLAGS, run it in an
# empty directory (build/conformance/run/NAME) with
# stdin from /dev/null under a time limit, and diff its stdout against
# conformance/expected/NAME.txt (made by scripts/bless.sh).
#
# A case can set environment variables for its run (not for qb64pe) with
# "' env: NAME=VALUE" lines among its first comment lines, e.g.
# "' env: QBRT_AUDIO_DRAIN=realtime" (docs/adr/0005-headless-audio-queue.md).
#
# A case whose second line is "' fatal: MESSAGE" must also exit with status 1
# and end its stderr with MESSAGE (see scripts/bless.sh).
#
# Then, for each conformance/errors/NAME.bas, check that qbooster rejects it with
# the "file:line: error: ..." message given on its first line after
# "' expect: ".
#
# And for each conformance/failfast/NAME.bas, a program qbooster accepts but the
# runtime does not implement (ADR-0016): it must exit with status 1 and write
# the message after "' expect: " as the first line of stderr.
#
# A case whose header (first five lines) has "' requires: NAME..." runs only
# where scripts/probe-platform.c reports every NAME; elsewhere it prints
# "skip NAME (requires ...)". On an x86-64 host a case that would be skipped
# fails instead: there every case must run (docs/adr/1036-*.md).
#
# Environment: CC (default cc), QBOOSTER_RUN_TIMEOUT (seconds, default 10).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
CC=${CC:-cc}
RUN_TIMEOUT=${QBOOSTER_RUN_TIMEOUT:-10}
MAX_OUTPUT=1048576
OUT="$ROOT/build/conformance"
mkdir -p "$OUT"

cd "$ROOT" || exit 2
timeout 300 make -s all >"$OUT/make.log" 2>&1 || { cat "$OUT/make.log" | tail -n 30; echo "conformance: build failed"; exit 2; }
CFLAGS=$(make -s print-cflags)

# shellcheck disable=SC2086
if ! timeout 120 "$CC" $CFLAGS -o "$OUT/probe-platform" scripts/probe-platform.c -lm >"$OUT/probe.log" 2>&1 ||
    [ -s "$OUT/probe.log" ]; then
    cat "$OUT/probe.log" | head -n 20
    echo "conformance: platform probe failed to build"
    exit 2
fi
have=$(timeout 10 "$OUT/probe-platform" </dev/null | head -n 20)
arch=$(uname -m)
echo "conformance: host $arch, platform properties: $(echo $have)"

if [ $# -gt 0 ]; then
    names=("$@")
else
    names=()
    for f in conformance/*.bas; do
        names+=("$(basename "$f" .bas)")
    done
fi

pass=0
fail=0
skip=0
failed_names=()
skipped_names=()

report_fail() {
    echo "FAIL $1: $2"
    fail=$((fail + 1))
    failed_names+=("$1")
}

for name in "${names[@]}"; do
    src="conformance/$name.bas"
    expected="conformance/expected/$name.txt"
    if [ ! -f "$expected" ]; then
        report_fail "$name" "no expected output (run scripts/bless.sh $name)"
        continue
    fi
    missing=
    for r in $(sed -n "1,5s/^' requires: //p" "$src"); do
        printf '%s\n' "$have" | grep -qx -- "$r" || missing="$missing $r"
    done
    if [ -n "$missing" ]; then
        if [ "$arch" = x86_64 ]; then
            report_fail "$name" "requires$missing, which this x86-64 host lacks; every case must run on x86-64"
        else
            echo "skip $name (requires$missing)"
            skip=$((skip + 1))
            skipped_names+=("$name")
        fi
        continue
    fi
    if ! timeout 30 build/qbooster "$src" -o "$OUT/$name.c" 2>"$OUT/$name.qbooster.log"; then
        report_fail "$name" "qbooster: $(head -n 3 "$OUT/$name.qbooster.log")"
        continue
    fi
    # shellcheck disable=SC2086
    if ! timeout 120 "$CC" $CFLAGS -Iruntime/core -o "$OUT/$name" "$OUT/$name.c" build/libqbrt.a -lm \
        >"$OUT/$name.cc.log" 2>&1; then
        report_fail "$name" "C compile failed (build/conformance/$name.cc.log)"
        head -n 10 "$OUT/$name.cc.log"
        continue
    fi
    if [ -s "$OUT/$name.cc.log" ]; then
        report_fail "$name" "C compiler warnings (build/conformance/$name.cc.log)"
        head -n 10 "$OUT/$name.cc.log"
        continue
    fi
    rm -rf "$OUT/run/$name" && mkdir -p "$OUT/run/$name"
    case_env=$(head -n 10 "$src" | sed -n "s/^' env: //p")
    # shellcheck disable=SC2086
    (cd "$OUT/run/$name" && timeout "$RUN_TIMEOUT" env $case_env "$OUT/$name" </dev/null) 2>"$OUT/$name.stderr" | head -c "$MAX_OUTPUT" >"$OUT/$name.txt"
    status=${PIPESTATUS[0]}
    fatal=$(sed -n "2s/^' fatal: //p" "$src")
    if [ -n "$fatal" ]; then
        sed '/^$/,$d' "$OUT/$name.txt" >"$OUT/$name.cut" && mv "$OUT/$name.cut" "$OUT/$name.txt"
        if [ "$status" -ne 1 ] || [ "$(grep -v '^$' "$OUT/$name.stderr" | tail -n 1)" != "$fatal" ]; then
            report_fail "$name" "expected the fatal error '$fatal' (exit 1), got exit $status: $(tail -n 2 "$OUT/$name.stderr" | tr '\n' '|')"
            continue
        fi
    fi
    if [ "$status" -eq 124 ]; then
        report_fail "$name" "timed out after ${RUN_TIMEOUT}s"
        continue
    fi
    if cmp -s "$expected" "$OUT/$name.txt"; then
        echo "pass $name"
        pass=$((pass + 1))
    else
        report_fail "$name" "output differs (exit $status)"
        diff -u "$expected" "$OUT/$name.txt" | head -n 20
    fi
done

if [ $# -eq 0 ]; then
    for src in conformance/errors/*.bas; do
        [ -f "$src" ] || continue
        name="errors/$(basename "$src" .bas)"
        want=$(sed -n "1s/^' expect: //p" "$src")
        if [ -z "$want" ]; then
            report_fail "$name" "first line must be ' expect: <message>"
            continue
        fi
        got=$(timeout 30 build/qbooster "$src" -o /dev/null 2>&1 >/dev/null | head -n 1)
        if [ "$got" = "$want" ]; then
            echo "pass $name"
            pass=$((pass + 1))
        else
            report_fail "$name" "expected '$want', got '$got'"
        fi
    done
fi

if [ $# -eq 0 ]; then
    for src in conformance/failfast/*.bas; do
        [ -f "$src" ] || continue
        base=$(basename "$src" .bas)
        name="failfast/$base"
        want=$(sed -n "1s/^' expect: //p" "$src")
        if [ -z "$want" ]; then
            report_fail "$name" "first line must be ' expect: <message>"
            continue
        fi
        if ! timeout 30 build/qbooster "$src" -o "$OUT/ff_$base.c" 2>"$OUT/ff_$base.qbooster.log"; then
            report_fail "$name" "qbooster: $(head -n 3 "$OUT/ff_$base.qbooster.log")"
            continue
        fi
        # shellcheck disable=SC2086
        if ! timeout 120 "$CC" $CFLAGS -Iruntime/core -o "$OUT/ff_$base" "$OUT/ff_$base.c" build/libqbrt.a -lm \
            >"$OUT/ff_$base.cc.log" 2>&1 || [ -s "$OUT/ff_$base.cc.log" ]; then
            report_fail "$name" "C compile failed or warned (build/conformance/ff_$base.cc.log)"
            continue
        fi
        (cd "$OUT" && timeout "$RUN_TIMEOUT" "./ff_$base" </dev/null) 2>"$OUT/ff_$base.stderr" | head -c "$MAX_OUTPUT" >/dev/null
        status=${PIPESTATUS[0]}
        got=$(head -n 1 "$OUT/ff_$base.stderr")
        if [ "$status" -eq 1 ] && [ "$got" = "$want" ]; then
            echo "pass $name"
            pass=$((pass + 1))
        else
            report_fail "$name" "expected exit 1 and '$want', got exit $status and '$got'"
        fi
    done
fi

if [ $# -eq 0 ]; then
    pending=$(find conformance/pending -maxdepth 1 -name '*.bas' 2>/dev/null | wc -l)
    echo "conformance: $pending pending case(s) not run (make rt-test runs their runtime drivers)"
fi
echo "conformance: $pass passed, $fail failed, $skip skipped"
[ "$skip" -eq 0 ] || echo "skipped: ${skipped_names[*]}"
if [ "$fail" -gt 0 ]; then
    echo "failed: ${failed_names[*]}"
    exit 1
fi
