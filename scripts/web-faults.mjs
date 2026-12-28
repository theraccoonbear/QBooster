// A server between a page's tests and the server of its files, which does harm to one file at a time
// (scripts/web-load-test.mjs, scripts/web-run-test.mjs).
//
//   const f = await Faults.start('http://127.0.0.1:N/');
//   f.url                               the address to use in its place
//   f.asked                             the paths asked for, in order
//   f.harm(path, kind, times)           the first times answers for a path that ends with path are harmed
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
    f.harm('', '', 0);
    f.server = http.createServer((req, res) => f.#answer(target, req, res).catch(() => res.destroy()));
    await new Promise((ready) => f.server.listen(0, '127.0.0.1', ready));
    f.url = `http://127.0.0.1:${f.server.address().port}/`;
    return f;
  }

  // gap: the time between the parts of a slow answer, in ms
  harm(path, kind, times, gap = 0) {
    Object.assign(this, { path, kind, times, gap });
  }

  async #answer(target, req, res) {
    const path = new URL(req.url, 'http://x/').pathname;
    // Chrome by itself asks again when a connection that it used before is closed
    res.setHeader('Connection', 'close');
    this.asked.push(path);
    const harm = this.times > 0 && path.endsWith(this.path) ? this.kind : '';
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
    const r = await fetch(new URL(path.slice(1), target)), body = Buffer.from(await r.arrayBuffer());
    res.writeHead(r.status, { 'Content-Type': r.headers.get('content-type'), 'Content-Length': body.length, 'Cache-Control': r.headers.get('cache-control') ?? 'no-store' });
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
