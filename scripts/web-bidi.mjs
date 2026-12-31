// A headless Firefox driven over WebDriver BiDi, for the browser tests (scripts/web-ide-test.mjs --firefox;
// docs/adr/1811-*.md): the calls of scripts/web-cdp.mjs, so that a check is the same in both. No packages:
// node's own WebSocket and child_process. Everything it starts it stops, by its process.
//
//   const b = await Browser.launch(firefoxPath, { log, touch }); // touch: a phone's screen, for touchScreen()
//   const page = await b.page(url, src); // a new tab at url; src run first in the page and its frames
//   page.eval, frame, key, insertText, mouse, touchScreen, finger, reload, onDialog, onRequest, chooseFile,
//   download: as there
//   page.send('browsingContext.getTree', {})    // a command of BiDi: a check that uses the DevTools' own
//                                               // commands is for Chrome only
//   await b.close();
import { spawn } from 'node:child_process';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { downloaded, sleep, until } from './web-cdp.mjs';

const PREFS = {
  // without a sound device an AudioContext never starts, whatever the page may do. With this one it starts
  // when Firefox lets the page play, which is what is tested
  'media.cubeb.force_mock_context': true,
  // the question on leaving a page, which preferences for automation may turn off
  'dom.disable_beforeunload': false,
  // downloads go into the driver's folder, which launch() names
  'browser.download.folderList': 2,
  // Firefox's list of downloads opens by itself at a download, and takes the focus and the keys from the page
  'browser.download.alwaysOpenPanel': false,
  'browser.download.panel.shown': true,
};
// a touch screen and no mouse: BiDi has no command for it that Firefox knows
const TOUCH = { 'dom.w3c_touch_events.enabled': 1, 'ui.primaryPointerCapabilities': 1, 'ui.allPointerCapabilities': 1 };

// The timers of a tab that is not in front end once a second at most, as for a person: the remote agent turns that off,
// but for a preference that has another value than its default
const THROTTLED = { 'dom.min_background_timeout_value': 1001 };

// the values that WebDriver gives to the keys without a character
const KEYS = { Backspace: 0xE003, Tab: 0xE004, Enter: 0xE006, Shift: 0xE008, Control: 0xE009, Alt: 0xE00A, Escape: 0xE00C, PageUp: 0xE00E, PageDown: 0xE00F,
  End: 0xE010, Home: 0xE011, ArrowLeft: 0xE012, ArrowUp: 0xE013, ArrowRight: 0xE014, ArrowDown: 0xE015, Insert: 0xE016, Delete: 0xE017, Meta: 0xE03D,
  ...Object.fromEntries(Array.from({ length: 12 }, (_, i) => ['F' + (i + 1), 0xE031 + i])) };
const PLAIN = '`1234567890-=[]\\;\',./', SHIFTED = '~!@#$%^&*()_+{}|:"<>?';
const MODIFIERS = { Alt: 1, Control: 2, Meta: 4, Shift: 8 };
const BUTTONS = { left: 0, middle: 1, right: 2 };

// a value as BiDi describes it, as Chrome gives it by value
function plain(r) {
  switch (r.type) {
  case 'number':
    return typeof r.value === 'string' ? Number(r.value) : r.value;
  case 'string': case 'boolean':
    return r.value;
  case 'null':
    return null;
  case 'array': case 'object':
    if (!r.value)
      throw new Error('a value that is there twice: BiDi sends it once');
    return r.type === 'array' ? r.value.map(plain) : Object.fromEntries(r.value.map(([k, v]) => [k, plain(v)]));
  }
}

class Tab {
  constructor(browser, context) {
    Object.assign(this, { browser, context, held: new Set(), lent: [] });
  }

  send(method, params = {}) {
    return this.browser.send(method, params);
  }

  on(fn) {
    this.browser.handlers.push(fn);
  }

  async evalIn(context, expression, where) {
    const r = await this.send('script.evaluate', { expression, target: { context }, awaitPromise: true });
    if (r.type === 'exception')
      throw new Error(where + ': ' + r.exceptionDetails.text);
    return plain(r.result);
  }

  eval(expression) {
    return this.evalIn(this.context, expression, 'in the page');
  }

  async child(oldest = false) {
    const { contexts } = await this.send('browsingContext.getTree', { root: this.context });
    const last = contexts[0].children.at(oldest ? 0 : -1);
    if (!last)
      throw new Error('no frame in the page');
    return last.context;
  }

  async frame(expression, oldest = false) {
    return this.evalIn(await this.child(oldest), expression, 'in the frame');
  }

  // where the keys go: the page, or the frame in it that has the focus
  async inFocus(expression) {
    if (await this.eval('document.activeElement?.tagName === "IFRAME"'))
      return this.frame(expression);
    return this.eval(expression);
  }

