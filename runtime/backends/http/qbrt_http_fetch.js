// HTTP through the browser's fetch: the page side of qbrt_http_fetch.c
// (docs/adr/1067-*.md), linked with --js-library by make TARGET=wasm
// BACKEND=browser.
//
// A request runs on its own while the program is between the host's steps;
// what arrives is kept here as pieces (header lines, then the body in pieces
// of at most the C side's buffer) until qbrt_plat_http_poll takes them. The
// browser decides what a page may fetch: a request to another origin needs
// that server's CORS headers (a preflight for the headers SSS sends), and a
// page served over https cannot fetch http: URLs. Either refusal looks like a
// failed connection, result 7.
addToLibrary({
  $qbrtHttp: { next: 1, xfers: new Map() },

  // a ByteString (header names and values) as its bytes
  $qbrtHttpBytes: (s) => Uint8Array.from(s, (c) => c.charCodeAt(0) & 255),

  qbrt_http_js_available: () =>
    typeof fetch === 'function' && typeof AbortController === 'function' ? 1 : 0,

  qbrt_http_js_start__deps: ['$qbrtHttp', '$qbrtHttpBytes', '$UTF8ToString'],
  qbrt_http_js_start: (url, headers, n, body, len, isPost, timeoutS, follow, failOnError) => {
    var id = qbrtHttp.next++;
    var x = { pieces: [], done: false, result: 0, status: 0, got: false, timedOut: false,
              abort: new AbortController(), timer: null };
    qbrtHttp.xfers.set(id, x);
    var finish = (result) => {
      if (x.done)
        return;
      x.done = true;
      x.result = result;
      clearTimeout(x.timer);
    };
    // as libcurl: no scheme means http, any scheme but http and https is
    // unsupported (1), a URL that does not parse is malformed (3)
    var u = UTF8ToString(url), scheme = /^([A-Za-z][A-Za-z0-9+.-]*):\/\//.exec(u), target;
    if (!scheme)
      u = 'http://' + u;
    else if (!/^https?$/i.test(scheme[1])) {
      finish(1);
      return id;
    }
    try {
      target = new URL(u);
    } catch (e) {
      finish(3);
      return id;
    }
    var h = new Headers();
    for (var i = 0; i < n; i++) {
      var line = UTF8ToString(HEAPU32[(headers >> 2) + i]), c = line.indexOf(':');
      if (c <= 0)
        continue;
      try {
        h.append(line.slice(0, c).trim(), line.slice(c + 1).trim());
      } catch (e) {
        // a name or value fetch refuses is left out
      }
    }
    var init = { method: isPost ? 'POST' : 'GET', headers: h, redirect: follow ? 'follow' : 'manual',
                 signal: x.abort.signal, cache: 'no-store' };
    if (isPost) {
      // libcurl's type for POSTFIELDS when the request names none
      if (!h.has('Content-Type'))
        h.set('Content-Type', 'application/x-www-form-urlencoded');
      init.body = HEAPU8.slice(body, body + len);
    }
    if (timeoutS > 0)
      x.timer = setTimeout(() => {
        x.timedOut = true;
        x.abort.abort();
      }, timeoutS * 1000);
    // A small request outlives the page: one started just before a tab is
    // hidden or closed still goes out. Browsers keep keepalive bodies to a
    // quota (64 KiB in all), so one they refuse is sent again without it.
    var keep = init.body !== undefined && init.body.byteLength <= 65536;
    var send = () => {
      if (!keep)
        return fetch(target, init);
      init.keepalive = true;
      var p;
      try {
        p = fetch(target, init);
      } catch (e) {
        if (!(e instanceof TypeError))
          throw e;
        keep = false;
        delete init.keepalive;
        return fetch(target, init);
      }
      return p.catch((e) => {
        if (!(e instanceof TypeError) || x.abort.signal.aborted)
          throw e;
        keep = false;
        delete init.keepalive;
        return fetch(target, init);
      });
    };
    send().then(async (r) => {
      // a redirect not followed: the browser shows neither its status nor
      // its headers
      if (r.type === 'opaqueredirect') {
        finish(0);
        return;
      }
      x.got = true;
      x.status = r.status;
      var lines = ['HTTP/1.1 ' + r.status + ' ' + r.statusText + '\r\n'];
      r.headers.forEach((v, k) => lines.push(k + ': ' + v + '\r\n'));
      lines.push('\r\n');
      for (var l of lines)
        x.pieces.push([0, qbrtHttpBytes(l)]);
      if (failOnError && r.status >= 400) {
        if (r.body)
          r.body.cancel().catch(() => {});
        finish(22);
        return;
      }
      var b = new Uint8Array(await r.arrayBuffer());
      if (b.length)
        x.pieces.push([1, b]);
      finish(0);
    }).catch(() => {
      finish(x.timedOut ? 28 : x.got ? 56 : 7);
    });
    return id;
  },

  // The next piece that has arrived, at most cap bytes of it, into buf: its
  // length (0: none), and in *kind 0 for a header line, 1 for body bytes.
  qbrt_http_js_next__deps: ['$qbrtHttp'],
  qbrt_http_js_next: (id, buf, cap, kind) => {
    var x = qbrtHttp.xfers.get(id);
    if (!x || !x.pieces.length)
      return 0;
    var p = x.pieces[0], k = Math.min(cap, p[1].length);
    HEAPU8.set(p[1].subarray(0, k), buf);
    if (k < p[1].length)
      p[1] = p[1].subarray(k);
    else
      x.pieces.shift();
    HEAP32[kind >> 2] = p[0];
    return k;
  },

  // 1 once the request has ended and every piece has been taken, with its
  // result and the status received (0 if none); else 0.
  qbrt_http_js_done__deps: ['$qbrtHttp'],
  qbrt_http_js_done: (id, result, status) => {
    var x = qbrtHttp.xfers.get(id);
    if (!x)
      return 1;
    if (!x.done || x.pieces.length)
      return 0;
    HEAP32[result >> 2] = x.result;
    HEAP32[status >> 2] = x.status;
    return 1;
  },

  qbrt_http_js_end__deps: ['$qbrtHttp'],
  qbrt_http_js_end: (id) => {
    var x = qbrtHttp.xfers.get(id);
    if (!x)
      return;
    if (!x.done) {
      x.done = true;
      x.abort.abort();
    }
    clearTimeout(x.timer);
    qbrtHttp.xfers.delete(id);
  },
});
