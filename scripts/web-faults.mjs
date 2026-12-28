// A server between a page's tests and the server of its files, which does harm to one file at a time
// (scripts/web-load-test.mjs, scripts/web-run-test.mjs). It lets the browser keep nothing, so that each load of a
// page asks for every file.
//
//   const f = await Faults.start('http://127.0.0.1:N/');
//   f.url                               the address to use in its place
//   f.asked                             the paths asked for, in order
//   f.harm(path, kind, times, { gap, skip })   of the answers for a path that ends with path, all after the first
//                                       skip are harmed, until there were times; gap is the time between the
//                                       parts of a slow one, in ms
//   f.instead = { path: bytes }         what is answered for a path the first time, in its place
//   f.close()
import http from 'node:http';

export const KINDS = {
  missing: 'an answer that it is not there',
  refused: 'a connection that is closed without an answer',
  cut: 'a connection that is closed in the middle of the file',
  silent: 'no answer',
  stuck: 'half of the file, and then nothing',
  slow: 'all of the file, a little at a time',
};

export class Faults {
  static async start(target) {
    const f = new Faults();
    f.asked = [];
    f.instead = {};
    f.harm('', '', 0);
    f.server = http.createServer((req, res) => f.#answer(target, req, res).catch(() => res.destroy()));
    await new Promise((ready) => f.server.listen(0, '127.0.0.1', ready));
    f.url = `http://127.0.0.1:${f.server.address().port}/`;
    return f;
  }

  harm(path, kind, times, { gap = 0, skip = 0 } = {}) {
    Object.assign(this, { path, kind, times, gap, skip });
  }

  async #answer(target, req, res) {
    const path = new URL(req.url, 'http://x/').pathname;
    // Chrome by itself asks again when a connection that it used before is closed
    res.setHeader('Connection', 'close');
    this.asked.push(path);
    const harm = this.times > 0 && path.endsWith(this.path) && this.skip-- <= 0 ? this.kind : '';
    if (harm)
      this.times--;
    if (harm === 'refused')
      return res.destroy();
    if (harm === 'silent')
      return;
    if (harm === 'missing') {
      res.writeHead(404, { 'Content-Type': 'text/html' });
      return res.end('not found');
    }
    const r = await fetch(new URL(path.slice(1), target)), body = this.instead[path] ?? Buffer.from(await r.arrayBuffer());
    delete this.instead[path];
    res.writeHead(r.status, { 'Content-Type': r.headers.get('content-type'), 'Content-Length': body.length, 'Cache-Control': 'no-store' });
    if (!harm)
      return res.end(body);
    if (harm === 'slow') {
      const size = Math.ceil(body.length / 8);
      for (let at = 0; at < body.length; at += size) {
        res.write(body.subarray(at, at + size));
        await new Promise((go) => setTimeout(go, this.gap));
      }
      return res.end();
    }
    res.write(body.subarray(0, body.length >> 1), () => harm === 'cut' && setTimeout(() => res.destroy(), 20));
  }

  close() {
    this.server.closeAllConnections();
    this.server.close();
  }
}