  act(source) {
    return this.send('input.performActions', { context: this.context, actions: [source] });
  }

  // Modifiers that the mask names and nobody holds are down for this key only, as the mask alone does it in
  // Chrome. A second keyDown without a keyUp is a repeat
  async key(type, code, key, modifiers = 0) {
    const down = type !== 'keyUp';
    // the key event of a phone's keyboard that hides which key it was
    if (key === 'Unidentified')
      return this.inFocus('document.activeElement.dispatchEvent(new KeyboardEvent("' + (down ? 'keydown' : 'keyup') + '", { key: "Unidentified", keyCode: 229, bubbles: true, cancelable: true, composed: true })); 1');
    const actions = [];
    if (down && !MODIFIERS[key])
      for (const name in MODIFIERS)
        if (modifiers & MODIFIERS[name] && !this.held.has(name) && !this.lent.includes(name)) {
          this.lent.push(name);
          actions.push({ type: 'keyDown', value: String.fromCodePoint(KEYS[name]) });
        }
    let value = key;
    if (KEYS[key])
      value = String.fromCodePoint(KEYS[key]);
    else if ([...key].length !== 1)
      throw new Error('no value for the key ' + key);
    else if (modifiers & 8)
      value = PLAIN.includes(key) ? SHIFTED[PLAIN.indexOf(key)] : key.toUpperCase();
    actions.push({ type: down ? 'keyDown' : 'keyUp', value });
    if (MODIFIERS[key])
      down ? this.held.add(key) : this.held.delete(key);
    else if (!down)
      for (const name of this.lent.splice(0).reverse())
        actions.push({ type: 'keyUp', value: String.fromCodePoint(KEYS[name]) });
    return this.act({ type: 'key', id: 'keyboard', actions });
  }

  // BiDi has no command for text without keys: Firefox's own editing command, which gives an input event
  async insertText(text) {
    if (!await this.inFocus('document.execCommand("insertText", false, ' + JSON.stringify(text) + ')'))
      throw new Error('the text went nowhere: nothing to edit has the focus');
  }

  mouse(type, x, y, button = 'none') {
    const actions = [{ type: 'pointerMove', x: Math.round(x), y: Math.round(y) }];
    if (type !== 'mouseMoved')
      actions.push({ type: type === 'mousePressed' ? 'pointerDown' : 'pointerUp', button: BUTTONS[button] });
    return this.act({ type: 'pointer', id: 'mouse', parameters: { pointerType: 'mouse' }, actions });
  }

  async touchScreen(width, height) {
    if (!this.browser.touch)
      throw new Error('this Firefox was started without a touch screen');
    if (width)
      await this.send('browsingContext.setViewport', { context: this.context, viewport: { width, height }, devicePixelRatio: 3 });
  }

  finger(type, id, x, y) {
    const move = { type: 'pointerMove', x: Math.round(x), y: Math.round(y) };
    const actions = { start: [move, { type: 'pointerDown', button: 0 }], move: [move], end: [{ type: 'pointerUp', button: 0 }] }[type];
    return this.act({ type: 'pointer', id: 'finger' + id, parameters: { pointerType: 'touch' }, actions });
  }

  reload() {
    return this.send('browsingContext.reload', { context: this.context });
  }

  async onDialog(fn) {
    this.on((m) => {
      if (m.method === 'browsingContext.userPromptOpened' && m.params.context === this.context)
        this.send('browsingContext.handleUserPrompt', { context: this.context, accept: fn(m.params.type) }).catch((e) => this.browser.log('dialog: ' + e.message));
    });
    await this.send('session.subscribe', { events: ['browsingContext.userPromptOpened'] });
  }

  async onRequest(fn) {
    this.on((m) => {
      if (m.method === 'network.beforeRequestSent' && /^http/.test(m.params.request.url))
        fn(m.params.request.url);
    });
    await this.send('session.subscribe', { events: ['network.beforeRequestSent'] });
  }

  async chooseFile(press, path) {
    let element = null;
    this.on((m) => {
      if (m.method === 'input.fileDialogOpened' && m.params.context === this.context)
        element ??= m.params.element;
    });
    await this.send('session.subscribe', { events: ['input.fileDialogOpened'] });
    await press();
    await until('the window for a file', () => element, 5000);
    await this.send('input.setFiles', { context: this.context, element: { sharedId: element.sharedId }, files: [path] });
  }

  async download(press) {
    await press();
    return downloaded(this.browser.downloads);
  }
}

