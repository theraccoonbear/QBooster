// Runs a page built by scripts/web-build.sh in headless Chrome and checks it
// (scripts/web-test.sh; docs/adr/1066-*.md).
//
// usage: node scripts/web-test.mjs --chrome BIN --url URL --wasm jspi|asyncify --check case|touch|pads|sss|sssnet|persist|run
//            [--case FILE.bas] [--expected FILE.txt] [--shot FILE] [--touch 1]
//            [--compare FILE [--ignore REGEX]] [--name NAME] [--other URL]
//
//   case  a conformance input case built for the browser: its input script
//         (the "'> " lines, docs/adr/1055-*.md) is played into the page as a
//         person would, Chrome's own key and mouse events (DevTools
//         Input.dispatchKeyEvent and dispatchMouseEvent; the keys as the
//         KeyboardEvent.code of the physical key), and its console output
//         must equal the blessed output. A "wait FILE" waits for FILE in the
//         program's directory (/app) in its file system. With --touch 1 the
//         page is on a touch screen and is started with a tap, and the left
//         button is a finger (Input.dispatchTouchEvent): it goes down at the
//         pointer's position on "press 1", moves with "move" while down and
//         lifts on "release 1"; a script that moves the pointer with no
//         button held except right before a press, or uses another button,
//         cannot be played so.
//   touch runtime/tests/pads/touch.bas on a phone's screen (844 by 390, in
//         landscape): the touch controls come on by themselves, a sequence
//         of taps on them and drags of the stick is played as touches, and
//         the output must equal the expected file (runtime/tests/pads/
//         touch.txt, which scripts/pad-test.sh checks against the same
//         sequence as a QBRT_PADS script; docs/adr/1071-*.md).
//   pads  runtime/tests/browser/pads.bas, which prints what it sees of the
//         controllers (_DEVICES, _DEVICE$, _BUTTON, _AXIS), against synthetic
//         gamepads (navigator.getGamepads replaced): the standard mapping's
//         translation of every control, a pad that is held at first sight,
//         disconnect, reconnect and a new pad at the same index with input
//         held, blur and hiding, and a pad with another mapping (pads()
//         below; docs/adr/1498-*.md). With --touch 1, on a phone's screen:
//         the touch controls' numbering equals a standard gamepad's.
//   sss   SSS's game: it starts, shows frames, takes keys, plays audio and
//         reports no error over 600 frames, and its settings directory is
//         in the page's kept files; the frame rate is printed. With
//         --touch 1, on a phone's screen in landscape and then in portrait:
//         the touch controls are on and cover neither the canvas nor each
//         other, lie inside the viewport, and taps on them are taken; the
//         screenshot (--shot) is taken in each orientation.
//   sssnet  SSS built with an unreachable telemetry server and started with
//         no arguments: it is answered through the data notice and callsign
//         prompt, its leaderboard request fails in the browser, and it keeps
//         running without a message on stderr (sssNet() below).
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
    console.error('usage: web-test.mjs --chrome BIN --url URL --wasm jspi|asyncify --check case|touch|pads|sss|sssnet|persist|run [--case F] [--expected F] [--shot F] [--touch 1] [--compare F [--ignore RE]] [--name N] [--other URL]');
    process.exit(2);
  }
const touch = opt.touch === '1' || opt.check === 'touch';
// a phone in landscape and in portrait, CSS pixels
const PHONE = [844, 390], PORTRAIT = [390, 844];

