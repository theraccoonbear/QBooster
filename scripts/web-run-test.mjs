// The checks of the page that compiles and runs BASIC (scripts/web-run.sh, docs/adr/1731-*.md), in
// headless Chrome. Called by scripts/web-run-test.sh. Three of them, boxfield, capitals and editing, in
// Firefox too (docs/adr/1811-*.md): scripts/web-firefox-test.sh.
//
// usage: node scripts/web-run-test.mjs --chrome BIN|--firefox BIN --url URL [--shots DIR] [--compiler own] [--files DIR] [NAME...]
//   URL serves the page, built with the interim compiler or with our own (scripts/web-run.sh --compiler);
//   NAME: only these checks (default: all but packed, which is for a page changed by scripts/web-pack.mjs and
//   takes --files, the directory it moved the files to). --shots gets a screenshot of the graphics program.
// Prints one line per check, and at the end the times of the first check; exits 0 when all pass.
import { createHash } from 'node:crypto';
import { readFileSync, renameSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { gunzipSync, gzipSync } from 'node:zlib';
import { Browser as Firefox } from './web-bidi.mjs';
import { Browser, sleep, until } from './web-cdp.mjs';
import { outputs } from './web-test-sound.mjs';
import { Faults, KINDS } from './web-faults.mjs';
import { VIEW } from './web-test-keyboard.mjs';

const opt = {}, names = [];
for (let i = 2; i < process.argv.length; i++) {
  if (process.argv[i].startsWith('--'))
    opt[process.argv[i].slice(2)] = process.argv[++i];
  else
    names.push(process.argv[i]);
}
if (!opt.chrome === !opt.firefox || !opt.url || (opt.firefox && !names.length)) {
  console.error('usage: web-run-test.mjs --chrome BIN|--firefox BIN --url URL [--shots DIR] [NAME...] (Firefox: the names of the checks)');
  process.exit(2);
}

// Runs in the page before its scripts. __runs: the tool of each run a worker is given, for clang with
// the name of its input; __alter(message) can change one. __busy(): the workers that were given a run and
// neither answered it nor were terminated; __alive(): all that were not terminated.
const WATCH = `window.__runs = [];
  { const busy = new Set(), alive = new Set(), post = Worker.prototype.postMessage, terminate = Worker.prototype.terminate;
    window.__busy = () => busy.size;
    window.__alive = () => alive.size;
    // the first listener, so that an answer counts before the page's own code sees it
    window.Worker = class extends Worker {
      constructor(...args) {
        super(...args);
        alive.add(this);
        this.addEventListener('message', () => busy.delete(this));
      }
    };
    Worker.prototype.terminate = function () {
      busy.delete(this);
      alive.delete(this);
      return terminate.call(this);
    };
    Worker.prototype.postMessage = function (m, ...rest) {
      if (m.tool) {
        busy.add(this);
        __runs.push(m.tool + (m.tool === 'clang' ? ' ' + m.args.at(-1).replace(/.*\\//, '') : ''));
        window.__alter?.(m);
      }
      return post.call(this, m, ...rest);
    };
  }`;

let failures = [];
const expect = (what, got, want) => {
  const ok = want instanceof RegExp ? want.test(got) : want === got;
  if (!ok)
    failures.push(`${what}: got ${JSON.stringify(got)?.slice(0, 600)}, expected ${want instanceof RegExp ? want : JSON.stringify(want)}`);
  return ok;
};

// A tab with the page
class Tab {
  static async open(browser, init = '', url = opt.url) {
    const t = new Tab();
    t.browser = browser;
    t.frames = [];
    t.log = [];
    browser.log = (line) => t.log.push(line);
    t.page = await browser.page(url, WATCH + init);
    t.page.on((m) => {
      if (m.method === 'Runtime.executionContextCreated')
        t.frames.push({ id: m.params.context.id, frame: m.params.context.auxData.frameId });
    });
    await until('the page', () => t.page.eval('!!window.qbrtRun?.builder && document.readyState === "complete"').catch(() => false));
    return t;
  }

  state() {
    return this.page.eval('({ state: qbrtRun.state, error: qbrtRun.error, code: qbrtRun.exitCode, times: qbrtRun.times, built: qbrtRun.built, status: document.getElementById("status").textContent, message: document.getElementById("error").hidden ? "" : document.getElementById("error").textContent, frames: document.querySelectorAll("iframe").length, run: !document.getElementById("run").disabled, stop: !document.getElementById("stop").disabled })');
  }

  async click(id) {
    const [x, y] = await this.page.eval(`(() => { const r = document.getElementById("${id}").getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
    await this.page.mouse('mousePressed', x, y, 'left');
    await this.page.mouse('mouseReleased', x, y, 'left');
  }

  // types a program over the one in the editor, or puts a long one there, and presses Run
  async start(source) {
    if (source.length > 5000) {
      await this.page.eval(`document.getElementById("source").value = ${JSON.stringify(source)}; 1`);
      return this.click('run');
    }
    await this.page.eval('document.getElementById("source").select()');
    await this.click('source');
    await this.page.key('keyDown', 'KeyA', 'a', 2, { commands: ['selectAll'] });
    await this.page.key('keyUp', 'KeyA', 'a', 2);
    await this.page.insertText(source);
    expect('the editor\'s text', await this.page.eval('document.getElementById("source").value'), source);
    await this.click('run');
  }

  async wait(...states) {
    await until(`the state ${states.join(' or ')} (it is ${JSON.stringify(await this.state()).slice(0, 700)})`,
      () => this.page.eval(`${JSON.stringify(states)}.includes(qbrtRun.state)`), 120000);
    return this.state();
  }

  async run(source) {
    await this.start(source);
    return this.wait('ended', 'error');
  }

  // an expression in the program's frame
  async inFrame(expression) {
    return this.page.frame(expression);
  }

  output() {
    return this.inFrame('qbrtPage.output');
  }

  async works(after) {
    const s = await this.run('$CONSOLE:ONLY\nPRINT "again"; 6 * 7\nSYSTEM\n');
    expect('a run after ' + after, s.state + ' ' + s.message, 'ended ');
    if (s.state === 'ended')
      expect('its output', await this.output(), 'again 42 \n');
  }

  // For a Chrome with little memory, which is too little for the program itself
  builds() {
    return this.page.eval('qbrtRun.builder.build("a.bas", { "a.bas": "PRINT 1" }).then(() => "built", (e) => e.kind + ": " + e.message + e.text)');
  }

  // answers requests for a URL that ends with a name: with a status, or with other bytes
  async answer(name, responseCode, change) {
    await this.page.send('Fetch.enable', { patterns: [{ urlPattern: '*' + name, requestStage: 'Response' }] });
    this.page.on(async (m) => {
      if (m.method !== 'Fetch.requestPaused')
        return;
      const { requestId, responseHeaders } = m.params;
      if (!change)
        return this.page.send('Fetch.fulfillRequest', { requestId, responseCode, body: '' });
      const { body } = await this.page.send('Fetch.getResponseBody', { requestId });
      return this.page.send('Fetch.fulfillRequest', { requestId, responseCode, responseHeaders: responseHeaders.filter((h) => !/^content-length$/i.test(h.name)), body: change(Buffer.from(body, 'base64')).toString('base64') });
    });
  }
}

// A program that qbooster writes in parts (docs/adr/1309-*.md): about 40 lines of C for each line here
const PARTS = (changed = 'x = 0', field = 'LONG') => {
  let s = `$CONSOLE:ONLY\nDEFLNG A-Z\nTYPE pair\n  one AS ${field}\n  two AS LONG\nEND TYPE\nDIM SHARED a(100), both AS pair\n`;
  for (let i = 0; i < 400; i++)
    s += `CALL p${i}\n`;
  s += 'PRINT a(1); a(7); both.one; both.two\nSYSTEM\n';
  for (let i = 0; i < 400; i++) {
    s += `SUB p${i}\n`;
    for (let k = 0; k < 12; k++)
      s += `FOR i = ${k} TO 50: a(i) = (a(i) * 3 + a(i + ${k}) + ${i}) MOD 1009: NEXT\n`;
    s += `${i === 200 ? changed : 'x = 0'}\n${i % 90 === 0 ? 'both.one = both.one + 1.5: both.two = both.two + 1\n' : ''}END SUB\n`;
  }
  return s;
};
const main = 'program.bas';
// Programs that print for ever (docs/adr/1842-*.md)
const ENDLESS = [['PRINT', '$CONSOLE:ONLY\nDO\nPRINT "again"\nLOOP\n'], ['PRINT;', '$CONSOLE:ONLY\nDO\nPRINT "again";\nLOOP\n']];

// A console program that asks (docs/adr/1830-*.md), and what it wrote once it was answered with a name
const ASKS = '$CONSOLE:ONLY\nINPUT "Name"; n$\nPRINT "Hello, "; n$\nEND\n';
const ASKED = (name) => `Name? Hello, ${name}\n\nPress enter to continue\n`;
// a box takes a press only once it has been in sight for 300 ms (docs/adr/1692-*.md)
const takesPresses = (t) => t.inFrame('new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(() => setTimeout(done, 330, true))))');

// it waits for a line now, behind this text
const asks = (t, text) => until('a question after ' + text, () => t.inFrame(`typeof qbrtPage === "object" && qbrtPage.asks() && document.getElementById("console").textContent.endsWith(${JSON.stringify(text)})`).catch(() => false), 60000)
  .catch(async (e) => { throw new Error(e.message + ': ' + await t.inFrame('JSON.stringify([qbrtPage.phase, qbrtPage.exitCode, document.getElementById("console").textContent])').catch(String)); });

// C that Clang needs minutes for in little memory, however fast it is built: the time of the analysis for
// this warning grows with the square of the loops (#774; natively 1,000 take 2 s, 2,000 take 8 s)
const SLOW = '#pragma clang diagnostic warning "-Wuninitialized"\nvoid slow(int x, int *p) {\n' + 'for (;;) { x++; if (x > 3) break; { int q = x; p[1] += q; } }\n'.repeat(10000) + '}\n';
const MANY = Array.from({ length: 100000 }, (_, i) => `int extra${i}(int a) { return a * ${i}; }`).join('\n');
// The two steps of a second compile (build.mjs): an argument that only this step has, its input, and the tools
// that have run when it runs. insteadOf() puts C in the place of a step's input.
const STEPS = [['-emit-llvm', 'program.c', 'qbooster,clang program.c,clang program.c'],
  ['-disable-llvm-passes', 'program.bc', 'qbooster,clang program.c,clang program.c,clang program.bc']];
const insteadOf = ([arg, input], c) => `__runs.length = 0; window.__alter = (m) => {
  if (m.tool === 'clang' && m.args.includes('${arg}')) {
    m.files['/w/${input}'] = new TextEncoder().encode(${JSON.stringify(c)});
    m.args.splice(-1, 0, '-x', 'c');
  } }; 1`;

// By touch: a tap at a place, the box of an element of the page and of the program's frame, and a key of the bar there
const touching = (t) => {
  const tap = async (x, y) => {
    await t.page.finger('start', 1, x, y);
    await t.page.finger('end', 1);
  };
  const box = (id) => t.page.eval(`(({ left, top, right, bottom }) => [left, top, right, bottom])((${id}).getBoundingClientRect())`);
  const frame = () => box('document.querySelector("iframe")');
  const key = async (name) => {
    await until('the controls at the lower edge of the frame', () => t.inFrame('(({ touch }) => { const r = Object.values(touch.rects()); return Math.abs(Math.max(...r.map((k) => k.y + k.h)) - innerHeight) < 8; })(Module.qbrtState())'), 5000);
    const [left, top] = await frame(), r = await t.inFrame('Module.qbrtState().touch.rects()');
    await tap(left + r[name].x + r[name].w / 2, top + r[name].y + r[name].h / 2);
  };
  return { tap, box, frame, key };
};

const checks = {
  // A console program, twice, and one with an exit status; the first is a conformance case, whose
  // expected output qb64pe gave and a normal build gives.
  async console(t) {
    const cold = await t.run('$CONSOLE:ONLY\nPRINT "Hello from BASIC"\nSYSTEM\n');
    expect('hello', [cold.state, cold.error, cold.code, cold.message, cold.status].join('|'), 'ended||0||The program ended');
    expect('its output', await t.output(), 'Hello from BASIC\n');
    expect('its tools', (await t.page.eval('__runs')).join(), 'qbooster,clang program.c,wasm-ld');
    const warm = await t.run('$CONSOLE:ONLY\nPRINT "Hello from BASIC"; 2\nSYSTEM\n');
    expect('the output of the second run', await t.output(), 'Hello from BASIC 2 \n');
    const again = await t.run('$CONSOLE:ONLY\nPRINT "Hello from BASIC"; 2\nSYSTEM\n');
    expect('parts compiled for the same program', again.built.compiled.length, 0);
    expect('the output of the third run', await t.output(), 'Hello from BASIC 2 \n');
    const s = await t.run(readFileSync('conformance/strings.bas', 'utf8'));
    expect('conformance/strings.bas', s.state, 'ended');
    expect('its output', await t.output(), readFileSync('conformance/expected/strings.txt', 'utf8'));
    const code = await t.run('$CONSOLE:ONLY\nPRINT "x"\nSYSTEM 3\n');
    expect('SYSTEM 3', code.code + ' ' + code.status, '3 The program ended with status 3');
    const ms = (s) => `${Math.round(s.times.output)} ms (${Object.entries(s.built.ms).map(([k, v]) => k + ' ' + Math.round(v)).join(', ')})`;
    return `first output after Run: cold ${ms(cold)}; a changed program ${ms(warm)}; unchanged ${ms(again)}`;
  },

  async graphics(t) {
    await t.start('SCREEN 13\nLINE (0, 0)-(159, 199), 4, BF\nLINE (160, 0)-(319, 199), 2, BF\nDO: _LIMIT 30: LOOP\n');
    await t.wait('running', 'error');
    await until('drawn pixels', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.frames() > 2'));
    const px = await t.inFrame(`(() => { const c = document.getElementById('canvas'), g = c.getContext('2d');
      return [c.width, c.height, ...[[80, 100], [240, 100]].map(([x, y]) => [...g.getImageData(x * c.width / 320, y * c.height / 200, 1, 1).data].join())].join(' '); })()`);
    expect('the canvas and a pixel of each half', px, '320 200 170,0,0,255 0,170,0,255');
    const shot = await t.page.send('Page.captureScreenshot', { format: 'png' });
    if (opt.shots)
      writeFileSync(join(opt.shots, 'web-run.png'), Buffer.from(shot.data, 'base64'));
    // and on the page itself, where the frame shows it
    const seen = await t.page.eval(`new Promise((done) => { const im = new Image(); im.onload = () => {
      const r = document.querySelector('iframe').getBoundingClientRect(), c = document.createElement('canvas'); c.width = im.width; c.height = im.height;
      const g = c.getContext('2d'); g.drawImage(im, 0, 0);
      done([-40, 40].map((dx) => [...g.getImageData(r.x + r.width / 2 + dx, r.y + r.height / 2, 1, 1).data].join()).join(' ')); };
      im.src = 'data:image/png;base64,${shot.data}'; })`);
    expect('the two halves on the page', seen, '170,0,0,255 0,170,0,255');
    expect('the sound output after a click on Run', await t.inFrame('Module.qbrtState().audio?.state ?? "none"'), /^(running|none)$/);
  },

  // Keys go to the program without a click on it, and the editor does not get them.
  async keyboard(t) {
    const source = 'SCREEN 13\nLINE (0, 0)-(319, 199), 4, BF\nDO: _LIMIT 60: LOOP UNTIL INKEY$ = "g"\nLINE (0, 0)-(319, 199), 2, BF\nDO: _LIMIT 60: LOOP UNTIL INKEY$ = CHR$(27)\nSYSTEM\n';
    await t.start(source);
    await t.wait('running', 'error');
    const pixel = () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.frames() ? [...document.getElementById("canvas").getContext("2d").getImageData(9, 9, 1, 1).data].join() : ""');
    await until('red', async () => await pixel() === '170,0,0,255');
    await t.page.key('keyDown', 'KeyG', 'g');
    await t.page.key('keyUp', 'KeyG', 'g');
    await until('green after the key G', async () => await pixel() === '0,170,0,255');
    await t.page.key('keyDown', 'Escape', 'Escape');
    await t.page.key('keyUp', 'Escape', 'Escape');
    expect('after Escape', (await t.wait('ended', 'error')).state, 'ended');
    expect('the editor', await t.page.eval('document.getElementById("source").value'), source);
    expect('the focus after the end', await t.page.eval('document.activeElement.id'), 'run');
  },

  // _MESSAGEBOX is a box in the program's frame (docs/adr/1692-*.md), where the browser's own are blocked
  async box(t) {
    const source = '$CONSOLE\nSCREEN 13\nn = _MESSAGEBOX("<b>Title</b>", "Line 1" + CHR$(10) + "Line 2", "yesnocancel", "question")\n_DEST _CONSOLE\nPRINT "answer"; n\nSYSTEM\n';
    const box = '(typeof qbrtPage === "object" && document.querySelector("dialog.qbrt-box[open]"))';
    const open = async () => {
      await t.start(source);
      await t.wait('running', 'error');
      await until('the box', () => t.inFrame('!!' + box).catch(() => false));
    };
    await open();
    expect('its text', await t.inFrame(`[...${box}.querySelectorAll('h2, p, button')].map((e) => e.textContent).join('|')`), '<b>Title</b>|Line 1\nLine 2|Yes|No|Cancel');
    expect('confirm() in the frame', await t.inFrame('confirm("x")'), false);
    const at = await t.inFrame(`((r) => [r.x + r.width / 2, r.y + r.height / 2])(${box}.querySelectorAll('button')[1].getBoundingClientRect())`);
    const frame = await t.page.eval('((r) => [r.x, r.y])(document.querySelector("iframe").getBoundingClientRect())');
    if (opt.shots)
      writeFileSync(join(opt.shots, 'web-run-box.png'), Buffer.from((await t.page.send('Page.captureScreenshot', { format: 'png' })).data, 'base64'));
    await takesPresses(t);
    for (const type of ['mousePressed', 'mouseReleased'])
      await t.page.mouse(type, frame[0] + at[0], frame[1] + at[1], 'left');
    expect('after a click on No', (await t.wait('ended', 'error')).state, 'ended');
    expect('its output', await t.output(), 'answer 2 \n');
    await open();
    await t.page.key('keyDown', 'Enter', 'Enter');
    await t.page.key('keyUp', 'Enter', 'Enter');
    expect('after Enter', (await t.wait('ended', 'error')).state, 'ended');
    expect('its output', await t.output(), 'answer 1 \n');
    await open();
    await t.click('stop');
    const s = await t.wait('idle', 'error');
    expect('after Stop with a box open', [s.status, s.frames].join(), 'Stopped,0');
    await t.works('Stop with a box open');
    // Boxes without an end, by the keyboard alone. The first comes when the editor has the focus, and leaves it there
    const tab = async (modifiers) => {
      for (const type of ['rawKeyDown', 'keyUp'])
        await t.page.key(type, 'Tab', 'Tab', modifiers, { windowsVirtualKeyCode: 9 });
    };
    const outside = (id) => until('the focus on ' + id, () => t.page.eval(`document.activeElement.id === "${id}"`), 5000);
    const button = (label) => until('the focus on ' + label, () => t.inFrame(`document.hasFocus() && document.activeElement.textContent === "${label}"`), 5000);
    await t.start('$CONSOLE:ONLY\n_DELAY 1.5\nDO\nn = n + 1\nx = _MESSAGEBOX("Box" + STR$(n), "Text", "yesno", "info", 0)\nLOOP\n');
    await t.wait('running', 'error');
    await t.page.eval('document.getElementById("source").focus()');
    await until('the first box', () => t.inFrame('!!' + box).catch(() => false));
    await sleep(200);
    expect('the focus when a box comes', await t.page.eval('document.activeElement.id'), 'source');
    await tab(0);
    await button('No');
    await t.page.key('keyDown', 'Enter', 'Enter');
    await t.page.key('keyUp', 'Enter', 'Enter');
    await until('the second box', () => t.inFrame(box + '?.querySelector("h2").textContent === "Box 2"'));
    await button('No');
    await tab(8);
    await button('Yes');
    // only a new press of the key leaves the box, and nothing that the program sends takes the focus from the editor
    await t.inFrame('document.activeElement.dispatchEvent(new KeyboardEvent("keydown", { key: "Tab", code: "Tab", shiftKey: true, bubbles: true, cancelable: true })); 1');
    await t.page.key('rawKeyDown', 'Tab', 'Tab', 8, { windowsVirtualKeyCode: 9, autoRepeat: true });
    await t.page.key('keyUp', 'Tab', 'Tab', 8, { windowsVirtualKeyCode: 9 });
    await sleep(200);
    await button('Yes');
    expect('the title of the first button', await t.inFrame('document.activeElement.title'), 'Shift+Tab leaves this box.');
    await t.page.eval('document.getElementById("source").focus()');
    await t.inFrame('parent.postMessage({ state: "leave" }, "*"); 1');
    await sleep(200);
    expect('the focus after a message without a key', await t.page.eval('document.activeElement.id'), 'source');
    await tab(0);
    await button('Yes');
    await tab(8);
    await outside('stop');
    await t.page.key('keyDown', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13, text: '\r' });
    await t.page.key('keyUp', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13 });
    const e = await t.wait('idle', 'error');
    expect('Stop with the keyboard', [e.status, e.frames].join(), 'Stopped,0');
  },

  // Lines of input and boxes in one program: Shift+Tab leaves both, and each gives the focus to the other
  async boxline(t) {
    const box = 'document.querySelector("dialog.qbrt-box[open]")', line = 'document.querySelector("#console input")';
    const key = async (code, name = code, held = 0, extra = {}) => {
      await t.page.key(name.length > 1 ? 'rawKeyDown' : 'keyDown', code, name, held, extra);
      await t.page.key('keyUp', code, name, held, extra);
    };
    const tab = (held = 0) => key('Tab', 'Tab', held, { windowsVirtualKeyCode: 9 });
    const outside = (id) => until('the focus on ' + id, () => t.page.eval(`document.activeElement.id === "${id}"`), 5000);
    const inLine = (what, value) => until(what + ': the line has the focus, with ' + JSON.stringify(value), () => t.inFrame(`document.hasFocus() && qbrtPage.asks() && document.activeElement === ${line} && ${line}.value === ${JSON.stringify(value)} && ${line}.selectionStart === ${value.length}`), 5000)
      .catch(async (e) => { throw new Error(e.message + ': ' + await t.inFrame(`JSON.stringify([document.hasFocus(), qbrtPage.asks(), document.activeElement.outerHTML.slice(0, 100), ${line}?.value])`)); });
    // (LINE INPUT makes spaces of a tab)
    const inBox = (n, text, label) => until(`box ${n} with ${text}, the focus on ${label}`, () => t.inFrame(`document.hasFocus() && !!${box} && ${box}.querySelector('h2').textContent === 'Box ${n}' && ${box}.querySelector('p').textContent.replace(/ +/g, ' ') === '${text}' && document.activeElement.textContent === '${label}'`), 5000)
      .catch(async (e) => { throw new Error(e.message + ': ' + await t.inFrame(`JSON.stringify([document.hasFocus(), document.activeElement.outerHTML.slice(0, 100), ${box}?.textContent, document.getElementById('console').textContent])`) + ' ' + await t.page.eval('document.activeElement.id')); });
    await t.start('$CONSOLE:ONLY\nLINE INPUT "first: ", a$\nDO\nn = n + 1\nx = _MESSAGEBOX("Box" + STR$(n), "[" + a$ + "]", "yesno")\nPRINT "answer"; x\nLINE INPUT "next: ", a$\nLOOP\n');
    await asks(t, 'first: ');
    await key('KeyA', 'a');
    await tab(8);
    await outside('source');
    await tab();
    await inLine('back in the line', 'a');
    await key('KeyB', 'b');
    await key('Enter');
    await inBox(1, '[ab]', 'Yes');
    await tab(8);
    await outside('stop');
    await tab();
    await outside('source');
    await tab();
    await inBox(1, '[ab]', 'Yes');
    await key('Enter');
    await asks(t, 'answer 1 \nnext: ');
    await inLine('after a box answered by a key', '');
    // Tab was the box's and the browser's before; it is the line's again
    await key('KeyC', 'c');
    await tab();
    await inLine('Tab types', 'c\t');
    await tab(8);
    await outside('source');
    await tab();
    await key('Enter');
    await inBox(2, '[c ]', 'Yes');
    // out of the box, and back into it with the mouse
    await tab(8);
    await outside('stop');
    await takesPresses(t);
    const at = await t.inFrame(`((r) => [r.x + r.width / 2, r.y + r.height / 2])(${box}.querySelectorAll('button')[1].getBoundingClientRect())`);
    const frame = await t.page.eval('((r) => [r.x, r.y])(document.querySelector("iframe").getBoundingClientRect())');
    for (const type of ['mousePressed', 'mouseReleased'])
      await t.page.mouse(type, frame[0] + at[0], frame[1] + at[1], 'left');
    await asks(t, 'answer 0 \nnext: ');
    await inLine('after a box answered by the mouse', '');
    await tab();
    await key('KeyD', 'd');
    await inLine('Tab and a letter type', '\td');
    await key('Enter');
    await inBox(3, '[ d]', 'Yes');
    // Enter held on Stop, for longer than the program is there, does not start it again
    await tab(8);
    await outside('stop');
    for (let i = 0; i < 6; i++)
      await t.page.key('keyDown', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13, text: '\r', autoRepeat: i > 0 });
    await t.page.key('keyUp', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13 });
    await sleep(300);
    expect('Enter held on Stop with a box open', await t.state().then((s) => [s.state, s.frames, s.run, s.stop].join()), 'idle,0,true,false');
    expect('the editor', /LOOP\n$/.test(await t.page.eval('document.getElementById("source").value')), true);
    await t.works('boxes and lines');
  },

  // _INPUTBOX$ and _COLORCHOOSERDIALOG are the same box with a field (docs/adr/1904-*.md)
  async boxfield(t) {
    const field = '(typeof qbrtPage === "object" && document.querySelector("dialog.qbrt-box[open] input"))';
    const asks = (type) => until('a field of type ' + type, () => t.inFrame(`(${field} || {}).type === "${type}"`).catch(() => false));
    const key = async (code, name = code, modifiers = 0, vk = 13) => {
      await t.page.key('keyDown', code, name, modifiers, { windowsVirtualKeyCode: vk });
      await t.page.key('keyUp', code, name, modifiers, { windowsVirtualKeyCode: vk });
    };
    const outside = (id) => until('the focus on ' + id, () => t.page.eval(`document.activeElement.id === "${id}"`), 5000);
    // The first box comes when the editor has the focus, and what is typed goes on into the editor. (Chrome lets a
    // frame take the focus only when it had a press a moment before, Firefox always)
    await t.start('$CONSOLE:ONLY\nDO: _LIMIT 50: LOOP UNTIL _FILEEXISTS("/tmp/go")\nPRINT "["; _INPUTBOX$("Name", "Your name?", "old"); "]"\nPRINT HEX$(_COLORCHOOSERDIALOG("Colour", &H102030))\nPRINT HEX$(_COLORCHOOSERDIALOG("Typed", &H102030))\nPRINT "["; _INPUTBOX$("Again"); "]"\nSYSTEM\n');
    await t.wait('running', 'error');
    const middle = await t.page.eval('((r) => [r.x + r.width / 2, r.y + r.height / 2])(document.querySelector("iframe").getBoundingClientRect())');
    for (const type of ['mousePressed', 'mouseReleased'])
      await t.page.mouse(type, ...middle, 'left');
    await t.page.eval('document.getElementById("source").focus()');
    expect('no box yet', await t.inFrame('!' + field), true);
    // not before it runs: a write that fails while the module loads keeps descriptor 0, and the program's text is lost
    await until('the program', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.phase === "running"').catch(() => false));
    await t.inFrame('FS.writeFile("/tmp/go", ""); 1');
    await asks('text');
    await sleep(200);
    expect('the focus when a box comes', await t.page.eval('document.activeElement.id'), 'source');
    await t.page.insertText('typed');
    await key('KeyZ', 'z', 0, 90);
    expect('the text in the editor', await t.page.eval('document.getElementById("source").value.includes("typedz")'), true);
    expect('the text in the box', await t.inFrame(field + '.value'), 'old');
    await key('Tab', 'Tab', 0, 9);
    await until('the focus in the box', () => t.inFrame(`document.hasFocus() && document.activeElement === ${field}`), 5000);
    expect('its text is selected', await t.inFrame(`[${field}.selectionStart, ${field}.selectionEnd].join()`), '0,3');
    await t.page.insertText('new  name');
    await key('Enter');
    await asks('color');
    expect('the colour', await t.inFrame(field + '.value'), '#102030');
    await key('Enter');
    // the second one typed, in the line beside the colour
    await until('the second colour', () => t.inFrame(`${field}.closest('dialog').querySelector('h2').textContent === 'Typed'`).catch(() => false));
    await key('Tab', 'Tab', 0, 9);
    const line = `${field}.nextElementSibling`;
    expect('the line beside the colour', await t.inFrame(`[document.activeElement === ${line}, ${line}.value, ${line}.selectionStart, ${line}.selectionEnd].join()`), 'true,#102030,0,7');
    await t.page.insertText('#0a0b0c');
    expect('the colour that was typed', await t.inFrame(field + '.value'), '#0a0b0c');
    await key('Enter');
    await asks('text');
    // out of the box to the page's Stop, and back into it with the text as it was
    await t.page.insertText('kept');
    await key('Tab', 'Tab', 8, 9);
    await outside('stop');
    const back = () => t.inFrame(`document.hasFocus() && document.activeElement === ${field}`);
    for (let i = 0; i < 3 && !await back(); i++) {
      await key('Tab', 'Tab', 0, 9);
      await sleep(100);
    }
    expect('the focus in the field', await back(), true);
    expect('the text', await t.inFrame(field + '.value'), 'kept');
    await key('Enter');
    expect('after the answers', (await t.wait('ended', 'error')).state, 'ended');
    expect('its output', await t.output(), '[new  name]\nFF102030\nFF0A0B0C\n[kept]\n');
    await t.works('boxes with a field');
    // Stop with a box open that comes again and again, by the keyboard and with a click
    for (const how of ['the keyboard', 'a click']) {
      await t.start('$CONSOLE:ONLY\nDO\nx$ = _INPUTBOX$("Name", "Your name?", "")\nPRINT LEN(x$)\nLOOP\n');
      await t.wait('running', 'error');
      await asks('password');
      await t.page.insertText('typed');
      if (how === 'a click') {
        await t.click('stop');
      } else {
        await key('Tab', 'Tab', 8, 9);
        await outside('stop');
        await t.page.key('keyDown', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13, text: '\r' });
        await t.page.key('keyUp', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13 });
      }
      const e = await t.wait('idle', 'error');
      expect('Stop with ' + how, [e.status, e.frames].join(), 'Stopped,0');
      await t.works('Stop with ' + how + ' and a field open');
    }
  },

  // INPUT on the program's screen is answered with the keys (docs/adr/1599-*.md), and in a console program
  // in the line behind its text, as END's prompt is (docs/adr/1830-*.md)
  async input(t) {
    await t.start('$CONSOLE\nINPUT "Name"; n$\n_DEST _CONSOLE\nPRINT "Hello, "; n$\nSYSTEM\n');
    await t.wait('running', 'error');
    await until('the cursor of INPUT', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.frames() > 2').catch(() => false));
    for (const [code, key] of [['KeyA', 'a'], ['KeyD', 'd'], ['KeyA', 'a'], ['Enter', 'Enter']]) {
      await t.page.key('keyDown', code, key);
      await t.page.key('keyUp', code, key);
    }
    expect('after Enter', (await t.wait('ended', 'error')).state, 'ended');
    expect('the answer', await t.output(), 'Hello, ada\n');
    await t.start(ASKS);
    await asks(t, 'Name? ');
    expect('a question is output', (await t.state()).times.output > 0, true);
    await t.click('stop');
    expect('Stop at a question', await t.state().then((s) => [s.state, s.frames, s.run, s.stop].join()), 'idle,0,true,false');
    // by the keyboard alone: Shift+Tab goes to the editor and from there to Stop
    await t.start(ASKS);
    await asks(t, 'Name? ');
    for (const [id, held] of [['source', 8], ['', 0], ['source', 8], ['stop', 8]]) {
      await t.page.key('rawKeyDown', 'Tab', 'Tab', held, { windowsVirtualKeyCode: 9 });
      await t.page.key('keyUp', 'Tab', 'Tab', held, { windowsVirtualKeyCode: 9 });
      await until('the focus on ' + (id || 'the line'), () => id ? t.page.eval('document.activeElement.id === "' + id + '"') : t.inFrame('document.hasFocus() && document.activeElement.matches("#console input")'), 5000);
    }
    await t.page.key('keyDown', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13, text: '\r' });
    await t.page.key('keyUp', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13 });
    expect('Stop with the keyboard', await t.state().then((s) => [s.state, s.frames, s.run, s.stop].join()), 'idle,0,true,false');
    await t.start(ASKS);
    await asks(t, 'Name? ');
    const old = t.frames.length;
    // and Run at one
    await t.start(ASKS);
    await until('the new program', () => t.frames.length > old);
    await asks(t, 'Name? ');
    expect('one frame', (await t.state()).frames, 1);
    for (const [code, key] of [['KeyA', 'a'], ['KeyD', 'd'], ['KeyA', 'a'], ['Enter', 'Enter']]) {
      await t.page.key('keyDown', code, key);
      await t.page.key('keyUp', code, key);
    }
    await asks(t, 'Press enter to continue');
    expect('END waits', (await t.state()).state, 'running');
    await t.page.key('keyDown', 'Enter', 'Enter');
    await t.page.key('keyUp', 'Enter', 'Enter');
    const s = await t.wait('ended', 'error');
    expect('a console program', s.code + ' ' + s.status, '0 The program ended');
    expect('its output', await t.output(), ASKED('ada'));
    await t.start(ASKS.replace('INPUT', "'"));
    await asks(t, 'Press enter to continue');
    await t.click('stop');
    expect('Stop at END', await t.state().then((s) => [s.state, s.frames, s.run, s.stop].join()), 'idle,0,true,false');
    await t.works('Stop at END');
  },

  // A program on a phone: it has the page, and is typed to by the phone's keyboard, by touch alone
  // (docs/adr/1779-*.md; what the emulation leaves out: scripts/web-test-keyboard.mjs)
  async phone(t) {
    await t.page.touchScreen(390, 844);
    const { tap, box, frame, key } = touching(t);
    const keyboard = () => t.inFrame('(({ state, area }) => state + " " + (document.activeElement === area))(Module.qbrtState().touch)');
    await t.page.eval('document.getElementById("source").value = ' + JSON.stringify(
      '$CONSOLE\nLOCATE 1, 1, 1\nDO: _LIMIT 30: k$ = INKEY$: IF k$ >= " " THEN n$ = n$ + k$: PRINT k$;\nLOOP UNTIL k$ = CHR$(13)\n_DEST _CONSOLE\nPRINT "Hello, "; n$\nDO: _LIMIT 30: LOOP UNTIL INKEY$ = CHR$(27)\nSYSTEM\n') + '; 1');
    const [left, top, right, bottom] = await box('document.getElementById("run")');
    await tap((left + right) / 2, (top + bottom) / 2);
    await t.wait('running', 'error');
    await until('the program\'s window', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.frames() > 2 && !!Module.qbrtState().touch.cursor').catch(() => false));
    expect('the editor gives way to the program', await t.page.eval('getComputedStyle(document.getElementById("source")).display'), 'none');
    const all = await frame();
    expect('the program has the width and the rest of the height', all[0] === 0 && all[2] === 390 && all[1] < 60 && all[3] > 840, true);
    expect('the keyboard before a touch', await keyboard(), 'closed false');
    await key('open');
    await until('the keyboard', async () => await keyboard() === 'open true');
    await t.page.eval('qbCover(340); 1');
    await until('a smaller frame', async () => (await frame())[3] <= 504);
    expect('Stop can be seen', (await box('document.getElementById("stop")'))[1] >= 0, true);
    await until('the bar in what is left of the frame', () => t.inFrame('Math.abs(Module.qbrtState().touch.bar.getBoundingClientRect().bottom - innerHeight) < 1'), 3000);
    for (const c of 'Ada!')
      await t.page.send('Input.insertText', { text: c });
    await t.page.key('keyDown', '', 'Enter', 0, { windowsVirtualKeyCode: 13 });
    await t.page.key('keyUp', '', 'Enter', 0, { windowsVirtualKeyCode: 13 });
    await until('the answer', async () => await t.output() === 'Hello, Ada!\n', 5000).catch(async () => expect('the output', await t.output(), 'Hello, Ada!\n'));
    await t.page.eval('qbCover(0); 1');
    await until('the phone\'s own key that closes it', async () => await keyboard() === 'bar false');
    await key('Esc');
    expect('after Esc of the bar', (await t.wait('ended', 'error')).state, 'ended');
    expect('the editor is back', await t.page.eval('getComputedStyle(document.getElementById("source")).display'), 'block');

    // a console program: a tap on its text brings the keyboard, for the line behind the text
    await t.page.eval('document.getElementById("source").value = ' + JSON.stringify(ASKS) + '; 1');
    const at = await box('document.getElementById("run")');
    await tap((at[0] + at[2]) / 2, (at[1] + at[3]) / 2);
    await asks(t, 'Name? ');
    const field = 'document.querySelector("#console input")';
    const f = await frame();
    await tap(f[0] + 200, f[1] + 200);
    await until('the line to have the focus', () => t.inFrame('document.activeElement === ' + field), 3000);
    await t.page.eval('qbCover(340); 1');
    await until('a smaller frame for it', async () => (await frame())[3] <= 504);
    for (const text of ['Z', 'Zo', 'Zoë'])
      await t.page.send('Input.imeSetComposition', { text, selectionStart: text.length, selectionEnd: text.length });
    await t.page.send('Input.insertText', { text: 'Zoë' });
    const enter = async () => {
      await t.page.key('keyDown', '', 'Enter', 0, { windowsVirtualKeyCode: 13 });
      await t.page.key('keyUp', '', 'Enter', 0, { windowsVirtualKeyCode: 13 });
    };
    await enter();
    await asks(t, 'Press enter to continue');
    expect('the line is in sight', await t.inFrame('(({ top, bottom }) => top >= 0 && bottom <= innerHeight)(' + field + '.getBoundingClientRect())'), true);
    await enter();
    expect('after the last Enter', (await t.wait('ended', 'error')).state, 'ended');
    expect('its output', await t.output(), ASKED('Zoë'));
    await t.page.eval('qbCover(0); 1');

    // Stop while a program prints for ever
    for (const [what, source] of ENDLESS) {
      await t.page.eval('document.getElementById("source").value = ' + JSON.stringify(source) + '; 1');
      const run = await box('document.getElementById("run")');
      await tap((run[0] + run[2]) / 2, (run[1] + run[3]) / 2);
      await t.wait('running', 'error');
      // a phone keeps 20,000 lines of the six characters (docs/adr/1842-*.md)
      await until('its text', () => t.inFrame('document.getElementById("console").textContent.length > 100000').catch(() => false), 20000);
      const stop = await box('document.getElementById("stop")'), at = Date.now();
      await tap((stop[0] + stop[2]) / 2, (stop[1] + stop[3]) / 2);
      expect('after Stop during ' + what, (await t.wait('idle')).frames, 0);
      if (Date.now() - at > 1000)
        expect(what + ': the time to stop', Date.now() - at, 'at most 1000 ms');
    }
  },

  // A program whose page asks the phone's keyboard for capitals (docs/adr/1779-*.md): a C that comes with the bar's
  // Ctrl or Alt held is the key C, as the c of a keyboard that does not obey is. The codes are those that qb64pe
  // gives for these keys (conformance/win_keyboard_*.bas; with Shift and Ctrl, win_keys_ctrl_alt.bas)
  async capitals(t) {
    await t.page.touchScreen(390, 844);
    const { tap, box, key } = touching(t);
    await t.page.eval('document.getElementById("source").value = ' + JSON.stringify(
      '$CONSOLE\nLOCATE 1, 1, 1\n_DEST _CONSOLE\nDO: _LIMIT 100: k& = _KEYHIT: IF k& > 0 THEN PRINT k&\nLOOP UNTIL k& = 27\nSYSTEM\n') + '; 1');
    const [left, top, right, bottom] = await box('document.getElementById("run")');
    await tap((left + right) / 2, (top + bottom) / 2);
    await t.wait('running', 'error');
    await until('the program\'s window', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.frames() > 2 && !!Module.qbrtState().touch.cursor').catch(() => false));
    await key('open');
    await until('the keyboard', () => t.inFrame('(({ state, area }) => state === "open" && document.activeElement === area)(Module.qbrtState().touch)'));
    expect('what the keyboard is asked for', await t.inFrame('Module.qbrtState().touch.area.getAttribute("autocapitalize")'), 'characters');
    const want = [];
    for (const [held, c, codes] of [[[], 'c', [100304, 67]], [['Ctrl'], 'C', [100306, 99]], [['Ctrl'], 'c', [100306, 99]], [['Alt'], 'C', [100308, 99]],
      [['Shift', 'Ctrl'], 'C', [100304, 100306, 67]], [[], 'C', [100304, 67]]]) {
      for (const name of held)
        await key(name);
      await t.page.insertText(c);
      want.push(...codes);
      const all = want.map((n) => ` ${n} \n`).join('');
      await until('the keys', async () => (await t.output()).length >= all.length, 3000).catch(() => {});
      expect([...held, c].join('+'), await t.output(), all);
    }
    await key('Esc');
    expect('after Esc of the bar', (await t.wait('ended', 'error')).state, 'ended');
  },

  // A phone's keyboard writes in the editor for as long as the editor has the focus. While it is there, Run and Stop
  // leave it, so that a mistake can be mended. They do not bring it, also when it was put away and the editor has kept
  // the focus. And without the page's own listener Run takes it
  async editing(t) {
    await t.page.touchScreen(390, 844);
    const { tap, box } = touching(t);
    const press = async (id) => {
      const [left, top, right, bottom] = await box(`document.getElementById("${id}")`);
      await tap((left + right) / 2, (top + bottom) / 2);
    };
    const focus = () => t.page.eval('document.activeElement === document.getElementById("source") ? "editor" : document.activeElement?.tagName ?? ""');
    const put = (source) => t.page.eval('document.getElementById("source").value = ' + JSON.stringify(source) + '; 1');
    const build = async (...states) => {
      await t.page.eval('qbrtRun.state = "pressed"; 1');
      await press('run');
      return (await t.wait(...states)).state;
    };
    await put('x$ = 5\n');
    await build('error');
    expect('the focus after Run, outside the editor before', await focus() !== 'editor', true);
    await press('source');
    await until('the editor to have the focus', async () => await focus() === 'editor', 3000);
    await build('error');
    expect('the focus after Run, with the keyboard put away', await focus() !== 'editor', true);
    await press('source');
    await until('the editor to have the focus', async () => await focus() === 'editor', 3000);
    const cover = async () => {
      await t.page.eval('qbCover(340); 1');
      await until('the page above the keyboard', () => t.page.eval('document.body.getBoundingClientRect().bottom <= 504'), 3000);
    };
    await cover();
    await build('error');
    expect('the focus after a mistake', await focus(), 'editor');
    await t.page.insertText('Z');
    expect('the editor\'s text after typing', await t.page.eval('document.getElementById("source").value.length'), 8);

    await put(PARTS());
    await t.page.eval('__runs.length = 0; 1');
    await build('building');
    await until('a compile', () => t.page.eval('__runs.some((r) => r.startsWith("clang"))'));
    await press('run');
    expect('the focus after a tap on Run during a build', [await focus(), (await t.state()).state].join(), 'editor,building');
    await press('stop');
    expect('after Stop', (await t.wait('idle', 'running', 'ended', 'error')).state, 'idle');
    expect('the focus after Stop', await focus(), 'editor');

    await put('$CONSOLE:ONLY\nPRINT "mended"\nSYSTEM\n');
    expect('the mended program', await build('ended', 'error'), 'ended');
    expect('its output', await t.output(), 'mended\n');
    // from the program, which had it, the focus goes to Run
    expect('the focus after the program', await focus(), 'BUTTON');

    await press('source');
    await until('the editor to have the focus again', async () => await focus() === 'editor', 3000);
    await cover();
    await put('x$ = 5\n');
    await t.page.eval('window.addEventListener("mousedown", (e) => e.stopPropagation(), true); 1');
    await build('error');
    expect('the focus after a mistake, in a page without the listener', await focus() !== 'editor', true);
  },

  async basicerror(t) {
    const s = await t.run('PRINT "one"\nPRINT "two"\nx$ = 5\n');
    expect('a program with an error', [s.state, s.error, s.frames, s.run, s.stop].join(), 'error,program,0,true,false');
    expect('the message', s.message, /^The program has an error\.\n\nprogram\.bas:3: error: type mismatch: assigning a number to a string$/);
    await t.works('a BASIC error');
    expect('the old message', (await t.state()).message, '');
  },

  // C that clang rejects does not come from qbooster, so the tests put it there, in a part of a program
  // in parts.
  async cerror(t) {
    await t.page.eval('window.__alter = (m) => { for (const f in m.files) if (m.tool === "clang" && f.endsWith("program.2.c")) m.files[f] = new TextEncoder().encode("int broken(void) { return nothing; }\\n"); }; 1');
    const s = await t.run(PARTS());
    expect('a part that clang rejects', [s.state, s.error, s.frames].join(), 'error,c,0');
    expect('the message', s.message, /^Internal error: the C compiler rejected program\.2\.c, a part of the C[^]*program\.2\.c:1:\d+: error: use of undeclared identifier 'nothing'/);
    await t.page.eval('window.__alter = null; 1');
    await t.works('a C error');
  },

  async linkerror(t) {
    await t.page.eval('window.__alter = (m) => { if (m.tool === "clang") m.files["/w/program.c"] = new TextEncoder().encode(new TextDecoder().decode(m.files["/w/program.c"]) + "int gone(void);\\n__attribute__((used)) int there(void) { return gone(); }\\n"); }; 1');
    const s = await t.run('PRINT 1\n');
    expect('a program that does not link', [s.state, s.error].join(), 'error,link');
    expect('the message', s.message, /^Internal error: the program could not be linked\.[^]*undefined symbol: gone/);
    await t.page.eval('window.__alter = null; 1');
    await t.works('a link error');
  },

  // A module that the browser cannot start, and a tool that ends abnormally
  async abnormal(t) {
    await t.page.eval('window.__alter = (m) => { if (m.tool === "clang") m.args = null; }; 1');
    const s = await t.run('PRINT 1\n');
    expect('a tool that ends abnormally', [s.state, s.error].join(), 'error,tool');
    expect('the message', s.message, /^Internal error: the C compiler ended abnormally \(program\.c\)\./);
    await t.page.eval('window.__alter = null; { const build = qbrtRun.builder.build; qbrtRun.builder.build = async function (...a) { const r = await build.apply(this, a); r.wasm = r.wasm.slice(0, 5000); return r; }; } 1');
    const m = await t.run('PRINT 2\n');
    expect('a module that is no module', [m.state, m.error, m.frames].join(), 'error,module,0');
    expect('the message', m.message, /^Internal error: the browser cannot run the compiled program\.\n\n.*WebAssembly/);
    await t.page.eval('delete qbrtRun.builder.build; 1');
    await t.works('a module that is no module');
  },

  // The messages of the tools quote the program, which may name what a tool prints when it has no memory.
  async kinds(t) {
    const lines = ['qbooster: error: out of memory', 'LLVM ERROR: out of memory', 'libc++abi: bad_alloc was thrown in -fno-exceptions mode', "fatal error: cannot open file '/w/program.c': Out of memory",
      "/w/program.c:7:10: fatal error: cannot open file '/kit/runtime/core/qbrt.h': Out of memory", 'wasm-ld: error: cannot open /w/program.o: Out of memory', 'wasm-ld: error: failed to open /out/program.wasm: Out of memory'];
    const sources = [...lines.map((l) => '$ERROR ' + l), ...lines.map((l) => 'x = 1\r' + l), ...lines.map((l) => "PRINT 1 ' \n" + l), 'x = bad_alloc$', 'GOSUB out_of_memory', 'PRINT "LLVM ERROR: out of memory" + 1'];
    const kinds = await t.page.eval(`(async () => { const kinds = []; for (const s of ${JSON.stringify(sources)}) kinds.push(await qbrtRun.builder.build('a.bas', { 'a.bas': s + '\\n' }).then(() => 'built', (e) => e.kind)); return kinds; })()`);
    sources.forEach((s, i) => expect('the kind of ' + JSON.stringify(s), kinds[i], 'program'));
    for (const source of ['CALL bad_alloc\n', 'GOTO bad_alloc\n', '$ERROR out of memory\n', '$ERROR LLVM ERROR: out of memory\n']) {
      const s = await t.run(source);
      expect(source.trim(), [s.state, s.error].join(), 'error,program');
      expect('the message', s.message, /^The program has an error\.\n\nprogram\.bas:1: error: .*(bad_alloc|out of memory)/i);
    }
    // the same in C, and a defect in clang after it: the pragma makes it trap
    await t.page.eval('window.__alter = (m) => { if (m.tool === "clang") m.files["/w/program.c"] = new TextEncoder().encode("#warning LLVM ERROR: out of memory\\n#warning bad_alloc\\n#pragma clang __debug crash\\n"); }; 1');
    const s = await t.run('PRINT 1\n');
    expect('a trap in clang', [s.state, s.error].join(), 'error,tool');
    expect('the message', s.message, /^Internal error: the C compiler ended abnormally \(program\.c\)\.[^]*#warning LLVM ERROR: out of memory[^]*RuntimeError/);
    // the same words where clang rejects the C
    await t.page.eval('window.__alter = (m) => { if (m.tool === "clang") m.files["/w/program.c"] = new TextEncoder().encode(' + JSON.stringify(lines.map((l) => '#error ' + l).join('\n')) + '); }; 1');
    const rejected = await t.run('PRINT 1\n');
    expect('the words in C that clang rejects', [rejected.error, lines.every((l) => rejected.message.includes(l))].join(), 'c,true');
    await t.page.eval('window.__alter = null; 1');
    await t.works('a trap in clang');
  },

  // Files that a tool has no room for. Chrome gives no module more than 35 MB here, see memory.
  async noroom(t) {
    // to read: spaces, so that they are nothing else than large
    await t.page.eval('window.__kept = qbrtRun.builder; 1');
    for (const [tool, path, line, arg = '-o'] of [['clang', '/w/program.c', "fatal error: cannot open file '/w/program.c': Out of memory"],
      ['clang', '/kit/runtime/core/qbrt.h', "/w/program.c:7:10: fatal error: cannot open file '/kit/runtime/core/qbrt.h': Out of memory"],
      ['clang', '/kit/runtime/gfx/qbrt_gfx.h', "fatal error: cannot open file '/kit/runtime/core/../gfx/qbrt_gfx.h': Out of memory"],
      ['wasm-ld', '/w/program.o', 'wasm-ld: error: cannot open /w/program.o: Out of memory'], ['wasm-ld', '/kit/lib/libqbrt.a', 'wasm-ld: error: cannot open /kit/lib/libqbrt.a: Out of memory'],
      // in each step of a second compile
      ...STEPS.map(([arg, input]) => ['clang', '/w/' + input, `fatal error: cannot open file '/w/${input}': Out of memory`, arg])]) {
      if (arg !== '-o')
        await t.page.eval('qbrtRun.builder = new qbrtRun.Builder({ locals: 0 }); 1');
      await t.page.eval(`window.__alter = (m) => { if (m.tool === '${tool}' && m.args.includes('${arg}')) m.files['${path}'] = new Uint8Array(3e7).fill(32); }; 1`);
      const s = await t.run('PRINT 1\n');
      expect(`no room for ${path} in ${tool} ${arg}`, [s.state, s.error, s.message.includes(line)].join(), 'error,memory,true');
    }
    await t.page.eval('qbrtRun.builder = __kept; 1');
    // and to write: data that grows until the program no longer fits. Another PRINT each time, or the
    // object from before is used again. What the linker says depends on the sizes, the library's too, so
    // none of its messages is waited for: 3 MB from the first size that does not fit.
    const seen = new Set();
    let end = 15e6;
    for (let size = 0; size <= end; size += 25e4) {
      await t.page.eval(`window.__alter = (m) => { if (m.tool === 'clang') m.files['/w/program.c'] = new TextEncoder().encode(new TextDecoder().decode(m.files['/w/program.c']) + '\\n__attribute__((used)) static char room[${size} + 1] = { 1 };\\n'); }; 1`);
      const [kind, text] = await t.page.eval(`qbrtRun.builder.build('a.bas', { 'a.bas': 'PRINT ${size}' }).then(() => ['built', ''], (e) => [e.kind, e.text])`);
      expect(`the kind with ${size} bytes more, ${text}`, kind, /^(built|memory)$/);
      if (kind !== 'built')
        end = Math.min(end, size + 3e6);
      seen.add(/ open .*\/out\/program\.wasm: Out of memory/.test(text) ? 'no file' : /bad_alloc/.test(text) ? 'bad_alloc' : kind);
    }
    expect('a size that does not fit, after ' + [...seen].join(), end < 15e6, true);
    await t.page.eval('window.__alter = null; 1');
    expect('a build after it', await t.builds(), 'built');
    // each of its messages, from a linker that only says it
    await t.answer('/worker.mjs', 200, (b) => Buffer.concat([b, Buffer.from('const link = tools["wasm-ld"]; tools["wasm-ld"] = (args, ...rest) => (args.say ? { memory: 0, files: {}, ...args.say } : link(args, ...rest));\n')]));
    await t.page.eval('window.__kept = qbrtRun.builder; qbrtRun.builder = new qbrtRun.Builder(); 1');
    for (const [kind, status, line] of [
      ['memory', 1, 'wasm-ld: error: cannot open output file /out/program.wasm: Out of memory'],
      ['memory', 1, 'wasm-ld: error: failed to open /out/program.wasm: Out of memory'],
      ['memory', 'trap', 'libc++abi: bad_alloc was thrown in -fno-exceptions mode'],
      ['memory', 'trap', 'LLVM ERROR: out of memory'],
      ['link', 1, 'wasm-ld: error: cannot open output file /out/another.wasm: Out of memory']]) {
      const say = JSON.stringify({ status, text: line + '\n', reason: status === 'trap' ? 'RuntimeError: unreachable' : '' });
      await t.page.eval(`window.__alter = (m) => { if (m.tool === 'wasm-ld') m.args = { say: ${say} }; }; 1`);
      expect('the kind of ' + line, (await t.builds()).split(':')[0], kind);
    }
    await t.page.send('Fetch.disable');
    await t.page.eval('window.__alter = null; qbrtRun.builder = __kept; 1');
    return [...seen].join(', ');
  },

  async crash(t) {
    const s = await t.run('$CONSOLE:ONLY\nPRINT "before"\nPRINT f(1)\nFUNCTION f (n)\nf = 1 + f(n + 1)\nEND FUNCTION\n');
    expect('endless recursion', [s.state, s.error, s.frames].join(), 'error,crash,1');
    expect('the message', s.message, /^The program stopped by itself\.\n\n\S/);
    expect('the output before it', await t.output(), 'before\n');
    await t.works('a crash');
  },

  async time(t) {
    await t.page.eval('window.__kept = qbrtRun.builder; qbrtRun.builder = new qbrtRun.Builder({ seconds: 0.3 }); __kept.build(' + JSON.stringify(main) + ', { ' + JSON.stringify(main) + ': "PRINT 1" }).then(() => 1)');
    const s = await t.run(PARTS());
    expect('a tool over the time limit', [s.state, s.error].join(), 'error,time');
    expect('the message', s.message, /^(The C compiler|QBooster) was stopped after 0\.3 seconds( \(program\.\d+\.c\))?\.$/);
    await t.page.eval('qbrtRun.builder = __kept; 1');
    await t.works('the time limit');
  },

  // Chrome gives no module more than 35 MB here (560 pages): enough to build a small program, for whose
  // link LLD takes 522 pages, not for a large one or to run one
  async memory(t) {
    const s = await t.run(PARTS());
    expect('a tool without memory', [s.state, s.error].join(), 'error,memory');
    expect('the message', s.message, /^(The C compiler|QBooster) ran out of memory/);
    expect('the page after it', [s.run, s.stop].join(), 'true,false');
    // QBooster itself, by a file that does not fit
    const q = await t.page.eval(`qbrtRun.builder.build('a.bas', { 'a.bas': "' " + 'x'.repeat(3e7) }).then(() => 'built', (e) => [e.kind, e.message, e.text.slice(0, 200)].join('|'))`);
    expect('QBooster without memory', q, /^memory\|QBooster ran out of memory\.\|/);
    // clang, by C that does not fit
    await t.page.eval(`window.__alter = (m) => { if (m.tool === 'clang') m.files['/w/program.c'] = new TextEncoder().encode(${JSON.stringify(MANY)}); }; 1`);
    const c = await t.run('PRINT 1\n');
    expect('clang without memory', [c.state, c.error, c.message.split('\n')[0]].join(), 'error,memory,The C compiler ran out of memory (program.c).');
    // and in each step of a second compile
    await t.page.eval('window.__kept = qbrtRun.builder; qbrtRun.builder = new qbrtRun.Builder({ locals: 0 }); 1');
    for (const step of STEPS) {
      await t.page.eval(insteadOf(step, MANY));
      const s = await t.run('PRINT 1\n');
      expect('a second compile without memory, ' + step[0], [s.state, s.error, s.message.split('\n')[0], await t.page.eval('__runs.join()')].join('|'),
        'error|memory|The C compiler ran out of memory (program.c).|' + step[2]);
    }
    await t.page.eval('window.__alter = null; qbrtRun.builder = __kept; 1');
    // a browser that has no memory for a tool to start in
    await t.answer('/worker.mjs', 200, (b) => Buffer.concat([Buffer.from('WebAssembly.instantiate = async () => { throw new RangeError("WebAssembly.instantiate(): Out of memory: Cannot allocate Wasm memory for new instance"); };\n'), b]));
    await t.page.eval('window.__kept = qbrtRun.builder; qbrtRun.builder = new qbrtRun.Builder(); 1');
    const n = await t.run('PRINT 1\n');
    expect('a tool that gets no memory to start', [n.state, n.error, n.message.split('\n')[0]].join(), 'error,memory,QBooster ran out of memory.');
    await t.page.send('Fetch.disable');
    await t.page.eval('qbrtRun.builder = __kept; 1');
    expect('a build after it', await t.builds(), 'built');
  },

  // Each file that is loaded after Run, in each way that it can fail to come: once, and the program runs; every
  // time, and the message says which file, and the next Run works. One of the Builder's stands for all of them, as
  // they come in one way
  async faults(t) {
    const faults = await Faults.start(opt.url);
    try {
      const tab = await Tab.open(t.browser, 'window.qbrtPatience = 1500;', faults.url);
      const why = { missing: 'the server answered 404', refused: 'the connection failed', cut: 'the connection failed', silent: 'nothing came for 2 seconds', stuck: 'nothing came for 2 seconds' };
      let fresh = () => tab.page.eval('qbrtRun.builder = new qbrtRun.Builder({}); 1');
      const program = '$CONSOLE:ONLY\nPRINT 1\nSYSTEM\n';
      for (const path of ['files.json', 'worker.mjs', 'kit/lib/libqbrt.a', 'program/index.html', 'program/program.js', 'program/page.js'])
        for (const kind of Object.keys(KINDS)) {
          const frame = path.startsWith('program/');
          // the Builder keeps what it has, which the frame is not part of
          if (frame)
            fresh = () => {};
          if (kind === 'slow') {
            // the frame's files are small, and are waited for in all, not by their parts
            faults.harm('/' + path, kind, 1000, { gap: frame ? 100 : 300 });
            await fresh();
            expect(`${path}, slow`, (await tab.run(program)).message, '');
            continue;
          }
          faults.harm('/' + path, kind, 1);
          await fresh();
          expect(`${path}, once ${kind}`, [(await tab.run(program)).message, faults.times].join(), ',0');
          faults.harm('/' + path, kind, 1000);
          await fresh();
          const s = await tab.run(program);
          expect(`${path}, always ${kind}`, [s.state, s.error, s.frames].join(), 'error,download,0');
          if (frame)
            expect(`${path}, always ${kind}: the message`, s.message.startsWith('Cannot load program/') && s.message.split(', a part')[0].includes(path)
              && s.message.endsWith(', a part of this page that runs programs. Check the connection and start the program again.'), true) || t.log.push(s.message);
          else
            expect(`${path}, always ${kind}: the message`, s.message, `Cannot download ${path}: ${why[kind]}. Check the connection and try again.`);
        }
      faults.harm('', '', 0);
      await tab.works('files that did not come');
    } finally {
      faults.close();
    }
  },

  async wronghash(t) {
    for (const path of [opt.compiler === 'own' ? 'clang/clang.wasm' : 'clang/llvm.core2.wasm', 'kit/glue/program.js']) {
      await t.answer('/' + path, 200, (b) => {
        b[b.length >> 1] ^= 1;
        return b;
      });
      const s = await t.run('PRINT 1\n');
      expect(path + ' changed', [s.state, s.error].join(), 'error,download');
      expect('the message', s.message, path + ' is not the file this page was made with: its checksum differs. Check the connection and try again.');
      await t.page.send('Fetch.disable');
      t.page.handlers.pop();
    }
    await t.works('a download with a wrong checksum');
  },

  async packed(t) {
    const path = 'kit/lib/libqbrt.a';
    const { file, total, packed } = await t.page.eval(`fetch('files.json').then((r) => r.json()).then(({ files }) => ({ file: files['${path}'],
      total: Object.values(files).reduce((sum, f) => sum + f.packed, 0), packed: Object.values(files).every((f) => /^\\.\\.\\/files\\/[0-9a-f]{64}\\.gz$/.test(f.url)) }))`);
    expect('every file is one of the shared ones', packed, true);
    // each case starts with a builder that has downloaded nothing
    const fresh = () => t.page.eval('window.__last = null; window.__over = false; qbrtRun.builder = new qbrtRun.Builder({ onprogress: (step, done, total) => { if (step === "download") { __over ||= done > total; __last = [done, total]; } } }); 1');
    const progress = async () => JSON.stringify(await t.page.eval('[__last, __over]'));
    const differs = path + ' is not the file this page was made with: its checksum differs. Check the connection and try again.';
    const name = '/' + file.url.split('/').pop();
    const unpacked = gunzipSync(readFileSync(join(opt.files, name)));
    const damaged = (b) => { b[b.length >> 1] ^= 1; return b; };
    await fresh();
    await t.works('compressed downloads');
    expect('the progress counts compressed bytes', await progress(), JSON.stringify([[total, total], false]));
    let asked = 0;
    const cases = {
      'a damaged file': [damaged, differs, 2],
      'a file cut short': [(b) => b.subarray(0, b.length >> 1), differs, 2],
      'a file with more in it': [() => gzipSync(Buffer.concat([unpacked, unpacked])), differs, 2],
      'another file of the same size': [() => gzipSync(damaged(Buffer.from(unpacked))), differs, 2],
      'a file that is damaged the first time': [(b) => (asked === 1 ? damaged(b) : b), '', 2],
      'a file the server has unpacked': [() => unpacked, '', 1],
    };
    for (const [what, [change, message, times]] of Object.entries(cases)) {
      asked = 0;
      await t.answer(name, 200, (b) => { t.log.push(`${what}: request ${++asked}, ${b.length} bytes`); return change(b); });
      await fresh();
      const s = await t.run('$CONSOLE:ONLY\nPRINT 1\nSYSTEM\n');
      expect(what, [s.state, s.error ?? '', s.message].join(), message ? 'error,download,' + message : 'ended,,');
      expect(what + ': requests', asked, times);
      expect(what + ': the progress stays within the total', await progress(), /,false\]$/);
      await t.page.send('Fetch.disable');
      t.page.handlers.pop();
    }
    // with the browser's own cache, which keeps every answer, that a file is missing too
    const real = join(opt.files, name), good = readFileSync(real), missing = `Cannot download ${path}: the server answered 404. Check the connection and try again.`;
    const at = {
      'a file that was missing': [() => renameSync(real, real + '.away'), missing, () => renameSync(real + '.away', real)],
      'a file that was damaged': [() => writeFileSync(real, damaged(Buffer.from(good))), differs, () => writeFileSync(real, good)],
    };
    for (const [what, [harm, message, repair]] of Object.entries(at)) {
      await t.page.send('Network.clearBrowserCache');
      harm();
      await fresh();
      expect(what + ': while it is', (await t.run('PRINT 1\n')).message, message);
      repair();
      await fresh();
      await t.works(what);
    }
    // what is kept and good is not asked for again
    renameSync(real, real + '.away');
    await fresh();
    await t.works('a download that the browser has kept');
    renameSync(real + '.away', real);
    return `${total} bytes`;
  },

  async noworker(t) {
    await t.answer('/worker.mjs', 200, () => Buffer.from('<html>'));
    const s = await t.run('PRINT 1\n');
    expect('a worker that is no script', [s.state, s.error].join(), 'error,download');
    expect('the message', s.message, /^The worker that runs the compiler did not start: /);
    await t.page.send('Fetch.disable');
    await t.works('a worker that did not start');
  },

  // The page's own scripts, which nothing checks: one that is missing is reported.
  async noscript(t) {
    for (const name of ['page.mjs', 'frame.mjs', 'build.mjs']) {
      await t.answer('/' + name, 404);
      await t.page.send('Page.reload', { ignoreCache: true });
      await until('a message without ' + name, () => t.page.eval('typeof qbrtRun === "undefined" && document.getElementById("error")?.hidden === false').catch(() => false), 10000);
      expect('without ' + name, await t.page.eval('document.getElementById("error").textContent + document.getElementById("run").disabled'),
        'This page cannot work: page.mjs, frame.mjs or build.mjs did not load. Reload the page to try again.true');
      await t.page.send('Fetch.disable');
      t.page.handlers.pop();
    }
    await t.page.send('Page.reload', { ignoreCache: true });
    await until('the page', () => t.page.eval('!!window.qbrtRun?.builder').catch(() => false));
    await t.works('missing scripts');
  },

  async nojspi(t) {
    const s = await t.state();
    expect('a browser without JSPI', [s.state, s.run, s.stop].join(), 'unsupported,false,false');
    expect('the message', s.message, /^This browser cannot run programs here: it does not have JavaScript Promise Integration \(JSPI\)/);
    await t.click('run');
    await sleep(200);
    expect('after a click on Run', (await t.state()).state + (await t.page.eval('__runs.length')), 'unsupported0');
  },

  async stopbuild(t) {
    await t.start(PARTS());
    await until('a compile', () => t.page.eval('__runs.some((r) => r.startsWith("clang"))'));
    const s = await t.state();
    expect('during a build', [s.state, s.run, s.stop].join(), 'building,false,true');
    expect('the status', s.status, /^Compiling: \d+ of \d+ parts$/);
    await t.click('stop');
    const stopped = await t.wait('idle', 'running', 'ended', 'error');
    expect('after Stop', [stopped.state, stopped.status, stopped.message, stopped.run, stopped.stop].join(), 'idle,Stopped,,true,false');
    await t.works('a stopped build');
    // the first run of a page, stopped while it downloads
    await t.page.eval('window.__stop = true; qbrtRun.builder = new qbrtRun.Builder({ onprogress: (step) => { if (step === "download" && __stop) { __stop = false; document.getElementById("stop").click(); } } }); 1');
    await t.start('PRINT 1\n');
    expect('after Stop during the download', (await t.wait('idle', 'running', 'ended', 'error')).state, 'idle');
    await t.works('a stopped download');
  },

  // One Builder: a build() at once after a cancelled one, wherever that one was, gives the new program
  async again(t) {
    const got = await t.page.eval(`(async () => {
      const big = ${JSON.stringify(PARTS())}, got = [], real = window.fetch;
      const after = {
        'at once': () => true,
        'at the start of the download': (step, done) => step === 'download' && !done,
        'during the download': (step, done, total) => step === 'download' && done > total / 2,
        'after the download': (step, done, total) => step === 'download' && done === total,
        'during the translation': (step) => step === 'translate',
        'during the compile': (step, done) => step === 'compile' && done === 1,
        'during the link': (step) => step === 'link',
      };
      for (const [when, now] of Object.entries(after)) {
        let stop = true;
        const builder = new qbrtRun.Builder({ onprogress(...at) {
          if (stop && now(...at)) {
            stop = false;
            // out of the call: a person's click comes from outside too
            queueMicrotask(() => builder.cancel());
          }
        } });
        const first = builder.build('a.bas', { 'a.bas': big });
        if (when === 'at once') {
          stop = false;
          builder.cancel();
        }
        const kind = await first.then(() => 'built', (e) => e.kind);
        const next = await builder.build('b.bas', { 'b.bas': 'PRINT 1' }).then((r) => WebAssembly.validate(r.wasm) && r.parts, (e) => e.kind + ': ' + e.message);
        got.push(when + ': ' + kind + ', ' + next);
      }
      // downloads that end after the stop are not reported
      let late = null;
      window.fetch = (url) => real(url);
      const builder = new qbrtRun.Builder({ onprogress: () => { late === null ? builder.cancel() || (late = 0) : late++; } });
      await builder.build('a.bas', { 'a.bas': 'PRINT 1' }).catch(() => { late = 0; });
      await new Promise((done) => setTimeout(done, 1500));
      window.fetch = real;
      got.push('reports after a stop: ' + late);
      return got.join('\\n');
    })()`);
    expect('stopped builds and the ones after them', got, ['at once', 'at the start of the download', 'during the download', 'after the download', 'during the translation',
      'during the compile', 'during the link'].map((when) => when + ': stopped, 1').join('\n') + '\nreports after a stop: 0');
  },

  // A build leaves no worker, whether it ends well or early: the browser keeps a worker's memory as long as that
  async workers(t) {
    const got = await t.page.eval(`(async () => {
      const big = { 'a.bas': ${JSON.stringify(PARTS())} }, got = [];
      const early = async (what, options, alter) => {
        let most = 0;
        const builder = new qbrtRun.Builder({ ...options, onprogress: (...at) => options.onprogress?.(builder, ...at) });
        window.__alter = (m) => { most = Math.max(most, __busy()); alter?.(m); };
        const kind = await builder.build('a.bas', big).then(() => 'built', (e) => e.kind);
        got.push([what, kind, most, __busy(), __alive()].join(' '));
        window.__alter = null;
      };
      await early('end', {});
      await early('stop', { onprogress: (b, step, done) => { if (step === 'compile' && done === 1) setTimeout(() => b.cancel()); } });
      await early('error', {}, (m) => { for (const f in m.files) if (m.tool === 'clang' && f.endsWith('program.2.c')) m.files[f] = new TextEncoder().encode('int broken(void) { return nothing; }'); });
      const long = ${JSON.stringify(SLOW)};
      await early('time', { seconds: 2 }, (m) => { for (const f in m.files) if (m.tool === 'clang' && /[.][0-9]+[.]c$/.test(f)) m.files[f] = new TextEncoder().encode(long); });
      return got.join('\\n');
    })()`);
    expect('how a build ended, the most workers at work, those still at work, and still there', got, 'end built 2 0 0\nstop stopped 2 0 0\nerror c 2 0 0\ntime time 2 0 0');
  },

  // Loops that never wait: qbooster --watchdog lets the page's Stop in
  async stoprun(t) {
    for (const [what, source] of [['DO', 'DO\nLOOP\n'], ['GOTO', 'a:\nGOTO a\n'], ['FOR', '$CONSOLE:ONLY\nFOR i&& = 1 TO 100000000000\nNEXT\n'], ...ENDLESS]) {
      await t.start(source);
      const s = await t.wait('running', 'error');
      expect(what + ' running', [s.state, s.stop].join(), 'running,true');
      await sleep(what.startsWith('PRINT') ? 3000 : 500); // the loop has begun
      expect('its state', (await t.state()).state, 'running');
      const at = Date.now();
      await t.click('stop');
      const stopped = await t.wait('idle');
      if (Date.now() - at > 1000)
        expect(what + ': the time to stop', Date.now() - at, 'at most 1000 ms');
      expect('after Stop', [stopped.status, stopped.frames, stopped.run, stopped.stop].join(), 'Stopped,0,true,false');
    }
    // the sound goes with the frame, also what is queued
    const sounds = await outputs(t.page);
    await t.start('$CONSOLE:ONLY\nPLAY "MBT60L1CCCCCCCC"\nDO\nLOOP\n');
    await t.wait('running', 'error');
    await until('the tune', () => t.inFrame('typeof qbrtPage === "object" && !!Module.qbrtState?.().audio && Module.qbrtState().audioEnd > Module.qbrtState().audio.currentTime + 5').catch(() => false));
    expect('the sound output of a tune', await sounds(), 'running');
    await t.click('stop');
    await t.wait('idle');
    await until('the sound output to go with Stop', async () => await sounds() === '', 5000).catch(() => {});
    expect('the sound outputs after Stop', await sounds(), '');
    await t.works('Stop');
    // Run while a program runs starts the new one
    await t.start('DO\nLOOP\n');
    await t.wait('running');
    await t.works('Run during a run');
    expect('frames', (await t.state()).frames, 1);
  },

  // A loop that lets nothing in (docs/adr/1062-*.md, RESUME). With a process for the frame, which a
  // browser with site isolation gives it, the page still works.
  async stopstuck(t) {
    await t.start('ON ERROR GOTO h\nERROR 5\nEND\nh:\nRESUME\n');
    await t.wait('running', 'error');
    await sleep(500);
    await t.click('stop');
    expect('after Stop', (await t.wait('idle')).status, 'Stopped');
    const s = await t.run('$CONSOLE:ONLY\nPRINT 1\nSYSTEM\n');
    expect('a run after it', s.state + s.code, 'ended0');
  },

  // What a program could do if it broke out of WebAssembly: nothing of this page or its site
  async isolation(t) {
    await t.page.eval('localStorage.setItem("k", "v"); document.cookie = "c=1"; 1');
    await t.start('DO: _LIMIT 30: LOOP\n');
    const s = await t.wait('running', 'error');
    if (!expect('a program in its frame', s.state + s.message, 'running'))
      return;
    await until('the program', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.phase === "running"'));
    expect('the origin', await t.inFrame('self.origin'), 'null');
    for (const [what, js] of [['the page', 'parent.document.title'], ['its state', 'parent.qbrtRun'], ['storage', 'localStorage.length'], ['cookies', 'document.cookie'],
      ['databases', 'indexedDB.open("x")'], ['leaving the page', 'top.location = "about:blank"']])
      expect(what, await t.inFrame(`(() => { try { ${js}; return 'allowed'; } catch (e) { return e.name; } })()`), 'SecurityError');
    expect('a window', await t.inFrame('String(window.open("about:blank"))'), 'null');
    expect('a file of the site', await t.inFrame('fetch(new URL("../index.html", location.href)).then(() => "allowed", (e) => e.name)'), 'TypeError');
    // messages from elsewhere than the frame change nothing
    await t.page.eval('window.postMessage({ state: "ended", code: 9 }, "*"); 1');
    await sleep(200);
    expect('the state after a message of another window', (await t.state()).state, 'running');
  },

  // The frame's page runs nothing outside a sandbox, and in it only what the page around it sends.
  async framed(t) {
    const got = await t.page.eval(`(async () => {
      const got = [], here = new URL('program/index.html', location.href).href;
      const other = here.replace('127.0.0.1', 'localhost');
      const given = () => ({ wasm: new Uint8Array(8), glue: new TextEncoder().encode('parent.postMessage({ state: "ran " + self.origin }, "*")') });
      const frame = async (what, src, sandbox, use) => {
        const f = document.createElement('iframe'), said = [];
        const hear = (e) => { if (e.source === f.contentWindow) said.push(e.data.state + (e.data.text ? ' ' + e.data.text : '')); };
        window.addEventListener('message', hear);
        if (sandbox)
          f.setAttribute('sandbox', 'allow-scripts');
        f.src = src;
        const loaded = new Promise((done) => { f.onload = done; });
        document.body.append(f);
        await loaded;
        await use(f.contentWindow);
        await new Promise((done) => setTimeout(done, 1000));
        got.push(what + ': ' + said.join(', '));
        window.removeEventListener('message', hear);
        f.remove();
      };
      const send = (w) => w.postMessage(given(), '*');
      await frame('of this site', here, false, send);
      await frame('of another site', other, false, send);
      await frame('sandboxed', here, true, send);
      await frame('sandboxed, a message of another window', here, true, async (w) => {
        const g = document.createElement('iframe');
        g.setAttribute('sandbox', 'allow-scripts');
        const index = [...Array(window.length).keys()].find((i) => window[i] === w);
        g.srcdoc = '<script>parent.frames[' + index + '].postMessage({ wasm: 1, glue: "parent.postMessage({ state: String.fromCharCode(33) }, String.fromCharCode(42))" }, "*")<' + '/script>';
        const loaded = new Promise((done) => { g.onload = done; });
        document.body.append(g);
        await loaded;
        g.remove();
      });
      return got.join('\\n');
    })()`);
    expect('frames', got, ['of this site: failed its frame is not sandboxed', 'of another site: failed its frame is not sandboxed',
      'sandboxed: loading, waiting, ran null', 'sandboxed, a message of another window: loading, waiting'].join('\n'));
  },

  // Script in the frame can send the page anything: it is ignored, or shown, and Stop still works.
  async messages(t) {
    const send = async (...messages) => {
      await t.inFrame(messages.map((m) => `parent.postMessage(${m}, '*');`).join('') + '1');
      await sleep(300);
      return t.state();
    };
    await t.start('DO: _LIMIT 30: LOOP\n');
    await t.wait('running', 'error');
    await until('the program', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.phase === "running"'));
    const s = await send('null', '5', '"ended"', '[]', '{}', '{ state: {} }', '{ state: "toString" }', '{ state: "__proto__" }', '{ state: "ended" }', '{ state: "ended", code: "<b>" }',
      '{ state: "crashed" }', '{ state: "crashed", text: {} }', '{ state: "failed", text: 1 }', '{ state: "waiting" }', '{ state: "waiting" }');
    expect('after malformed messages', [s.state, s.status, s.error, s.frames, s.stop].join(), 'running,Running,,1,true');
    expect('exceptions in the page', t.log.filter((l) => l.startsWith('exception')).join(), '');
    const ended = await send('{ state: "ended", code: 0 }');
    if (!expect('after a false end', [ended.state, ended.frames, ended.run, ended.stop].join(), 'ended,1,true,true'))
      return;
    await t.click('stop');
    const stopped = await t.wait('idle');
    expect('after Stop', [stopped.status, stopped.frames, stopped.stop].join(), 'Stopped,0,false');
    await t.start('DO: _LIMIT 30: LOOP\n');
    await t.wait('running', 'error');
    await until('the program', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.phase === "running"'));
    const crashed = await send('{ state: "crashed", text: "<b>x</b>".repeat(1e6) }');
    expect('after a false crash', [crashed.state, crashed.error, crashed.frames, crashed.stop, crashed.message.length < 11000, crashed.message.includes('<b>x</b>')].join(), 'error,crash,1,true,true,true');
    await t.click('stop');
    expect('after Stop', (await t.wait('idle')).frames, 0);
    await t.works('false messages');
  },

  // The parts of a program are compiled in two workers while the page stays responsive, and after a
  // change only the changed part is compiled.
  async parts(t) {
    await t.page.eval('window.__gap = 0; { let last = performance.now(); setInterval(() => { const now = performance.now(); if (qbrtRun.state === "building") __gap = Math.max(__gap, now - last); last = now; }, 10); } 1');
    const clang = async () => (await t.page.eval('__runs.splice(0)')).filter((r) => r.startsWith('clang')).map((r) => r.slice(6)).sort();
    const all = await t.run(PARTS());
    const first = await clang();
    expect('a program in parts', [all.state, all.built?.parts > 2, all.built?.parts === first.length].join(), 'ended,true,true');
    const output = await t.output();
    expect('its output', output, /^ \d+  \d+  \d+  5 \n$/);
    const gap = await t.page.eval('__gap');
    expect(`the page's longest pause during the build, ${Math.round(gap)} ms, is under 1 s`, gap < 1000, true);
    const same = await t.run(PARTS());
    expect('the same program', [same.state, (await clang()).length].join(), 'ended,0');
    const changed = await t.run(PARTS('a(7) = a(7) + 1'));
    const names = await clang();
    expect('one procedure changed', [changed.state, names.length, first.includes(names[0])].join(), 'ended,1,true');
    expect('its output differs', await t.output() !== output, true);
    // a type that all parts share, and few name
    const typed = await t.run(PARTS('a(7) = a(7) + 1', 'DOUBLE'));
    expect('a field of a shared TYPE changed', [typed.state, (await clang()).join() === first.join()].join(), 'ended,true');
    expect('its output', await t.output(), /^ \d+  \d+  7\.5  5 \n$/);
    return `${first.length} parts in ${Math.round(all.built.ms.compile)} ms, one again in ${Math.round(changed.built.ms.compile)} ms; longest pause of the page ${Math.round(gap)} ms`;
  },

  // A function with more than 50,000 locals: the browser refuses the module as clang's -O0 writes it, and the
  // page says why. The Builder compiles such a part a second time. Here that is tested with a lower limit: the
  // interim compiler takes minutes for a function that has so many locals (scripts/web-kit-test.sh runs one).
  // The values of conformance/fp_const_calls.bas change when clang evaluates or fuses them, which the second
  // compile must not do, and the last line is true only when a subtraction keeps the sign of a NaN. Each of its
  // two steps can be stopped, by Stop and by the time limit; the check memory has both without memory.
  async locals(t) {
    const builder = (locals) => t.page.eval(`qbrtRun.builder = new qbrtRun.Builder({ locals: ${locals} }); __runs.length = 0; 1`);
    await builder('Infinity');
    const refused = await t.run(`$CONSOLE:ONLY\nDEFINT A-Z\nDIM x AS LONG\n${'x = x + -a + -b + -c + -a + -b + -c + -a\n'.repeat(6000)}PRINT x\nSYSTEM\n`);
    expect('too many locals', [refused.state, refused.error, refused.message].join('|'), /^error\|module\|Internal error: the browser cannot run the compiled program\.\s+.*local count too large/);
    const values = readFileSync('conformance/fp_const_calls.bas', 'utf8').replace(/^(\$CONSOLE:ONLY|SYSTEM)\n/gm, '');
    const source = `$CONSOLE:ONLY\nDIM a(9) AS LONG, n AS DOUBLE\n${'a(1) = a(1) + 1\n'.repeat(50)}PRINT a(1) / 4\n${values}` +
      'n = 1D+308: n = n * 10: n = n - n\nPRINT STR$(n) = STR$(x * x - n)\nSYSTEM\n';
    for (const [locals, tools] of [[2000, 'qbooster,clang program.c,wasm-ld'], [100, 'qbooster,clang program.c,clang program.c,clang program.bc,wasm-ld']]) {
      await builder(locals);
      const s = await t.run(source);
      if (expect(`with at most ${locals} locals`, [s.state, s.message, s.code].join('|'), 'ended||0'))
        expect('its output', await t.output(), ' 12.5 \n' + readFileSync('conformance/expected/fp_const_calls.txt', 'utf8') + '-1 \n');
      expect('its tools', (await t.page.eval('__runs')).join(), tools);
    }
    // Stop and the time limit in each step of the second compile
    for (const step of STEPS) {
      await t.page.eval('qbrtRun.builder = new qbrtRun.Builder({ locals: 100 }); 1');
      await t.page.eval(insteadOf(step, SLOW));
      await t.start(source);
      await until('the step ' + step[0], async () => await t.page.eval('__runs.join()') === step[2], 60000);
      expect('during ' + step[0], [(await t.state()).state, await t.page.eval('__busy()')].join(), 'building,1');
      await t.click('stop');
      const stopped = await t.wait('idle', 'running', 'ended', 'error');
      expect('after Stop in ' + step[0], [stopped.state, stopped.status, stopped.message, await t.page.eval('__busy()'), await t.page.eval('__runs.join()')].join('|'), 'idle|Stopped||0|' + step[2]);
      await t.page.eval('qbrtRun.builder = new qbrtRun.Builder({ locals: 100, seconds: 5 }); __runs.length = 0; 1');
      const slow = await t.run(source);
      expect('over the time limit in ' + step[0], [slow.state, slow.error, await t.page.eval('__busy()'), await t.page.eval('__runs.join()')].join('|'), 'error|time|0|' + step[2]);
      expect('the message', slow.message, /^The C compiler was stopped after 5 seconds \(program\.c\)\. A procedure in it, .* needed a second, slower compile\. Split into shorter procedures, it compiles faster\.$/);
      await t.page.eval('window.__alter = null; 1');
      await t.works('a second compile that was stopped');
    }
  },

  // apps/deepcable from its source, with its own test hooks: the frames and the trace must be those of
  // the qb64pe build, which a normal build gives too (scripts/oracle-programs.sh).
  async deepcable(t) {
    const dir = 'conformance/oracle-programs/deepcable/', keys = readFileSync(dir + 'deep.keys.txt', 'utf8');
    const want = readFileSync(dir + 'expected/main.txt', 'utf8').split('\n').map((l) => /^([0-9a-f]{64}) \d+ (deep-\S+)$/.exec(l)).filter(Boolean).map((m) => m[2] + ' ' + m[1]).sort();
    await t.page.eval(`qbrtRun.build('deepcable.bas', { 'deepcable.bas': ${JSON.stringify(readFileSync('apps/deepcable/deepcable.bas', 'utf8'))} },
      { args: ['--seed', '7', '--script', 'deep.keys.txt'], files: { '/app/deep.keys.txt': ${JSON.stringify(keys)} } }); 1`);
    const s = await t.wait('ended', 'error');
    expect('deepcable', [s.state, s.message, s.code].join(), 'ended,,0');
    const made = await t.inFrame(`FS.readdir('/app').filter((n) => n.startsWith('deep-')).map((n) => [n, btoa(Array.from(FS.readFile('/app/' + n), (b) => String.fromCharCode(b)).join(''))])`);
    const got = made.map(([n, b]) => n + ' ' + createHash('sha256').update(Buffer.from(b, 'base64')).digest('hex')).sort();
    expect('the number of files', want.length > 10, true);
    expect('its files', got.join('\n'), want.join('\n'));
    return `${got.length} files as qb64pe's; first output after ${Math.round(s.times.output)} ms`;
  },
};
// Checks of a page whose files scripts/web-pack.mjs has moved, run by name only
const PACKED = ['packed'];
// what a program's page gets from its config; the run page has none
const CAPITALS = `{ let config; Object.defineProperty(window, 'qbrtConfig', { configurable: true, get: () => config,
  set: (c) => { config = Object.assign(c, { touch: { keyboard: { capitals: true } } }); } }); }`;
const NOJSPI = 'delete WebAssembly.Suspending; delete WebAssembly.promising;';
const chromes = { memory: ['--js-flags=--wasm-max-mem-pages=560'], noroom: ['--js-flags=--wasm-max-mem-pages=560'], stopstuck: ['--site-per-process'] };

let failed = 0;
for (const name of names.length ? names : Object.keys(checks).filter((n) => !PACKED.includes(n))) {
  if (!checks[name]) {
    console.error('web-run-test: no check ' + name);
    process.exit(2);
  }
  const start = Date.now();
  let browser, tab, note = '';
  failures = [];
  try {
    browser = await (opt.firefox ? Firefox.launch(opt.firefox, { touch: ['capitals', 'editing'].includes(name) }) : Browser.launch(opt.chrome, { args: chromes[name] ?? [] }));
    tab = await Tab.open(browser, name === 'nojspi' ? NOJSPI : ['phone', 'editing'].includes(name) ? VIEW : name === 'capitals' ? CAPITALS : '');
    // a page that hangs answers nothing; faults waits for each file that does not come
    const seconds = name === 'faults' ? 900 : 240;
    const late = sleep(seconds * 1000).then(() => { throw new Error(`no result after ${seconds} s`); });
    late.catch(() => {});
    note = await Promise.race([checks[name](tab), late]) ?? '';
  } catch (e) {
    failures.push(e.stack);
  } finally {
    await browser?.close();
  }
  console.log(`web-run-test ${name}: ${failures.length ? 'FAIL' : 'ok'} (${((Date.now() - start) / 1000).toFixed(1)} s)${note && ': ' + note}`);
  if (failures.length) {
    failed++;
    for (const f of failures)
      console.log('  ' + f);
    for (const l of (tab?.log ?? []).slice(-10))
      console.log('  log: ' + l.slice(0, 300));
  }
}
console.log(`web-run-test: ${failed ? failed + ' failed' : 'all passed'}`);
process.exit(failed ? 1 : 0);
