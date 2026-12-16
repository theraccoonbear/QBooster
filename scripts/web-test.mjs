// Runs a page built by scripts/web-build.sh in headless Chrome and checks it
// (scripts/web-test.sh; docs/adr/1066-*.md).
//
// usage: node scripts/web-test.mjs --chrome BIN --url URL --wasm jspi|asyncify --check case|sss|persist|run
//            [--case conformance/NAME.bas] [--expected conformance/expected/NAME.txt] [--shot FILE]
//            [--compare FILE [--ignore REGEX]] [--name NAME] [--other URL]
//
//   case  a conformance input case built for the browser: its input script
//         (the "'> " lines, docs/adr/1055-*.md) is played into the page as a
//         person would, Chrome's own key and mouse events (DevTools
//         Input.dispatchKeyEvent and dispatchMouseEvent; the keys as the
//         KeyboardEvent.code of the physical key), and its console output
//         must equal the blessed output. A "wait FILE" waits for FILE in the
//         program's directory (/app) in its file system.
//   sss   SSS's game: it starts, shows frames, takes keys, plays audio and
//         reports no error over 600 frames, and its settings directory is
//         in the page's kept files; the frame rate is printed.
//   persist  files a program leaves are there after the page is reloaded
//         (persist() below; docs/adr/1067-*.md).
//   run   a program runs to its end with status 0 (run() below): the HTTP
//         programs against SSS's mock server.
// Prints one line per finding; exits 0 when the check passes.
import { readFileSync, writeFileSync } from 'node:fs';
import { Browser, sleep, until } from './web-cdp.mjs';

const opt = {};
for (let i = 2; i < process.argv.length; i += 2)
  opt[process.argv[i].replace(/^--/, '')] = process.argv[i + 1];
for (const k of ['chrome', 'url', 'wasm', 'check'])
  if (!opt[k]) {
    console.error('usage: web-test.mjs --chrome BIN --url URL --wasm jspi|asyncify --check case|sss [--case F --expected F] [--shot F]');
    process.exit(2);
  }