const what = (opt.name || (opt.check !== 'touch' && opt.case ? opt.case.replace(/.*\//, '').replace(/\.bas$/, '') : opt.check)) +
  (touch && opt.check !== 'touch' ? ' (touch)' : '');
const logs = [];
const say = (s) => console.log(`web-test ${what} ${opt.wasm}: ${s}`);
let failed = false;
const fail = (s) => { failed = true; say('FAIL ' + s); };

// After the tables below are defined: see the end of the file.
async function main() {
  const b = await Browser.launch(opt.chrome, { log: (s) => logs.push(s) });
  try {
    const page = await b.page(opt.url + (opt.url.includes('?') ? '&' : '?') + 'wasm=' + opt.wasm);
    if (touch)
      await page.touchScreen(...(opt.check === 'case' ? [] : PHONE));
    if (opt.check === 'sssnet')
      await page.eval(`(() => { const f = window.fetch; window.qbFetches = [];
        window.fetch = (...a) => { const e = { url: String(a[0]), method: (a[1] && a[1].method) || 'GET', state: 'pending' };
          if (new URL(e.url, location.href).origin === location.origin) return f.apply(window, a);
          window.qbFetches.push(e);
          return f.apply(window, a).then((r) => { e.state = 'ok'; return r; }, (x) => { e.state = 'rejected ' + x.name; throw x; }); }; })()`);
    if (opt.check === 'pads')
      await page.eval(FAKE_PADS);
    await begin(page);

    if (opt.check === 'case')
      await runCase(page);
    else if (opt.check === 'pads')
      await pads(page);
    else if (opt.check === 'touch')
      await touchPad(page);
    else if (opt.check === 'sss')
      await sss(page);
    else if (opt.check === 'sssnet')
      await sssNet(page);
    else if (opt.check === 'persist')
      await persist(page);
    else if (opt.check === 'run')
      await run(page);
    else
      throw new Error('no check ' + opt.check);

    if (opt.shot && !(touch && opt.check === 'sss')) {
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
  // the user's gesture: a click on the overlay, or a tap on a touch screen
  if (touch) {
    await page.finger('start', 0, 5, 5);
    await page.finger('end', 0);
  } else {
    await page.mouse('mousePressed', 5, 5, 'left', { buttons: 1 });
    await page.mouse('mouseReleased', 5, 5, 'left');
  }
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
  for (let i = 0; i < steps.length; i++) {
    const [op, a, c] = steps[i];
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
    if (touch && (op === 'move' || op === 'press' || op === 'release' || op === 'click')) {
      // the left button as a finger: down at the pointer, moved while down
      if (op === 'move') {
        pointer = await screenToPage(page, +a, +c);
        if (buttons)
          await page.finger('move', 1, pointer[0], pointer[1]);
        else if (steps[i + 1]?.[0] !== 'press')
          throw new Error(`step ${i + 1}: a move with no finger down, not before a press, cannot be a touch`);
      } else if (+a !== 1 || op === 'click') {
        throw new Error(`step ${i + 1}: only presses and releases of button 1 can be touches`);
      } else if (op === 'press') {
        buttons = 1;
        await page.finger('start', 1, pointer[0], pointer[1]);
      } else {
        buttons = 0;
        await page.finger('end', 1);
      }
    } else if (op === 'move') {
      pointer = await screenToPage(page, +a, +c);
      await page.mouse('mouseMoved', pointer[0], pointer[1], 'none', { buttons });
    }
    if (!touch && (op === 'press' || op === 'release' || op === 'click')) {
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
  await endsWithExpected(page);
}

// the program ends with status 0, having printed the expected file
async function endsWithExpected(page) {
  await until('the program to end', () => page.eval(`qbrtPage.phase !== 'running'`), 60000);
  const p = await page.eval('qbrtPage');
  const want = readFileSync(opt.expected, 'utf8');
  if (p.output !== want) {
    fail('the output differs from ' + opt.expected);
    console.log('--- page\n' + p.output + '--- expected\n' + want + '---');
  }
  if (p.exitCode !== 0)
    fail(`exit status ${p.exitCode}`);
}

// The touch controls, in client coordinates: each control's centre, the
// stick's radius.
async function controls(page) {
  await until('the touch controls', () => page.eval(`!!(Module.qbrtState().touch && Module.qbrtState().touch.enabled)`));
  const r = await page.eval('Module.qbrtState().touch.rects()');
  const at = {};
  for (const k of ['a', 'b', 'x', 'y', 'back', 'start', 'stick'])
    at[k] = [Math.round(r[k].x + r[k].w / 2), Math.round(r[k].y + r[k].h / 2)];
  return { at, r, stickR: r.stickR };
}

async function tap(page, at, id = 1) {
  await page.finger('start', id, at[0], at[1]);
  await sleep(30);
  await page.finger('end', id);
  await sleep(30);
}

// The sequence runtime/tests/pads/touch.pads gives as controller events.
async function touchPad(page) {
  const { at, stickR: R } = await controls(page);
  for (const k of ['a', 'b', 'x', 'y', 'back'])
    await tap(page, at[k]);
  await page.finger('start', 1, ...at.a);
  await sleep(30);
  await page.finger('start', 2, ...at.b);
  await sleep(30);
  await page.finger('end', 1);
  await sleep(30);
  await page.finger('end', 2);
  await sleep(30);
  const [sx, sy] = at.stick;
  await page.finger('start', 3, sx, sy);
  await sleep(30);
  await page.finger('move', 3, sx + R, sy);
  await sleep(30);
  await page.finger('move', 3, sx, sy - 2 * R);
  await sleep(30);
  await tap(page, at.a, 1);
  await page.finger('end', 3);
  await sleep(30);
  await tap(page, at.start);
  await endsWithExpected(page);
}

// On a touch screen: the controls cover neither the canvas nor each other
// and lie in the viewport; the canvas takes a fair part of it.
async function touchLayout(page, label) {
  const { r } = await controls(page);
  const v = await page.eval(`(() => { const c = document.getElementById('canvas').getBoundingClientRect();
    return { w: innerWidth, h: innerHeight, c: { x: c.left, y: c.top, w: c.width, h: c.height } }; })()`);
  const meet = (p, q) => p.x < q.x + q.w && q.x < p.x + p.w && p.y < q.y + q.h && q.y < p.y + p.h;
  const keys = ['a', 'b', 'x', 'y', 'back', 'start', 'stick'];
  // the face buttons are circles: their boxes' corners may overlap
  const face = new Set(['a', 'b', 'x', 'y']);
  const touches = (k, k2) => {
    if (!face.has(k) || !face.has(k2))
      return meet(r[k], r[k2]);
    const p = r[k], q = r[k2];
    return Math.hypot(p.x + p.w / 2 - q.x - q.w / 2, p.y + p.h / 2 - q.y - q.h / 2) < (p.w + q.w) / 2;
  };
  for (const k of keys) {
    if (meet(r[k], v.c))
      fail(`${label}: the ${k} control covers the canvas`);
    if (r[k].x < 0 || r[k].y < 0 || r[k].x + r[k].w > v.w || r[k].y + r[k].h > v.h)
      fail(`${label}: the ${k} control is outside the ${v.w} by ${v.h} viewport`);
    for (const k2 of keys)
      if (k < k2 && touches(k, k2))
        fail(`${label}: the ${k} and ${k2} controls overlap`);
  }
  const share = (v.c.w * v.c.h) / (v.w * v.h);
  if (v.c.x < 0 || v.c.y < 0 || v.c.x + v.c.w > v.w + 0.5 || v.c.y + v.c.h > v.h + 0.5 || share < 0.2)
    fail(`${label}: the canvas is at ${JSON.stringify(v.c)} in ${v.w} by ${v.h}`);
  say(`${label}: ${v.w} by ${v.h}, canvas ${v.c.w.toFixed(0)} by ${v.c.h.toFixed(0)} at ${v.c.x.toFixed(0)}, ${v.c.y.toFixed(0)}` +
      ` (${(share * 100).toFixed(0)}% of the viewport), controls clear of it`);
}

async function shot(page, file) {
  const png = await page.send('Page.captureScreenshot', { format: 'png' });
  writeFileSync(file, Buffer.from(png.data, 'base64'));
}

// SSS with the touch controls, in landscape then in portrait: taps on the
// stick, A, B and Start reach the pad (its queue drains: the program read
// them) on the title screen and its menu.
async function sssTouch(page) {
  for (const [label, size] of [['landscape', PHONE], ['portrait', PORTRAIT]]) {
    if (label === 'portrait') {
      await page.send('Emulation.setDeviceMetricsOverride', { width: size[0], height: size[1], deviceScaleFactor: 3, mobile: true });
      await sleep(500);
    }
    await touchLayout(page, label);
    const { at, stickR: R } = await controls(page);
    await page.finger('start', 3, ...at.stick);
    await sleep(80);
    await page.finger('move', 3, at.stick[0], at.stick[1] + R);
    await sleep(300);
    await page.finger('end', 3);
    await sleep(300);
    for (const k of ['a', 'b', 'start', 'start']) {
      await tap(page, at[k]);
      await sleep(300);
    }
    await until('the pad events to be read', () => page.eval('Module.qbrtState().padEvents.length === 0'), 5000);
    if (opt.shot)
      await shot(page, opt.shot.replace(/(\.png)?$/, `-${label}.png`));
  }
}

async function sss(page) {
  await until('120 frames', () => page.eval(`qbrtPage.frames() >= 120 || qbrtPage.phase !== 'running'`), 60000);
  if (touch) {
    await sssTouch(page);
  } else {
    // keys on the title screen and its menu
    for (const [code, key] of [['Enter', 'Enter'], ['ArrowDown', 'ArrowDown'], ['ArrowUp', 'ArrowUp'], ['Space', ' '], ['Escape', 'Escape']]) {
      await page.key('keyDown', code, key);
      await sleep(80);
      await page.key('keyUp', code, key);
      await sleep(300);
    }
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

// SSS built with an unreachable telemetry server (scripts/web-test.sh), started
// with no arguments: the data notice and the callsign prompt are answered,
// the game goes on to its title screen, where it asks for the leaderboard,
// and the request fails in the browser (fetch rejects). The game must still
// run: no error on stderr, no exit, frames keep coming (docs/adr/1067-*.md).
async function sssNet(page) {
  const press = async (code, key, wait = 300) => {
    await page.key('keyDown', code, key);
    await sleep(80);
    await page.key('keyUp', code, key);
    await sleep(wait);
  };
  await until('120 frames', () => page.eval(`qbrtPage.frames() >= 120 || qbrtPage.phase !== 'running'`), 60000);
  await press('Space', ' ');
  for (const c of 'ABC')
    await press('Key' + c, c.toLowerCase());
  await press('Enter', 'Enter');
  // through the lead-in cards and the crawl to the title screen
  const seen = () => page.eval('qbFetches.filter((e) => e.state !== "pending").length');
  const t0 = Date.now();
  while (!(await seen()) && Date.now() - t0 < 120000) {
    await press('Space', ' ', 700);
    await press('Escape', 'Escape', 700);
    if (await page.eval(`qbrtPage.phase !== 'running'`))
      break;
  }
  const reqs = await page.eval('qbFetches');
  if (!reqs.length)
    fail('the game made no request');
  else if (reqs.some((e) => e.state === 'ok'))
    fail('a request got through: ' + JSON.stringify(reqs));
  else
    say(`${reqs.length} request(s), ${reqs.map((e) => `${e.method} ${e.state}`).join(', ')}`);
  const f0 = await page.eval('qbrtPage.frames()');
  await until('120 more frames', () => page.eval(`qbrtPage.frames() >= ${f0 + 120} || qbrtPage.phase !== 'running'`), 60000);
  const p = await page.eval(`({ phase: qbrtPage.phase, frames: qbrtPage.frames(), exit: qbrtPage.exitCode, errors: qbrtPage.errors })`);
  if (p.phase !== 'running')
    fail(`the program is ${p.phase} (status ${p.exit}) after ${p.frames} frames: ${p.errors}`);
  if (p.errors)
    fail('stderr: ' + p.errors.trim().split('\n').slice(0, 5).join(' | '));
  say(`still running at frame ${p.frames} after the failed request`);
}

// Synthetic gamepads, the page's side: fp.pads is what navigator.getGamepads
// returns (4 slots, null where there is none).
const FAKE_PADS = `(() => {
  const fp = window.fp = { pads: [null, null, null, null], hidden: false };
  fp.make = (slot, id, mapping, nb, na) => {
    fp.pads[slot] = { index: slot, id, connected: true, mapping, timestamp: 0,
      buttons: Array.from({ length: nb }, () => ({ pressed: false, touched: false, value: 0 })),
      axes: new Array(na).fill(0) };
  };
  fp.button = (slot, i, v) => { const b = fp.pads[slot].buttons[i]; b.value = v; b.pressed = v > 0.5; };
  fp.axis = (slot, i, v) => { fp.pads[slot].axes[i] = v; };
  fp.drop = (slot) => { fp.pads[slot] = null; };
  navigator.getGamepads = () => fp.pads;
  Object.defineProperty(document, 'hidden', { configurable: true, get: () => fp.hidden });
})()`;

// The controllers as pads.bas prints them (see it for the line formats),
// against synthetic gamepads. Every step does something to a pad and names
// the lines the program must print for it, no more and no fewer.
async function pads(page) {
  let consumed = 0, steps = 0;
  const step = async (label, act, want, unordered = false) => {
    const start = consumed;
    await act;
    const tail = async () => {
      const t = await page.eval('qbrtPage.output');
      return [t, t.slice(start).split('\n').filter(Boolean)];
    };
    const t0 = Date.now();
    while (Date.now() - t0 < 4000 && (await tail())[1].length < want.length)
      await sleep(30);
    await sleep(want.length ? 250 : 500);
    const [t, got] = await tail();
    consumed = t.length;
    steps++;
    const a = unordered ? [...got].sort() : got, b = unordered ? [...want].sort() : want;
    if (a.length !== b.length || a.some((l, i) => l !== b[i]))
      fail(`${label}: the program printed\n    ${got.join('\n    ') || '(nothing)'}\n  wanted\n    ${want.join('\n    ') || '(nothing)'}`);
  };
  const ev = (js) => page.eval(js);
  const axes = (o) => Object.keys(o).map(Number).sort((x, y) => x - y).filter((k) => o[k] !== 0).map((k) => `${k}:${o[k]},`).join('');
  const REST = { 3: -1000, 6: -1000 };
  const line = (dev, b, a) => `pad ${dev} B=${b} A=${axes(a)}`;
  const rest = (dev, b = '', extra = {}) => line(dev, b, { ...REST, ...extra });
  const name = (dev, id, counts, gone = '') => `dev ${dev} [CONTROLLER][[NAME][${id}]][BUTTON][AXIS]${gone} ${counts}`;
  const ID = 'Test Pad (STANDARD GAMEPAD Vendor: 1234 Product: abcd)';
  const ID2 = 'Test Pad Two (STANDARD GAMEPAD Vendor: 1234 Product: abcd)';
  const ID3 = 'Test Pad Three (STANDARD GAMEPAD Vendor: 1234 Product: abcd)';
  const std = (slot, id, js = '') => ev(`fp.make(${slot}, ${JSON.stringify(id)}, 'standard', 17, 4); ${js}`);
  const press = (slot, i, v = 1) => ev(`fp.button(${slot}, ${i}, ${v})`);
  const stick = (slot, i, v) => ev(`fp.axis(${slot}, ${i}, ${v})`);

  if (touch)
    return padTouch(page, step, { ev, std, press, stick, ID, line, rest });

  // a standard pad at rest: every resting value is reported (the triggers at
  // -1, the sticks within a hair of 0), and the first line is the first event
  await step('a standard pad at rest', std(0, ID),
    [name(3, ID, '11 8'), 'pad 3 B= A=', rest(3).replace('6:-1000,', ''), rest(3)]);

  // every button: the standard index -> the native one, from 1
  for (const [s, n] of [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6], [8, 7], [9, 8], [16, 9], [10, 10], [11, 11]]) {
    await step(`standard button ${s} down`, press(0, s), [rest(3, `${n},`)]);
    await step(`standard button ${s} up`, press(0, s, 0), [rest(3)]);
  }
  // the triggers are axes 3 and 6, from -1 (resting) to 1, 0 to 255 scaled
  for (const [s, n] of [[6, 3], [7, 6]]) {
    const other = n === 3 ? 6 : 3;
    await step(`trigger ${s} full`, press(0, s, 1), [line(3, '', { [other]: -1000, [n]: 1000 })]);
    await step(`trigger ${s} a fifth`, press(0, s, 0.2), [line(3, '', { [other]: -1000, [n]: -600 })]);
    await step(`trigger ${s} released`, press(0, s, 0), [rest(3)]);
  }
  // the sticks: axes 1 and 2 (left), 4 and 5 (right)
  for (const [s, n] of [[0, 1], [1, 2], [2, 4], [3, 5]]) {
    await step(`stick axis ${s} to 1`, stick(0, s, 1), [rest(3, '', { [n]: 1000 })]);
    await step(`stick axis ${s} to -1`, stick(0, s, -1), [rest(3, '', { [n]: -1000 })]);
    await step(`stick axis ${s} to a half`, stick(0, s, 0.5), [rest(3, '', { [n]: 500 })]);
    await step(`stick axis ${s} to -half`, stick(0, s, -0.5), [rest(3, '', { [n]: -500 })]);
    await step(`stick axis ${s} centred`, stick(0, s, 0), [rest(3)]);
  }
  // the d-pad is the hat: axis 7 (left -1, right 1) and 8 (up -1, down 1)
  for (const [lo, hi, n] of [[14, 15, 7], [12, 13, 8]]) {
    await step(`d-pad ${lo} down`, press(0, lo), [rest(3, '', { [n]: -1000 })]);
    await step(`d-pad ${hi} down too`, press(0, hi), [rest(3)]);
    await step(`d-pad ${lo} up`, press(0, lo, 0), [rest(3, '', { [n]: 1000 })]);
    await step(`d-pad ${hi} up`, press(0, hi, 0), [rest(3)]);
    await step(`d-pad ${hi} down`, press(0, hi), [rest(3, '', { [n]: 1000 })]);
    await step(`d-pad ${hi} up again`, press(0, hi, 0), [rest(3)]);
  }
  // the d-pad is not buttons 13 to 16
  await step('no button for the d-pad', press(0, 12), [rest(3, '', { 8: -1000 })]);
  await step('the d-pad released', press(0, 12, 0), [rest(3)]);

  // disconnect: the values go back to 0, then the device is disconnected
  await step('disconnect', ev('fp.drop(0)'),
    [name(3, ID, '11 8', '[DISCONNECTED]'), rest(3).replace('3:-1000,', ''), 'pad 3 B= A=']);
  // the same pad again with A, the left trigger and the left stick held at
  // first sight: it takes its slot back and reports what is held
  await step('reconnect with input held',
    std(0, ID, 'fp.button(0, 0, 1); fp.button(0, 6, 1); fp.axis(0, 0, 0.5)'),
    [name(3, ID, '11 8'), 'pad 3 B=1, A=', 'pad 3 B=1, A=1:500,', 'pad 3 B=1, A=1:500,3:1000,',
     'pad 3 B=1, A=1:500,3:1000,6:-1000,']);
  // what was held is released, and the state is the resting one
  await step('release all', ev('fp.button(0, 0, 0); fp.button(0, 6, 0); fp.axis(0, 0, 0)'),
    [line(3, '', { 1: 500, 3: 1000, 6: -1000 }), line(3, '', { 3: 1000, 6: -1000 }), rest(3)]);

  // another pad at the same index (another id, the same vendor and product,
  // so it takes the same device) while A is held: released, then what the new
  // pad holds
  await step('A held', press(0, 0), [rest(3, '1,')]);
  await step('another pad, A held',
    std(0, ID2, 'fp.button(0, 0, 1)'),
    [rest(3), line(3, '', { 6: -1000 }), 'pad 3 B= A=', 'pad 3 B=1, A=', line(3, '1,', { 3: -1000 }), rest(3, '1,')]);
  await step('another pad again, nothing held', std(0, ID3),
    [rest(3), line(3, '', { 6: -1000 }), 'pad 3 B= A=', line(3, '', { 3: -1000 }), rest(3)]);

  // the page loses focus: everything is released, and nothing is read until it
  // is back, when what is held is reported again
  await step('A held before blur', press(0, 0), [rest(3, '1,')]);
  await step('blur', ev(`window.dispatchEvent(new Event('blur'))`),
    [rest(3), line(3, '', { 6: -1000 }), 'pad 3 B= A=']);
  await step('B pressed while blurred', press(0, 1), []);
  await step('focus', ev(`window.dispatchEvent(new Event('focus'))`),
    ['pad 3 B=1, A=', 'pad 3 B=1,2, A=', line(3, '1,2,', { 3: -1000 }), rest(3, '1,2,')]);
  await step('A and B released', ev('fp.button(0, 0, 0); fp.button(0, 1, 0)'), [rest(3, '2,'), rest(3)]);
  // hidden, as a background tab is
  await step('A held before hiding', press(0, 0), [rest(3, '1,')]);
  await step('hidden', ev(`fp.hidden = true; document.dispatchEvent(new Event('visibilitychange'))`),
    [rest(3), line(3, '', { 6: -1000 }), 'pad 3 B= A=']);
  await step('shown', ev(`fp.hidden = false; document.dispatchEvent(new Event('visibilitychange'))`),
    ['pad 3 B=1, A=', line(3, '1,', { 3: -1000 }), rest(3, '1,')]);
  await step('A released', press(0, 0, 0), [rest(3)]);

  // any other mapping: the browser's own order and values, unchanged
  const PID = 'Plain Pad (Vendor: 0abc Product: 0def)';
  await step('a pad with no mapping', ev(`fp.make(1, ${JSON.stringify(PID)}, '', 6, 3)`),
    [`dev 4 [CONTROLLER][[NAME][${PID}]][BUTTON][AXIS] 6 3`]);
  await step('its button 5', press(1, 4), ['pad 4 B=5, A=']);
  await step('its axis 2', stick(1, 1, 0.5), ['pad 4 B=5, A=2:500,']);
  await step('its axis 3', stick(1, 2, -1), ['pad 4 B=5, A=2:500,3:-1000,']);
  await step('its button 5 and axes released', ev('fp.button(1, 4, 0); fp.axis(1, 1, 0); fp.axis(1, 2, 0)'),
    ['pad 4 B= A=2:500,3:-1000,', 'pad 4 B= A=3:-1000,', 'pad 4 B= A=']);
  // held at first sight, a button's analog value is not its press
  await step('a pad with no mapping, held at first sight',
    ev(`fp.make(2, 'Other Pad (Vendor: 0123 Product: 0456)', '', 3, 3); fp.button(2, 0, 1); fp.pads[2].buttons[1].value = 0.9; fp.axis(2, 2, -0.75)`),
    ['dev 5 [CONTROLLER][[NAME][Other Pad (Vendor: 0123 Product: 0456)]][BUTTON][AXIS] 3 3', 'pad 5 B=1, A=', 'pad 5 B=1, A=3:-750,']);
  await step('its pad unplugged', ev('fp.drop(2)'),
    ['dev 5 [CONTROLLER][[NAME][Other Pad (Vendor: 0123 Product: 0456)]][BUTTON][AXIS][DISCONNECTED] 3 3', 'pad 5 B= A=3:-750,', 'pad 5 B= A=']);
  say(`${steps} steps matched`);
}

// The touch controls' pad (the first device) beside a standard gamepad (the
// second): each control is the same button or axis number on both.
async function padTouch(page, step, { ev, std, press, stick, ID, line, rest }) {
  const { at, stickR: R } = await controls(page);
  const TOUCH = 'Microsoft X-Box 360 pad';
  await step('the touch pad and a standard pad', std(0, ID),
    [`dev 3 [CONTROLLER][[NAME][${TOUCH}]][BUTTON][AXIS] 11 8`, `dev 4 [CONTROLLER][[NAME][${ID}]][BUTTON][AXIS] 11 8`,
     'pad 4 B= A=', rest(4).replace('6:-1000,', ''), rest(4)]);
  for (const [k, s, n] of [['a', 0, 1], ['b', 1, 2], ['x', 2, 3], ['y', 3, 4], ['back', 8, 7], ['start', 9, 8]]) {
    await step(`touch ${k}`, page.finger('start', 1, ...at[k]), [`pad 3 B=${n}, A=`]);
    await step(`touch ${k} lifted`, page.finger('end', 1), ['pad 3 B= A=']);
    await step(`standard button ${s}`, press(0, s), [rest(4, `${n},`)]);
    await step(`standard button ${s} up`, press(0, s, 0), [rest(4)]);
  }
  // the stick: full to the right is axis 1, full up axis 2 (-1)
  const [sx, sy] = at.stick;
  await step('touch stick centre', page.finger('start', 2, sx, sy), []);
  await step('touch stick right', page.finger('move', 2, sx + R, sy), ['pad 3 B= A=1:1000,']);
  await step('touch stick up', page.finger('move', 2, sx, sy - 2 * R), ['pad 3 B= A=', 'pad 3 B= A=2:-1000,']);
  await step('touch stick released', page.finger('end', 2), ['pad 3 B= A=']);
  await step('standard stick right', stick(0, 0, 1), [rest(4, '', { 1: 1000 })]);
  await step('standard stick up', ev('fp.axis(0, 0, 0); fp.axis(0, 1, -1)'), [rest(4), rest(4, '', { 2: -1000 })]);
  await step('standard stick released', stick(0, 1, 0), [rest(4)]);
  // blur releases a touch held down, and the gamepad's triggers
  await step('touch A held', page.finger('start', 3, ...at.a), ['pad 3 B=1, A=']);
  await step('blur', ev(`window.dispatchEvent(new Event('blur'))`),
    ['pad 3 B= A=', line(4, '', { 6: -1000 }), 'pad 4 B= A='], true);
  await step('the finger lifted after the blur', page.finger('end', 3), []);
  say('touch and standard pads match');
}

await main();