export class Browser {
  static async launch(firefox, { log = () => {}, width = 1280, height = 800, touch = false, throttled = false, limit = 60000 } = {}) {
    const b = new Browser();
    Object.assign(b, { log, width, height, touch, next: 1, waiting: new Map(), handlers: [], lost: null });
    b.dir = mkdtempSync(join(tmpdir(), 'qbooster-firefox-'));
    b.downloads = join(b.dir, 'downloads');
    mkdirSync(b.downloads);
    writeFileSync(join(b.dir, 'user.js'), Object.entries({ ...PREFS, ...(touch ? TOUCH : {}), ...(throttled ? THROTTLED : {}), 'browser.download.dir': b.downloads }).map(([k, v]) => `user_pref("${k}", ${JSON.stringify(v)});\n`).join(''));
    b.proc = spawn(firefox, ['--headless', '--no-remote', '--profile', b.dir, '--remote-debugging-port', '0', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'], env: { ...process.env, LC_ALL: 'C.UTF-8' } }); // as in web-cdp.mjs
    let err = '', timer;
    const address = new Promise((res) => b.proc.stderr.on('data', (d) => {
      err += d;
      const m = /WebDriver BiDi listening on (ws:\S+)/.exec(err);
      if (m)
        res(m[1]);
    }));
    try {
      await Promise.race([address.then((url) => b.start(url)), new Promise((res, rej) => {
        timer = setTimeout(() => rej(new Error('Firefox did not start:\n' + err.slice(-2000))), limit);
        b.proc.on('error', rej);
        b.proc.on('exit', (code, signal) => {
          rej(new Error(`Firefox exited (${code ?? signal}):\n` + err.slice(-2000)));
          b.end(`Firefox exited (${code ?? signal})`);
        });
      })]);
    } catch (e) {
      await b.close();
      throw e;
    } finally {
      clearTimeout(timer);
    }
    return b;
  }

  async start(url) {
    this.ws = new WebSocket(url + '/session');
    await new Promise((res, rej) => {
      this.ws.addEventListener('open', res);
      this.ws.addEventListener('error', () => rej(new Error('cannot connect to Firefox')));
    });
    this.ws.addEventListener('message', (m) => this.got(JSON.parse(m.data)));
    this.ws.addEventListener('close', () => this.end('Firefox closed the connection'));
    // a dialog waits for onDialog's answer. No window for a file is shown: chooseFile() gives the file
    const { capabilities } = await this.send('session.new', { capabilities: { alwaysMatch: { unhandledPromptBehavior: { default: 'ignore', file: 'dismiss' } } } });
    this.version = { Browser: 'Firefox/' + capabilities.browserVersion };
    this.handlers.push((m) => {
      if (m.method === 'log.entryAdded')
        this.log((m.params.type === 'console' ? 'console.' + m.params.method : 'exception') + ': ' + m.params.text);
    });
    await this.send('session.subscribe', { events: ['log.entryAdded'] });
  }

  // Firefox is gone: no command gets an answer any more
  end(why) {
    this.lost ??= new Error(why);
    for (const [, rej] of this.waiting.values())
      rej(this.lost);
    this.waiting.clear();
  }

  got(msg) {
    if (msg.method) {
      for (const h of this.handlers)
        h(msg);
    } else if (this.waiting.has(msg.id)) {
      const [res, rej] = this.waiting.get(msg.id);
      this.waiting.delete(msg.id);
      msg.type === 'error' ? rej(new Error(msg.error + ': ' + msg.message)) : res(msg.result);
    }
  }

  send(method, params = {}) {
    const id = this.next++;
    return new Promise((res, rej) => {
      if (this.lost)
        return rej(this.lost);
      this.waiting.set(id, [res, rej]);
      this.ws.send(JSON.stringify({ id, method, params }));
    });
  }

  // A tab of its own: the one that Firefox opens at its start never has the focus. The press on the empty tab
  // takes it from the address bar, which a touch would not; the page at url has seen no press
  async page(url, init) {
    const { context } = await this.send('browsingContext.create', { type: 'tab' });
    const t = new Tab(this, context);
    await this.send('browsingContext.activate', { context });
    await this.send('browsingContext.setViewport', { context, viewport: { width: this.width, height: this.height } });
    await t.mouse('mousePressed', 3, 3, 'left');
    await t.mouse('mouseReleased', 3, 3, 'left');
    if (init)
      await this.send('script.addPreloadScript', { functionDeclaration: '() => {' + init + '\n}', contexts: [context] });
    await this.send('browsingContext.navigate', { context, url, wait: 'none' });
    return t;
  }

  async close() {
    // what an abandoned check still waits for is not an error now
    this.waiting.clear();
    if (this.proc.exitCode === null && this.proc.signalCode === null) {
      const gone = new Promise((res) => this.proc.on('exit', res));
      this.proc.kill('SIGTERM');
      await Promise.race([gone, sleep(5000)]);
      if (this.proc.exitCode === null && this.proc.signalCode === null)
        this.proc.kill('SIGKILL');
    }
    rmSync(this.dir, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
  }
}
