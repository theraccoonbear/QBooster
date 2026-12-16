#!/usr/bin/env python3
"""Serve a directory built by scripts/web-build.sh on 127.0.0.1 (docs/adr/1066-*.md).

usage: scripts/web-serve.py [--port N] DIR

A static server and nothing more: the page needs no special headers (no
COOP/COEP; it uses no SharedArrayBuffer), only the right types, which are set
here for .wasm, .js and .data whatever the host's MIME table says. Port 0 (the
default 8066 otherwise) picks a free port. The first line on stdout is the URL.
Bound to 127.0.0.1 only; stop it with Ctrl-C.
"""
import argparse
import functools
import http.server
import sys


class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".wasm": "application/wasm",
        ".js": "text/javascript",
        ".data": "application/octet-stream",
        ".html": "text/html; charset=utf-8",
    }

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def log_message(self, fmt, *args):
        pass


def main():
    ap = argparse.ArgumentParser(description="Serve a web build on 127.0.0.1.")
    ap.add_argument("--port", type=int, default=8066)
    ap.add_argument("dir")
    a = ap.parse_args()
    handler = functools.partial(Handler, directory=a.dir)
    with http.server.ThreadingHTTPServer(("127.0.0.1", a.port), handler) as srv:
        print("http://127.0.0.1:%d/" % srv.server_address[1], flush=True)
        try:
            srv.serve_forever()
        except KeyboardInterrupt:
            pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