const what = opt.name || (opt.case ? opt.case.replace(/.*\//, '').replace(/\.bas$/, '') : opt.check);
const logs = [];
const say = (s) => console.log(`web-test ${what} ${opt.wasm}: ${s}`);
let failed = false;
const fail = (s) => { failed = true; say('FAIL ' + s); };

// After the tables below are defined: see the end of the file.
async function main() {
  const b = await Browser.launch(opt.chrome, { log: (s) => logs.push(s) });
  try {
    const page = await b.page(opt.url + (opt.url.includes('?') ? '&' : '?') + 'wasm=' + opt.wasm);
    await begin(page);

    if (opt.check === 'case')
      await runCase(page);
    else if (opt.check === 'sss')
      await sss(page);
    else if (opt.check === 'persist')
      await persist(page);
    else if (opt.check === 'run')
      await run(page);
    else
      throw new Error('no check ' + opt.check);

    if (opt.shot) {
      const png = await page.send('Page.captureScreenshot', { format: 'png' });
      writeFileSync(opt.shot, Buffer.from(png.data, 'base64'));
    }
    page.close();
  } catch (e) {
    fail(e.message);
  } finally {
    await b.close();
  }
  if (failed && logs.length)
    console.log(logs.slice(-20).map((l) => '  ' + l).join('\n'));
  say(failed ? 'failed' : `passed (${b.version.Browser})`);
  process.exit(failed ? 1 : 0);
}

// Waits for the page to load its build, then starts the program as a person
// would: a click on the overlay.
async function begin(page) {
  await until('the page to be ready', () => page.eval(`window.qbrtPage && (qbrtPage.phase === 'ready' || qbrtPage.phase === 'error')`), 60000);
  const p0 = await page.eval('qbrtPage');
  if (p0.phase === 'error')
    throw new Error('the page failed: ' + p0.errors);
  if (p0.mechanism !== opt.wasm)
    fail(`the page loaded ${p0.mechanism}, not ${opt.wasm}`);
  await page.mouse('mousePressed', 5, 5, 'left', { buttons: 1 });
  await page.mouse('mouseReleased', 5, 5, 'left');
  await until('the program to run', () => page.eval(`qbrtPage.phase !== 'ready'`));
}

// Waits for the program to end; returns the page's report.
async function ended(page, ms = 60000) {
  await until('the program to end', () => page.eval(`qbrtPage.phase !== 'running'`), ms);
  return page.eval(`({ ...qbrtPage, storage: Module.qbrtState().storage &&
    { state: Module.qbrtState().storage.state, error: Module.qbrtState().storage.error } })`);
}

// persist: the program (conformance/files_persist.bas, built with --args once
// and its directory under a kept one) is loaded once per "--- run N" section
// of its blessed output, the page reloaded in between, in one browser
// profile: load N must print section N, which qb64pe printed for the Nth run
// over the files the runs before left.
async function persist(page) {
  const sections = [];
  for (const line of readFileSync(opt.expected, 'utf8').split('\n')) {
    if (/^--- run +\d+ *$/.test(line))
      sections.push('');
    else if (sections.length && line !== '')
      sections[sections.length - 1] += line + '\n';
  }
  if (sections.length < 2)
    throw new Error(opt.expected + ' has no "--- run N" sections');
  // the loads: [page, run]; with --other URL (the same build under another
  // directory of the same origin), that page is loaded after the first run
  // and must start afresh with run 1, and the first page then goes on with
  // run 2: each page directory keeps its own files
  const url = (u) => u + (u.includes('?') ? '&' : '?') + 'wasm=' + opt.wasm;
  const loads = sections.map((_, i) => [opt.url, i]);
  if (opt.other)
    loads.splice(1, 0, [opt.other, 0]);
  for (let i = 0; i < loads.length; i++) {
    const [at, n] = loads[i];
    if (i > 0) {
      await page.send('Page.navigate', { url: url(at) });
      await begin(page);
    }
    const p = await ended(page);
    const which = `load ${i + 1} (${new URL(at).pathname})`;
    if (p.storage?.state !== 'persistent')
      fail(`${which}: the files are not kept: ${JSON.stringify(p.storage)}`);
    if (p.output !== sections[n]) {
      fail(`${which} printed other than run ${n + 1} of ${opt.expected}`);
      console.log('--- page\n' + p.output + '--- blessed\n' + sections[n] + '---');
    }
    if (p.exitCode !== 0 || p.errors)
      fail(`${which}: exit status ${p.exitCode}, stderr ${p.errors}`);
    await until('the files to be written back', () => page.eval('Module.qbrtStorageIdle()'), 30000);
  }
  say(`${loads.length} loads, each printed its run` + (opt.other ? '; the other page directory started afresh' : ''));
}

// run: the program runs to its end with status 0 and nothing on stderr; with
// --compare FILE its output must equal FILE's, leaving out the lines that
// match --ignore REGEX in both.
async function run(page) {
  const p = await ended(page, 120000);
  if (p.exitCode !== 0 || p.errors)
    fail(`exit status ${p.exitCode}, stderr ${p.errors}`);
  if (opt.compare) {
    const ignore = opt.ignore ? new RegExp(opt.ignore) : null;
    const keep = (s) => s.split('\n').filter((l) => !ignore || !ignore.test(l)).join('\n');
    const want = readFileSync(opt.compare, 'utf8');
    if (keep(p.output) !== keep(want)) {
      fail('the output differs from ' + opt.compare);
      console.log('--- page\n' + p.output + '--- ' + opt.compare + '\n' + want + '---');
    } else if (ignore) {
      // the lines not compared, for the record
      for (const l of p.output.split('\n').filter((x) => ignore.test(x)))
        console.log('  | ' + l);
    }
  }
  if (!opt.compare || failed)
    console.log(p.output.split('\n').map((l) => '  | ' + l).join('\n'));
}

// The page position of screen pixel (x, y): where the canvas draws it.
function screenToPage(page, x, y) {
  return page.eval(`(() => { const c = document.getElementById('canvas'), r = c.getBoundingClientRect();
    return [r.left + (${x} + 0.5) * r.width / c.width, r.top + (${y} + 0.5) * r.height / c.height]; })()`);
}

// X keysym names (the input script's) as the key a browser reports: the
// KeyboardEvent.code of the physical key, and its key value unshifted
// and shifted (the "us" layout)
const keyTable = (() => {
  const t = {
    Return: ['Enter', 'Enter'], Escape: ['Escape', 'Escape'], BackSpace: ['Backspace', 'Backspace'],
    Tab: ['Tab', 'Tab'], space: ['Space', ' '], minus: ['Minus', '-', '_'], equal: ['Equal', '=', '+'],
    bracketleft: ['BracketLeft', '[', '{'], bracketright: ['BracketRight', ']', '}'],
    backslash: ['Backslash', '\\', '|'], semicolon: ['Semicolon', ';', ':'], apostrophe: ['Quote', "'", '"'],
    grave: ['Backquote', '`', '~'], comma: ['Comma', ',', '<'], period: ['Period', '.', '>'],
    slash: ['Slash', '/', '?'], Caps_Lock: ['CapsLock', 'CapsLock'], Print: ['PrintScreen', 'PrintScreen'],
    Scroll_Lock: ['ScrollLock', 'ScrollLock'], Pause: ['Pause', 'Pause'], Insert: ['Insert', 'Insert'],
    Home: ['Home', 'Home'], Prior: ['PageUp', 'PageUp'], Delete: ['Delete', 'Delete'], End: ['End', 'End'],
    Next: ['PageDown', 'PageDown'], Right: ['ArrowRight', 'ArrowRight'], Left: ['ArrowLeft', 'ArrowLeft'],
    Down: ['ArrowDown', 'ArrowDown'], Up: ['ArrowUp', 'ArrowUp'], Num_Lock: ['NumLock', 'NumLock'],
    KP_Divide: ['NumpadDivide', '/'], KP_Multiply: ['NumpadMultiply', '*'], KP_Subtract: ['NumpadSubtract', '-'],
    KP_Add: ['NumpadAdd', '+'], KP_Enter: ['NumpadEnter', 'Enter'], KP_0: ['Numpad0', 'Insert'],
    KP_Delete: ['NumpadDecimal', 'Delete'], less: ['IntlBackslash', '<', '>'], Menu: ['ContextMenu', 'ContextMenu'],
    Control_L: ['ControlLeft', 'Control'], Shift_L: ['ShiftLeft', 'Shift'], Alt_L: ['AltLeft', 'Alt'],
    Super_L: ['MetaLeft', 'Meta'], Control_R: ['ControlRight', 'Control'], Shift_R: ['ShiftRight', 'Shift'],
    Alt_R: ['AltRight', 'Alt'], Super_R: ['MetaRight', 'Meta'],
  };
  const kp = ['End', 'ArrowDown', 'PageDown', 'ArrowLeft', 'Clear', 'ArrowRight', 'Home', 'ArrowUp', 'PageUp'];
  for (let i = 1; i <= 9; i++)
    t['KP_' + i] = ['Numpad' + i, kp[i - 1]];
  for (let i = 1; i <= 12; i++)
    t['F' + i] = ['F' + i, 'F' + i];
  const shifted = ')!@#$%^&*(';
  for (let i = 0; i <= 9; i++)
    t[String(i)] = ['Digit' + i, String(i), shifted[i]];
  for (let i = 0; i < 26; i++) {
    const c = String.fromCharCode(97 + i);
    t[c] = ['Key' + c.toUpperCase(), c, c.toUpperCase()];
  }
  return t;
})();
// DevTools modifier bits for the modifier keys
const modBit = { ShiftLeft: 8, ShiftRight: 8, ControlLeft: 2, ControlRight: 2, AltLeft: 1, AltRight: 1,
                 MetaLeft: 4, MetaRight: 4 };
// X11 buttons as DevTools mouse buttons
const buttonName = { 1: 'left', 2: 'middle', 3: 'right', 8: 'back', 9: 'forward' };
const buttonBit = { left: 1, right: 2, middle: 4, back: 8, forward: 16 };

async function runCase(page) {
  const steps = readFileSync(opt.case, 'utf8').split('\n').filter((l) => l.startsWith("'> "))
    .map((l) => l.slice(3).replace(/#.*/, '').trim().split(/\s+/));
  const down = new Set();
  let pointer = [0, 0], buttons = 0;
  const mods = () => [...down].reduce((m, c) => m | (modBit[c] || 0), 0);
  const key = async (dir, name) => {
    const k = keyTable[name];
    if (!k)
      throw new Error('no key ' + name);
    const [code, plain, shifted] = k;
    if (dir === 'keyDown')
      down.add(code);
    else
      down.delete(code);
    const m = mods();
    await page.key(dir, code, (m & 8) && shifted ? shifted : plain, m);
  };
  for (const [op, a, c] of steps) {
    if (op === 'wait') {
      await until(`${a} in /app`, () => page.eval(`Module.qbrtFS.analyzePath('/app/${a}').exists || qbrtPage.phase !== 'running'`), 30000, 10);
      continue;
    }
    if (op === 'down' || op === 'tap')
      await key('keyDown', a);
    if (op === 'tap')
      await sleep(10);
    if (op === 'up' || op === 'tap')
      await key('keyUp', a);
    if (op === 'move') {
      pointer = await screenToPage(page, +a, +c);
      await page.mouse('mouseMoved', pointer[0], pointer[1], 'none', { buttons });
    }
    if (op === 'press' || op === 'release' || op === 'click') {
      const n = +a;
      if (n >= 4 && n <= 7) {
        // a wheel step: one notch
        if (op !== 'release')
          await page.send('Input.dispatchMouseEvent', { type: 'mouseWheel', x: pointer[0], y: pointer[1],
            deltaX: n === 6 ? -100 : n === 7 ? 100 : 0, deltaY: n === 4 ? -100 : n === 5 ? 100 : 0 });
      } else {
        const bn = buttonName[n];
        if (op !== 'release') {
          buttons |= buttonBit[bn];
          await page.mouse('mousePressed', pointer[0], pointer[1], bn, { buttons });
        }
        if (op === 'click')
          await sleep(10);
        if (op !== 'press') {
          buttons &= ~buttonBit[bn];
          await page.mouse('mouseReleased', pointer[0], pointer[1], bn, { buttons });
        }
      }
    }
    if (op === 'focus')
      await page.eval(`window.dispatchEvent(new FocusEvent('${a === 'in' ? 'focus' : 'blur'}'))`);
    await sleep(10);
  }
  await until('the program to end', () => page.eval(`qbrtPage.phase !== 'running'`), 60000);
  const p = await page.eval('qbrtPage');
  const want = readFileSync(opt.expected, 'utf8');
  if (p.output !== want) {
    fail('the output differs from ' + opt.expected);
    console.log('--- page\n' + p.output + '--- blessed\n' + want + '---');
  }
  if (p.exitCode !== 0)
    fail(`exit status ${p.exitCode}`);
}

async function sss(page) {
  await until('120 frames', () => page.eval(`qbrtPage.frames() >= 120 || qbrtPage.phase !== 'running'`), 60000);
  // keys on the title screen and its menu
  for (const [code, key] of [['Enter', 'Enter'], ['ArrowDown', 'ArrowDown'], ['ArrowUp', 'ArrowUp'], ['Space', ' '], ['Escape', 'Escape']]) {
    await page.key('keyDown', code, key);
    await sleep(80);
    await page.key('keyUp', code, key);
    await sleep(300);
  }
  const f0 = await page.eval('qbrtPage.frames()');
  await sleep(3000);
  const rate = ((await page.eval('qbrtPage.frames()')) - f0) / 3;
  await until('600 frames', () => page.eval(`qbrtPage.frames() >= 600 || qbrtPage.phase !== 'running'`), 120000);
  const p = await page.eval(`({ phase: qbrtPage.phase, frames: qbrtPage.frames(), exit: qbrtPage.exitCode,
    errors: qbrtPage.errors, audio: Module.qbrtState().audio ? Module.qbrtState().audio.state : 'none',
    rate: Module.qbrtState().audio ? Module.qbrtState().audio.sampleRate : 0,
    ahead: Module.qbrtState().audio ? Module.qbrtState().audioEnd - Module.qbrtState().audio.currentTime : 0 })`);
  if (p.phase !== 'running')
    fail(`the program is ${p.phase} (status ${p.exit}) after ${p.frames} frames: ${p.errors}`);
  if (p.errors)
    fail('stderr: ' + p.errors.trim().split('\n').slice(0, 5).join(' | '));
  if (p.audio !== 'running' || !(p.ahead > 0))
    fail(`audio: the context is ${p.audio}, ${p.ahead} s scheduled`);
  // SSS makes its settings directory under $HOME, which the page keeps
  const kept = await page.eval(`({ state: Module.qbrtState().storage.state,
    dir: Module.qbrtFS.analyzePath('/home/web_user/.config/sss').exists })`);
  if (kept.state !== 'persistent' || !kept.dir)
    fail(`settings: storage ${kept.state}, /home/web_user/.config/sss ${kept.dir ? 'made' : 'missing'}`);
  // the canvas shows something: more than a few colours
  const colours = await page.eval(`(() => { const c = document.getElementById('canvas');
    const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; const s = new Set();
    for (let i = 0; i < d.length; i += 4 * 7) s.add(d[i] << 16 | d[i + 1] << 8 | d[i + 2]); return s.size; })()`);
  if (colours < 4)
    fail(`the canvas has ${colours} colours`);
  say(`${p.frames} frames, ${rate.toFixed(1)} per second; audio ${p.audio} at ${p.rate} Hz, ` +
      `${(p.ahead * 1000).toFixed(0)} ms scheduled; ${colours} colours sampled`);
}

await main();
