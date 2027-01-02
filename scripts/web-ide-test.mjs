// The checks of the IDE page (scripts/web-ide.sh, docs/adr/1711-*.md) in headless Chrome. Called by
// scripts/web-ide-test.sh. Some of them in Firefox too (docs/adr/1811-*.md): scripts/web-firefox-test.sh.
//
// usage: node scripts/web-ide-test.mjs --chrome BIN|--firefox BIN --url URL [--show 1] [--site 1 [--version V] [--between FILE]] [NAME...]
//   URL serves the page; NAME: only these checks (default: all but site)
//   --site 1: URL is the site's apps/ide/, whose button opens the IDE (docs/adr/1767-*.md); the check site is for
//   it only. --version: the version that must be used, and no other. --between: a program that is run when that
//   page is open and before its button is pressed. --update: one that the check saved runs between its visits,
//   after which the site must have another version
//   --show 1: a failed check prints the IDE's screen. For local use only: CI's logs are public, and the
//   screen has the IDE's texts (#708). Nothing here takes or keeps a screenshot.
// The IDE is used as a person would: its keys are the browser's key events, and its screen is read from the
// canvas by the shapes of the runtime's 8 by 16 font. Prints one line per check, with the times and the
// memory measured; exits 0 when all pass.
import { execFileSync } from 'node:child_process';
import { createServer } from 'node:http';
import { mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { Browser as Firefox } from './web-bidi.mjs';
import { Browser, sleep, until } from './web-cdp.mjs';
import { VIEW } from './web-test-keyboard.mjs';
import { COST, resizes } from './web-test-resize.mjs';

const opt = {}, names = [];
for (let i = 2; i < process.argv.length; i++) {
  if (process.argv[i].startsWith('--'))
    opt[process.argv[i].slice(2)] = process.argv[++i];
  else
    names.push(process.argv[i]);
}
if (!opt.chrome === !opt.firefox || !opt.url || (opt.firefox && !names.length)) {
  console.error('usage: web-ide-test.mjs --chrome BIN|--firefox BIN --url URL [--show 1] [NAME...] (Firefox: the names of the checks)');
  process.exit(2);
}

let failures = [];
const expect = (what, got, want) => {
  const ok = want instanceof RegExp ? want.test(got) : want === got;
  if (!ok)
    failures.push(`${what}: got ${JSON.stringify(got)?.slice(0, 400)}, expected ${want instanceof RegExp ? want : JSON.stringify(want)}`);
  return ok;
};

// The characters of the font by their 16 rows of 8 pixels, a hexadecimal digit for each 4
const font = readFileSync('runtime/gfx/qbrt_font_data.c', 'latin1').split('qbrt_font16[256][16]')[1]
  .match(/\{[^{}]*\}/g).slice(0, 256).map((row) => row.match(/0x[0-9A-Fa-f]{2}/g).map((b) => b.slice(2).toLowerCase()).join(''));
const shapes = new Map();
for (let c = 126; c > 32; c--)
  shapes.set(font[c], String.fromCharCode(c));
// and with the IDE's text cursor on them, rows 12 to 14, which blinks. Under it an underscore is not to be told
// from a space, nor q from g
for (let c = 33; c < 127; c++) {
  const under = font[c].slice(0, 24) + 'ffffff' + font[c].slice(30);
  if (/[^0]/.test(font[c].slice(0, 24)) && !shapes.has(under))
    shapes.set(under, String.fromCharCode(c));
}

const read = (screen) => screen.map((row) => row.map((s) => shapes.get(s) ?? ' ').join('').trimEnd());

// In the page: the shape of each character cell, 0 where the pixel has the colour of the cell's corner
const SCREEN = `(() => {
  const c = document.getElementById('canvas'), w = c.width, rows = [];
  const d = new Uint32Array(c.getContext('2d').getImageData(0, 0, w, c.height).data.buffer);
  for (let y = 0; y + 16 <= c.height; y += 16) {
    const row = [];
    for (let x = 0; x + 8 <= w; x += 8) {
      let hex = '';
      const back = d[y * w + x];
      for (let r = 0; r < 16; r++)
        for (let h = 0; h < 8; h += 4) {
          let bits = 0;
          for (let b = 0; b < 4; b++)
            bits = bits * 2 + (d[(y + r) * w + x + h + b] !== back);
          hex += bits.toString(16);
        }
      row.push(hex);
    }
    rows.push(row);
  }
  return rows;
})()`;

// In the page: the columns and rows of the IDE, and those that its part of the page has room for: characters of 8 by 16
// pixels, each a pixel of the page or as ?scale= says, smaller where 120 by 40 would not fit, and larger where there are
// more than 4 million of them (docs/adr/1701-*.md)
const GRID = `(() => { const s = Module.qbrtState(), g = s.stage.getBoundingClientRect(), link = document.getElementById('credits').getBoundingClientRect();
  const w = s.stage.clientWidth, h = (!document.fullscreenElement && link.width ? link.top : g.bottom) - g.top, c = +new URLSearchParams(location.search).get('scale') || Math.max(Math.min(1, w / 960, h / 640), Math.sqrt(w * h / 4e6));
  return { is: s.w / 8 + ' by ' + s.h / 16, want: Math.max(120, Math.floor(w / c / 8 + .001)) + ' by ' + Math.max(40, Math.floor(h / c / 16 + .001)) }; })()`;

const SHIFTED = Object.fromEntries([...'~!@#$%^&*()_+{}|:"<>?'].map((c, i) => [c, '`1234567890-=[]\\;\',./'[i]]));
const CODES = { ' ': 'Space', '-': 'Minus', '=': 'Equal', '[': 'BracketLeft', ']': 'BracketRight', '\\': 'Backslash', ';': 'Semicolon', "'": 'Quote', ',': 'Comma', '.': 'Period', '/': 'Slash', '`': 'Backquote' };
const codeOf = (c) => CODES[c] ?? (/^[a-z]$/.test(c) ? 'Key' + c.toUpperCase() : /^\d$/.test(c) ? 'Digit' + c : c);
const MODIFIERS = { Alt: 1, Control: 2, Shift: 8 };
const TOUCH = 'Module.qbrtState().touch';
// 'open true' with the phone's keyboard, 'bar false' with the bar alone, 'closed false' with neither
const KEYBOARD = '(({ state, area }) => state + " " + (document.activeElement === area))(' + TOUCH + ')';

class Ide {
  // args: what the IDE is started with. No address can say that, so they go in as if they were the build's.
  // query: more of the address; phone: on a phone's screen, upright
  // silent: without sound, as Firefox does not slow down the timers of a page that has it on
  // plain: without ?scale=1
  async open(browser, files = {}, args = '', query = '', { phone = false, silent = false, plain = false } = {}) {
    const t = this;
    t.phone = phone;
    t.chrome = browser;
    t.log = [];
    t.browser = { grant: (...permissions) => t.page.send('Browser.grantPermissions', { permissions }) };
    browser.log = (line) => t.log.push(line);
    t.requests = [];
    t.address = opt.url + (phone || plain ? '?' : '?scale=1') + query;
    t.page = await browser.page(t.address, `window.__runs = [];
      if (${JSON.stringify(args)} && window === top) {
        let config;
        Object.defineProperty(window, 'qbrtConfig', { configurable: true, get: () => config, set: (c) => { config = Object.assign(c, { args: [${JSON.stringify(args)}] }); } });
      }
      window.__reads = 0;
      // no check asks another server than its own
      window.__wiki = 'http://127.0.0.1:${wiki.port}';
      { const was = window.fetch; window.fetch = function (address, ...rest) { return was.call(this, String(address).startsWith('https:') ? __wiki + String(address).replace(/^https:\\/\\/[^/]*/, '') : address, ...rest); }; }
      ${silent ? 'window.AudioContext = undefined;' : ''}
      ${phone ? VIEW : ''};
      for (const name of ['readText', 'read']) { const was = navigator.clipboard?.[name]; if (was) navigator.clipboard[name] = function () { __reads++; return was.call(this); }; }
      // the browser's keys in the page and in the frame of a program: seen, and taken from the browser
      window.__keys = { seen: 0, taken: 0, frame: 0 };
      { const say = (what, frame) => { if (window !== top) top.postMessage({ key: what }, '*'); else { __keys[what]++; __keys.frame += frame && what === 'seen'; } };
        if (window === top)
          addEventListener('message', (e) => { if (e.data?.key) say(e.data.key, true); });
        const prevent = Event.prototype.preventDefault;
        Event.prototype.preventDefault = function () { if (this.type === 'keydown' && !this.defaultPrevented) say('taken', false); return prevent.call(this); };
        addEventListener('keydown', () => say('seen', false), true); }
      { const post = Worker.prototype.postMessage;
        Worker.prototype.postMessage = function (m, ...rest) { if (m.tool) { __runs.push(m.tool); window.__alter?.(m); }
          // an answer in place of the tool's own, or none
          const said = m.tool && window.__reply?.(m);
          if (said) { if (said.data) setTimeout(() => this.dispatchEvent(new MessageEvent('message', said))); return; }
          return post.call(this, m, ...rest); };
        let last = performance.now();
        window.__pause = 0;
        setInterval(() => { const now = performance.now(); __pause = Math.max(__pause, now - last); last = now; }, 10); }`);
    t.dialogs = [];
    await t.page.onDialog((type) => {
      t.dialogs.push(type);
      return t.leaves === true;
    });
    await t.page.onRequest((url) => t.requests.push(url));
    await t.enter(files);
  }

  // The page from its start until it shows the IDE. When it says that something did not load, that is the result
  async enter(files = {}) {
    const t = this;
    const loaded = (what, expression, ms) => until(what, async () => {
      const said = await t.page.eval(`document.getElementById('reload')?.offsetWidth ? (document.getElementById('message') ?? document.getElementById('status')).textContent
        : window.qbrtPage?.phase === 'error' ? qbrtPage.errors : ''`).catch(() => '');
      if (said)
        throw new Error('the page says: ' + said);
      return t.page.eval(expression).catch(() => false);
    }, ms);
    if (t.phone)
      await t.page.touchScreen(390, 844);
    if (opt.site) {
      await loaded('the button', 'document.getElementById("open")?.disabled === false');
      t.launcher = await t.page.eval(`({ text: document.body.innerText, version: document.querySelector('meta[name="ide-version"]').content, credits: document.getElementById('credits').href,
        loaded: performance.getEntriesByType('resource').map((e) => e.name) })`);
      if (opt.between)
        console.log(execFileSync(opt.between, { encoding: 'utf8', timeout: 120000 }).trim());
      if (t.phone) {
        // the button is below the text, past the end of a phone's screen
        await t.ide('document.getElementById("open").scrollIntoView({ block: "center" })');
        const [left, top, right, bottom] = await t.box('document.getElementById("open")');
        await t.tap((left + right) / 2, (top + bottom) / 2);
      } else
        await t.click('open');
    }
    await loaded('the page', 'window.qbrtPage?.phase === "ready"', 60000);
    t.ready = Math.round(await t.page.eval('performance.now()'));
    for (const [path, text] of Object.entries(files))
      await t.page.eval(`FS.mkdirTree(${JSON.stringify(path.replace(/\/[^/]*$/, ''))}); FS.writeFile(${JSON.stringify(path)}, ${JSON.stringify(text)}); 1`);
    const start = Date.now();
    if (t.phone)
      await t.tap(195, 700);
    else {
      await t.page.mouse('mousePressed', 640, 700, 'left');
      await t.page.mouse('mouseReleased', 640, 700, 'left');
    }
    await until('the IDE', () => t.page.eval('window.qbrtPage.frames() > 0 && document.getElementById("canvas").width >= 960'), 60000);
    t.shown = Date.now() - start;
    await t.grown();
    await t.settled();
  }

  // The IDE has the columns and rows that its part of the page has room for. Not while it asks whether it is to recover a
  // program; and a phone's has always 120 by 40
  async grown(what = 'the grid', ms = 20000) {
    if (this.phone)
      return;
    let g;
    await until(what, async () => {
      g = await this.ide(GRID);
      return g.is === g.want || (await this.lines()).some((l) => /Recover program/.test(l));
    }, ms).catch((e) => { throw new Error(`${e.message}: ${g?.is}, not ${g?.want}`); });
    return g.is;
  }

  // the browser's window gets this size; ratio: with a zoom, which makes it smaller in the page's pixels
  resize(width, height, ratio = 1) {
    return opt.firefox ? this.page.send('browsingContext.setViewport', { context: this.page.context, viewport: { width, height }, devicePixelRatio: ratio })
      : this.page.send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: ratio, mobile: false });
  }

  // The page again: after a reload, or, with crash, after its process has gone, as when a browser throws away a page
  // in the background: nothing in it runs any more
  async visit(files, crash = false) {
    const t = this;
    if (crash) {
      const gone = new Promise((done) => t.page.on((m) => m.method === 'Inspector.targetCrashed' && done()));
      await t.page.send('Inspector.enable');
      t.page.send('Page.crash').catch(() => {});
      await gone;
      t.page.send('Page.navigate', { url: t.address }).catch(() => {});
    } else {
      await t.ide('window.__old = 1');
      t.leaves = true;
      t.page.reload().catch(() => {});
    }
    // on the site it begins with the button
    await until('the next visit', () => t.page.eval('!window.__old && !!(window.qbrtPage || document.getElementById("open"))').catch(() => false));
    await t.enter(files);
  }

  // The page is hidden, and seen again: in Firefox another tab is in front; in Chrome, which has each tab in a window of
  // its own when it is headless, the window is minimized
  async hide() {
    if (opt.firefox)
      await this.chrome.page('about:blank');
    else {
      await this.page.send('Emulation.setFocusEmulationEnabled', { enabled: false });
      await this.windowState('minimized');
    }
    await until('a hidden page', () => this.page.eval('document.hidden'), 5000);
  }

  async unhide() {
    if (opt.firefox)
      await this.page.send('browsingContext.activate', { context: this.page.context });
    else {
      await this.windowState('normal');
      await this.page.send('Emulation.setFocusEmulationEnabled', { enabled: true });
    }
    await until('a page that is seen', () => this.page.eval('!document.hidden'), 5000);
  }

  async windowState(windowState) {
    const { windowId } = await this.page.send('Browser.getWindowForTarget');
    await this.page.send('Browser.setWindowBounds', { windowId, bounds: { windowState } });
  }

  // Whether the IDE asks if it is to recover a program; answer: the key for Yes or No
  async recovers(answer) {
    const asks = (await this.lines()).some((l) => /Recover program/.test(l));
    if (asks && answer) {
      await this.press(answer);
      await this.settled();
      await this.grown();
    }
    return asks;
  }

  // The boxes with a text that the IDE did not get, and a button of the first
  offers() {
    return this.ide("[...document.querySelectorAll('#ide-offers pre')].map((e) => e.textContent).join('|')");
  }

  answer(button) {
    return this.ide(`[...document.querySelectorAll('#ide-offers button')].find((b) => b.textContent === '${button}').click()`);
  }

  // Everything that changed is stored
  stored() {
    return until('the text to be stored', () => this.ide('qbrtIde.unsaved.idle'), 10000);
  }

  // The records of unsaved text, each after change, the body of a function of it that says whether it is to be put back
  records(change = '') {
    return this.ide(`new Promise((done, failed) => { const open = indexedDB.open('qbooster:' + new URL('.', location.href).pathname + ':unsaved');
      open.onerror = () => failed(open.error);
      open.onsuccess = () => { const all = open.result.transaction('texts', 'readwrite'), store = all.objectStore('texts'), get = store.getAll();
        get.onsuccess = () => { for (const r of get.result) if (((r) => { ${change} })(r)) store.put(r); };
        all.oncomplete = () => { open.result.close(); done(get.result.map(({ path, name, tries, text }) => ({ path, name, tries, text: new TextDecoder().decode(text) }))); }; }; })`);
  }

  // a press of Open from this device, and this file chosen in the browser's window
  choose(path, press = () => this.click('ide-open')) {
    return this.page.chooseFile(press, path);
  }

  // a press of Download: the name and the bytes, a character for each
  async download(press = () => this.click('ide-download')) {
    const { name, data } = await this.page.download(press);
    return name + ': ' + data.toString('latin1');
  }

  async tap(x, y) {
    await this.page.finger('start', 1, x, y);
    await this.page.finger('end', 1);
  }

  // left, top, right and bottom of an element in the page
  box(what) {
    return this.ide(`(({ left, top, right, bottom }) => [left, top, right, bottom])((${what}).getBoundingClientRect())`);
  }

  // a tap on a key of the phone keyboard's bar
  async bar(name) {
    const [left, top, right, bottom] = await this.box(TOUCH + '.el[' + JSON.stringify(name) + ']');
    await this.tap((left + right) / 2, (top + bottom) / 2);
  }

  // text from a phone's keyboard, Android's: a hidden key event and the text, and Enter as a key with a name and
  // no code
  async write(text) {
    for (const c of text)
      if (c === '\n') {
        await this.page.key('keyDown', '', 'Enter', 0, { windowsVirtualKeyCode: 13 });
        await this.page.key('keyUp', '', 'Enter', 0, { windowsVirtualKeyCode: 13 });
      } else {
        await this.page.key('rawKeyDown', '', 'Unidentified', 0, { windowsVirtualKeyCode: 229 });
        await this.page.insertText(c);
        await this.page.key('keyUp', '', 'Unidentified', 0, { windowsVirtualKeyCode: 229 });
      }
  }

  async lines() {
    return read(await this.page.eval(SCREEN));
  }

  // the screen of a program that runs shows this line
  async programShows(what, ms = 15000) {
    let lines = [];
    await until('the program to show ' + what, async () => (lines = read(await this.inFrame(SCREEN).catch(() => []))).some((l) => l.startsWith(what)), ms)
      .catch((e) => failures.push(e.message + (opt.show ? '\n' + lines.join('\n') : '')));
  }

  // the program with a window waits for a key at END, which drops those that came before
  async programEnds() {
    await this.programShows('Press any key to continue');
    await until('the wait at END', () => this.inFrame('Module.qbrtState().waitStart !== null'), 5000);
  }

  async shows(what, ms = 15000) {
    const found = (l) => l.some((line) => (what instanceof RegExp ? what.test(line) : line.includes(what)));
    const end = Date.now() + ms;
    for (;;) {
      const lines = await this.lines();
      if (found(lines))
        return true;
      if (Date.now() > end) {
        failures.push('not on the screen: ' + what);
        if (opt.show)
          console.log(lines.join('\n'));
        return false;
      }
      await sleep(50);
    }
  }

  // no change of the screen for half a second, but in one character, where the cursor blinks
  async settled() {
    let last = [], since = Date.now();
    await until('a screen that stays', async () => {
      const now = (await this.lines()).map((l) => l.padEnd(400)).join('');
      let changes = 0;
      for (let i = 0; i < now.length; i++)
        changes += now[i] !== last[i];
      if (changes > 1) {
        since = Date.now();
        last = now;
      }
      return Date.now() - since > 500;
    }, 60000);
  }

  // press('a'), press('Control', 'z'): the last key with the others held
  async press(...keys) {
    let held = 0;
    for (const k of keys) {
      held |= MODIFIERS[k] ?? 0;
      await this.page.key('rawKeyDown', MODIFIERS[k] ? k + 'Left' : codeOf(k), k, held);
    }
    for (const k of keys.toReversed()) {
      held &= ~(MODIFIERS[k] ?? 0);
      await this.page.key('keyUp', MODIFIERS[k] ? k + 'Left' : codeOf(k), k, held);
    }
    await sleep(15);
  }

  async type(text) {
    for (const c of text) {
      if (c === '\n')
        await this.press('Enter');
      else if (SHIFTED[c])
        await this.press('Shift', SHIFTED[c]);
      else if (/[A-Z]/.test(c))
        await this.press('Shift', c.toLowerCase());
      else
        await this.press(c);
    }
  }

  // all of the program replaced by another
  async program(text) {
    await this.press('Control', 'a');
    await this.press('Delete');
    await this.type(text);
    await this.settled();
  }

  ide(expression) {
    return this.page.eval(expression);
  }

  commands(first) {
    return this.ide(`qbrtIde.commands.filter((c) => c.command.split(' ')[0] === '${first}').map((c) => c.status)`);
  }

  // F5, or another key, and the end of the build it starts
  async make(key = 'F5') {
    const before = (await this.commands('make')).length;
    await this.press(key);
    await until('the build', async () => { const m = await this.commands('make'); return m.length > before && m.at(-1) !== null; }, 120000);
    return (await this.commands('make')).at(-1);
  }

  async run() {
    expect('the build', await this.make(), 0);
    await this.started();
  }

  started() {
    return until('the program', () => this.ide('document.querySelectorAll("iframe").length === 1 && qbrtIde.times.started !== undefined'), 60000);
  }

  // in the program that is seen; with true in the IDE that has started it, when that runs in a frame too
  async inFrame(expression, below = false) {
    return this.page.frame(expression, below);
  }

  // the text of a console program that has ended
  async output() {
    await until('the program\'s end', () => this.ide('document.getElementById("ide-stop").textContent === "Close"'), 60000);
    return this.inFrame('qbrtPage.output');
  }

  state() {
    return this.ide(`[document.getElementById('ide-program').hidden ? 'no program' : document.getElementById('ide-state').textContent,
      document.getElementById('ide-box').hidden ? 'no box' : document.getElementById('ide-text').textContent || document.getElementById('ide-status').textContent, document.querySelectorAll('iframe').length].join('|')`);
  }

  async click(id) {
    const [x, y] = await this.ide(`(() => { const r = document.getElementById('${id}').getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
    await this.page.mouse('mousePressed', x, y, 'left');
    await this.page.mouse('mouseReleased', x, y, 'left');
  }

  // the IDE has the keyboard again, and builds and runs
  async works(after) {
    await this.program('$CONSOLE:ONLY\nPRINT "again"; 6 * 7\nSYSTEM\n');
    await this.run();
    expect('the output of a run after ' + after, await this.output(), 'again 42 \n');
    await this.press('Enter');
    expect('the page after ' + after, await this.state(), 'no program|no box|0');
  }

  // of the IDE's WebAssembly, the largest tool of the last build, and all processes of the browser, their
  // shared pages counted once
  async memory() {
    const [wasm, tool] = await this.ide('[HEAPU8.length, qbrtIde.built.memory]'), all = this.browserMemory();
    const mb = (n) => Math.round(n / 1048576) + ' MB';
    return `memory: IDE ${mb(wasm)}, largest tool ${mb(tool)}, ${opt.firefox ? 'Firefox' : 'Chrome'} in all ${mb(all)}`;
  }

  browserMemory() {
    let all = 0;
    for (const pid of readdirSync('/proc').filter((p) => /^\d+$/.test(p)))
      try {
        if (readFileSync(`/proc/${pid}/cmdline`, 'latin1').startsWith(opt.chrome ?? opt.firefox))
          all += Number(/^Pss: +(\d+)/m.exec(readFileSync(`/proc/${pid}/smaps_rollup`, 'latin1'))[1]) * 1024;
      } catch {
        // ended, or not ours
      }
    return all;
  }
}

// A program with INPUT, as one learns it, and what its screen shows once a name and an age are typed (docs/adr/1599-*.md)
const ASKS = 'INPUT "What is your name"; n$\nINPUT "How old are you"; a\nPRINT "Hello, "; n$; "! Next year you are"; a + 1\nPRINT "Press any key"\nk$ = INPUT$(1)\nPRINT "It was "; k$\n';
// and one on the console, which END holds until Enter (docs/adr/1830-*.md)
const CONSOLE_ASKS = '$CONSOLE:ONLY\nINPUT "Name"; n$\nPRINT "Hello, "; n$\nEND\n';
const consoleAsks = (t, text) => until('a question after ' + text, () => t.inFrame(`typeof qbrtPage === "object" && qbrtPage.asks() && document.getElementById("console").textContent.endsWith(${JSON.stringify(text)})`).catch(() => false), 60000)
  .catch(async (e) => { throw new Error(e.message + ': ' + await t.inFrame('JSON.stringify([qbrtPage.phase, qbrtPage.exitCode, document.getElementById("console").textContent])').catch(String)); });
const ASKED = ['What is your name? Ada', 'How old are you? 36', 'Hello, Ada! Next year you are 37', 'Press any key'];

// From now on qbooster gets _refused for each name refused: an error in a program that the IDE accepts,
// whatever qbooster learns, since qb64pe has no such name either
const refuse = (t) => t.ide(`window.__alter = (m) => { if (m.tool === 'qbooster') for (const f in m.files)
  m.files[f] = new TextEncoder().encode(new TextDecoder().decode(m.files[f]).replaceAll('refused', '_refused')); }; 1`);

// The place that the IDE's source comes from (docs/adr/1929-*.md): the files of the installed QB64-PE, from another origin,
// as the project's own host serves them. harm(name): null, or what goes wrong with the file
async function sourceHost() {
  const from = (process.env.QBOOSTER_QB64PE_DIR ?? '/opt/qb64pe') + '/source/', host = { requests: [], harm: () => null };
  const server = createServer(({ method, url, headers, socket }, response) => {
    const name = decodeURIComponent(url).replace(/^\/source\//, ''), harm = host.harm(name);
    host.requests.push({ method, name, headers });
    if (harm === 'gone')
      return socket.destroy();
    if (harm === 'silent')
      return;
    const head = { 'access-control-allow-origin': '*', 'content-type': 'text/plain; charset=utf-8', 'cache-control': 'no-store' };
    if (harm === 'missing')
      return response.writeHead(404, head).end();
    const data = readFileSync(from + name);
    if (harm === 'wrong')
      data[1000] ^= 1;
    response.writeHead(200, head).end(data);
  });
  await new Promise((done) => server.listen(0, '127.0.0.1', done));
  host.url = `http://127.0.0.1:${server.address().port}/source/`;
  host.close = () => { server.closeAllConnections(); server.close(); };
  return host;
}

// The wiki of the IDE's help, or what stands in for it: the real one is never asked. Every request with https goes here
// (Ide.open). mode: what it does with one; got: what it was asked for
const wiki = { mode: 'answers', got: [], port: 0, closed: 0 };
wiki.server = createServer((request, response) => {
  const title = new URL(request.url, 'http://wiki').searchParams.get('title');
  wiki.got.push({ title, url: request.url, cookie: request.headers.cookie ?? '', referrer: request.headers.referer ?? '' });
  const open = wiki.mode === 'has no header' ? {} : { 'access-control-allow-origin': '*' };
  if (wiki.mode === 'is silent')
    return;
  if (wiki.mode === 'fails')
    return response.writeHead(500, open).end('stand-in error');
  if (wiki.mode === 'leads elsewhere')
    return response.writeHead(302, { ...open, location: '/elsewhere?title=elsewhere' }).end();
  // the IDE makes its list of keywords from the links of one page
  if (wiki.mode === 'stops halfway')
    return response.writeHead(200, open).write('<html><textarea id="wpTextbox1" name="wpTextbox1">');
  const text = /^Keyword_Reference/.test(title) ? HELPED.map((k) => `* [[${k}]] a keyword\n`).join('') : 'The stand-in text for ' + title + '.\n';
  response.writeHead(200, { ...open, 'content-type': 'text/html; charset=UTF-8' }).end(`<html><textarea id="wpTextbox1" name="wpTextbox1">${text}</textarea></html>`);
});
const HELPED = ['PRINT', 'BEEP', 'CLS', 'COLOR', 'LOCATE', 'SCREEN', 'SLEEP'];
// closed: where nobody listens. Both listen first, or the wiki could get the port that has just become free (#943)
const nobody = createServer();
for (const [at, server] of [['closed', nobody], ['port', wiki.server]]) {
  await new Promise((done) => server.listen(0, '127.0.0.1', done));
  wiki[at] = server.address().port;
}
nobody.close();
wiki.server.unref();

// Help pages opened by a person, with on: press(...keys), close() the box of the page, word(name) in place of the
// program, with the cursor on it
async function help(t, on) {
  const titles = () => wiki.got.map((g) => g.title).join();
  const box = async () => (await t.state()).split('|')[1];
  const close = async () => {
    if (await box() !== 'no box')
      await on.close();
    await t.settled();
  };
  const leave = async () => {
    await on.press('Escape');
    await t.settled();
  };
  const menu = async (...keys) => {
    await on.press('Alt', 'h');
    await t.settled();
    for (const key of keys) {
      await on.press(key);
      await t.settled();
    }
  };
  await t.ide('document.cookie = "session=1"; 1');
  expect('help files', await t.ide('FS.analyzePath("/app/internal/help").exists ? FS.readdir("/app/internal/help").length - 2 : 0'), 0);
  await on.word('PRINT');
  await t.settled();
  expect('asked for before help is opened', titles(), '');

  await on.press('F1');
  if (await t.shows('not yet initialized'))
    await on.press('y');
  await t.shows('The stand-in text for PRINT.');
  const first = titles();
  expect('the page after the first help', await box(), 'no box');
  expect('what the wiki gets to see', JSON.stringify(wiki.got.find((g) => g.cookie || g.referrer) ?? ''), '""');
  await leave();
  await on.press('F1');
  await t.shows('The stand-in text for PRINT.');
  expect('asked for the second time', titles(), first);
  await menu('u');
  await until('the page again', async () => titles() !== first, 5000).catch(() => {});
  await t.settled();
  expect('asked for by Update Current Page', titles(), first + ',PRINT');
  await t.shows('The stand-in text for PRINT.');
  expect('the page after it', await box(), 'no box');
  await leave();

  const before = titles();
  await menu('p', 'y');
  await until('the message', async () => /^Update All Pages would ask/.test(await box()), 5000).catch(() => {});
  expect('after Update All Pages', await box(), /^Update All Pages would ask the wiki [^]*does nothing here/);
  expect('asked for by Update All Pages', titles(), before);
  await close();
  await leave();

  const words = HELPED.slice(1), took = {};
  for (const [mode, reason] of [['fails', 'the server answered 500'], ['has no header', 'does not let this page read it'], ['leads elsewhere', 'the connection failed'], ['is not there', 'the connection failed'], ['stops halfway', 'no answer came in time'], ['is silent', 'no answer came in time']]) {
    wiki.mode = mode;
    await t.ide(`window.__wiki = 'http://127.0.0.1:${mode === 'is not there' ? wiki.closed : wiki.port}'; 1`);
    const word = words.shift(), start = Date.now();
    await on.word(word);
    await on.press('F1');
    await until('the message', async () => (await box()).includes(reason), 20000).catch(() => {});
    took[mode] = Date.now() - start;
    expect('the page, when the wiki ' + mode, await box(), new RegExp('^The help page could not be fetched from the wiki: [^]*' + reason));
    await t.shows(/Sorry, an error occurred/, 3000);
    await close();
    await leave();
  }
  expect('it did not go elsewhere', titles().includes('elsewhere'), false);
  expect('a silent wiki is given up in time', took['is silent'] < 18000, true);
  // the page that failed last opens when the wiki answers again, and Contents Page as well
  wiki.mode = 'answers';
  const failed = titles();
  await on.press('F1');
  await t.shows('The stand-in text for SLEEP.');
  expect('asked for after the failures', titles(), failed + ',SLEEP');
  expect('the page after them', await box(), 'no box');
  await leave();
  const count = wiki.got.length;
  await menu('c');
  await until('the contents', async () => wiki.got.length > count, 5000).catch(() => {});
  const contents = wiki.got.slice(count).map((g) => g.title);
  expect('Contents Page asks for a page', contents.length > 0, true);
  await t.shows(new RegExp('The stand-in text for ' + /^[A-Za-z0-9]*/.exec(contents.at(-1) ?? 'nothing')[0]));
  expect('the page after Contents Page', await box(), 'no box');
  await leave();
  expect('requests to other hosts', t.requests.filter((u) => ![new URL(opt.url).host, '127.0.0.1:' + wiki.port, '127.0.0.1:' + wiki.closed].includes(new URL(u).host)).join(), '');
  expect('commands without an answer', (await t.commands('curl')).filter((s) => s === null || s < 0).length, 0);
  const note = `asked for at the first F1: ${first}, by Contents Page: ${contents.join()}; the message of a silent wiki after ${took['is silent']} ms`;
  if (failures.length)
    failures.push('asked for in all: ' + titles());
  return note;
}

const ms = (t) => t.ide('({ built: Math.round(qbrtIde.times.built), output: Math.round(qbrtIde.times.output) })');

// A build that was stopped, or failed for a reason that is not in the program, does not count as one: the same text is
// built by the next F5 or F11. But a key pressed during it starts no other. on: press(key), one of the two; write(text);
// tap(id), a button of the page
const again = async (t, on) => {
  let download = 'fails';
  const held = [];
  const answer = (requestId) => t.page.send(...(download === 'fails' ? ['Fetch.failRequest', { requestId, errorReason: 'ConnectionFailed' }] : ['Fetch.continueRequest', { requestId }])).catch(() => {});
  const downloads = (what) => { download = what; held.splice(0).forEach(answer); };
  t.page.on((m) => {
    if (m.method === 'Fetch.requestPaused')
      download === 'waits' ? held.push(m.params.requestId) : answer(m.params.requestId);
  });
  await t.page.send('Fetch.enable', { patterns: [{ urlPattern: '*/run/clang/*' }] });
  const builds = () => t.commands('make');
  const close = async () => {
    if (!await t.ide('document.getElementById("ide-box").hidden'))
      await on.tap('ide-button');
  };
  let after = 'nothing', count = 0;
  const build = async (key) => {
    await t.ide('__runs.length = 0; 1');
    await on.press(key);
    await until(`a build by ${key} after ${after}`, async () => (await builds()).length > count, 5000);
    count++;
  };
  // the build has ended, and no other has started; box: what the page then says
  const ended = async (what, box = 'no box') => {
    await until('the end of the build', async () => (await builds())[count - 1] !== null, 60000);
    after = what;
    await t.settled();
    expect('builds, and the status of the last, after ' + what, [(await builds()).length, (await builds()).at(-1)].join(), count + ',2');
    const said = (await t.state()).split('|');
    expect('the page after ' + what, box instanceof RegExp ? box.test(said[1]) : said[1] === box, true);
    await close();
    await t.settled();
    expect('the page, closed, after ' + what, await t.state(), 'no program|no box|0');
  };
  const reason = /^Cannot download [^]*Check the connection and try again\./;
  const loading = () => until('the download', async () => /\|Loading the compiler/.test(await t.state()), 20000);
  const patience = (ms) => t.ide(`window.qbrtPatience = ${ms}; 1`);

  await patience(600);
  for (const key of ['F5', 'F11', 'F5']) {
    await build(key);
    await ended('a download that failed', reason);
  }
  await patience(undefined);
  for (const [first, ...more] of [['F11'], ['F5'], ['F5', 'F5', 'F11', 'F5']]) {
    download = 'waits';
    await build(first);
    await loading();
    for (const key of more)
      await on.press(key);
    await on.tap('ide-button');
    await ended(`Stop during the download and ${more.length} more keys`);
  }
  // several F5 and a failure: its reason stays
  await build('F5');
  await loading();
  for (const key of ['F5', 'F5', 'F5'])
    await on.press(key);
  await patience(600);
  downloads('fails');
  await ended('a download that failed and 3 more keys', reason);
  await patience(undefined);
  // text written during a build is kept, and a start after it is one of the new text
  download = 'waits';
  await build('F5');
  await loading();
  await on.press('F5');
  await on.write("'during");
  await on.tap('ide-button');
  await ended('Stop and text');
  await t.shows("'during");
  await build('F5');
  await loading();
  await on.write('2');
  await on.press('F5');
  await on.tap('ide-button');
  await until('a build of the new text', async () => (await builds()).length > count, 10000);
  count++;
  await t.shows("'during2");
  await loading();
  await on.tap('ide-button');
  await ended('Stop, text and F5');

  downloads('goes on');
  // a compile that goes on until Stop
  await t.ide('window.__reply = (m) => (m.tool === "clang" ? { data: null } : null); 1');
  for (const [first, ...more] of [['F11'], ['F5', 'F5', 'F5']]) {
    await build(first);
    await until('the C compiler', () => t.ide('__runs.includes("clang")'), 60000);
    for (const key of more)
      await on.press(key);
    await on.tap('ide-button');
    await ended(`Stop during a compile and ${more.length} more keys`);
  }
  // the answers of a tool that has no memory, that crashes, and none before the time limit, which here comes soon
  await t.ide('{ const later = window.__later = window.setTimeout; window.setTimeout = (what, ms, ...rest) => later(what, ms === 120000 ? 300 : ms, ...rest); } 1');
  for (const [what, reply, box] of [
    ['no memory', { status: 'trap', reason: 'RangeError: WebAssembly.Memory(): out of memory' }, /ran out of memory/],
    ['a crash', { status: 'trap', reason: 'RuntimeError: unreachable' }, /^Internal error: [^]* ended abnormally/],
    ['the time limit', null, /was stopped after 120 seconds/]]) {
    await t.ide(`window.__reply = (m) => (m.tool === 'clang' ? { data: ${JSON.stringify(reply && { text: '', files: {}, memory: 0, ...reply })} } : null); 1`);
    await build('F5');
    await ended(what, box);
  }
  await t.ide('window.__reply = null; window.setTimeout = window.__later; 1');
  await build('F5');
};

const checks = {
  // A typed program that was never saved, twice, changed and unchanged
  async run(t) {
    await t.type('$CONSOLE:ONLY\nPRINT "typed"; 6 * 7\nSYSTEM\n');
    await t.settled();
    await t.run();
    expect('its output', await t.output(), 'typed 42 \n');
    const cold = await ms(t), memory = await t.memory();
    expect('the frame', await t.ide('document.querySelector("iframe").getAttribute("sandbox")'), 'allow-scripts');
    expect('the origin of the program', await t.inFrame('self.origin'), 'null');
    expect('gamepads and full screen for the program', await t.inFrame('((pads) => [pads(), document.fullscreenEnabled].join())(() => { try { return navigator.getGamepads().length >= 0; } catch (e) { return e.name; } })'), 'true,true');
    await t.press('x');
    expect('the page after a key', await t.state(), 'no program|no box|0');
    await t.shows(/PRINT "typed"; 6 \* 7/i);
    expect('the key that closed the program is not in the text', (await t.lines()).some((l) => /^\S*\s*\d*\S?\s*x$/i.test(l)), false);
    await t.program('$CONSOLE:ONLY\nPRINT "second"\nSYSTEM\n');
    // a message that was not closed is there again after the build
    await t.ide('Module.qbrtState().shell("nm x.o", false)');
    const message = 'no program|The IDE asked for a command that this page does not have: nm x.o|0';
    expect('a message before the build', await t.state(), message);
    await t.run();
    expect('the output of a changed program', await t.output(), 'second\n');
    expect('no message over the program', (await t.state()).split('|')[1], 'no box');
    const warm = await ms(t);
    await t.press('Enter');
    expect('the message after it', await t.state(), message);
    await t.click('ide-button');
    expect('the page after Close', await t.state(), 'no program|no box|0');
    // unchanged: the IDE starts what is there, without a build
    const builds = (await t.commands('make')).length;
    await t.press('F5');
    await until('the program again', () => t.ide('document.querySelectorAll("iframe").length === 1'));
    expect('the output of an unchanged program', await t.output(), 'second\n');
    expect('builds for it', (await t.commands('make')).length - builds, 0);
    await t.press('Enter');
    return `page ready ${t.ready} ms, IDE shown ${t.shown} ms after the click; F5 to first output: cold ${cold.output} ms (build ${cold.built}), changed program ${warm.output} ms (build ${warm.built}); ${memory}`;
  },

  // An address cannot give the IDE a program: opened.link has the file there, and names it as ?args= does for
  // other programs. The check file opens the same one as an argument of the build
  async link(t) {
    expect('the address', await t.ide('location.search'), /args=/);
    expect('the file is there', await t.ide('FS.analyzePath("/app/strings.bas").exists'), true);
    expect('its text in the editor', (await t.lines()).some((l) => /strings\.bas|CONSOLE:ONLY/i.test(l)), false);
    await sleep(1000);
    expect('builds and programs', [(await t.commands('make')).length, await t.state()].join('|'), '0|no program|no box|0');
    await t.works('a link with arguments');
  },

  // Help, whose files are not in the page: each page comes from the wiki when it is opened, here from the stand-in
  async help(t) {
    const note = await help(t, {
      press: (...keys) => t.press(...keys), close: () => t.click('ide-button'),
      async word(name) {
        await t.program(name);
        await t.press('Home');
      },
    });
    await t.works('help');
    return note;
  },

  // the same by touch alone, on a phone
  async phonehelp(t) {
    const keys = { Escape: 'Esc' };
    await t.bar('open');
    await until('the keyboard', () => t.ide(TOUCH + '.state === "open"'));
    await t.ide('qbCover(340)');
    const on = {
      async press(...pressed) {
        for (const k of pressed)
          await (k.length > 1 ? t.bar(keys[k] ?? k) : t.write(k));
      },
      async close() {
        const [left, top, right, bottom] = await t.box('document.getElementById("ide-button")');
        await t.tap((left + right) / 2, (top + bottom) / 2);
        await until('the box to close', async () => (await t.state()).split('|')[1] === 'no box', 5000);
        expect('the keyboard after Close', await t.ide(KEYBOARD), 'open true');
      },
      async word(name) {
        await t.bar('Ctrl');
        await t.write('a');
        await t.bar('Del');
        await t.write(name);
        await t.bar('Home');
      },
    };
    const note = await help(t, on);
    await on.word('$CONSOLE:ONLY\nPRINT "after help"\nSYSTEM\n');
    await t.settled();
    await t.bar('Run');
    await until('the program', () => t.ide('document.querySelectorAll("iframe").length === 1 && qbrtIde.times.started !== undefined'), 120000);
    expect('the output of a run after help', await t.output(), 'after help\n');
    return note;
  },

  // A tap on a button beside the IDE leaves the phone's keyboard as it was, open or not: Close, Stop during a build,
  // Close of an unsaved text. And with the page's own listener out of the way it does not (docs/adr/1779-*.md)
  async phoneclose(t) {
    const button = 'document.getElementById("ide-button")';
    const tap = async (what) => {
      const [left, top, right, bottom] = await t.box(what);
      await t.tap((left + right) / 2, (top + bottom) / 2);
    };
    const close = async (what, want) => {
      await t.ide('Module.qbrtState().shell("not-a-command", false); 1');
      await until('a box', async () => (await t.state()).split('|')[1].endsWith('does not have: not-a-command'), 5000);
      await tap(button);
      await until('no box', async () => (await t.state()).split('|')[1] === 'no box', 5000);
      expect(what, await t.ide(KEYBOARD), want);
    };
    await t.type("'here");
    await t.settled();
    await t.stored();
    await t.visit();
    expect('a question', await t.recovers('n'), true);
    expect('an unsaved text', /./.test(await t.offers()), true);

    await close('the keyboard after Close, closed before', 'closed false');
    // with the mouse, while another button has the focus: it goes back to the IDE
    await t.ide('Module.qbrtState().shell("not-a-command", false); 1');
    await until('a box', async () => (await t.state()).split('|')[1] !== 'no box', 5000);
    await t.press('Shift', 'F6');
    expect('the focus after Shift+F6', await t.ide('document.activeElement.id'), 'ide-open');
    await t.click('ide-button');
    expect('the focus after a click on Close', await t.ide('document.activeElement.tagName'), 'BODY');
    await t.type("'keys ");
    await t.settled();
    await t.shows("'keys");
    expect('the keyboard after the mouse', await t.ide(KEYBOARD), 'closed false');
    await t.bar('open');
    await until('the keyboard', async () => await t.ide(KEYBOARD) === 'open true');
    await t.ide('qbCover(340)');
    await tap("[...document.querySelectorAll('#ide-offers button')].find((b) => b.textContent === 'Close')");
    await until('no unsaved text', async () => await t.offers() === '', 5000);
    expect('the keyboard after Close of an unsaved text', await t.ide(KEYBOARD), 'open true');
    await close('the keyboard after Close', 'open true');
    await t.write("'typed");
    await t.settled();
    await t.shows("'typed");

    await t.ide('window.__reply = (m) => (m.tool === "clang" ? { data: null } : null); __runs.length = 0; 1');
    await t.bar('Run');
    await until('the C compiler', () => t.ide('__runs.includes("clang")'), 60000);
    await tap(button);
    await until('the end of the build', async () => (await t.commands('make')).at(-1) === 2);
    expect('the keyboard after Stop', await t.ide(KEYBOARD), 'open true');
    await t.settled();
    await t.write('more');
    await t.settled();
    await t.shows("'typedmore");

    await t.ide('qbCover(0)');
    await until('the phone\'s own key that closes it', async () => await t.ide(KEYBOARD) === 'bar false', 5000);
    await close('the keyboard after Close, put away before', 'bar false');

    await t.bar('type');
    await until('the keyboard again', async () => await t.ide(KEYBOARD) === 'open true', 5000);
    await t.ide('window.addEventListener("mousedown", (e) => e.stopPropagation(), true); 1');
    await close('the keyboard after Close of a page without the listener', 'bar false');
  },

  // The site's page: what it says before anything is downloaded, one version and no other place, the notices,
  // what the program can reach of the site's storage, and where the page keeps its own
  async site(t) {
    const { text, version, credits, loaded } = t.launcher, root = credits.replace(/ide\/v\/[0-9a-f]+\/credits\.html$/, '');
    expect('the version', version, opt.version ?? /^[0-9a-f]{64}$/);
    expect('the credits', credits, root + 'ide/v/' + version + '/credits.html');
    expect('loaded before the button', loaded.filter((u) => !/favicon/.test(u)).join(), '');
    expect('it says how a file goes in and out', /Open from this device[^]*Download/.test(text), true);
    expect('it says what it needs', /JSPI/.test(text) && /help comes from the wiki of QB64 Phoenix Edition: each page when you open it/.test(text.replace(/\s+/g, ' ')), true);
    expect('it says what it is not', /not an official build of the QB64-PE project/.test(text), true);
    expect('it says what stays', /the text stays in this browser[^]*offers it to whoever opens this page next\.[^]*the button Delete[^]*stay in this browser at this address[^]*data of this site is cleared[^]*preview do not move/.test(text.replace(/\s+/g, ' ')), true);
    const [, open, run] = /downloads (\d+) MB when it opens, and (\d+) MB more at the first F5/.exec(text) ?? [];
    const files = await t.ide(`fetch('${root}ide/v/${version}/run/files.json').then((r) => r.json()).then((l) => Object.values(l.files).reduce((sum, f) => sum + f.packed, 0))`);
    expect('the size of the first F5', Number(run), Math.ceil(files / 1e6));
    await t.type('$CONSOLE:ONLY\nPRINT "from the site"; 6 * 7\nSYSTEM\n');
    await t.settled();
    await t.run();
    expect('its output', await t.output(), 'from the site 42 \n');
    expect('what the program can see', await t.inFrame(`[self.origin, ...['localStorage', 'sessionStorage', 'caches'].map((n) => { try { return typeof self[n] + self[n]; } catch (e) { return e.name; } })].join()`),
      'null,SecurityError,SecurityError,SecurityError');
    expect('databases for the program', await t.inFrame('new Promise((done) => { try { const r = indexedDB.open("x"); r.onsuccess = () => done("open"); r.onerror = () => done("error"); } catch (e) { done(e.name); } })'), 'SecurityError');
    await t.press('x');
    // the home directory, as every page does, and the unsaved text, under its own address and not the version's;
    // and in the tab which text is its own
    const kept = 'qbooster:' + new URL(opt.url).pathname;
    expect('what the page keeps', await t.ide('indexedDB.databases().then((d) => [...d.map((x) => x.name).sort(), localStorage.length, ...Object.keys(sessionStorage)].join())'),
      [kept + ':files', kept + ':unsaved', 0, kept + ':unsaved'].join());
    const used = t.requests.filter((u) => !/favicon/.test(u)), ours = [opt.url.replace(/\?.*/, ''), root + 'ide/v/' + version + '/'];
    expect('requests elsewhere', used.filter((u) => !ours.some((o) => u.startsWith(o)) && !/^[0-9a-f]{64}\.gz$/.test(u.replace(root + 'ide/files/', ''))).join(), '');
    expect('requests for the compiler', used.some((u) => u.startsWith(root + 'ide/files/')), true);
    const opened = await t.ide(`Promise.all(${JSON.stringify([...new Set(used)].filter((u) => u.startsWith(ours[1]) && !u.includes('/run/')))}.map((u) => fetch(u).then((r) => r.arrayBuffer()).then((b) => b.byteLength))).then((n) => n.reduce((a, b) => a + b, 0))`);
    expect('the size to open is not less than what was loaded', Number(open) * 1e6 >= opened && Number(open) * 1e6 < opened + 2e6, true);
    const notices = await t.ide(`(async () => { const page = await (await fetch('${credits}')).text(), doc = new DOMParser().parseFromString(page, 'text/html'), got = [];
      for (const a of doc.querySelectorAll('a[href^="licenses/"]')) { const r = await fetch(new URL(a.getAttribute('href'), '${credits}')); got.push(a.getAttribute('href') + (r.ok ? '' : ' ' + r.status) + ' ' + (await r.text()).length); }
      return got; })()`);
    expect('notices', notices.length >= 12 && notices.every((n) => /^\S+ [1-9]\d*$/.test(n)), true);
    expect('the notice of QB64-PE', await t.ide(`fetch(new URL('licenses/QB64-PE.txt', '${credits}')).then((r) => r.text())`), /Galleon[^]*Permission is hereby granted/);
    return `version ${version.slice(0, 12)}, ${open} MB and ${run} MB, ${notices.length} notices`;
  },

  // A program saved where the IDE starts is there at the next visit, and what was not saved is offered. With
  // --update, a program that is run between the two, the next visit has another version of the page
  async saved(t) {
    await t.type('$CONSOLE:ONLY\nPRINT "kept"; 6 * 7\nSYSTEM\n');
    await t.settled();
    await t.press('Control', 's');
    await t.shows(/< *Cancel *>/);
    await t.shows(/Path: \/home\/web_user$/);
    await t.press('Enter');
    await until('the file', () => t.ide('FS.analyzePath("/home/web_user/untitled.bas").exists && Module.qbrtStorageIdle()'));
    await t.settled();
    await t.type("'unsaved");
    await t.settled();
    await t.stored();
    const version = 'document.querySelector("base")?.href ?? ""', before = await t.ide(version);
    if (opt.update)
      console.log(execFileSync(opt.update, { encoding: 'utf8', timeout: 120000 }).trim());
    await t.ide('window.__old = 1');
    t.leaves = true;
    t.page.reload().catch(() => {});
    await until('the next visit', () => t.page.eval('!window.__old').catch(() => false));
    await t.enter();
    expect('another version', await t.ide(version) !== before, !!opt.update);
    expect('the unsaved text is offered', await t.recovers('n'), true);
    const kept = async () => (await t.lines()).filter((l) => /"kept"|unsaved/.test(l)).map((l) => l.trim().slice(2).trim()).join();
    expect('the editor at the next visit', await kept(), '');
    await t.press('Control', 'o');
    await t.shows(/< *Cancel *>/);
    await t.type('untitled.bas\n');
    await t.shows(/PRINT "kept"/i);
    expect('the program', await kept(), 'Print "kept"; 6 * 7');
    await t.run();
    expect('its output', await t.output(), 'kept 42 \n');
  },

  // Two tabs save a program under one name: both are kept, and the later tab says so
  async copies(t) {
    const other = new Ide();
    await other.open(t.chrome);
    for (const [tab, text] of [[t, 'first'], [other, 'second']]) {
      await tab.type(`PRINT "the ${text}"\n`);
      await tab.settled();
      await tab.press('Control', 's');
      await tab.shows(/< *Cancel *>/);
      await tab.press('Enter');
      await until('the file', () => tab.ide('FS.analyzePath("/home/web_user/untitled.bas").exists && Module.qbrtStorageIdle()'));
      await tab.settled();
    }
    const box = 'document.getElementById("ide-box").hidden ? "" : document.getElementById("ide-text").textContent';
    expect('the first tab', await t.ide(box), '');
    expect('the second tab', await other.ide(box), '/home/web_user/untitled.bas was also saved in another tab. That version is kept as /home/web_user/untitled-copy1.bas.');
    await t.ide('window.__old = 1');
    t.leaves = true;
    t.page.send('Page.reload').catch(() => {});
    await until('the next visit', () => t.page.eval('!window.__old').catch(() => false));
    await t.enter();
    for (const [file, text] of [['untitled', 'second'], ['untitled-copy1', 'first']])
      expect(file + '.bas', /the \w+/.exec(await t.ide(`new TextDecoder().decode(FS.readFile("/home/web_user/${file}.bas"))`))?.[0], 'the ' + text);
  },

  // A conformance case opened as a file: the output that qb64pe gave
  async file(t) {
    await t.run();
    expect('conformance/strings.bas', await t.output(), readFileSync('conformance/expected/strings.txt', 'utf8'));
  },

  // Pixels, keys to the program, and its window gone at its end
  async graphics(t) {
    await t.type('SCREEN 13\nLINE (0, 0)-(159, 199), 4, BF\nLINE (160, 0)-(319, 199), 2, BF\nDO: _LIMIT 30: LOOP UNTIL INKEY$ = "q"\nSYSTEM\n');
    await t.settled();
    await t.run();
    await until('drawn pixels', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.frames() > 2'));
    expect('a pixel of each half', await t.inFrame(`(() => { const c = document.getElementById('canvas'), g = c.getContext('2d');
      return [c.width, c.height, ...[[80, 100], [240, 100]].map(([x, y]) => [...g.getImageData(x, y, 1, 1).data].join())].join(' '); })()`), '320 200 170,0,0,255 0,170,0,255');
    await t.press('q');
    await until('the end', async () => await t.state() === 'no program|no box|0');
    await t.works('a graphics program');
  },

  // A program that the IDE accepts and qbooster does not: the message and the line in the IDE, and its
  // link to the line
  async error(t) {
    await refuse(t);
    await t.type('$CONSOLE:ONLY\nPRINT 1\nrefused$ = "a"\nPRINT 2\nSYSTEM\n');
    await t.settled();
    expect('the build', await t.make(), 2);
    await t.shows(/^ Invalid variable name on line 3\b/);
    expect('the page', await t.state(), 'no program|no box|0');
    // the same text would give the same error
    await t.press('F5');
    await t.settled();
    expect('builds', (await t.commands('make')).length, 1);
    await t.press('Control', 'Shift', 'g');
    await t.settled();
    await t.press('End');
    await t.type("'here");
    await t.shows(/3 refused\$ = "a" *'here/i);
    await t.works('an error');
  },

  // A program with INPUT, typed in, started with F5 and answered (docs/adr/1599-*.md)
  async asks(t) {
    await t.program(ASKS);
    await t.run();
    await t.programShows('What is your name?');
    await t.type('Adx');
    await t.press('Backspace');
    await t.type('a\n');
    await t.programShows('How old are you?');
    await t.type('3b6\n');
    for (const line of ASKED)
      await t.programShows(line);
    await t.type('x');
    await t.programShows('It was x');
    await t.programEnds();
    await t.press('Enter');
    await until('the IDE', async () => await t.state() === 'no program|no box|0', 5000);

    // on the console: Stop at a question, F5 again, an answer, and Enter for END
    await t.program(CONSOLE_ASKS);
    await t.run();
    await consoleAsks(t, 'Name? ');
    await t.click('ide-stop');
    expect('Stop at a question', await t.state(), 'no program|no box|0');
    // by the keyboard alone: Shift+Tab goes from the line to Stop
    await t.press('F5');
    await consoleAsks(t, 'Name? ');
    for (const [what, held] of [['Stop', 8], ['the line', 0], ['Stop', 8]]) {
      await t.page.key('rawKeyDown', 'Tab', 'Tab', held, { windowsVirtualKeyCode: 9 });
      await t.page.key('keyUp', 'Tab', 'Tab', held, { windowsVirtualKeyCode: 9 });
      await until('the focus on ' + what, () => held ? t.ide('document.activeElement.id === "ide-stop"') : t.inFrame('document.hasFocus() && document.activeElement.matches("#console input")'), 5000);
    }
    // Enter is held for longer than the program is there: none of it comes to the IDE's text
    const enter = async () => {
      for (let i = 0; i < 6; i++)
        await t.page.key('keyDown', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13, text: '\r', autoRepeat: i > 0 });
      await t.page.key('keyUp', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13 });
    };
    await enter();
    expect('Stop with the keyboard', await t.state(), 'no program|no box|0');
    await t.settled();
    await t.type("'here");
    // behind the four lines of the program, whose numbers the IDE shows
    await t.shows(/^\S*\s*5 *'here/);
    await t.press('F5');
    await consoleAsks(t, 'Name? ');
    // the browser's field wants key events with their text, which press does not send
    for (const [code, key, held] of [['KeyA', 'A', 8], ['KeyD', 'd', 0], ['KeyA', 'a', 0], ['Enter', 'Enter', 0]]) {
      await t.page.key('keyDown', code, key, held);
      await t.page.key('keyUp', code, key, held);
    }
    await consoleAsks(t, 'Hello, Ada\n\nPress enter to continue');
    await t.press('Enter');
    expect('its output', await t.output(), 'Name? Hello, Ada\n\nPress enter to continue\n');
    await enter();
    expect('the page after it', await t.state(), 'no program|no box|0');
    await t.settled();
    await t.type("'there");
    await t.shows("'here'there");
    await t.program('$CONSOLE:ONLY\nPRINT "done"\nEND\n');
    await t.run();
    await consoleAsks(t, 'done\n\nPress enter to continue');
    await t.click('ide-stop');
    expect('Stop at END', await t.state(), 'no program|no box|0');
    await t.works('Stop at END');
  },

  // The same on a phone, by touch alone, with a name the keyboard composes
  async phoneasks(t) {
    const compose = (text) => t.page.send('Input.imeSetComposition', { text, selectionStart: text.length, selectionEnd: text.length });
    await t.bar('open');
    await until('the keyboard', () => t.ide(TOUCH + '.state === "open"'));
    await t.ide('qbCover(340)');
    await t.write(ASKS);
    await t.settled();
    await t.bar('Run');
    await t.programShows('What is your name?', 120000);
    // a tap on the line with the cursor opens the keyboard of the program
    await until('the cursor of the program', () => t.inFrame('!!' + TOUCH + '.cursor'), 5000);
    const [left, top] = await t.box('document.querySelector("iframe")');
    const [x, y] = await t.inFrame(`(() => { const { canvas, touch } = Module.qbrtState(), r = canvas.getBoundingClientRect(), k = r.width / canvas.width, c = touch.cursor;
      return [r.left + (c[0] + c[2] / 2) * k, r.top + (c[1] + c[3] / 2) * k]; })()`);
    await t.tap(left + x, top + y);
    await until('the keyboard of the program', () => t.inFrame(TOUCH + '.state === "open"'), 5000);
    for (const part of ['A', 'Ad', 'Ada'])
      await compose(part);
    await t.write('Ada\n');
    await t.programShows('How old are you?');
    await until('the second question\'s cursor', () => t.inFrame('((c) => !!c && c[1] === 16)(' + TOUCH + '.cursor)'), 5000);
    const [cursor, high] = await t.inFrame(`(() => { const { canvas, touch } = Module.qbrtState(), r = canvas.getBoundingClientRect(), c = touch.cursor; return [r.top + (c[1] + c[3]) * r.width / canvas.width, touch.bar.getBoundingClientRect().top]; })()`);
    expect('the cursor at ' + cursor + ' is above the bar at ' + high, cursor <= high + 1, true);
    await t.write('36\n');
    for (const line of ASKED)
      await t.programShows(line);
    await t.write('x');
    await t.programShows('It was x');
    await t.programEnds();
    await t.write('\n');
    await until('the IDE', async () => await t.state() === 'no program|no box|0', 5000);

    // on the console: a tap on the text brings the keyboard for the line behind it
    await t.press('Control', 'a');
    await t.press('Delete');
    await t.write(CONSOLE_ASKS);
    await t.settled();
    await t.bar('Run');
    await consoleAsks(t, 'Name? ');
    const stop = await t.box('document.getElementById("ide-stop")');
    await t.tap((stop[0] + stop[2]) / 2, (stop[1] + stop[3]) / 2);
    expect('Stop at a question', await t.state(), 'no program|no box|0');
    await until('the keyboard of the IDE after Stop', () => t.ide(TOUCH + '.state === "open"'), 5000);
    await t.bar('Run');
    await consoleAsks(t, 'Name? ');
    const field = 'document.querySelector("#console input")';
    const at = await t.box('document.querySelector("iframe")');
    await t.tap(at[0] + 200, at[1] + 100);
    await until('the line to have the focus', () => t.inFrame('document.activeElement === ' + field), 3000);
    for (const part of ['Z', 'Zo', 'Zoë'])
      await compose(part);
    await t.page.insertText('Zoë');
    await t.write('\n');
    await consoleAsks(t, 'Hello, Zoë\n\nPress enter to continue');
    expect('the line is in sight', at[3] <= 505 && await t.inFrame('(({ top, bottom }) => top >= 0 && bottom <= innerHeight)(' + field + '.getBoundingClientRect())'), true);
    await t.write('\n');
    expect('its output', await t.output(), 'Name? Hello, Zoë\n\nPress enter to continue\n');
  },

  // A program written, run and typed to on a phone, by touch alone (docs/adr/1779-*.md; what the
  // emulation leaves out: scripts/web-test-keyboard.mjs)
  async phone(t) {
    const T = TOUCH;
    const box = (what) => t.box(what), key = (name) => t.bar(name);
    const middle = ([left, top, right, bottom]) => [(left + right) / 2, (top + bottom) / 2];
    const frameKey = async (name) => {
      await until('the controls at the lower edge of the frame', () => t.inFrame('(({ touch }) => { const r = Object.values(touch.rects()); return Math.abs(Math.max(...r.map((k) => k.y + k.h)) - innerHeight) < 8; })(Module.qbrtState())'), 5000);
      const [left, top] = await box('document.querySelector("iframe")'), r = await t.inFrame(T + '.rects()');
      await t.tap(left + r[name].x + r[name].w / 2, top + r[name].y + r[name].h / 2);
    };
    const keyboard = '(({ state, area }) => state + " " + (document.activeElement === area))(' + T + ')';
    const type = (text) => t.write(text);
    const inView = async (what) => {
      const [cursor, bar] = await t.ide(`(() => { const t = ${T}, r = Module.qbrtState().canvas.getBoundingClientRect(), k = r.width / Module.qbrtState().canvas.width, c = t.cursor;
        return [c && [r.left + c[0] * k, r.top + c[1] * k, r.left + (c[0] + c[2]) * k, r.top + (c[1] + c[3]) * k], t.bar.getBoundingClientRect().top]; })()`);
      expect(what + ': the text cursor ' + cursor + ' is above the bar at ' + bar, !!cursor && cursor[0] >= 0 && cursor[1] >= 0 && cursor[2] <= 390.5 && cursor[3] <= bar + 1, true);
    };
    expect('the keyboard at the start', await t.ide(keyboard), 'closed false');
    await key('open');
    await until('the keyboard', async () => await t.ide(keyboard) === 'open true');
    await t.ide('qbCover(340)');
    await type('$CONSOLE\nDO: _LIMIT 30: k$ = INKEY$: LOOP UNTIL LEN(k$)\n_DEST _CONSOLE: PRINT "got "; k$\nSYSTEM 3\n');
    await t.settled();
    await t.shows(/k\$ = INKEY\$: LOOP UNTIL LEN\(k\$\)/i);
    await inView('after typing');
    expect('the bar has the actions of the IDE and all keys on one page', await t.ide('["Run", "Save", "Undo", "Enter", "F12", "more"].map((k) => !!' + T + '.rects()[k]).join()'), 'true,true,true,true,true,false');
    await type('z');
    await t.shows(/^\S*\s*\d*\s*z\b/i);
    await key('Undo');
    await t.settled();
    expect('after Undo', (await t.lines()).some((l) => /^\S*\s*\d*\s*z\b/i.test(l)), false);
    await key('Save');
    await t.shows(/< *Cancel *>/);
    await key('Esc');
    await t.settled();

    const start = async () => {
      const before = (await t.commands('make')).length;
      await key('Run');
      await until('the program', () => t.inFrame('qbrtPage.frames() > 0').catch(() => false), 120000);
      return (await t.commands('make')).length - before;
    };
    expect('builds of Run', await start(), 1);
    expect('the keyboard of the program before a touch', await t.inFrame(keyboard), 'closed false');
    await t.ide('qbCover(0)');
    await until('a frame as high as the screen allows', async () => (await box('document.querySelector("iframe")'))[3] > 505 && await t.inFrame('innerHeight > 450'), 5000);
    await frameKey('open');
    await until('the keyboard of the program', async () => await t.inFrame(keyboard) === 'open true');
    await t.ide('qbCover(340)');
    await until('a frame that can be seen', async () => (await box('document.querySelector("iframe")'))[3] <= 505);
    expect('Stop can be seen', (await box('document.getElementById("ide-stop")'))[1] >= 0, true);
    await type('k');
    expect('the output', await t.output(), 'got k\n');
    await t.tap(...middle(await box('document.getElementById("ide-stop")')));
    await until('the IDE', async () => await t.state() === 'no program|no box|0');
    expect('the keyboard is the IDE\'s again', await t.ide(keyboard), 'open true');
    await type("'more");
    await t.settled();
    await t.shows(/'more/);
    await inView('after the program');
  },

  // The program's cursor moves between a word and the keyboard's correction of it: nothing is deleted
  // (docs/adr/1779-*.md, decision 1). And the size of the text at the start
  async phonemoves(t) {
    const compose = (text) => t.page.send('Input.imeSetComposition', { text, selectionStart: text.length, selectionEnd: text.length });
    const insert = (text) => t.page.insertText(text);
    const cell = () => t.ide(`(() => { const { canvas } = Module.qbrtState(); return canvas.getBoundingClientRect().width / canvas.width * 8; })()`);
    // the place of a character of the editor's text, from line 1 and column 1
    const spot = async (line, column) => {
      const [left, top] = await t.box('Module.qbrtState().canvas'), w = await cell();
      return [left + (column + 3.5) * w, top + (line + 1.5) * 2 * w];
    };
    const backs = () => t.ide('__backs.splice(0).length');
    await t.bar('open');
    await until('the keyboard', () => t.ide(TOUCH + '.state === "open"'));
    await t.ide('qbCover(340)');
    await t.ide(`{ const y = ${TOUCH}.typist, press = y.press; window.__backs = []; y.press = function (codes) { if (codes[0] === 'Backspace') __backs.push(1); return press.call(this, codes); }; } 1`);
    await until('text of a size to read', async () => await cell() >= 6, 5000).catch((e) => failures.push(e.message));
    await t.bar('zoom');
    await until('the whole width after Zoom', async () => { const [left, , right] = await t.box('Module.qbrtState().canvas'); return left >= -1 && right <= 391; }, 5000).catch((e) => failures.push(e.message));
    await t.bar('zoom');

    await insert("'first line\n'second line\n'third line\n");
    await t.shows("'third line");
    await t.settled();
    const word = async (text) => {
      for (let i = 1; i <= text.length; i++)
        await compose(text.slice(0, i));
      await t.settled();
    };
    await word("'com");
    await t.shows("'com");
    expect('Backspaces before a move', await backs(), 0);
    await t.tap(...await spot(1, 12));
    await t.settled();
    await insert('REM com ');
    await t.shows("'first lineREM com");
    await t.settled();
    expect('Backspaces after a tap', await backs(), 0);
    const text = await t.lines();
    for (const line of ["'first lineREM com", "'second line", "'third line", "'com"])
      expect(line + ' after a tap', text.some((l) => l.includes(line)), true);

    const [x, y] = await spot(2, 5);
    for (const [what, move] of [
      ['the wheel', () => t.page.send('Input.dispatchMouseEvent', { type: 'mouseWheel', x, y, deltaX: 0, deltaY: 100 })],
      ['Undo', () => t.bar('Undo')], ['a dialog', () => t.bar('Save')]]) {
      await word('teh');
      await move();
      if (what === 'a dialog')
        await t.shows(/< *Cancel *>/);
      await t.settled();
      await insert('the ');
      await t.settled();
      expect('Backspaces after ' + what, await backs(), 0);
    }
    await t.bar('Esc');
    await t.settled();
    // a letter in a menu opens a dialog
    await t.bar('Alt');
    await insert('f');
    await t.shows('Save As');
    await t.settled();
    await compose('s');
    await t.shows(/< *Cancel *>/);
    await t.settled();
    await insert('Save ');
    await t.settled();
    expect('Backspaces after a letter in a menu', await backs(), 0);
    await t.bar('Esc');
    await t.settled();
    for (const line of ["'second line", "'third line"])
      expect(line + ' after all of it', (await t.lines()).some((l) => l.includes(line)), true);

    // and without a move a correction is one, however late
    await t.bar('End');
    await insert(" '");
    await word('teh');
    await sleep(3000);
    await insert('the ');
    await t.settled();
    expect('Backspaces of a late correction', await backs(), 2);
    await t.shows("'the");
  },

  // The same by touch alone, on a phone: saved with the bar's key, and opened again at the next visit
  async phonesaved(t) {
    const keyboard = async () => {
      await t.bar('open');
      await until('the keyboard', () => t.ide(TOUCH + '.state === "open"'));
      await t.ide('qbCover(340)');
      await t.settled();
    };
    await keyboard();
    await t.write('$CONSOLE:ONLY\nPRINT "by touch"; 6 * 7\nSYSTEM\n');
    await t.shows(/PRINT "by touch"/i);
    await t.settled();
    await t.bar('Save');
    await t.shows(/< *Cancel *>/);
    await t.write('\n');
    await until('the file', () => t.ide('FS.analyzePath("/home/web_user/untitled.bas").exists && Module.qbrtStorageIdle()'));
    await t.settled();
    await t.ide('window.__old = 1');
    t.leaves = true;
    t.page.reload().catch(() => {});
    await until('the next visit', () => t.page.eval('!window.__old').catch(() => false));
    await t.enter();
    await keyboard();
    expect('the editor at the next visit', (await t.lines()).some((l) => /"by touch"/.test(l)), false);
    await t.bar('Ctrl');
    await t.write('o');
    await t.shows(/< *Cancel *>/);
    await t.write('untitled.bas\n');
    await t.shows(/PRINT "by touch"/i);
    await t.settled();
    await t.bar('Run');
    await until('its output', async () => await t.output() === 'by touch 42 \n', 120000).catch(() => {});
    expect('its output', await t.output(), 'by touch 42 \n');
  },

  // The text at twice the size stays so while a long line is typed, and a menu, which the IDE draws away
  // from the text cursor and without one, can be seen
  async phonemenu(t) {
    const canvas = () => t.box('Module.qbrtState().canvas');
    const whole = async () => { const [left, , right] = await canvas(); return left >= -1 && right <= 391; };
    const failed = (e) => failures.push(e.message);
    await t.bar('open');
    await until('the keyboard', () => t.ide(TOUCH + '.state === "open"'));
    await t.ide('qbCover(340)');
    await until('text of a size to read', async () => !await whole(), 5000).catch(failed);
    await t.ide('{ const { canvas } = Module.qbrtState(); window.__sizes = []; const look = () => { const w = Math.round(canvas.getBoundingClientRect().width); if (__sizes.at(-1) !== w) __sizes.push(w); requestAnimationFrame(look); }; look(); } 1');
    for (const c of "'" + 'a comment as long as this '.repeat(4).slice(0, 88)) {
      await t.page.insertText(c);
      await sleep(40);
    }
    await t.settled();
    expect('widths of the screen while a line was typed', (await t.ide('__sizes')).length, 1);
    expect('the start of the line is out of view', (await canvas())[0] < -100, true);
    await t.bar('Alt');
    await t.page.insertText('f');
    await t.shows('Save As');
    await until('the whole width with a menu', whole, 5000).catch(failed);
    for (let i = 0; i < 3 && (await t.lines()).some((l) => l.includes('Save As')); i++) {
      await t.bar('Esc');
      await t.settled();
    }
    await until('the size as before after the menu', async () => !await whole(), 5000).catch(failed);
    expect('the end of the line in view', (await canvas())[0] < -100, true);
  },

  // The IDE's own check of the source goes on, and what it refuses is not built
  async syntax(t) {
    await t.type('PRINT 1\nFOR i = 1 TO\nPRINT 2\n');
    await t.settled();
    await t.shows(/ on line \d/);
    await t.press('F5');
    await t.settled();
    expect('builds', (await t.commands('make')).length, 0);
    await t.works('a syntax error');
  },

  // Undo and Redo: the text on the screen is built, not the newest that the IDE saved
  async undo(t) {
    await t.type('$CONSOLE:ONLY\nPRINT "one"\nSYSTEM\n');
    await t.settled();
    await t.press('ArrowUp');
    await t.press('ArrowUp');
    await t.press('End');
    await t.type(': PRINT "two"');
    await t.press('ArrowDown');
    await t.settled();
    await t.run();
    expect('the output with the change', await t.output(), 'one\ntwo\n');
    await t.press('Enter');
    let undone = 0;
    for (; undone < 30 && (await t.lines()).some((l) => l.includes('"two"')); undone++) {
      await t.press('Control', 'z');
      await t.settled();
    }
    await t.run();
    const after = await t.output();
    expect('the output after Undo has the screen\'s text', after.includes('two'), false);
    expect('and the rest', after, /^one\n/);
    await t.press('Enter');
    for (let i = 0; i < undone; i++) {
      await t.press('Control', 'y');
      await t.settled();
    }
    await t.run();
    expect('the output after Redo', await t.output(), 'one\ntwo\n');
    await t.press('Enter');
  },

  async stop(t) {
    // during a build, when the compiler has started
    await t.type('$CONSOLE:ONLY\nPRINT "stopped"\nSYSTEM\n');
    await t.settled();
    await t.press('F5');
    await until('the C compiler', () => t.ide('__runs.includes("clang")'), 60000);
    await t.click('ide-button');
    await until('the end of the build', async () => (await t.commands('make'))[0] === 2);
    expect('the page', await t.state(), 'no program|no box|0');
    expect('launched', (await t.ide('qbrtIde.commands.at(-1).command.split(" ")[0]')), 'make');
    await t.works('a stopped build');
    // a program that never ends
    await t.program('DO\nx = x + 1\nLOOP\n');
    await t.run();
    await sleep(500);
    expect('the page', await t.state(), 'The program is running|no box|1');
    expect('F5 with the focus on Stop does not reach the browser', await t.ide(`(() => { const b = document.getElementById('ide-stop');
      b.focus(); return b.dispatchEvent(new KeyboardEvent('keydown', { key: 'F5', code: 'F5', bubbles: true, cancelable: true })); })()`), false);
    await t.click('ide-stop');
    expect('the page after Stop', await t.state(), 'no program|no box|0');
    await t.press('F5');
    await until('the program again', () => t.ide('document.querySelectorAll("iframe").length === 1'));
    // at once, not after the next rendering
    expect('Stop gives up the focus', await t.ide(`(() => { const b = document.getElementById('ide-stop');
      b.focus(); b.click(); return document.activeElement === document.body; })()`), true);
    await t.works('a stopped program');
  },

  // Stop before a build, in an included file: a key pressed before it starts nothing, the next F5 begins again
  async stopkeys(t) {
    const CHECKS = /^The IDE checks the program, .*: large\.bi, line [\d,]+$/;
    const checking = () => until('the box', async () => CHECKS.test((await t.state()).split('|')[1]), 20000);
    const stops = async (what, stop = () => t.click('ide-button')) => {
      await stop();
      await until('the keys to be read, ' + what, () => t.ide('!Module.qbrtState().events.some((e) => e[0] === 1)'), 20000);
      await t.shows('Stopped');
      // a check that began again would show its box after half a second
      await sleep(1500);
      expect(what, [await t.state(), (await t.commands('make')).length].join(), 'no program|no box|0,' + made);
      expect('the message, ' + what, (await t.lines()).some((l) => /Stopped/.test(l)), true);
    };
    await t.shows('large.bi');
    // F5 before the IDE has gone over the program by itself. On a quick machine it has already, and builds at once: then
    // after a change
    let made = 0, note = 'F5 came during the first check';
    await t.press('F5');
    await until('a check or a build', async () => (made = (await t.commands('make')).length) || CHECKS.test((await t.state()).split('|')[1]), 20000);
    if (made) {
      note = 'F5 came after the first check';
      await t.click('ide-button');
      await until('the end of the build', async () => (await t.commands('make')).at(-1) !== null, 20000);
      await t.settled();
      await t.type("'");
      await t.press('F5');
    }
    await checking();
    await t.press('F5');
    await t.press('F11');
    await stops('F5, then F5 and F11');
    // the IDE reads its keys at each line, so these wait only when they come in one moment with Stop, as after a moment
    // in which the page was busy: here while it asks whether to go on
    await t.press('F5');
    await checking();
    await stops('F5, then F5, F11 and Stop in one moment', () => t.ide(`{
      const s = Module.qbrtState(), was = s.shell;
      s.shell = (line, nowait) => {
        if (line.startsWith('web-ide-pass ')) {
          s.shell = was;
          for (const code of ['F5', 'F11'])
            for (const type of ['keydown', 'keyup'])
              window.dispatchEvent(new KeyboardEvent(type, { key: code, code, cancelable: true }));
          document.getElementById('ide-button').click();
        }
        return was(line, nowait);
      };
    } 1`));
    // the check after a change, which nobody sees, and F5 in it
    await t.type("'");
    await sleep(500);
    await t.press('F5');
    await checking();
    await stops('F5 in the check after a change');
    await t.press('F5');
    await checking();
    await stops('F5 after Stop');
    await t.works('Stop in the check');
    return note;
  },

  // The check before a build in a tab that is not in front, where the browser slows the page's timers down
  async hidden(t) {
    const make = async (hide) => {
      const before = (await t.commands('make')).length;
      await t.type("'");
      await t.press('F5');
      let timers = 0;
      if (hide) {
        await t.hide();
        expect('builds before the page was hidden', (await t.commands('make')).length, before);
        timers = await t.ide('new Promise((done) => { const start = performance.now(); setTimeout(() => setTimeout(() => setTimeout(() => done(performance.now() - start), 10), 10), 10); })');
      }
      await until('the build', async () => (await t.commands('make')).length > before, 60000);
      const ms = Math.round(await t.ide('qbrtIde.times.start - __f5'));
      if (hide)
        await t.unhide();
      await t.started();
      expect('the output', await t.output(), 'built\n');
      await t.press('Enter');
      expect('the page after the program', await t.state(), 'no program|no box|0');
      await t.settled();
      return [ms, timers];
    };
    await t.ide("window.addEventListener('keydown', (e) => { if (e.code === 'F5') window.__f5 = performance.now(); }, true); 1");
    await t.shows("'line 2");
    await t.settled();
    const [seen] = await make(false), [hidden, timers] = await make(true);
    expect('three timers of 10 ms in the hidden page took a second or more', timers >= 1000 || timers, true);
    return `from F5 to the build ${seen} ms, in a hidden tab ${hidden} ms`;
  },

  async again(t) {
    await t.type('$CONSOLE:ONLY\nPRINT "again"\nSYSTEM\n');
    await t.settled();
    await again(t, { press: (key) => t.press(key), write: (text) => t.type(text), tap: (id) => t.click(id) });
    expect('its output', await t.output(), 'again\n');
    await t.press('Enter');
    // nothing of the program before runs in place of a changed one
    await t.program('$CONSOLE:ONLY\nPRINT "changed"\nSYSTEM\n');
    await t.ide('__runs.length = 0; 1');
    await t.press('F5');
    await until('the C compiler', () => t.ide('__runs.includes("clang")'), 60000);
    await t.click('ide-button');
    await until('the end of the build', async () => (await t.commands('make')).at(-1) === 2);
    await t.settled();
    await t.run();
    expect('the output of a changed program', await t.output(), 'changed\n');
  },

  // The same by touch alone, on a phone
  async phoneagain(t) {
    await t.bar('open');
    await until('the keyboard', () => t.ide(TOUCH + '.state === "open"'));
    await t.ide('qbCover(340)');
    await t.write('$CONSOLE:ONLY\nPRINT "again"\nSYSTEM\n');
    await t.settled();
    const tap = async (id) => {
      const [left, top, right, bottom] = await t.box(`document.getElementById('${id}')`);
      await t.tap((left + right) / 2, (top + bottom) / 2);
      expect('the keyboard after a tap on ' + id, await t.ide(KEYBOARD), 'open true');
    };
    const press = async (key) => {
      const name = key === 'F5' ? 'Run' : key;
      for (let i = 0; i < 6 && !await t.ide(`!!${TOUCH}.rects()[${JSON.stringify(name)}]`); i++)
        await t.bar('more');
      await t.bar(name);
    };
    await again(t, { press, write: (text) => t.write(text), tap });
    expect('its output', await t.output(), 'again\n');
  },

  // F11 builds and does not run; F5 after it runs what is there
  async make(t) {
    await t.type('$CONSOLE:ONLY\nPRINT "made"\nSYSTEM\n');
    await t.settled();
    expect('the build', await t.make('F11'), 0);
    await t.shows(/ created$/);
    await t.settled();
    expect('the output file', await t.ide('FS.readFile("/app/untitled", { encoding: "utf8" })'), /^Built by QBooster/);
    expect('no program runs', await t.state(), 'no program|no box|0');
    await t.press('F5');
    expect('its output', await t.output(), 'made\n');
    expect('builds', (await t.commands('make')).length, 1);
    await t.press('Enter');
    await t.works('F11');
  },

  // $INCLUDE from the folder of the program, whose name is not ASCII, in a file from there too, and an
  // error in it
  async include(t) {
    await t.run();
    expect('its output', await t.output(), 'from the included file\n');
    await t.press('Enter');
    await refuse(t);
    await t.ide('FS.writeFile("/app/dossié/more/last.bi", "\\nrefused$ = x$\\n"); 1');
    await t.type(' ');
    await t.settled();
    expect('the build with an error in an included file', await t.make(), 2);
    await t.shows(/Invalid variable name \(line 2 of the included file last\.bi\)/);
    await t.ide('FS.writeFile("/app/dossié/more/first.bi", "refused$ = x$\\n"); 1');
    await t.type(' ');
    await t.settled();
    expect('the build with an error in the file that the program names', await t.make(), 2);
    await t.shows(/\(line 1 of the included file first\.bi\) on line 2\b/);
  },

  // A build that fails without an error in the program: the IDE's own message, and the text on the page
  async internal(t) {
    await t.ide('window.__alter = (m) => { if (m.tool === "clang") m.files["/w/program.c"] = new TextEncoder().encode("int broken(void) { return nothing; }\\n"); }; 1');
    await t.type('PRINT 1\n');
    await t.settled();
    expect('the build', await t.make(), 2);
    expect('the page', await t.state(), /^no program\|Internal error: the C compiler rejected [^]*undeclared identifier 'nothing'[^]*\|0$/);
    expect('the log', await t.ide('FS.readFile("/app/internal/temp/compilelog.txt", { encoding: "utf8" })'), /undeclared identifier 'nothing'/);
    await t.settled();
    await t.shows('compilelog.txt');
    await t.ide('window.__alter = null; 1');
    // nobody closes the message: it goes with the next build
    await t.works('an internal error');
  },

  // The other commands: the start directory, the lists of the IDE's Open, and one that nothing serves
  async commands(t) {
    expect('root.txt', await t.ide('FS.readFile("/app/internal/temp/root.txt", { encoding: "utf8" })'), '/app\n');
    expect('all commands of the start are served', await t.ide('qbrtIde.commands.filter((c) => c.status === -1).map((c) => c.command).join()'), '');
    await t.ide('FS.writeFile("/home/web_user/zebra.bas", "PRINT 1"); FS.mkdirTree("/home/web_user/folder"); 1');
    await t.press('Control', 'o');
    await t.shows('zebra.bas');
    await t.shows('folder');
    await t.press('Escape');
    const shell = (command) => t.ide(`Module.qbrtState().shell(${JSON.stringify(command)}, false)`);
    const file = () => t.ide('FS.readFile("/tmp/out", { encoding: "utf8" })');
    await t.ide('FS.mkdirTree("/tmp/a b/d"); for (const f of ["2.bas", "3.bas", "1.bas", "x.BAS", "y.txt"]) FS.writeFile("/tmp/a b/" + f, ""); 1');
    expect('find of files', [await shell("find '/tmp/a b' -maxdepth 1 -type f -name \"*.bas\" | sort >/tmp/out"), await file()].join('|'), '0|/tmp/a b/1.bas\n/tmp/a b/2.bas\n/tmp/a b/3.bas\n');
    expect('find of folders', [await shell("find '/tmp/a b' -maxdepth 1 -mindepth 1 -type d >/tmp/out"), await file()].join('|'), '0|/tmp/a b/d\n');
    expect('a terminal', [await shell('command -v "konsole" >/dev/null 2>&1'), await shell('command -v "xterm" >/dev/null 2>&1')].join(), '1,0');
    expect('nothing shown yet', await t.state(), 'no program|no box|0');
    for (const command of ['nm "/tmp/x.o" >/tmp/out', 'xdg-open "https://example.org/"', 'pwd && rm -rf /tmp', 'find /tmp -delete', '/app/untitled']) {
      expect(command, await shell(command), -1);
      expect('the page', (await t.state()).endsWith('does not have: ' + command + '|0'), true);
    }
    await t.click('ide-button');
    expect('the page after Close', await t.state(), 'no program|no box|0');
    // one that fails in the page: at once, and after a while
    for (const command of ['pwd >/no/such/folder', 'make EXE=/tmp/x >>/no/such/folder/log']) {
      expect(command, await shell(command), -1);
      expect('the page', await t.state(), /^no program\|This page failed at a command of the IDE: (pwd|make) [^]*\n[^]*Error[^]*\|0$/);
      expect('it names the command', (await t.state()).includes(command + '\n'), true);
      await t.click('ide-button');
    }
  },

  // The browser's own keys, pressed without a pause while a program starts, ends or is stopped, and while
  // the mouse is pressed where the program will be: the page or the program's frame takes every one. After one
  // that neither takes, F5 say, the page is loaded again without the text. F24 stands for F5, which would
  // start programs.
  async keys(t) {
    const counts = [];
    const during = async (what, steps) => {
      await t.ide('Object.assign(__keys, { seen: 0, taken: 0, frame: 0 }); 1');
      let on = true, sent = 0;
      const pressing = (async () => {
        for (; on; await sleep(3), sent++)
          t.page.key('rawKeyDown', 'F24', 'F24').catch(() => {});
      })();
      await steps();
      on = false;
      await pressing;
      await sleep(300);
      const { seen, taken, frame } = await t.ide('__keys');
      expect(what + ': keys that nothing took', seen - taken, 0);
      counts.push(`${seen - frame}+${frame}/${sent}`);
      return frame;
    };
    const gone = () => until('the end', async () => await t.state() === 'no program|no box|0', 60000);
    const starts = async (count) => {
      await t.press('F5');
      await until('the program', () => t.ide(`qbrtIde.commands.length > ${count} && !!document.querySelector('iframe')`), 60000);
    };
    const count = () => t.ide('qbrtIde.commands.length');
    let slow = false, held = 0;
    t.page.on(async (m) => {
      if (m.method !== 'Fetch.requestPaused')
        return;
      if (slow) {
        held++;
        await sleep(300);
      }
      t.page.send('Fetch.continueRequest', { requestId: m.params.requestId }).catch(() => {});
    });
    await t.page.send('Network.setCacheDisabled', { cacheDisabled: true });
    await t.page.send('Fetch.enable', { patterns: [{ urlPattern: '*/program/program.js' }] });
    // the window of the first goes at its end, the text of the second at the next key
    for (const program of ['SCREEN 13\nPSET (1, 1)\n_DELAY .3\nSYSTEM\n', '$CONSOLE:ONLY\nPRINT 1\n_DELAY .3\nSYSTEM\n']) {
      await t.program(program);
      for (let i = 0; i < 4; i++) {
        // the frame's script comes late, so that there is time to click before it
        slow = i % 2 === 1;
        const n = await count();
        const frame = await during('start and end', async () => {
          await starts(n);
          for (const end = Date.now() + 400; i % 2 && Date.now() < end;) {
            await t.page.mouse('mousePressed', 640, 400, 'left');
            await t.page.mouse('mouseReleased', 640, 400, 'left');
          }
          await gone();
        });
        expect('keys in the page and in the frame', frame > 0, true);
        await t.settled();
      }
    }
    slow = false;
    expect('starts with a late script', held, 4);
    await t.program('DO\nx = x + 1\n_LIMIT 100\nLOOP\n');
    for (let i = 0; i < 4; i++) {
      const n = await count();
      await during('start and Stop', async () => {
        await starts(n);
        await sleep(150 * i);
        await t.click('ide-stop');
        await gone();
      });
      await t.settled();
    }
    await t.press('F5');
    await until('the program', () => t.inFrame('qbrtPage.phase === "running"').catch(() => false));
    // with the focus on Stop, all but the keys that use it
    expect('keys taken with the focus on Stop', await t.ide(`(() => { const b = document.getElementById('ide-stop');
      b.focus();
      return [['F5'], ['r', true], ['Tab'], [' ']].map(([key, ctrlKey = false]) => !b.dispatchEvent(new KeyboardEvent('keydown', { key, ctrlKey, bubbles: true, cancelable: true }))).join(); })()`), 'true,true,false,false');
    await t.click('ide-stop');
    await t.works('many keys');
    return 'keys in the page+frame/sent: ' + counts.join(' ');
  },

  // Copy, cut and paste in the editor, with the system's clipboard on both sides, and in a program. The
  // page may write the clipboard, which a headless browser has to be told, and not read it: it never does but by
  // a paste.
  async clipboard(t) {
    const line = (what) => new RegExp('^\\S*\\s*\\d*\\s*' + what + '\\s*\\S?$');
    const count = async (what) => (await t.lines()).filter((l) => line(what).test(l)).length;
    const permission = (name) => t.ide(`navigator.permissions.query({ name: '${name}' }).then((p) => p.state)`);
    const paste = async (mod, code, key, vk) => {
      const [name, bit] = mod === 'Control' ? ['ControlLeft', 2] : ['ShiftLeft', 8];
      await t.page.key('rawKeyDown', name, mod, bit);
      await t.page.key('keyDown', code, key, bit, { windowsVirtualKeyCode: vk });
      await t.page.key('keyUp', code, key, bit, { windowsVirtualKeyCode: vk });
      await t.page.key('keyUp', name, mod, 0);
      await t.settled();
    };
    const ctrlV = () => paste('Control', 'KeyV', 'v', 86);
    await t.browser.grant('clipboardSanitizedWrite');
    expect('the page may read the clipboard', await permission('clipboard-read') === 'granted', false);
    await t.type("'copied");
    await t.press('Shift', 'Home');
    await t.press('Control', 'c');
    await t.press('End');
    await t.press('Enter');
    await ctrlV();
    expect('copied and pasted', await count("'copied"), 2);
    await t.press('Shift', 'Home');
    await t.press('Control', 'x');
    await t.settled();
    expect('cut', await count("'copied"), 1);
    await ctrlV();
    await t.press('Enter');
    await paste('Shift', 'Insert', 'Insert', 45);
    expect('pasted twice after that', await count("'copied"), 3);
    // what the system has, and gives
    await t.browser.grant('clipboardReadWrite', 'clipboardSanitizedWrite');
    const get = async () => { const text = await t.ide('navigator.clipboard.readText()'); await t.ide('--__reads'); return text; };
    const set = (text) => t.ide(`navigator.clipboard.writeText(${JSON.stringify(text)}).then(() => 1)`);
    expect('the system has the text', await get(), "'copied");
    await t.program('');
    await set("'from outside\n'its second line\n");
    await ctrlV();
    expect('two lines from the system', [await count("'from outside"), await count("'its second line")].join(), '1,1');
    await set("'later");
    await paste('Shift', 'Insert', 'Insert', 45);
    expect('Shift+Insert', await count("'later"), 1);
    expect('reads of the clipboard', await t.ide('__reads'), 0);
    // a program has its keys, and the system's text on a paste of its own; the editor gets none of it
    await t.program('$CONSOLE\nSCREEN _NEWIMAGE(64, 48, 32)\n_DEST _CONSOLE\nDO\n_LIMIT 100\nk$ = INKEY$\nIF k$ = CHR$(22) THEN PRINT "paste "; _CLIPBOARD$ ELSE IF k$ <> "" THEN PRINT "key"; ASC(k$)\nLOOP UNTIL k$ = "q"\nSYSTEM 3\n');
    await set('for the program');
    await t.run();
    await until('drawn pixels', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.frames() > 0').catch(() => false));
    await t.press('v');
    await paste('Control', 'KeyV', 'v', 86);
    await t.press('Control', 'c');
    await t.press('q');
    expect('the keys of a program', await t.output(), 'key 118 \npaste for the program\nkey 3 \nkey 113 \n');
    await t.press('Enter');
    await t.settled();
    expect('nothing of it in the editor', (await t.lines()).some((l) => l.includes('for the program')), false);
    await t.works('the clipboard');
  },

  // With GUI Dialogs on, which is not how the page starts, the IDE gets the answer "cancelled" for each: it goes
  // on at once, with the text and unsaved, and with GUI Dialogs off it has its own again
  async guidialogs(t) {
    await t.type("'kept\n");
    await t.settled();
    const toggle = async () => { await t.press('Alt', 'o'); await t.settled(); await t.press('g'); await t.settled(); };
    const kept = async (what) => {
      await t.settled();
      const lines = await t.lines();
      expect(what + ': the text', lines.filter((l) => /'kept/.test(l)).length, 1);
      expect(what + ': no box is open', lines.some((l) => /< *(Cancel|No|OK) *>/.test(l)), false);
      await t.type('x');
      await t.shows(/^\S*\s*\d*\s*x\b/i);
      await t.press('Backspace');
      await t.settled();
    };
    await toggle();
    expect('the setting', await t.ide('FS.readFile("/app/settings/config.ini", { encoding: "utf8" })'), /^UseGuiDialogs=True/m);
    await t.press('Control', 's');
    await kept('Save');
    await t.press('Alt', 'f');
    await t.settled();
    await t.press('a');
    await kept('Save As');
    for (const answer of ['y', 'n', 'Escape']) {
      await t.press('Control', 'o');
      await t.shows(/< *Cancel *>/);
      await t.press(answer);
      await kept('Open, ' + answer);
    }
    await toggle();
    await t.press('Control', 's');
    await t.shows(/< *Cancel *>/);
    await t.press('Escape');
    await kept('its own dialog');
    await t.works('dialogs');
  },

  // A text that is not saved comes back after a reload, as it was on the screen, with its folder and name, and so
  // does one that was saved where the browser keeps no files, and the last one when all of it was deleted. One that was
  // saved in the start folder does not
  async unsaved(t) {
    const files = opened.unsaved[0], main = opened.unsaved[1];
    const text = async () => (await t.lines()).filter((l) => /'|"disk"/.test(l)).join('\n');
    await t.type("'one\n");
    await t.settled();
    await t.type("'two");
    await t.settled();
    for (let i = 0; i < 30 && /'two/.test(await text()); i++) {
      await t.press('Control', 'z');
      await t.settled();
    }
    const before = await text();
    expect('the text after Undo', [/'one/, /'two/, /"disk"/].map((w) => w.test(before)).join(), 'true,false,true');
    await t.stored();
    await t.visit(files);
    expect('a question after a reload', await t.recovers('y'), true);
    expect('the text is as it was', await text() === before, true);
    await t.press('Control', 's');
    await t.settled();
    expect('no dialog, as it has a name', (await t.lines()).some((l) => /< *Cancel *>/.test(l)), false);
    expect('it is saved to its file', await t.ide(`FS.readFile(${JSON.stringify(main)}, { encoding: 'utf8' })`), /^'one\n[^]*"disk"/i);
    await t.stored();
    expect('the page', await t.state(), /main\.bas is lost when this page goes[^]*keeps only files in \/home\/web_user/);
    await t.visit(files);
    expect('a question after Save in a folder that is not kept', await t.recovers('y'), true);
    expect('that text', /'one/.test(await text()), true);
    await t.press('Control', 'n');
    await t.settled();
    await t.press('n');
    await t.settled();
    await t.stored();
    expect('records after New', (await t.records()).length, 0);
    await t.type("'three");
    await t.settled();
    await t.press('Control', 's');
    await t.shows(/< *Cancel *>/);
    await t.press('Enter');
    await until('the file', () => t.ide('FS.analyzePath("/home/web_user/untitled.bas").exists && Module.qbrtStorageIdle()'));
    await t.settled();
    await t.stored();
    expect('records after Save', (await t.records()).length, 0);
    await t.visit(files);
    expect('a question after Save', await t.recovers(), false);
    await t.type("'four");
    await t.settled();
    await t.stored();
    await t.visit(files);
    expect('a question again', await t.recovers('n'), true);
    expect('the text after No', /'four/.test(await text()), false);
    await t.stored();
    expect('the box after No', await t.offers(), /^You chose not to recover the unsaved program, main\.bas,/);
    expect('records after No', (await t.records()).map((r) => /'four/.test(r.text)).join(), 'true');
    await t.answer('Close');
    await t.type("'five");
    await t.settled();
    await t.stored();
    const five = async () => (await t.records()).map((r) => /'five/.test(r.text) && !/'four/.test(r.text)).join();
    expect('records of the next text', await five(), 'true');
    // all of it is deleted, with an empty line after it, and the page is lost
    await t.press('Control', 'a');
    await t.press('Delete');
    await t.settled();
    expect('the editor is empty', /'five/.test(await text()), false);
    await t.press('Enter');
    await t.settled();
    await t.stored();
    expect('records of an empty editor', await five(), 'true');
    await t.visit(files);
    expect('a question after all was deleted', await t.recovers('y'), true);
    expect('the text before', /'five/.test(await text()), true);
    await t.stored();
    await t.press('Alt', 'f');
    await t.settled();
    await t.press('x');
    await t.settled();
    await t.press('n');
    await until('the end of the IDE', () => t.ide('qbrtPage.phase === "ended" && qbrtIde.unsaved.idle'));
    expect('records after Exit', (await t.records()).length, 0);
  },

  // A text of 1 MB, whose result Chrome gives after the end of the transaction
  async unsavedlarge(t) {
    await t.shows("'line 3 ", 60000);
    await t.type("'mine");
    await t.shows("'mine", 60000);
    await until('the record of all the text', async () => (await t.records()).some((r) => /'mine/.test(r.text) && r.text.length > 900000), 60000);
    await t.stored();
    await t.visit(opened.unsavedlarge[0]);
    await until('a question after a reload', () => t.recovers(), 30000);
    await t.recovers('y');
    await t.shows("'mine");
    await t.shows("'line 3 ");
  },

  // Another tab keeps the database busy: the IDE starts all the same, and the text stays
  async unsavedbusy(t) {
    await t.type("'before");
    await t.settled();
    await t.stored();
    const other = new Ide();
    await other.open(t.chrome);
    await other.ide(`new Promise((done, failed) => { const open = indexedDB.open('qbooster:' + new URL('.', location.href).pathname + ':unsaved');
      open.onerror = () => failed(open.error);
      open.onsuccess = () => { const store = open.result.transaction('texts', 'readwrite').objectStore('texts');
        const again = () => { if (!window.__free) store.get('').onsuccess = again; done(); };
        again(); }; })`);
    await t.visit();
    await until('the page to say so', async () => /could not read the text[^]*did not answer/.test(await t.state()), 30000);
    expect('a question', await t.recovers(), false);
    await t.click('ide-button');
    await t.type("'after");
    await t.shows("'after");
    await other.ide('window.__free = true');
    await t.settled();
    await t.stored();
    expect('the records', (await t.records()).map((r) => /'(before|after)/.exec(r.text)?.[1]).sort().join(), 'after,before');
  },

  // A phone's browser throws a page in the background away. What was typed just before the page was hidden is there
  // when it is opened again. And a text whose recovery ends the page does so twice at most
  async discarded(t) {
    const hide = async () => {
      await t.ide("Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => 'hidden' }); document.dispatchEvent(new Event('visibilitychange'))");
      await t.stored();
    };
    const tries = async () => (await t.records()).map((r) => r.tries).join();
    // no write by the time that has passed
    await t.ide('{ const later = setTimeout; window.setTimeout = (f, ms, ...more) => (ms === 1000 ? 0 : later(f, ms, ...more)); } 1');
    await t.type("'typed late");
    await t.settled();
    expect('records before the page is hidden', (await t.records()).length, 0);
    await hide();
    await t.visit({}, true);
    expect('a question after the page was thrown away', await t.recovers('y'), true);
    await t.shows("'typed late");
    await t.stored();
    await hide();
    expect('failed recoveries, when the page has lived to be hidden', await tries(), '0');
    for (const n of [1, 2]) {
      await t.visit({}, true);
      expect('a question after ' + (n - 1) + ' failed recoveries', await t.recovers(), true);
      await t.press('y');
      await until('recovery ' + n, async () => await tries() === String(n), 5000);
    }
    await t.visit({}, true);
    expect('a question after 2 failed recoveries', await t.recovers(), false);
    expect('the editor is empty', (await t.lines()).some((l) => l.includes('typed late')), false);
    await t.works('a text that could not be recovered');
    expect('the box, also after a build and a run', await t.offers(), /^The unsaved program of an earlier visit could not be recovered/);
    await t.ide('HTMLAnchorElement.prototype.click = function () { window.__got = fetch(this.href).then((r) => r.text()).then((text) => this.download + ": " + text); }; 1');
    await t.answer('Download');
    expect('the download', await t.ide('__got'), /^untitled\.bas: 'typed late\n/);
    await t.answer('Delete');
    await until('no box', async () => await t.offers() === '');
    expect('records after Delete', (await t.records()).some((r) => r.text.includes('typed late')), false);
  },

  // On a phone the box leaves most of the screen free, and goes with a tap
  async phonebox(t) {
    await t.type("'here");
    await t.settled();
    await t.stored();
    await t.visit();
    expect('a question', await t.recovers('n'), true);
    const [left, top, right, bottom] = await t.box("document.querySelector('#ide-offers > div')"), canvas = await t.box('Module.qbrtState().canvas');
    expect('the box is on the screen', left >= 0 && top >= 0 && right <= 390, true);
    expect('its height is at most a quarter of it', bottom - top <= 844 / 4, true);
    for (const name of ['Download', 'Delete', 'Close']) {
      const [l, u, r, b] = await t.box(`[...document.querySelectorAll('#ide-offers button')].find((b) => b.textContent === '${name}')`);
      expect(name + ' is in it', l >= left && u >= top && r <= right && b <= bottom, true);
      if (name === 'Close')
        await t.tap((l + r) / 2, (u + b) / 2);
    }
    await until('no box', async () => await t.offers() === '', 5000);
    return `the box from ${Math.round(top)} to ${Math.round(bottom)}, the editor from ${Math.round(canvas[1])} to ${Math.round(canvas[3])}`;
  },

  // Open from this device and Download: the bytes, the IDE's question about unsaved text with each answer, a name that
  // is there, a menu that is open, the limit, and the program is built (docs/adr/1916-*.md)
  async device(t) {
    const dir = mkdtempSync(resolve('build') + '/web-ide-device.');
    const file = (name, text) => { writeFileSync(dir + '/' + name, text, 'latin1'); return dir + '/' + name; };
    const has = (name) => t.ide(`FS.analyzePath('/home/web_user/${name}').exists ? String.fromCharCode(...FS.readFile('/home/web_user/${name}')) : null`);
    const button = (id) => t.ide(`(({ textContent, disabled }) => textContent + '|' + disabled)(document.getElementById('${id}'))`);
    const box = async () => (await t.state()).split('|')[1];
    const asks = /Program is not saved/;
    try {
      expect('Open at the start', await button('ide-open'), 'Open from this device|false');
      expect('Download at the start', await button('ide-download'), 'Download|true');
      const [strip, canvas] = [await t.box("document.getElementById('ide-files')"), await t.box('Module.qbrtState().canvas')];
      expect('the buttons beside the IDE', strip[0] >= canvas[2] || strip[3] <= canvas[1], true);

      await t.type("'mine");
      await t.settled();
      expect('Download of what has no name', await button('ide-download'), 'Download untitled.bas|false');
      expect('its text', await t.download(), "untitled.bas: 'mine\n");
      expect('the focus after a press', await t.ide('document.activeElement.id.startsWith("ide-")'), false);

      const focus = () => t.ide('document.activeElement.id');
      const key = async (k, code, more) => { await t.page.key('keyDown', k, k, 0, { windowsVirtualKeyCode: code, ...more }); await t.page.key('keyUp', k, k, 0, { windowsVirtualKeyCode: code }); };
      await t.press('Shift', 'F6');
      expect('the focus after Shift+F6', await focus(), 'ide-open');
      await key('Tab', 9);
      expect('and Tab', await focus(), 'ide-download');
      expect('Download with Enter', await t.download(() => key('Enter', 13, { text: '\r' })), "untitled.bas: 'mine\n");
      expect('the focus after Enter', await focus(), '');
      await t.press('Shift', 'F6');
      await key('Escape', 27);
      expect('the focus after Escape', await focus(), '');
      await t.type(' too');
      await t.shows("'mine too");
      await t.settled();
      // with the mouse, while another button has the focus: it goes back to the IDE
      await t.press('Shift', 'F6');
      expect('Download with the mouse after Shift+F6', await t.download(), "untitled.bas: 'mine too\n");
      expect('the focus after it', await focus(), '');
      await t.type(' far');
      await t.shows("'mine too far");
      await t.settled();

      const text = '$CONSOLE:ONLY\r\nPRINT "from the device"; 6 * 7\r\nSYSTEM\r\n\'\xe9';
      const chosen = file('prog.bas', text);
      await t.choose(chosen);
      await t.shows(asks);
      expect('nothing is there while the IDE asks', await has('prog.bas'), null);
      await t.press('c');
      await t.settled();
      expect('nor after Cancel', [await has('prog.bas'), await button('ide-download')].join(), ',Download untitled.bas|false');
      await t.shows("'mine");
      await t.choose(chosen);
      await t.shows(asks);
      await t.press('n');
      await t.shows(/PRINT "from the device"/i);
      await t.settled();
      expect('the file in the browser', await has('prog.bas'), text);
      expect('its name on Download', await button('ide-download'), 'Download prog.bas|false');
      expect('the same bytes back', await t.download(), 'prog.bas: ' + text);
      await until('the browser has stored it', () => t.ide('Module.qbrtStorageIdle()'));
      expect('no message', await box(), 'no box');
      await t.run();
      expect('the output', await t.output(), 'from the device 42 \n');
      await t.press('x');
      await t.settled();

      await t.type("'more");
      await t.settled();
      expect('what is not saved yet', await t.download(), /^prog\.bas: 'more\$CONSOLE:ONLY\n[^\r]*'\xe9\n$/i);
      await t.choose(file('prog.bas', "'another\n"));
      await t.shows(asks);
      await t.press('y');
      await t.shows("'another");
      await t.settled();
      expect('the new file', await has('prog.bas'), "'another\n");
      expect('what was saved under the name', await has('prog-copy1.bas'), /^'more\$CONSOLE:ONLY\n/i);
      expect('the message', await box(), 'There was another /home/web_user/prog.bas here. It is kept as /home/web_user/prog-copy1.bas.');
      await t.click('ide-button');

      await t.press('Alt', 'f');
      await t.shows('Save As');
      await t.choose(file('second.bas', "'second\n"));
      await until('the message with a menu open', async () => await box() === 'The IDE opens second.bas when its menu or window is closed.', 5000).catch((e) => failures.push(e.message));
      await t.press('Escape');
      await t.shows("'second");
      await t.settled();
      expect('the message when the file is open', await box(), 'no box');
      const named = 'mon \u{e9}t\u{e9} 1.bas';
      await t.choose(file(named, "'summer\r\n"));
      await t.shows("'summer");
      await t.settled();
      expect('no message about it', await box(), 'no box');
      expect('a name with a space and accents', await t.download(), named + ": 'summer\r\n");
      // what the file dialog of the IDE shows is what the page put there
      await t.press('Control', 'o');
      await t.shows(/< *Cancel *>/);
      await t.shows('prog-copy1.bas');
      await t.press('Escape');
      await t.settled();

      await t.choose(file('big.bas', 'x'.repeat(2000001)));
      await until('the message about a large file', async () => /^big\.bas is too large: it has 2,000,001 bytes, and this page opens files of up to 2,000,000\.$/.test(await box()), 5000).catch((e) => failures.push(e.message));
      await t.click('ide-button');
      const line = "'" + 'a line of a large file '.repeat(2) + '\n', most = "'the largest\n" + line.repeat(Math.floor(1999900 / line.length));
      await t.ide(`window.__drawn = []; (function look(at) { if (document.getElementById('ide-status').textContent === 'Opening most.bas') __drawn.push(at); requestAnimationFrame(look); })(0); 1`);
      const start = Date.now();
      await t.choose(file('most.bas', most));
      await t.shows("'the largest", 60000);
      const took = Date.now() - start;
      await t.settled();
      const drawn = await t.ide('__drawn');
      expect(`Opening is drawn before the file is loaded (${drawn.slice(0, 3).map(Math.round)})`, drawn.length > 1 && drawn[1] - drawn[0] < 1000, true);
      expect('and is gone then', await box(), 'no box');
      expect('a file at the limit', await t.ide("FS.stat('/home/web_user/most.bas').size"), most.length);
      expect('requests elsewhere', t.requests.filter((u) => new URL(u).host !== new URL(opt.url).host).join(), '');
      await t.works('files of the device');
      return `${most.length} bytes were in the editor after ${took} ms`;
    } finally {
      rmSync(dir, { recursive: true });
    }
  },

  // The same on a phone, upright and on its side: the buttons cover nothing, and leave its keyboard open
  async phonedevice(t) {
    const dir = mkdtempSync(resolve('build') + '/web-ide-device.');
    const press = (id) => async () => { const [l, u, r, b] = await t.box(`document.getElementById('${id}')`); await t.tap((l + r) / 2, (u + b) / 2); };
    const apart = ([l, u, r, b], [l2, u2, r2, b2]) => r <= l2 + 1 || r2 <= l + 1 || b <= u2 + 1 || b2 <= u + 1;
    const look = async (what, width, height, keyboard) => {
      const all = await t.ide(`(() => { const box = (e) => (({ left, top, right, bottom }) => [left, top, right, bottom])(e.getBoundingClientRect()), { touch } = Module.qbrtState();
        return { stage: box(document.getElementById('stage')), canvas: box(document.getElementById('canvas')), open: box(document.getElementById('ide-open')), download: box(document.getElementById('ide-download')),
          keys: Object.values(touch.rects()).map((r) => [r.x, r.y, r.x + r.w, r.y + r.h]) }; })()`);
      for (const name of ['open', 'download']) {
        const b = all[name];
        expect(`${what}: ${name} at ${b.map(Math.round)} is on the screen`, b[0] >= 0 && b[1] >= 0 && b[2] <= width && b[3] <= height && b[3] - b[1] >= 32, true);
        expect(`${what}: ${name} is outside the stage`, apart(b, all.stage), true);
      }
      const low = Math.max(...all.keys.map((k) => k[3]));
      expect(`${what}: the keys end at ${Math.round(low)}`, low <= height + 1, true);
      // with the keyboard open the screen can be larger than its part of the stage
      if (!keyboard)
        expect(`${what}: the IDE at ${all.canvas.map(Math.round)}`, all.canvas[0] >= -1 && all.canvas[1] >= -1 && all.canvas[2] <= width + 1 && all.keys.every((k) => apart(k, all.canvas)), true);
    };
    try {
      mkdirSync(dir + '/x');
      writeFileSync(dir + '/x/a program with a long name, as they are.bas', "'by touch\n");
      await look('upright', 390, 844);
      await t.bar('open');
      await until('the keyboard', () => t.ide(TOUCH + '.state === "open"'));
      await t.ide('qbCover(340)');
      await t.write("'typed");
      await t.settled();
      await look('upright with the keyboard', 390, 504, true);
      expect('the text', await t.download(press('ide-download')), "untitled.bas: 'typed\n");
      expect('the keyboard after a tap on Download', await t.ide(TOUCH + '.state + document.activeElement.tagName'), 'openTEXTAREA');
      await t.choose(dir + '/x/a program with a long name, as they are.bas', press('ide-open'));
      await t.shows(/Program is not saved/);
      await t.write('n');
      await t.shows("'by touch");
      await t.settled();
      await look('upright with a long name', 390, 504, true);
      await t.ide('qbCover(0)');
      await until('the bar without the keyboard', () => t.ide(TOUCH + '.state !== "open"'), 5000);
      await t.page.touchScreen(844, 390);
      await sleep(1500);
      await t.settled();
      await look('on its side', 844, 390);
    } finally {
      rmSync(dir, { recursive: true });
    }
  },

  // The buttons for the display size, in the strip and over a program (docs/adr/1959-*.md)
  async size(t) {
    const sizes = (what) => sizesOf(t, what), settled = () => sleep(400);
    const press = async (n) => { const [l, u, r, b] = (await sizes()).buttons[n]; await t.page.mouse('mousePressed', (l + r) / 2, (u + b) / 2, 'left'); await t.page.mouse('mouseReleased', (l + r) / 2, (u + b) / 2, 'left'); await settled(); };
    const inStrip = async (how) => {
      const s = await sizes();
      // to fill the window is of no use, as the IDE takes its size (docs/adr/1701-*.md)
      expect(how + ': one button in the strip', [s.buttons.length, s.place].join(), '1,ide-files');
      expect(how + ': they are clear of the stage, the other buttons and the link', s.buttons.every((b) => [s.stage, s.link, ...s.others].every((o) => apart(b, o))), true);
      expect(how + ': the IDE at ' + s.canvas.map(Math.round) + ' fills the stage at ' + s.stage.map(Math.round), grown(s.canvas, s.stage, s.whole ? null : s.link), true);
      expect(how + ': it is in the stage and clear of the link', within(s.canvas, s.stage) && (s.whole !== '' || apart(s.canvas, s.link)), true);
      return s;
    };
    const heard = (n) => t.ide('document.activeElement.id || document.activeElement.tagName').then((id) => expect('the focus ' + n, id, 'BODY'));
    const full = (on) => until(on ? 'full screen' : 'the end of full screen', () => t.ide('(document.fullscreenElement === document.documentElement) === ' + on), 5000).then(settled);

    await inStrip('default');
    await t.ide(`(() => { const q = Module.qbrtState().events, push = q.push; window.__presses = []; q.push = function (...e) { for (const x of e) if (x[0] === 4) __presses.push(x.slice(2)); return push.apply(this, e); }; return 1; })()`);
    const { canvas: [l, u, r, b], w, h } = await sizes(), x = Math.round(l + (r - l) * 0.6), y = Math.round(u + (b - u) * 0.6);
    await t.page.mouse('mousePressed', x, y, 'left');
    await t.page.mouse('mouseReleased', x, y, 'left');
    const at = (await t.ide('__presses')).map((p) => [p[2], p[3]]);
    expect('a press in the IDE at ' + at, at.length === 2 && at.every(([px, py]) => Math.abs(px - (x - l) * w / (r - l)) <= 1.5 && Math.abs(py - (y - u) * h / (b - u)) <= 1.5), true);
    await t.press('Control', 'Home');
    await t.type('SCREEN 13\nLINE (0, 0)-(319, 199), 4, BF\nDO: _LIMIT 30: k$ = INKEY$\nIF k$ = "f" THEN _FULLSCREEN\nIF k$ = "g" THEN _FULLSCREEN OFF\nLOOP UNTIL k$ = "q"\nSYSTEM\n');
    await t.shows(/SCREEN 13/i);

    // by the keyboard to full screen, and there a program
    await t.press('Shift', 'F6');
    for (let i = 0; i < 6 && await t.ide('document.activeElement.getAttribute("aria-label")') !== 'Full screen'; i++)
      await t.page.key('keyDown', 'Tab', 'Tab', 0, { windowsVirtualKeyCode: 9 }).then(() => t.page.key('keyUp', 'Tab', 'Tab', 0, { windowsVirtualKeyCode: 9 }));
    await t.press('Enter');
    await full(true);
    await heard('in full screen');
    await t.grown('the grid in full screen');
    await inStrip('full screen');
    await t.run();
    const program = async (how, wide) => {
      await until('the picture of the program', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.frames() > 2').catch(() => false));
      await settled();
      const s = await sizes(), f = await t.inFrame(FRAME);
      expect(how + ': the buttons in the bar over the program', [s.buttons.length, s.place].join(), '2,ide-bar');
      expect(how + ': clear of the program and of Stop', s.buttons.every((b) => [s.frame, s.stop].every((o) => apart(b, o)) && within(b, [0, 0, s.inner[0], s.inner[1]])), true);
      expect(how + ': the program is seen', s.seen, 'IFRAME');
      expect(how + ': none in the frame', f.buttons, 0);
      expect(how + ': the program at ' + f.canvas.map(Math.round) + ' fills the frame', fills(f.canvas, f.stage), wide);
      if (!wide)
        expect(how + ': whole pixels', Math.abs(f.scale - Math.round(f.scale)) < 0.01, true);
      return s;
    };
    expect('the sandbox', await t.ide('document.querySelector("iframe").getAttribute("sandbox")'), 'allow-scripts');
    await program('full screen', true);
    // the program's own full screen lies over the page's, which is there again after it
    const INNER = "[!!document.fullscreenElement, Module.qbrtState().fsMode].join()";
    await t.press('f');
    await until('the full screen of the program', async () => await t.ide('document.fullscreenElement?.tagName') === 'IFRAME' && await t.inFrame(INNER) === 'true,1', 5000);
    await t.press('g');
    await full(true);
    expect('the program after its own full screen', await t.inFrame(INNER), 'false,0');
    expect("the page's full screen after the program's", (await program("after the program's own full screen", true)).pressed, 'false,true');
    await press(1);
    await full(false);
    expect('the state before', (await program('after full screen', false)).pressed, 'false,false');
    await press(0);
    expect('filled', (await program('filled', true)).pressed, 'true,false');
    // it has the keyboard after a press
    await t.press('q');
    await until('the end', async () => await t.state() === 'no program|no box|0', 5000);
    await heard('after a press');
    await t.grown('the grid after the program');
    await inStrip('after the program');
    await t.visit();
    expect('a question about the program', await t.recovers('n'), true);
    expect('the choice after a reload', (await inStrip('after a reload')).pressed, 'true,false');
    await t.type('SCREEN 13: DO: _LIMIT 30: LOOP UNTIL INKEY$ = "q": SYSTEM\n');
    await t.settled();
    await t.run();
    await program('filled after a reload', true);
    await press(0);
    await program('default', false);
    await t.press('q');
    await until('the end', async () => await t.state() === 'no program|no box|0', 5000);
    expect('what the browser keeps of it', await t.ide('localStorage.length'), 0);
    await t.works('the display size');
  },

  // The columns and rows of the IDE follow the window (docs/adr/1701-*.md)
  async grid(t) {
    const seen = [], count = () => t.ide('[Module.qbrtState().sizesGiven, __again]');
    const press = async (x, y) => { await t.page.mouse('mousePressed', x, y, 'left'); await t.page.mouse('mouseReleased', x, y, 'left'); };
    const now = async (what, before) => {
      const start = Date.now(), is = await t.grown('the grid ' + what);
      seen.push(`${what} ${is}${before ? ` (${((Date.now() - start) / 1000).toFixed(1)} s, ${(await count())[1] - before[1]} again)` : ''}`);
      await t.settled();
      expect('the grid stays ' + what, (await t.ide(GRID)).is, is);
      if (before)
        expect('sizes given ' + what, (await count())[0] - before[0], 1);
      return is.split(' by ').map(Number);
    };
    const resized = async (what, width, height, ratio) => { const before = await count(); await t.resize(width, height, ratio); return now(what, before); };
    await t.ide('{ const was = Module.qbrtResizeAgain; window.__again = 0; Module.qbrtResizeAgain = () => { __again++; was(); }; } 1');
    expect('the first screen', await t.ide('[Module.qbrtState().base.w, Module.qbrtState().base.h].join()'), '960,640');
    const first = await now('at the start');
    expect('more than 120 by 40 at the start', first[0] > 120 && first[1] > 40, true);

    // in a large window lines and columns are there that were not
    const [columns, rows] = await resized('at 1700 by 1000', 1700, 1000), lines = await t.lines();
    expect('the lines and the columns of the screen', [lines.length, await t.ide('Module.qbrtState().w / 8')].join(), rows + ',' + columns);
    expect('the end of a line past column 120', lines.some((l) => l.indexOf('the end of line 1') > 120), true);
    const at = lines.findIndex((l) => /'line 50\b/.test(l));
    expect('the row of line 50', at >= 40, true);
    // a press on that line puts the cursor there, and one in the last cell is there for the program
    const [l, u, r, b] = (await sizesOf(t)).canvas;
    expect('a character is 8 by 16 pixels of the page', [(r - l) / columns, (b - u) / rows].join(), '8,16');
    await press(l + 8 * (lines[at].indexOf("'line 50") + 8) + 4, u + 16 * at + 8);
    await t.press('End');
    await t.type(' pressed');
    await t.shows("'line 50 pressed");
    await t.ide(`(() => { const q = Module.qbrtState().events, push = q.push; window.__presses = []; q.push = function (...e) { for (const x of e) if (x[0] === 4) __presses.push([x[4], x[5]].join()); return push.apply(this, e); }; return 1; })()`);
    await press(r - 1, b - 1);
    expect('a press in the last cell', [...new Set(await t.ide('__presses'))].join(' '), new RegExp(`^${8 * columns - 1},${16 * rows - 1}$`));
    // it can have opened something there
    await t.settled();
    await t.press('Escape');
    await t.settled();

    await resized('at 1100 by 700', 1100, 700);
    await resized('at 900 by 560', 900, 560);
    await resized('at 1280 by 800, zoomed to 125%', 1024, 640, 1.25);
    await resized('at 1700 by 1000, zoomed to 80%', 2125, 1250, 0.8);
    // a menu is open, or a window of the IDE: it follows at the latest when that is closed
    let before = await count();
    await t.press('Alt', 'f');
    await t.settled();
    await t.resize(1400, 900);
    await sleep(600);
    await t.press('Escape');
    await now('after a menu', before);
    before = await count();
    await t.press('Control', 'o');
    await t.settled();
    await t.resize(1300, 1000);
    await sleep(1500);
    await t.press('Escape');
    await now('after a dialog', before);

    // in full screen and back
    const fullscreen = async (on) => {
      const [x, y, right, bottom] = (await sizesOf(t)).buttons.at(-1);
      await press((x + right) / 2, (y + bottom) / 2);
      await until(on ? 'full screen' : 'its end', () => t.ide('!!document.fullscreenElement === ' + on), 5000);
      await sleep(300);
      await now(on ? 'in full screen' : 'after full screen');
    };
    await fullscreen(true);
    await fullscreen(false);

    // during a build, and while a program runs
    before = await count();
    const built = (await t.commands('make')).length;
    await t.press('F5');
    await until('the build', async () => (await t.commands('make')).length > built, 20000);
    await t.resize(1500, 850);
    await t.started();
    await t.programEnds();
    expect('the build', (await t.commands('make')).at(-1), 0);
    await t.resize(1450, 950);
    await sleep(500);
    await t.press('q');
    await until('the end', async () => await t.state() === 'no program|no box|0', 5000);
    await now('after a program');
    // and then no more sizes
    const last = await count();
    await sleep(1000);
    expect('sizes when nothing changes', (await count()).join(), last.join());
    // the limit of 4 million pixels, and the time of a frame there
    await resized('at 3840 by 2160', 3840, 2160);
    await resized('at 2680 by 1600', 2680, 1600);
    const cost = t.ide(COST);
    await t.type('abcdefghijklmnopqrstuvwxyz');
    seen.push('a frame of ' + await cost);
    await resized('at 1280 by 800', 1280, 800);
    await t.works('the sizes');
    return seen.join('; ');
  },

  // A program with $RESIZE:ON, over the page (docs/adr/1701-*.md)
  async answers(t) {
    await t.run();
    await until('the picture of the program', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.frames() > 2').catch(() => false));
    const [x, y] = (await sizesOf(t)).frame;
    return 'told ' + await resizes({ eval: (e) => t.inFrame(e), size: (w, h) => t.resize(w, h), key: (k) => t.press(k), always: !opt.firefox,
      click: async (px, py) => { await t.page.mouse('mousePressed', x + px, y + py, 'left', { buttons: 1 }); await sleep(50); await t.page.mouse('mouseReleased', x + px, y + py, 'left'); } }, (f) => failures.push(f));
  },

  // On a phone: one button, for full screen, as the IDE has all of its part of the page anyway
  async phonesize(t) {
    const tapOn = async ([l, u, r, b]) => { await t.tap((l + r) / 2, (u + b) / 2); await sleep(500); };
    const look = async (how, place, whole) => {
      const s = await sizesOf(t), b = s.buttons[0] ?? [0, 0, 0, 0];
      expect(how + ': one button', [s.buttons.length, s.place, s.whole].join(), ['1', place, whole ? 'page' : ''].join());
      expect(how + ': at ' + b.map(Math.round) + ' it is on the screen and clear of the rest', within(b, [0, 0, ...s.inner]) && b[3] - b[1] >= 32 && [s.stage, s.link, ...s.others, ...(s.frame ? [s.frame, s.stop] : [])].every((o) => place === 'ide-bar' && o !== s.frame && o !== s.stop || apart(b, o)), true);
      return b;
    };
    await tapOn(await look('at the start', 'ide-files', false));
    await tapOn(await look('full screen', 'ide-files', true));
    await look('after it', 'ide-files', false);
    await t.bar('open');
    await until('the keyboard', async () => await t.ide(KEYBOARD) === 'open true');
    await t.write('SCREEN 13\nDO: _LIMIT 30: LOOP UNTIL INKEY$ = "q"\nSYSTEM\n');
    await t.settled();
    await t.bar('Run');
    await t.started();
    await until('the picture of the program', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.frames() > 2').catch(() => false));
    await tapOn(await look('over a program', 'ide-bar', false));
    const b = await look('over a program in full screen', 'ide-bar', true);
    expect('the program is seen', (await sizesOf(t)).seen, 'IFRAME');
    await tapOn(b);
    await look('and after it', 'ide-bar', false);
  },

  // The browser takes the text and refuses the file: after a reload the text is offered
  async refusedsave(t) {
    await t.type("'only here");
    await t.settled();
    await t.ide(`{ const { put } = IDBObjectStore.prototype;
      IDBObjectStore.prototype.put = function (...a) { if (this.transaction.db.name.endsWith(':files')) throw new DOMException('no room', 'QuotaExceededError'); return put.apply(this, a); }; } 1`);
    await t.press('Control', 's');
    await t.shows(/< *Cancel *>/);
    await t.press('Enter');
    await until('the page to say so', async () => /untitled\.bas is lost when this page goes[^]*no room/.test(await t.state()), 10000);
    await t.stored();
    await t.visit();
    expect('the file', await t.ide('FS.analyzePath("/home/web_user/untitled.bas").exists'), false);
    expect('a question', await t.recovers('y'), true);
    await t.shows("'only here");
  },

  // The page left by a link and opened again by a link, then Back to the first one, and its tab closed and the page
  // opened in a new one
  async returns(t) {
    const follow = (to) => t.ide(`{ const a = document.createElement('a'); a.href = ${JSON.stringify(to)}; document.body.append(a); a.click(); } 1`).catch(() => {});
    await t.type("'left by a link");
    await t.settled();
    await t.ide("addEventListener('pageshow', (e) => { window.__persisted = e.persisted; }); 1");
    t.leaves = true;
    await follow(new URL('credits.html', t.address).href);
    await until('the other page', () => t.page.eval('location.pathname.endsWith("credits.html") && document.readyState === "complete"').catch(() => false));
    await follow(t.address);
    await until('the page', () => t.page.eval('!!window.qbrtPage').catch(() => false));
    await t.enter();
    expect('a question after a link', await t.recovers('y'), true);
    await t.shows("'left by a link");
    await t.press('End');
    await t.type(' and more');
    await t.settled();
    await t.stored();
    await t.ide('window.__second = 1');
    await t.ide('history.go(-2)').catch(() => {});
    await until('the first page', () => t.page.eval('!window.__second && !!window.qbrtPage').catch(() => false));
    const persisted = await t.ide('window.__persisted === true');
    if (!persisted) {
      await t.enter();
      expect('a question after Back', await t.recovers('y'), true);
    }
    await t.settled();
    await t.stored();
    expect('the text of the second page after Back', (await t.records()).some((r) => r.text.includes('by a link and more')), true);
    t.page.send('Page.close').catch(() => {});
    await until('the end of the tab', () => t.page.ws.readyState === 3);
    const next = new Ide();
    await next.open(t.chrome);
    expect('a question in a new tab', await next.recovers('y'), true);
    await next.shows("'left by a link");
    return 'pageshow.persisted after Back: ' + persisted;
  },

  // Each tab has its own text, and the text of one that is open is not offered in another
  async tabs(t) {
    const other = new Ide();
    await t.type("'of the first");
    await t.settled();
    await t.stored();
    await other.open(t.chrome);
    expect('a question in a second tab', await other.recovers(), false);
    await other.type("'of the second");
    await other.settled();
    await other.stored();
    for (const [tab, own] of [[t, 'first'], [other, 'second']]) {
      await tab.visit();
      expect('a question in the ' + own + ' tab', await tab.recovers('y'), true);
      const text = (await tab.lines()).join('\n');
      expect('the text of the ' + own + ' tab', /'of the (\w+)/.exec(text)?.[1], own);
    }
  },

  // What the browser's storage says is not trusted, and without it the IDE goes on
  async storage(t) {
    await t.type("'here");
    await t.settled();
    await t.stored();
    await t.records("r.path = '/home/web_user/../../app'; r.name = '../elsewhere.bas'; return true;");
    await t.visit({}, true);
    expect('a question', await t.recovers('y'), true);
    await t.shows("'here");
    await t.press('Control', 's');
    await t.shows(/< *Cancel *>/);
    await t.shows(/Path: \/home\/web_user$/);
    await t.press('Escape');
    await t.settled();
    await t.stored();
    await t.records("r.format = 'of a later version'; return true;");
    await t.visit({}, true);
    expect('a question about a text in another format', await t.recovers(), false);
    expect('the box', await t.offers(), /could not be recovered/);
    await t.ide("IDBObjectStore.prototype.put = () => { throw new DOMException('no room', 'QuotaExceededError'); }; 1");
    await t.type("'more");
    await until('the page to say so', async () => /does not let the page keep text[^]*no room/.test(await t.state()), 10000);
    await t.click('ide-button');
    await t.type(' and more');
    await t.settled();
    await t.stored();
    expect('it says so once', await t.state(), 'no program|no box|0');
    await t.works('storage that is full');
  },

  // _MESSAGEBOX of a program is a box in its frame (docs/adr/1692-*.md): the IDE gets no key of it
  async box(t) {
    const box = '(typeof qbrtPage === "object" && document.querySelector("dialog.qbrt-box[open]"))';
    const open = async () => {
      await t.run();
      await until('the box', () => t.inFrame('!!' + box).catch(() => false), 60000);
    };
    await t.type('$CONSOLE:ONLY\nPRINT "answer"; _MESSAGEBOX("Title", "Text", "yesnocancel")\nSYSTEM\n');
    await t.settled();
    await open();
    expect('its text', await t.inFrame(`[...${box}.querySelectorAll('h2, p, button')].map((e) => e.textContent).join('|')`), 'Title|Text|Yes|No|Cancel');
    await t.press('Tab');
    await t.press('Enter');
    expect('the output', await t.output(), 'answer 2 \n');
    await t.press('Enter');
    expect('the page after it', await t.state(), 'no program|no box|0');
    await t.program('$CONSOLE:ONLY\n_MESSAGEBOX "Title", "Text"\nSYSTEM\n');
    await open();
    await t.click('ide-stop');
    expect('the page after Stop with a box open', await t.state(), 'no program|no box|0');
    await t.works('Stop with a box open');
    // by the keyboard alone: a box that comes leaves the focus on Stop, and Shift+Tab goes back there
    const tab = async (held) => {
      for (const type of ['rawKeyDown', 'keyUp'])
        await t.page.key(type, 'Tab', 'Tab', held, { windowsVirtualKeyCode: 9 });
    };
    const onStop = () => t.ide('document.activeElement.id === "ide-stop"');
    await t.program('$CONSOLE:ONLY\n_DELAY 2\nDO: _MESSAGEBOX "Title", "Text": LOOP\n');
    await t.run();
    await t.ide('document.getElementById("ide-stop").focus()');
    await until('the box', () => t.inFrame('!!' + box).catch(() => false), 60000);
    await sleep(200);
    expect('the focus on Stop when a box comes', await onStop(), true);
    await tab(0);
    const onOK = () => t.inFrame('document.hasFocus() && document.activeElement.textContent === "OK"');
    await until('the focus on OK', onOK, 5000);
    // only a key that was pressed leaves the box, and nothing that the program sends takes the focus from the page
    await t.inFrame('document.activeElement.dispatchEvent(new KeyboardEvent("keydown", { key: "Tab", code: "Tab", shiftKey: true, bubbles: true, cancelable: true })); 1');
    await sleep(200);
    expect('the focus on OK after an event without a key', await onOK(), true);
    await t.ide('document.getElementById("ide-program").focus()');
    await t.inFrame('parent.postMessage({ state: "leave" }, "*"); 1');
    await sleep(200);
    expect('the focus after a message without a key', await t.ide('document.activeElement.id'), 'ide-program');
    await t.ide('document.getElementById("ide-stop").focus()');
    await tab(0);
    await until('the focus on OK again', onOK, 5000);
    await tab(8);
    await until('the focus on Stop', onStop, 5000);
    await t.page.key('keyDown', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13, text: '\r' });
    await t.page.key('keyUp', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13 });
    expect('Stop with the keyboard', await t.state(), 'no program|no box|0');
    // a box between two lines of input: Shift+Tab goes to Stop from both, and Enter held there stays out of the text
    const inLine = (what) => until('the focus on ' + what, () => t.inFrame('document.hasFocus() && document.activeElement.matches("#console input")'), 5000);
    const press = async (code, key) => {
      await t.page.key('keyDown', code, key);
      await t.page.key('keyUp', code, key);
    };
    await t.program('$CONSOLE:ONLY\nLINE INPUT "first: ", a$\n_MESSAGEBOX "Title", a$\nLINE INPUT "second: ", a$\n_MESSAGEBOX "Title", a$\n');
    await t.run();
    await consoleAsks(t, 'first: ');
    await press('KeyA', 'a');
    await tab(8);
    await until('the focus on Stop from the line', onStop, 5000);
    await tab(0);
    await inLine('the line');
    await press('Enter', 'Enter');
    await until('the box after the line', () => t.inFrame(`${box}?.querySelector('p').textContent === 'a'`), 5000);
    await tab(8);
    await until('the focus on Stop from the box', onStop, 5000);
    await tab(0);
    await until('the focus on OK again', () => t.inFrame('document.hasFocus() && document.activeElement.textContent === "OK"'), 5000);
    await press('Enter', 'Enter');
    await consoleAsks(t, 'second: ');
    await inLine('the second line');
    await press('KeyB', 'b');
    await press('Enter', 'Enter');
    await until('the second box', () => t.inFrame(`${box}?.querySelector('p').textContent === 'b'`), 5000);
    await tab(8);
    await until('the focus on Stop from the second box', onStop, 5000);
    for (let i = 0; i < 6; i++)
      await t.page.key('keyDown', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13, text: '\r', autoRepeat: i > 0 });
    await t.page.key('keyUp', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13 });
    expect('Enter held on Stop with a box open', await t.state(), 'no program|no box|0');
    await t.settled();
    await t.type("'here");
    // behind the five lines of the program, whose numbers the IDE shows
    await t.shows(/^\S*\s*6 *'here/);
  },

  // A program started by touch is heard, though its frame was never touched. A page that nobody has touched is
  // not: the browser that lets every page play would show nothing here
  async sound(t) {
    await t.bar('open');
    await until('the keyboard', () => t.ide(TOUCH + '.state === "open"'));
    await t.write('PLAY "MBL1CDEFG"\nSLEEP\n');
    await t.settled();
    await t.bar('Run');
    await until('the program', () => t.inFrame('qbrtPage.frames() > 0').catch(() => false), 120000);
    const audio = `(({ audio, audioEnd }) => [audio?.state, audio?.currentTime, audioEnd])(Module.qbrtState())`;
    const heard = async () => { const [state, now, end] = await t.inFrame(audio); return state === 'running' && now > 0.5 && end > now; };
    await until('sound that is played', heard, 10000).catch(async (e) => failures.push(e.message + ': ' + await t.inFrame(audio)));
    const other = await t.chrome.page(opt.url);
    await until('another tab', () => other.eval('document.readyState === "complete" && location.protocol === "http:"').catch(() => false));
    expect('sound in a tab that nobody has touched', await other.eval(`new Promise((done) => { const a = new AudioContext(); a.resume(); setTimeout(() => done(a.state + ' ' + a.currentTime), 1500); })`), 'suspended 0');
  },

  // Leaving the page by a way that no key handler sees asks first: what is built is only in its memory
  async leave(t) {
    await t.type('PRINT "unsaved"\n');
    await t.settled();
    t.page.reload().catch(() => {});
    await until('the question', () => t.dialogs.length > 0, 5000).catch((e) => failures.push(e.message));
    expect('the question', t.dialogs.join(), 'beforeunload');
    await t.shows(/PRINT "unsaved"/i);
  },

  // The IDE's own source (docs/adr/1929-*.md): it comes only after Load and says nothing about the person, all of it or
  // nothing; changed, it is built, and the IDE that comes out starts in the frame. Nothing of the text is printed here
  async own(t) {
    const root = '/home/web_user/qb64pe-4.5.0/source', METHODS = root + '/ide/ide_methods.bas', host = await sourceHost();
    const box = async () => (await t.state()).split('|')[1];
    const says = (what, ms = 20000) => until('the page to say ' + what, async () => what.test(await box()), ms);
    const files = () => t.ide(`(function count(path) {
      return !FS.analyzePath(path).exists ? 0 : FS.readdir(path).filter((n) => !/^\\.\\.?$/.test(n)).reduce((sum, n) => sum + (FS.isDir(FS.stat(path + '/' + n).mode) ? count(path + '/' + n) : 1), 0); })('${root}')`);
    const has = (text) => t.ide(`new TextDecoder('windows-1252').decode(FS.readFile('${METHODS}')).includes(${JSON.stringify(text)})`);
    const makes = () => t.commands('make');
    const load = async (button) => { await t.click('ide-own'); await until('the box', async () => (await t.offers()) !== '', 5000); await t.answer(button); };
    let most = 0;
    const memory = setInterval(() => { most = Math.max(most, t.browserMemory()); }, 500);
    const times = {}, time = async (name, wait) => { const start = Date.now(); await wait(); times[name] = ((Date.now() - start) / 1000).toFixed(1) + ' s'; };
    const mark = () => { const was = Math.round(most / 1048576); most = 0; return was; };
    try {
      await t.ide(`window.qbrtOwnSource = '${host.url}'; document.cookie = 'person=1'; 1`);
      await t.click('ide-own');
      await until('the box', async () => (await t.offers()) !== '', 5000);
      for (const what of [/40 files, 2\.7 MB/, /come from raw\.githubusercontent\.com/, /says nothing about you/, /a phone may not have it/, /not quite the unchanged program/])
        expect('the box says ' + what, what.test(await t.offers()), true);
      await t.answer('Close');
      expect('requests before Load', host.requests.length, 0);

      for (const [harm, said] of [['missing', /ide_methods\.bas: the server answered 404\./], ['wrong', /ide_methods\.bas is not the file of QB64-PE 4\.5\.0: its checksum differs\./], ['gone', /ide_methods\.bas: the connection failed\./]]) {
        host.harm = (name) => (name === 'ide/ide_methods.bas' ? harm : null);
        await load('Load');
        await says(said);
        expect('files after ' + harm, await files(), 0);
        await t.click('ide-button');
      }
      host.harm = (name) => (name === 'ide/ide_methods.bas' ? 'silent' : null);
      await load('Load');
      await says(/^Loading the IDE's source: 39 of 40 files$/);
      // a help page that fails meanwhile leaves the load its box with Stop, and is told after it
      wiki.mode = 'fails';
      const shell = (command) => t.ide(`Module.qbrtState().shell(${JSON.stringify(command)}, false)`);
      await shell('web-ide-wiki 0 https://wiki.example/w');
      expect('a help page during the load', await shell('curl --silent --retry 3 -o "/tmp/page.txt" "https://wiki.example/w/index.php?title=PRINT"'), 1);
      expect('the box then', [await box(), await t.ide('document.getElementById("ide-button").textContent')].join('|'), "Loading the IDE's source: 39 of 40 files|Stop");
      await t.click('ide-button');
      await says(/^The help page could not be fetched from the wiki: the server answered 500\./);
      expect('files after Stop', await files(), 0);
      await t.click('ide-button');
      expect('the page after Close', await box(), 'no box');

      host.harm = () => null;
      host.requests.length = 0;
      await time('load', async () => { await load('Load'); await until('the files', async () => await files() === 40, 60000); });
      await time('open', () => until('the IDE to open it', async () => (await t.lines()).some((l) => /qb64pe\.bas/.test(l)), 60000));
      await t.settled();
      expect('each file once', [host.requests.length, new Set(host.requests.map((r) => r.name)).size].join(), '40,40');
      expect('what the requests say', host.requests.flatMap((r) => [r.method, ...Object.keys(r.headers)]).filter((n) => n !== 'GET' && (/^[A-Z]/.test(n) || /cookie|authorization|referer/.test(n))).join(), '');
      expect('requests to elsewhere', t.requests.filter((url) => !/^(http:\/\/127\.0\.0\.1:|blob:|data:)/.test(url)).join(), '');
      expect('the page', await t.state(), 'no program|no box|0');

      // an included file as Save leaves it, and the program itself without Save
      expect('a text of the IDE', await has('= "Search": i'), true);
      await t.ide(`{ const text = FS.readFile('${METHODS}'), from = '= "Search": i', at = Array.from(text).map((c) => String.fromCharCode(c)).join('').indexOf(from);
        text.set(new TextEncoder().encode('= "Sought": i'), at); FS.writeFile('${METHODS}', text); } 1`);
      await t.type("'mine\n");
      await t.shows("'mine");
      const CHECK = /^The IDE checks the program, (first|second) time of two: (\S+), line [\d,]+$/;
      await time('until a sign of progress', async () => { await t.press('F5'); await says(CHECK, 30000); });
      await until('an included file', async () => !['qb64pe.bas', undefined].includes(CHECK.exec(await box())?.[2]), 120000);
      await time('Stop before the build', async () => { await t.click('ide-button'); await says(/^no box$/, 10000); });
      await t.shows('Stopped');
      await t.settled();
      expect('builds after Stop', (await makes()).length, 0);

      // no memory for the C compiler: the text is still there, and the next F5 builds at once
      await t.ide(`window.__reply = (m) => (m.tool === 'clang' ? { data: { text: '', files: {}, memory: 0, status: 'trap', reason: 'RangeError: WebAssembly.Memory(): out of memory' } } : null); __pause = 0; 1`);
      mark();
      let last = '', since = Date.now(), still = 0;
      await time('check', async () => {
        await t.press('F5');
        await until('the build', async () => {
          const now = await box();
          if (now !== last) {
            // a box is there half a second after F5
            still = Math.max(still, last && last !== 'no box' ? Date.now() - since : 0);
            since = Date.now();
            last = now;
          }
          return (await makes()).length;
        }, 300000);
      });
      still = Math.max(still, Date.now() - since);
      const pause = Math.round(await t.ide('__pause')), checking = mark();
      expect('the longest time without progress in the box is too long', still > 5000 ? still : 0, 0);
      await until('the end of the build', async () => (await makes()).at(-1) !== null, 120000);
      await says(/ran out of memory[^]* The IDE and your text are as they were\./);
      await t.click('ide-button');
      await t.ide('window.__reply = null; 1');
      await t.settled();
      await t.shows("'mine");

      mark();
      await t.press('F5');
      await until('the next build', async () => (await makes()).length === 2, 10000);
      await until('its end', async () => (await makes()).at(-1) !== null, 300000);
      expect('the build', (await makes()).at(-1), 0);
      const building = mark(), built = await t.ide('({ ...qbrtIde.built.ms, all: qbrtIde.times.built, parts: qbrtIde.built.parts, memory: qbrtIde.built.memory })');
      const shows = (what, ms = 60000) => until('the IDE inside to show ' + what, async () => read(await t.inFrame(SCREEN).catch(() => [])).some((l) => what.test(l)), ms);
      await time('the IDE inside', () => shows(/File +Edit +View +Sought/));
      const bar = () => t.ide('document.getElementById("ide-state").textContent');
      expect('the bar', await bar(), /^The IDE that you have built is running\./);
      await t.press('Escape');
      await t.type('FOR i = 1 TO\nPRINT 2\n');
      await shows(/ on line \d/);
      await t.press('Control', 'a');
      await t.press('Delete');
      await t.type('print 6*7\n');
      await shows(/print 6 \* 7/i);
      const inner = await runsInside(t, bar, mark);
      // one that asks for the next thing at once after each answer gets nothing by a press on Stop: two of them end it
      await t.inFrame(`{ const ask = (request) => parent.postMessage({ state: 'ask', id: ++__last, request }, '*'),
          build = () => ask({ build: '/app/a.bas', files: { '/app/a.bas': bytes('PRINT 1: DO: _LIMIT 30: LOOP') } });
        addEventListener('message', (e) => { if (e.data.program) ask({ start: e.data.program, args: [] }); else build(); });
        window.__begin = build; } 1`, true);
      const inside = () => t.ide('[qbrtIde.inside.built, qbrtIde.inside.started, document.querySelectorAll("iframe").length].join()');
      const [built0, started0] = (await inside()).split(',').map(Number);
      await t.press('End');
      await t.inFrame('__begin(); 1', true);
      await until('its program', async () => await inside() === [built0 + 1, started0 + 1, 2].join(), 30000);
      await t.click('ide-stop');
      expect('the browser counts the press on Stop', await t.ide('navigator.userActivation.isActive'), true);
      await sleep(1000);
      expect('built, started and frames after Stop', await inside(), [built0 + 1, started0 + 1, 1].join());
      expect('the bar', await bar(), /^The build was not started: /);
      await t.click('ide-stop');
      expect('the page after Stop', await t.state(), 'no program|no box|0');
      await t.shows("'mine");

      // the page goes, in Chrome as when a browser has no memory left, and the text comes back
      await t.stored();
      await until('the files to be stored', () => t.ide('Module.qbrtStorageIdle()'), 20000);
      await t.visit({}, !opt.firefox);
      // the text has 1.2 MB: the IDE is on the screen before the browser has given it back
      await until('a question about the text', () => t.recovers(), 15000).catch(async (e) => {
        const records = (await t.records()).map((r) => [r.tries, r.text.length]), locks = await t.ide('navigator.locks.query().then((l) => l.held.length)');
        failures.push(e.message + ': records ' + JSON.stringify(records) + ', locks ' + locks);
      });
      await t.recovers('y');
      await t.shows("'mine");
      await t.press('Control', 's');
      await t.settled();
      await t.ide(`window.qbrtOwnSource = '${host.url}'; 1`);
      host.requests.length = 0;
      await t.click('ide-own');
      await until('the box', async () => (await t.offers()) !== '', 5000);
      expect('the box about changed files', await t.offers(), /You have changed 2 files: ide\/ide_methods\.bas, qb64pe\.bas\./);
      await t.answer('Load the originals');
      await until('the files beside the originals', async () => await files() === 42, 60000);
      expect('what was fetched', host.requests.map((r) => r.name).sort().join(), 'ide/ide_methods.bas,qb64pe.bas');
      expect('the original', [await has('= "Search": i'), await has('= "Sought": i')].join(), 'true,false');
      await says(/ide_methods-copy1\.bas\./);
      return Object.entries(times).map(([name, s]) => name + ' ' + s).join(', ') + `, no longer than ${still} ms without progress and ${pause} ms without an answer of the page; build ` +
        `${(built.all / 1000).toFixed(1)} s (${built.parts} parts, largest tool ${Math.round(built.memory / 1048576)} MB); the browser had at most ${checking} MB before the build, ${building} MB in it; ${inner}`;
    } finally {
      clearInterval(memory);
      host.close();
    }
  },

  // Programs in the folder of the IDE's source that take in a file with the name of one of it, but not its text: such a
  // program runs with a way to the page, and gets nothing by it. One in another folder has no such way
  async lookalike(t) {
    const text = "'$INCLUDE:'ide/ide_methods.bas'\nPRINT \"no IDE in ", root = '/home/web_user/qb64pe-4.5.0/source';
    await t.ide(`for (const dir of ['${root}', '/home/web_user/other']) { FS.mkdirTree(dir + '/ide'); FS.writeFile(dir + '/ide/ide_methods.bas', "'\\n"); FS.writeFile(dir + '/mine.bas', ${JSON.stringify(text)} + dir + '"\\nDO: _LIMIT 30: LOOP\\n'); } 1`);
    for (const [dir, answers, bar] of [[root, '2', /^Run does not work in this IDE: what the page needs for it goes after line 20 of the original utilities\/build\.bas, .* Stop ends the IDE inside/], ['/home/web_user/other', '', /^The program is running$/]]) {
      await t.ide(`FS.writeFile(FS.cwd() + '/internal/temp/web-ide.open', '${dir}/mine.bas\\n'); 1`);
      await t.shows('no IDE in ' + dir);
      await t.settled();
      await t.run();
      await t.programShows('no IDE in ' + dir);
      await hears(t);
      await t.press('a');
      await asks(t, "{ build: '/app/a.bas', files: { '/app/a.bas': bytes('PRINT 1') } }");
      await sleep(1000);
      expect('answers to a program in ' + dir, (await t.inFrame('__answers', true)).map((a) => a.status).join(), answers);
      expect('the bar', await t.ide('document.getElementById("ide-state").textContent'), bar);
      expect('frames', await t.ide('document.querySelectorAll("iframe").length'), 1);
      await t.click('ide-stop');
      await t.settled();
    }
    // two places that have changed their order: nothing is built
    await t.ide(`import(new URL('web-ide/own-places.mjs', document.baseURI)).then(({ PLACES, fingerprint }) => {
      const text = ['one = 1', 'two = 2'];
      FS.writeFile('${root}/mine.bas', "'$INCLUDE:'ide/ide_methods.bas'\\n" + text.join('\\n') + '\\nPRINT "in another order"\\n');
      PLACES.splice(0, PLACES.length, ...text.toReversed().map((line, n) => ({ file: 'qb64pe.bas', line: 10 * (n + 1), lines: 1, sum: fingerprint([line]), text: '' })));
      FS.writeFile(FS.cwd() + '/internal/temp/web-ide.open', '${root}/mine.bas\\n');
      return 1; })`);
    await t.shows('in another order');
    await t.settled();
    await t.press('F5');
    await until('the reason', async () => /\|The IDE is not built: in qb64pe\.bas, the code around line 10 of the original now comes after that around line 20\./.test(await t.state()), 30000)
      .catch(async (e) => { throw new Error(e.message + ', not ' + await t.state()); });
    expect('frames', await t.ide('document.querySelectorAll("iframe").length'), 0);
  },

  // The page goes on while it builds. The bound is far above what was measured, and far below a build.
  async responsive(t) {
    await t.type('PRINT 1\n');
    await t.settled();
    await t.ide('__pause = 0; 1');
    const frames = await t.ide('qbrtPage.frames()');
    expect('the build', await t.make(), 0);
    const pause = Math.round(await t.ide('__pause'));
    expect('a pause of the page during a build that is too long', pause > 600 ? pause : 0, 0);
    return `longest pause of the page during the first build: ${pause} ms`;
  },
};
// What a program in the frame can do that has got hold of its script: say to the page what it likes, and see the answers
const hears = (t) => t.inFrame(`window.__answers = []; window.__last = 1000; window.bytes = (text) => new TextEncoder().encode(text);
  addEventListener('message', (e) => __answers.push(e.data)); 1`, true);
const asks = (t, request, id = '++__last') => t.inFrame(`parent.postMessage({ state: 'ask', id: ${id}, request: ${request} }, '*'); 1`, true);

// For the display size (docs/adr/1959-*.md): boxes as [left, top, right, bottom]
const apart = (a, b) => !a || !b || a[2] <= b[0] + 0.1 || b[2] <= a[0] + 0.1 || a[3] <= b[1] + 0.1 || b[3] <= a[1] + 0.1;
const within = (a, b) => a[0] >= b[0] - 1 && a[1] >= b[1] - 1 && a[2] <= b[2] + 1 && a[3] <= b[3] + 1;
// as wide or as high as the box, or down to the link
const fills = (a, b, link) => Math.abs(a[2] - a[0] - b[2] + b[0]) < 1.1 || Math.abs(a[3] - a[1] - b[3] + b[1]) < 1.1 || !!link && Math.abs(a[3] - link[1]) < 1.1;
// or as many whole characters as it has room for
const grown = (a, b, link) => { const w = b[2] - b[0] - (a[2] - a[0]), h = Math.min(b[3], link?.[1] ?? b[3]) - b[1] - (a[3] - a[1]); return w > -1 && w < 8 && h > -1 && h < 16; };
const sizesOf = (t) => t.ide(`(() => { const at = (id) => document.getElementById(id), box = (e) => { const r = e?.getBoundingClientRect(); return r?.width && getComputedStyle(e).visibility !== 'hidden' ? [r.left, r.top, r.right, r.bottom] : null; };
  const all = [...document.querySelectorAll('.qbrt-size button')], frame = box(document.querySelector('iframe')), s = Module.qbrtState();
  return { buttons: all.map(box).filter(Boolean), pressed: all.map((b) => b.getAttribute('aria-pressed')).join(), place: document.querySelector('.qbrt-size')?.parentNode.id ?? '', stage: box(s.stage), canvas: box(s.canvas), w: s.w, h: s.h, link: box(at('credits')),
    others: ['ide-open', 'ide-download', 'ide-own'].map((id) => box(at(id))), frame, stop: box(at('ide-stop')), inner: [innerWidth, innerHeight],
    whole: document.fullscreenElement === document.documentElement ? 'page' : document.fullscreenElement ? 'other' : '', seen: document.elementFromPoint(innerWidth / 2, innerHeight / 2)?.tagName }; })()`);
const FRAME = `(() => { const box = (e) => { const r = e.getBoundingClientRect(); return [r.left, r.top, r.right, r.bottom]; }, { canvas, stage, w } = Module.qbrtState();
  return { canvas: box(canvas), stage: box(stage), scale: canvas.getBoundingClientRect().width * devicePixelRatio / w, buttons: document.querySelectorAll('.qbrt-size').length }; })()`;

// The IDE in the frame builds and runs programs (docs/adr/1930-*.md). Leaves it on the screen; gives the figures
async function runsInside(t, bar, mark) {
  const IDE = /^The IDE that you have built is running\. Stop ends the IDE inside, with all that you typed in it\.$/, RUNS = /^The program of the IDE inside is running\. Stop ends only this program\.$/;
  const state = () => t.ide('({ ...qbrtIde.inside, frames: document.querySelectorAll("iframe").length })');
  const screen = async (below) => read(await t.inFrame(SCREEN, below).catch(() => []));
  const says = (what, ms = 20000) => until('the bar to say ' + what, async () => what.test(await bar()), ms).catch(async (e) => { throw new Error(e.message + ', not ' + await bar()); });
  const ide = (what) => until('the IDE inside to show ' + what, async () => (await screen(true)).some((l) => what.test(l)), 20000)
    .catch(async (e) => { throw new Error(e.message + '; the focus is at ' + await t.ide('document.activeElement?.id || document.activeElement?.tagName') + ', the bar: ' + await bar()); });
  const program = async (what) => { await until('two frames', async () => (await state()).frames === 2, 30000); await until('the program inside to show ' + what, async () => (await screen(false)).some((l) => what.test(l)), 15000); };
  const back = async () => { await until('one frame', async () => (await state()).frames === 1, 5000); await says(IDE, 5000); };
  const write = async (text) => { await t.press('Control', 'a'); await t.press('Delete'); await t.type(text); };
  // every file of the outer IDE and its content
  const outer = () => t.ide(`(async () => { const all = [];
    for (const todo = ['/home/web_user', FS.cwd()]; todo.length;) {
      const path = todo.pop();
      if (FS.isDir(FS.stat(path).mode))
        todo.push(...FS.readdir(path).filter((n) => !/^\\.\\.?$/.test(n)).map((n) => path + '/' + n));
      else
        all.push(path + ' ' + Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', FS.readFile(path))), (b) => b.toString(16)).join(''));
    }
    return all.sort(); })()`);
  await t.ide(`FS.writeFile('/app/untitled.bas', 'outer'); FS.writeFile('/app/untitled', 'outer'); 1`);
  const before = await outer(), mb = (n) => n + ' MB';
  expect('what Stop ends, with the IDE inside', await bar(), IDE);

  // a program, its frame, and Stop
  await write('PRINT "inside"; 6 * 7\nDO: _LIMIT 30: LOOP\n');
  await t.press('F5');
  await program(/^inside 42/);
  expect('what Stop ends, with a program of it', await bar(), RUNS);
  // the display size is that of the program; the IDE fills its frame anyway (docs/adr/1959-*.md, 1701-*.md)
  for (const wide of [true, false]) {
    const [l, u, r, b] = (await sizesOf(t)).buttons[0];
    await t.page.mouse('mousePressed', (l + r) / 2, (u + b) / 2, 'left');
    await t.page.mouse('mouseReleased', (l + r) / 2, (u + b) / 2, 'left');
    await sleep(300);
    for (const below of [false, true]) {
      const f = await t.inFrame(FRAME, below);
      expect(`${below ? 'the IDE' : 'the program'} inside fills its frame`, [(below ? grown : fills)(f.canvas, f.stage), f.buttons].join(), (below || wide) + ',0');
    }
  }
  for (const below of [false, true])
    for (const [what, js] of [['the page', 'parent.document.title'], ['the other frame', `parent.frames[${below ? 1 : 0}].document.title`], ['storage', 'localStorage.length'], ['cookies', 'document.cookie'], ['databases', 'indexedDB.open("x")'], ['leaving the page', 'top.location = "about:blank"'], ['sending the other frame away', `parent.frames[${below ? 1 : 0}].location = "about:blank"`]])
      expect(what + ', from the ' + (below ? 'IDE' : 'program') + ' inside', await t.inFrame(`(() => { try { ${js}; return 'reached'; } catch (e) { return e.name; } })()`, below), 'SecurityError');
  expect('the origins', [await t.inFrame('self.origin'), await t.inFrame('self.origin', true)].join(), 'null,null');
  await t.click('ide-stop');
  await back();
  await t.type("'after stop\n");
  await ide(/'after stop/);

  // a double click on Stop, over a program and in a build, leaves the IDE inside with its text
  const twice = async () => { await t.click('ide-stop'); await t.click('ide-stop'); await sleep(300); await back(); };
  await write('PRINT "twice"\nDO: _LIMIT 30: LOOP\n');
  await t.press('F5');
  await program(/^twice/);
  await twice();
  await t.ide('window.__reply = (m) => (m.tool === "clang" ? { data: null } : null); 1');
  await t.type("'once more\n");
  await ide(/'once more/);
  await t.press('F5');
  await says(/^The IDE inside builds your program: Compiling\. Stop ends only the build\.$/);
  await twice();
  await t.ide('window.__reply = null; 1');
  await ide(/PRINT "twice"/i);

  // a loop that lets nothing in by itself
  await write('PRINT "loops"\nDO: LOOP\n');
  await t.press('F5');
  await program(/^loops/);
  await t.click('ide-stop');
  await back();

  // a program that ends by itself is left with a key, which is not for the IDE inside
  await write('$CONSOLE:ONLY\nPRINT "ends"\nSYSTEM\n');
  await t.press('F5');
  await says(/^The program ended\. Press a key to go back to the IDE inside\.$/);
  expect('its output', await t.inFrame('qbrtPage.output'), 'ends\n');
  await t.press('q');
  await back();
  await t.type("'after it\n");
  await ide(/'after it/);
  expect('a line with the key', (await screen(true)).some((l) => /q'after it/.test(l)), false);

  // an error that only qbooster finds, with its line
  await refuse(t);
  await write('$CONSOLE:ONLY\nPRINT 1\nrefused$ = "a"\nPRINT 2\nSYSTEM\n');
  await t.press('F5');
  await ide(/^ Invalid variable name on line 3\b/);
  expect('the bar', await bar(), IDE);
  await t.ide('window.__alter = null; 1');

  // a file that the IDE inside has
  await t.inFrame(`{ const dir = new TextDecoder().decode(FS.readFile('/app/internal/temp/web-ide.txt')).split(/\\r?\\n/)[1]; FS.mkdirTree(dir); FS.writeFile(dir + '/more.bi', 'PRINT "from the file inside"\\n'); } 1`, true);
  await write("'$include:'more.bi'\nDO: _LIMIT 30: LOOP\n");
  await t.press('F5');
  await program(/^from the file inside/);
  await t.click('ide-stop');
  await back();

  // Stop during a build, and no memory for it: F5 builds again without a change
  const silent = (reply) => t.ide(`window.__reply = (m) => (m.tool === 'clang' ? ${JSON.stringify(reply)} : null); 1`);
  await silent({ data: null });
  await write('PRINT "again"\nDO: _LIMIT 30: LOOP\n');
  await t.press('F5');
  await says(/^The IDE inside builds your program: Compiling\. Stop ends only the build\.$/);
  await t.press('F5');
  await t.click('ide-stop');
  await back();
  await silent({ data: { text: '', files: {}, memory: 0, status: 'trap', reason: 'RangeError: WebAssembly.Memory(): out of memory' } });
  await sleep(500);
  await t.press('F5');
  await says(/ran out of memory.* Stop ends the IDE inside/);
  await t.ide('window.__reply = null; 1');

  // a build that comes too long after the last key
  const { built } = await state();
  await t.ide("Object.defineProperty(navigator.userActivation, 'isActive', { configurable: true, get: () => false }); 1");
  await sleep(500);
  await t.press('F5');
  await says(/^The build was not started: .* Press F5 once more, and it starts at once\. Stop ends the IDE inside/);
  expect('programs built', (await state()).built, built);
  await t.ide('delete navigator.userActivation.isActive; 1');
  await sleep(500);
  await t.press('F5');
  await program(/^again/);
  await t.click('ide-stop');
  await back();

  // how long a key counts; Escape never does, in any browser
  await t.press('End');
  const pressed = Date.now();
  await until('the end of the time that a key counts', async () => !await t.ide('navigator.userActivation.isActive'), 30000);
  const counts = ((Date.now() - pressed) / 1000).toFixed(1);

  // what only looks like the IDE can say the same: nothing without a key, and nothing but the two requests
  await hears(t);
  const GOOD = "{ build: '/app/a.bas', files: { '/app/a.bas': bytes('PRINT 1: _DELAY .3: SYSTEM') } }", answers = () => t.inFrame('__answers', true);
  await asks(t, GOOD);
  await until('an answer', async () => (await answers()).length === 1, 5000);
  expect('a build without a key', (await answers()).map((a) => [a.status, a.again]).join(), '2,true');
  await t.press('End');
  for (const bad of ['null', '1', "{ build: 1, files: {} }", "{ build: '/app/a.bas' }", "{ build: '/app/a.bas', files: {} }", "{ build: '/app/a.bas', files: { '/app/a.bas': 'PRINT 1' } }", "{ build: 'a.bas', files: { 'a.bas': bytes('') } }",
    "{ build: '/app/../a.bas', files: { '/app/../a.bas': bytes('') } }", "{ build: '', files: { '/app/a.bas': bytes('') } }", "{ start: '1', args: [] }", '{ start: 1 }', '{ start: 1, args: [1] }', '{ start: 1.5, args: [] }'])
    await asks(t, bad);
  await asks(t, GOOD, "'x'");
  await asks(t, '{ start: 9999, args: [] }');
  await until('an answer', async () => (await answers()).length > 1, 5000);
  await sleep(300);
  expect('answers to what is no request, and to a program that is not there', (await answers()).slice(1).map((a) => a.status).join(), '-1');
  await asks(t, "{ build: '/app/a.bas', files: Object.fromEntries(Array.from({ length: 65 }, (_, n) => ['/app/' + (n ? n : 'a') + '.bas', bytes('')])) }");
  await says(/^This program is too large for the IDE inside: at most 64 files and 4 MB together\./);
  await asks(t, "{ build: '/app/b.bas', files: { '/app/b.bas': bytes(''), '/app/x/ide/IDE_methods.bas': bytes('') } }");
  await says(/^An IDE inside the IDE inside is not built\. Build it in the outer IDE\. Stop ends the IDE inside/);
  await asks(t, "{ start: 1, args: Array(101).fill('') }");
  await says(/^The program was not started: it can have at most 100 arguments, each of at most 10000 characters\. Stop ends the IDE inside/);
  expect('programs built', (await state()).built, built + 1);
  await t.press('End');
  const had = (await answers()).length;
  await asks(t, GOOD);
  await asks(t, GOOD);
  await until('the answer', async () => (await answers()).length > had, 30000);
  await sleep(500);
  expect('answers to two at once', (await answers()).slice(had).map((a) => a.status).join(), '0');
  expect('programs built', (await state()).built, built + 2);
  const number = (await answers()).at(-1).program;
  // one key, one build, though the browser still counts it
  expect('the browser counts the key', await t.ide('navigator.userActivation.isActive'), true);
  await asks(t, GOOD);
  await says(/^The build was not started: .* Press F5 once more/);
  await until('the answer', async () => (await answers()).length > had + 1, 5000);
  expect('programs built with one key', (await state()).built, built + 2);
  await until('no key that counts', async () => !await t.ide('navigator.userActivation.isActive'), 30000);
  await asks(t, `{ start: ${number}, args: [] }`);
  await until('its end', async () => (await answers()).length > had + 2, 15000);
  await back();
  await until('no key that counts', async () => !await t.ide('navigator.userActivation.isActive'), 30000);
  await asks(t, `{ start: ${number}, args: [] }`);
  await says(/^The program was not started: .* Press F5 once more/);

  // twenty programs in a row, each another one
  const memory = [], start = Date.now(), series = await state();
  const now = async () => { await sleep(1000); memory.push(Math.round(t.browserMemory() / 1048576)); };
  mark();
  await now();
  for (let n = 1; n <= 20; n++) {
    await write(`PRINT "run"; ${n}\n_DELAY .3\nSYSTEM\n`);
    await t.press('F5');
    await until('program ' + n + ' and its end', async () => { const s = await state(); return s.started === series.started + n && s.frames === 1; }, 30000);
    await now();
  }
  const most = mark(), took = ((Date.now() - start) / 20000 - 1).toFixed(1);
  expect('the outer files afterwards', (await outer()).join('\n') === before.join('\n'), true);
  return `a key counts for ${counts} s; 20 programs inside, ${took} s each, at most ${mb(most)}, before the first and after each: ${memory.join(' ')} MB`;
}
const INCLUDING = { '/app/dossié/main.bas': "$CONSOLE:ONLY\n'$INCLUDE:'more/first.bi'\nSYSTEM\n", '/app/dossié/more/first.bi': "'$INCLUDE:'last.bi'\n", '/app/dossié/more/last.bi': 'PRINT "from the included file"\n' };
const opened = {
  grid: [{ '/app/grid.bas': `'line 1 ${'-'.repeat(130)} the end of line 1\n` + Array.from({ length: 70 }, (_, n) => `'line ${n + 2}\n`).join('') }, '/app/grid.bas', '', { plain: true }],
  answers: [{ '/app/resize.bas': readFileSync('runtime/tests/browser/resize.bas', 'latin1') }, '/app/resize.bas'],
  file: [{ '/app/strings.bas': readFileSync('conformance/strings.bas', 'latin1') }, '/app/strings.bas'],
  include: [INCLUDING, '/app/dossié/main.bas'],
  unsaved: [{ '/app/dossié/main.bas': 'PRINT "disk"\n' }, '/app/dossié/main.bas'],
  stopkeys: [{ '/app/main.bas': "'\n'$INCLUDE:'large.bi'\nSYSTEM\n", '/app/large.bi': 'x = x + 1\n'.repeat(30000) }, '/app/main.bas'],
  hidden: [{ '/app/hidden.bas': "'line 1\n'line 2 \n$CONSOLE:ONLY\n" + 'x = x + 1\n'.repeat(30000) + 'PRINT "built"\nSYSTEM\n' }, '/app/hidden.bas', '', { silent: true }],
  unsavedlarge: [{ '/app/large.bas': Array.from({ length: 20000 }, (_, n) => `'line ${n + 1} of a program that is longer than most\n`).join('') }, '/app/large.bas'],
  link: [{ '/app/strings.bas': readFileSync('conformance/strings.bas', 'latin1') }, '', '&args=/app/strings.bas'],
  phone: [{}, '', '', { phone: true }],
  phoneagain: [{}, '', '', { phone: true }],
  phoneasks: [{}, '', '', { phone: true }],
  phonebox: [{}, '', '', { phone: true }],
  phoneclose: [{}, '', '', { phone: true }],
  phonedevice: [{}, '', '', { phone: true }],
  phonehelp: [{}, '', '', { phone: true }],
  phonemoves: [{}, '', '', { phone: true }],
  phonemenu: [{}, '', '', { phone: true }],
  phonesaved: [{}, '', '', { phone: true }],
  phonesize: [{}, '', '', { phone: true }],
  sound: [{}, '', '', { phone: true }],
};

let failed = 0;
for (const name of names.length ? names : Object.keys(checks).filter((n) => n !== 'site')) {
  if (!checks[name]) {
    console.error('web-ide-test: no check ' + name);
    process.exit(2);
  }
  const start = Date.now();
  let browser, tab, note = '';
  Object.assign(wiki, { mode: 'answers', got: [] });
  failures = [];
  try {
    browser = await (opt.firefox ? Firefox.launch(opt.firefox, { touch: !!opened[name]?.[3]?.phone, throttled: name === 'hidden' }) : Browser.launch(opt.chrome, { throttled: name === 'hidden' }));
    tab = new Ide();
    await tab.open(browser, ...(opened[name] ?? []));
    // a page that hangs answers nothing
    const limit = name === 'own' ? 600 : 240, late = sleep(limit * 1000).then(() => { throw new Error(`no result after ${limit} s`); });
    late.catch(() => {});
    note = await Promise.race([checks[name](tab), late]) ?? '';
  } catch (e) {
    failures.push(e.stack);
  }
  if (failures.length && opt.show && tab)
    console.log(await Promise.race([Promise.all([tab.lines().then((l) => l.join('\n')), tab.state()]), sleep(5000)]).then((l) => l?.join('\n'), String));
  await browser?.close();
  console.log(`web-ide-test ${name}: ${failures.length ? 'FAIL' : 'ok'} (${((Date.now() - start) / 1000).toFixed(1)} s)${note && ': ' + note}`);
  if (failures.length) {
    failed++;
    for (const f of failures)
      console.log('  ' + f);
    // what the page printed can quote the IDE's source
    for (const l of name === 'own' ? [] : (tab?.log ?? []).slice(-10))
      console.log('  log: ' + l.slice(0, 300));
  }
}
console.log(`web-ide-test: ${failed ? failed + ' failed' : 'all passed'}`);
process.exit(failed ? 1 : 0);
