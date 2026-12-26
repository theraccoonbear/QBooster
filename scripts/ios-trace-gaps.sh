#!/usr/bin/env bash
# The phases of an HTTP transfer that took long, from the QBRT_HTTP_TRACE lines of a run
# (runtime/backends/http/qbrt_http_mbedtls.c: start, resolve, connect, handshake, trust, one line each).
# usage: scripts/ios-trace-gaps.sh TRACE_FILE [MIN_MS]   (default 1000)
# Prints "<url> <phase> -> <phase>: N ms" per gap of at least MIN_MS between two lines of one transfer;
# the gap that follows a transfer's last line (to the next transfer's start) is not one.
set -uo pipefail
[ -n "${1:-}" ] || { echo "usage: $0 TRACE_FILE [MIN_MS]" >&2; exit 2; }
awk -v min="${2:-1000}" '
    $5 == "start" { url[$4] = $6; last[$4] = $2; prev[$4] = "start"; next }
    ($4 in last) {
        d = $2 - last[$4]
        if (d >= min) printf "%s %s -> %s: %d ms\n", url[$4], prev[$4], $5, d
        last[$4] = $2; prev[$4] = $5
    }
    END {
        for (j in prev)
            if (prev[j] == "resolve-begin" || prev[j] == "tls-init-begin" || prev[j] == "handshake-begin" || prev[j] == "trust-begin")
                printf "%s %s: never returned\n", url[j], prev[j]
    }' "$1"
