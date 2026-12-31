// A headless Chrome driven over the DevTools protocol, for the browser tests
// (scripts/web-test.mjs; docs/adr/1066-*.md). No packages: node's own
// WebSocket and child_process. Everything it starts it stops, by its process.
//
//   const b = await Browser.launch(chromePath, { log }); // args: more options for Chrome
//   const page = await b.page(url);      // a new tab at url
//   const page = await b.page(url, src); // the same, src run first in the page
//   await page.eval('1 + 1');           // Runtime.evaluate, awaited, by value
//   await page.key('keyDown', 'KeyA', 'a');
//   await page.touchScreen(844, 390);   // a phone's touch screen
//   await page.finger('start', 1, x, y); // a finger down; 'move', 'end'
//   await page.insertText('é');         // text without a key, as an input method gives it
//   await page.frame('1 + 1');          // eval in the newest frame in the page, with true after it in the oldest
//   await page.onDialog((type) => true); // accept the browser's questions, or not
//   await page.onRequest((url) => {});  // every request over HTTP, of its frames too
//   await page.chooseFile(press, path); // press opens the browser's window for a file, which gives this one
//   await page.download(press);         // { name, data } of the file that press puts on the disk
//   await b.close();
// scripts/web-bidi.mjs has the same calls for Firefox.
import { spawn } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

class Session {
  constructor(ws, downloads) {
    this.ws = ws;
    this.downloads = downloads;
    this.next = 1;
    this.waiting = new Map();
    this.handlers = [];
    this.contexts = [];
    this.on((msg) => {
      if (msg.method === 'Runtime.executionContextCreated')
        this.contexts.push({ id: msg.params.context.id, frame: msg.params.context.auxData.frameId });
      if (msg.method === 'Runtime.executionContextDestroyed')
        this.contexts = this.contexts.filter((c) => c.id !== msg.params.executionContextId);
      if (msg.method === 'Runtime.executionContextsCleared')
        this.contexts = [];
    });
    ws.addEventListener('message', (m) => {
      const msg = JSON.parse(m.data);
      if (msg.id && this.waiting.has(msg.id)) {
        const [res, rej] = this.waiting.get(msg.id);
        this.waiting.delete(msg.id);
        if (msg.error)
          rej(new Error(msg.error.message));
        else
          res(msg.result);
      } else if (msg.method) {
        for (const h of this.handlers)
          h(msg);
      }
    });
  }

  send(method, params = {}) {
    const id = this.next++;
    return new Promise((res, rej) => {
      this.waiting.set(id, [res, rej]);
      this.ws.send(JSON.stringify({ id, method, params }));
    });
  }

  on(fn) {
    this.handlers.push(fn);
  }

  async evalIn(contextId, expr, where) {
    const r = await this.send('Runtime.evaluate', { expression: expr, contextId, awaitPromise: true, returnByValue: true });
    if (r.exceptionDetails)
      throw new Error(where + ': ' + (r.exceptionDetails.exception?.description || r.exceptionDetails.text));
    return r.result.value;
  }

  eval(expr) {
    return this.evalIn(undefined, expr, 'in the page');
  }

  async frame(expr, oldest = false) {
    this.main ??= (await this.send('Page.getFrameTree')).frameTree.frame.id;
    const context = this.contexts.filter((c) => c.frame !== this.main).at(oldest ? 0 : -1);
    if (!context)
      throw new Error('no frame in the page');
    return this.evalIn(context.id, expr, 'in the frame');
  }

  // a key as a keyboard gives it: code is KeyboardEvent.code, key the
  // character or name; modifiers the CDP bit mask (1 alt, 2 ctrl, 4 meta, 8 shift)
  key(type, code, key, modifiers = 0, extra = {}) {
    const p = { type, code, key, modifiers, ...extra };
    if (type === 'keyDown' && key.length === 1 && !(modifiers & 2))
      p.text = key;
    return this.send('Input.dispatchKeyEvent', p);
  }

  insertText(text) {
    return this.send('Input.insertText', { text });
  }

  mouse(type, x, y, button = 'none', extra = {}) {
    return this.send('Input.dispatchMouseEvent', { type, x, y, button, clickCount: type === 'mouseMoved' ? 0 : 1, ...extra });
  }

  // A touch screen: the page sees a coarse pointer and gets touches from
  // finger(); with a size, the viewport is a phone's of that size (CSS
  // pixels, 3 device pixels to one).
  async touchScreen(width, height) {
    await this.send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
    if (width)
      await this.send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 3, mobile: true });
    this.fingers = this.fingers || new Map();
  }

  // Finger id goes down at x, y ('start'), moves there ('move') or lifts
  // ('end'): Input.dispatchTouchEvent with every finger down for a start or
  // a move, and with the lifted one for an end.
  finger(type, id, x, y) {
    const f = this.fingers;
    if (type === 'end') {
      const p = f.get(id);
      f.delete(id);
      return this.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [p] });
    }
    f.set(id, { id, x, y });
    return this.send('Input.dispatchTouchEvent', { type: type === 'start' ? 'touchStart' : 'touchMove', touchPoints: [...f.values()] });
  }

  reload() {
    return this.send('Page.reload');
  }

  async onDialog(fn) {
    this.on((msg) => {
      if (msg.method === 'Page.javascriptDialogOpening')
        this.send('Page.handleJavaScriptDialog', { accept: fn(msg.params.type) });
    });
    await this.send('Page.enable');
  }

  async onRequest(fn) {
    this.on((msg) => {
      if (msg.method === 'Network.requestWillBeSent' && /^http/.test(msg.params.request.url))
        fn(msg.params.request.url);
    });
    await this.send('Network.enable');
  }

  async chooseFile(press, path) {
    let input = null;
    this.on((msg) => {
      if (msg.method === 'Page.fileChooserOpened')
        input ??= msg.params.backendNodeId;
    });
    await this.send('Page.setInterceptFileChooserDialog', { enabled: true });
    await press();
    await until('the window for a file', () => input, 5000);
    await this.send('DOM.setFileInputFiles', { files: [path], backendNodeId: input });
  }

  async download(press) {
    mkdirSync(this.downloads, { recursive: true });
    await this.send('Browser.setDownloadBehavior', { behavior: 'allow', downloadPath: this.downloads });
    await press();
    return downloaded(this.downloads);
  }

  close() {
    this.ws.close();
  }
}

