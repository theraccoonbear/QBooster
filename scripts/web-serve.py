#!/usr/bin/env python3
"""Serve a directory built by scripts/web-build.sh on 127.0.0.1 (docs/adr/1066-*.md).

usage: scripts/web-serve.py [--port N] [--max-age N] DIR

A static server: the page needs no special headers (no COOP/COEP; it uses no
SharedArrayBuffer), only the right types, which are set here for .wasm, .js
and .data whatever the host's MIME table says. Port 0 (the default 8066
otherwise) picks a free port. The first line on stdout is the URL. Bound to
127.0.0.1 only; stop it with Ctrl-C.

--proxy PREFIX=URL (may be repeated) forwards every request whose path starts
with PREFIX to URL plus the rest of the path, and returns the answer as it
came: so a page can reach a server on another port of this host as its own
origin, without CORS (scripts/web-test.sh puts SSS's mock HTTP server under
/mock/; docs/adr/1067-*.md).

--max-age N: a file may be kept by the browser, for N seconds without a question,
and an error is sent as GitHub Pages sends it, with an ETag and no word about
keeping it (docs/adr/1767-*.md). Without it nothing may be kept.
"""
import argparse
import functools
import http.client
import http.server
import sys
import urllib.parse

# not forwarded in either direction (RFC 9110 section 7.6.1), with Host and the
# length, which are set again
HOP = {"connection", "keep-alive", "proxy-connection", "transfer-encoding", "te", "trailer",
       "upgrade", "host", "content-length"}


class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".wasm": "application/wasm",
        ".js": "text/javascript",
        ".data": "application/octet-stream",
        ".html": "text/html; charset=utf-8",
    }

    proxies = []
    max_age = None

    def send_response(self, code, message=None):
        self.code = code
        super().send_response(code, message)

    def end_headers(self):
        if self.max_age is None:
            self.send_header("Cache-Control", "no-store")
        elif self.code >= 400:
            self.send_header("ETag", '"error"')
        else:
            self.send_header("Cache-Control", "max-age=%d" % self.max_age)
        super().end_headers()

    def forward(self):
        for prefix, target in self.proxies:
            if self.path.startswith(prefix):
                break
        else:
            return False
        url = urllib.parse.urlsplit(target)
        path = url.path.rstrip("/") + "/" + self.path[len(prefix):]
        n = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(n) if n else None
        headers = {k: v for k, v in self.headers.items() if k.lower() not in HOP}
        conn = http.client.HTTPConnection(url.hostname, url.port or 80, timeout=30)
        try:
            conn.request(self.command, path, body=body, headers=headers)
            resp = conn.getresponse()
            data = resp.read()
        except OSError as e:
            self.send_error(502, "proxy: %s" % e)
            return True
        finally:
            conn.close()
        self.send_response(resp.status, resp.reason)
        for k, v in resp.getheaders():
            if k.lower() not in HOP:
                self.send_header(k, v)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)
        return True

    def do_GET(self):
        if not self.forward():
            super().do_GET()

    def do_HEAD(self):
        if not self.forward():
            super().do_HEAD()

    def do_POST(self):
        if not self.forward():
            self.send_error(405)

    def do_DELETE(self):
        if not self.forward():
            self.send_error(405)

    def log_message(self, fmt, *args):
        pass


def main():
    ap = argparse.ArgumentParser(description="Serve a web build on 127.0.0.1.")
    ap.add_argument("--port", type=int, default=8066)
    ap.add_argument("--proxy", action="append", default=[], metavar="PREFIX=URL")
    ap.add_argument("--max-age", type=int, metavar="N")
    ap.add_argument("dir")
    a = ap.parse_args()
    for p in a.proxy:
        prefix, sep, target = p.partition("=")
        if not sep or not prefix.startswith("/") or not target.startswith("http://"):
            ap.error("--proxy %s: PREFIX=http://HOST:PORT/PATH" % p)
        Handler.proxies.append((prefix, target))
    Handler.max_age = a.max_age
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