export class Browser {
  // throttled: a tab that is not in front is slowed down, as Chrome does it for a person
  static async launch(chrome, { log = () => {}, width = 1280, height = 800, args = [], throttled = false } = {}) {
    const b = new Browser();
    b.dir = mkdtempSync(join(tmpdir(), 'qbooster-chrome-'));
    b.log = log;
    // --no-sandbox: the container has no user namespaces for Chrome's sandbox
    b.proc = spawn(chrome, [
      '--headless', '--no-sandbox', '--disable-gpu', '--no-first-run', '--no-default-browser-check',
      ...(throttled ? [] : ['--disable-background-timer-throttling', '--disable-renderer-backgrounding']),
      `--window-size=${width},${height}`, '--remote-debugging-port=0', `--user-data-dir=${b.dir}`, ...args, 'about:blank',
    ], { stdio: ['ignore', 'ignore', 'pipe'], env: { ...process.env, LC_ALL: 'C.UTF-8' } }); // for names of files that are not ASCII
    let err = '';
    const url = await new Promise((res, rej) => {
      const t = setTimeout(() => rej(new Error('Chrome did not start:\n' + err.slice(-2000))), 30000);
      b.proc.stderr.on('data', (d) => {
        err += d;
        const m = /DevTools listening on (ws:\/\/\S+)/.exec(err);
        if (m) {
          clearTimeout(t);
          res(m[1]);
        }
      });
      b.proc.on('exit', (code) => rej(new Error(`Chrome exited (${code}):\n` + err.slice(-2000))));
    });
    b.httpBase = url.replace(/^ws:/, 'http:').replace(/\/devtools\/.*$/, '');
    b.version = await (await fetch(b.httpBase + '/json/version')).json();
    return b;
  }

  // init, a script's source, runs in the page before any of its own scripts,
  // in the document at url: the tab opens blank, so that a navigation still
  // under way cannot replace the document the script was run in
  async page(url, init) {
    const r = await fetch(this.httpBase + '/json/new?' + encodeURIComponent(init ? 'about:blank' : url), { method: 'PUT' });
    const t = await r.json();
    const ws = new WebSocket(t.webSocketDebuggerUrl);
    await new Promise((res, rej) => {
      ws.addEventListener('open', res);
      ws.addEventListener('error', () => rej(new Error('cannot connect to the tab')));
    });
    const s = new Session(ws, join(this.dir, 'downloads'));
    s.on((msg) => {
      if (msg.method === 'Runtime.consoleAPICalled')
        this.log('console.' + msg.params.type + ': ' + msg.params.args.map((a) => a.value ?? a.description).join(' '));
      else if (msg.method === 'Runtime.exceptionThrown')
        this.log('exception: ' + (msg.params.exceptionDetails.exception?.description || msg.params.exceptionDetails.text));
    });
    await s.send('Runtime.enable');
    // a headless tab has no focus of its own: without this it gets no key
    // events and reports blur
    await s.send('Emulation.setFocusEmulationEnabled', { enabled: true });
    if (init) {
      await s.send('Page.enable');
      await s.send('Page.addScriptToEvaluateOnNewDocument', { source: init });
      await s.send('Page.navigate', { url });
    }
    return s;
  }

  async close() {
    if (this.proc.exitCode === null) {
      const gone = new Promise((res) => this.proc.on('exit', res));
      this.proc.kill('SIGTERM');
      await Promise.race([gone, sleep(5000)]);
      if (this.proc.exitCode === null)
        this.proc.kill('SIGKILL');
    }
    rmSync(this.dir, { recursive: true, force: true });
  }
}

// The one file in the directory, once the browser has all of it there: until then it has another name, and Firefox
// holds the right one with an empty file. It is taken away, for the next one
export async function downloaded(dir) {
  const name = await until('a file on the disk', () => {
    const [name, ...more] = readdirSync(dir);
    return name && !more.length && !/^\.|\.(part|crdownload)$/.test(name) && statSync(join(dir, name)).size && name;
  }, 10000);
  const data = readFileSync(join(dir, name));
  rmSync(join(dir, name));
  return { name, data };
}

// polls fn until it returns a truthy value; fails after ms
export async function until(what, fn, ms = 30000, every = 50) {
  const end = Date.now() + ms;
  for (;;) {
    const v = await fn();
    if (v)
      return v;
    if (Date.now() > end)
      throw new Error('timed out waiting for ' + what);
    await sleep(every);
  }
}
