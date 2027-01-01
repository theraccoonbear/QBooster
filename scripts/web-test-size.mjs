// The buttons for the display size on a page of scripts/web-build.sh or of the site, in headless Chrome or Firefox
// (docs/adr/1959-*.md). Where the screen goes at many sizes is in scripts/web-test-size-places.mjs, without a browser; the
// IDE's page is in scripts/web-ide-test.mjs, checks size and phonesize.
//
// usage: node scripts/web-test-size.mjs --chrome BIN|--firefox BIN --url URL [--wasm jspi|asyncify] [--name NAME] [--touch 1 [--taps 1]]
//
// The program can be any that takes keys and has a window. What it gets is read where the page hands it over. With
// --touch 1 on a phone's screen, upright and on its side, and with --taps 1 the faint buttons by touch too. Each check goes on when another has failed. Prints one line
// for each that fails and one at the end; exits 0 when all pass.
import { Browser as Firefox } from './web-bidi.mjs';
import { Browser, sleep, until } from './web-cdp.mjs';

const opt = {};
for (let i = 2; i < process.argv.length; i += 2)
  opt[process.argv[i].replace(/^--/, '')] = process.argv[i + 1];
if (!opt.chrome === !opt.firefox || !opt.url) {
  console.error('usage: web-test-size.mjs --chrome BIN|--firefox BIN --url URL [--wasm jspi|asyncify] [--name NAME] [--touch 1 [--taps 1]]');
  process.exit(2);
}
const touch = opt.touch === '1', fails = [], notes = [];
let checks = 0, item = '';
const expect = (what, got, want) => {
  checks++;
  if (JSON.stringify(got) !== JSON.stringify(want))
    fails.push(`${item}: ${what}: ${JSON.stringify(got)}, not ${JSON.stringify(want)}`);
};
const near = (a, b, by = 1.01) => Math.abs(a - b) <= by;

// In the page: boxes as [left, top, right, bottom], null for what is not seen
const LOOK = `(() => {
  const box = (e) => { const r = e?.getBoundingClientRect(); return r?.width && getComputedStyle(e).visibility !== 'hidden' ? [r.left, r.top, r.right, r.bottom] : null; };
  const s = Module.qbrtState(), [fill, full] = document.querySelectorAll('.qbrt-size button'), at = document.activeElement;
  return { stage: box(s.stage), canvas: box(s.canvas), sharp: box(s.sharp?.canvas), fill: box(fill), full: box(full), pressed: [fill, full].map((b) => b?.getAttribute('aria-pressed') === 'true').join(),
    faint: +getComputedStyle(fill?.parentNode ?? document.body).opacity < 0.5, takes: !!fill && getComputedStyle(full.hidden ? fill : full).pointerEvents !== 'none', others: [...document.querySelectorAll('#stage [data-control], #credits, #mech')].map(box).filter(Boolean),
    whole: document.fullscreenElement === document.documentElement ? 'page' : document.fullscreenElement === s.stage ? 'program' : '', mode: s.fsMode,
    focus: at === fill ? 'fill' : at === full ? 'full' : at === document.body ? '' : at?.tagName, dpr: devicePixelRatio, w: s.w, h: s.h };
})()`;
// What the program gets: keys as usage and 1 or 0, buttons as button, 1 or 0, x, y. A, Escape and the buttons end here,
// so that a game stays where it is
const RECORD = `(() => { const q = Module.qbrtState().events, push = q.push; window.__got = [];
  q.push = function (...all) { for (const e of all) if (Array.isArray(e) && (e[0] === 1 || e[0] === 4)) __got.push(e[0] === 1 ? 'key ' + e[1] + ' ' + e[2] : ['button', e[1], e[2], e[4], e[5]].join(' ')); return push.apply(this, all.filter((e) => !(Array.isArray(e) && (e[0] === 4 || e[0] === 1 && (e[1] === 4 || e[1] === 41))))); }; return 1; })()`;

let page;
const look = () => page.eval(LOOK);
// what it got since the last time: after that many, if any are to come, and two frames of the page
const FRAMES = 'new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(() => done(1))))';
const got = async (count = 0) => {
  await until(`${count} events`, () => page.eval(`__got.length >= ${count}`), 2000, 10).catch(() => {});
  await page.eval(FRAMES);
  return page.eval('__got.splice(0)');
};
// The pixels of the program's canvas that the one over it does not have, and a sum of all
const SAME = `(() => { const s = Module.qbrtState(), { width: w, height: h } = s.canvas, c = s.sharp.canvas, n = c.width / w;
  const all = (ctx) => new Uint32Array(ctx.getImageData(0, 0, ctx.canvas.width, ctx.canvas.height).data.buffer), a = all(s.ctx), b = all(s.sharp);
  let other = 0, sum = 0;
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      sum = sum * 31 + a[y * w + x] | 0;
      other += a[y * w + x] !== b[(y * n + (n >> 1)) * c.width + x * n + (n >> 1)];
    }
  return [other, sum]; })()`;
// what is asked of the browser for full screen: by whom, with which keyboardLock; and of keyboard.lock()
const ASKED = `{ window.__asked = [];
  const was = Element.prototype.requestFullscreen, lock = navigator.keyboard?.lock;
  if (was) Element.prototype.requestFullscreen = function (o) { __asked.push((this === document.documentElement ? 'page ' : 'program ') + (o?.keyboardLock ?? '')); return was.call(this, o); };
  if (lock) Object.getPrototypeOf(navigator.keyboard).lock = function (keys) { __asked.push('lock ' + keys); return lock.call(this, keys); }; }`;
const asked = async (what, ...want) => expect(what, await page.eval('__asked.splice(0)'), [...want, ...(await page.eval('!!navigator.keyboard?.lock') ? ['lock Escape'] : [])]);
const tap = async (x, y) => { await page.finger('start', 1, x, y); await page.finger('end', 1); };
const click = async (x, y) => {
  if (touch)
    return tap(x, y);
  await page.mouse('mousePressed', x, y, 'left', { buttons: 1 });
  await page.mouse('mouseReleased', x, y, 'left');
};
// the middle of a button that stays where it is: the page can still be at its layout
const spot = async (name) => {
  let b = null;
  await until('a button at rest', async () => {
    const was = JSON.stringify(b);
    b = (await look())[name];
    if (b && JSON.stringify(b) === was)
      return true;
    await page.eval(FRAMES);
  }, 2000, 0).catch(async () => { throw new Error(`no button ${name} at rest: ${JSON.stringify(await look())}`); });
  return [(b[0] + b[2]) / 2, (b[1] + b[3]) / 2];
};
const press = async (name) => click(...await spot(name));
const MORE = { Enter: { windowsVirtualKeyCode: 13, text: '\r' }, Tab: { windowsVirtualKeyCode: 9 }, Escape: { windowsVirtualKeyCode: 27 }, F6: { windowsVirtualKeyCode: 117 } };
const key = async (code, name = code, mods = 0) => {
  await page.key('keyDown', code, name, mods, MORE[code]);
  await page.key('keyUp', code, name, mods, MORE[code] && { ...MORE[code], text: undefined });
};
const shiftF6 = async () => {
  await page.key('keyDown', 'ShiftLeft', 'Shift', 8);
  await key('F6', 'F6', 8);
  await page.key('keyUp', 'ShiftLeft', 'Shift', 0);
};
const changes = (what, test) => until(what, async () => test(await look()), 5000, 50).catch(() => expect(what, false, true));
const isWhole = (want) => changes(want ? `the full screen of the ${want}` : 'the end of the full screen', (l) => l.whole === want).then(() => page.eval(FRAMES)); // and the page has put all in its place for it
const apart = (a, b) => a[2] <= b[0] + 0.1 || b[2] <= a[0] + 0.1 || a[3] <= b[1] + 0.1 || b[3] <= a[1] + 0.1;

// Firefox keeps the layout of a tab with a size of its own; Chrome's is set over the window's
const resize = (width, height, ratio) => (opt.firefox ? page.send('browsingContext.setViewport', { context: page.context, viewport: { width, height }, devicePixelRatio: ratio })
  : page.send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: ratio, mobile: touch }));

// the page at url from its start; SSS's screen fills its window by itself ($RESIZE:STRETCH), which is taken away
async function start(browser, init, url = opt.url) {
  const at = new URL(url);
  if (opt.wasm)
    at.searchParams.set('wasm', opt.wasm);
  // the size first, as the page asks for a touch screen when it loads. The desktop's leaves bars beside the screens of
  // the programs here: without one, full screen has no place for the buttons
  page = await browser.page(new URL('config.js', at).href, (init ?? '') + ';window.__broken = ' + JSON.stringify(opt.broken ?? '') + ';' + ASKED);
  await until('the tab', () => page.eval("location.pathname.endsWith('/config.js') && document.readyState === 'complete'").catch(() => false));
  if (touch)
    await page.touchScreen(390, 844);
  else
    await resize(1300, 900, 1);
  await page.eval(`(location.href = ${JSON.stringify(at.href)}, 1)`);
  await begin();
}
async function begin() {
  await until('the page to be ready', () => page.eval("window.qbrtPage && ['ready', 'error'].includes(qbrtPage.phase) && !window.__old").catch(() => false), 60000);
  await click(5, 5);
  await until('the program', () => page.eval("qbrtPage.phase === 'running' && qbrtPage.frames() > 2"), 60000);
  // SSS begins with a full screen of its own: out of it, as by the browser's way
  if (await page.eval('Module.qbrtState().stretch && !!Element.prototype.requestFullscreen')) {
    await isWhole('program');
    const l = await look();
    expect('no buttons in the full screen of the program', [l.fill, l.full], [null, null]);
    await page.eval('document.exitFullscreen().then(() => 1)');
    await changes('the window after it', (l) => l.whole === '' && !l.mode);
  }
  await page.eval(RECORD);
}
const plain = () => page.eval('(() => { const s = Module.qbrtState(), was = s.stretch; s.stretch = false; s.size?.place(); return was; })()');

// the screen where it is to be: 'default', a whole number of device pixels; 'filled', as large as the stage allows
async function placed(how) {
  const l = await look(), [x, y, r, b] = l.canvas, w = r - x, h = b - y, W = l.stage[2] - l.stage[0], H = l.stage[3] - l.stage[1];
  const k = w * l.dpr / l.w;
  expect(`${how}: the aspect ratio of ${w.toFixed(1)} by ${h.toFixed(1)}`, near(w / h, l.w / l.h, 0.01), true);
  if (how === 'default')
    expect(`${how}: ${k.toFixed(3)} device pixels for one`, near(k, Math.round(k), 0.01) && k > 0.99, true);
  else if (!touch)
    // or the strip for the buttons is beside it, or the link to the credits below
    expect(`${how}: ${w.toFixed(1)} by ${h.toFixed(1)} in ${W} by ${H}`, near(w, W) || near(h, H) || !l.whole && (near(w, W - 40) || near(h, H - 40) || l.others.some((o) => near(b, o[1]))), true);
  expect(`${how}: it is in the window`, x >= l.stage[0] - 1 && y >= l.stage[1] - 1 && r <= l.stage[2] + 1 && b <= l.stage[3] + 1, true);
  expect(`${how}: a sharp one over it`, l.sharp && l.sharp.map(Math.round), how === 'filled' && Math.abs(k - Math.round(k)) * l.w >= 0.5 && k > 1 ? l.canvas.map(Math.round) : null);
  const seen = [l.fill, l.full].filter(Boolean);
  for (const b of seen) {
    expect(`${how}: a button on the page`, b[0] >= 0 && b[1] >= 0 && b[2] <= l.stage[2] + 0.1 && b[3] <= l.stage[3] + 0.1, true);
    expect(`${how}: the button at ${b.map(Math.round)} clear of the screen at ${l.canvas.map(Math.round)}`, apart(b, l.canvas), true);
    expect(`${how}: and of the rest`, l.others.every((o) => apart(b, o)), true);
  }
  return l;
}

// presses at three places of the screen come to the program as these pixels, and a key does
async function mapped(how) {
  await got();
  const { canvas: [x, y, r, b], w, h } = await look(), wrong = [];
  // not by touch at the text cursor, where a tap opens the phone's keyboard
  for (const [fx, fy] of touch ? [[0.25, 0.75], [0.97, 0.95]] : [[0.25, 0.75], [0.02, 0.03], [0.97, 0.98]]) {
    const at = [Math.round(x + (r - x) * fx), Math.round(y + (b - y) * fy)];
    await click(...at);
    const want = [Math.floor((at[0] - x) * w / (r - x)), Math.floor((at[1] - y) * h / (b - y))], e = (await got(2)).filter((g) => g.startsWith('button 1 '));
    if (e.length !== 2 || !e.every((g, i) => { const [, , value, px, py] = g.split(' ').map(Number); return value === 1 - i && near(px, want[0]) && near(py, want[1]); }))
      wrong.push(`${want}: ${e}`);
  }
  expect(`${how}: presses on the screen`, wrong, []);
  await typed(how);
}
async function typed(how) {
  await got();
  await key('KeyA', 'a');
  expect(`${how}: a key for the program`, await got(2), ['key 4 1', 'key 4 0']);
}

// Of a window that the default fills, so that the buttons lie over the screen
const faint = async () => {
  if (!touch)
    await page.mouse('mouseMoved', 300, 300);
  await changes('the buttons fade', (l) => l.faint && !l.takes);
};
const there = () => changes('the buttons are there', (l) => !l.faint && l.takes);
const PRESS = ['button 1 1', 'button 1 0'], presses = async (count) => (await got(count)).map((g) => g.split(' ').slice(0, 3).join(' '));
async function covered() {
  const { w, h } = await look();
  await resize(2 * w, 2 * h, 1);
  await changes('the window', (l) => near(l.stage[2], 2 * w));
  await page.eval(FRAMES);
  await changes('the screen is as large as without the buttons', (l) => near(l.canvas[2] - l.canvas[0], 2 * w) && near(l.canvas[3] - l.canvas[1], 2 * h));
  const l = await look();
  expect('both buttons, over it', l.fill && l.full && apart(l.fill, l.canvas), false);
  return w;
}

const desktop = {
  async 'the default'() {
    const l = await placed('default');
    expect('both buttons', [!!l.fill, !!l.full, l.pressed], [true, true, 'false,false']);
    await mapped('default');
  },
  async 'the whole window'() {
    await got();
    const was = await look();
    await press('fill');
    expect('the press is not for the program', await got(), []);
    const l = await placed('filled');
    expect('the buttons and the focus', [l.pressed, l.focus, l.whole], ['true,false', '', '']);
    expect('it is not smaller', l.canvas[2] - l.canvas[0] >= was.canvas[2] - was.canvas[0] - 41, true);
    await mapped('filled');
  },
  async 'a new picture'() {
    const [other, was] = await page.eval(SAME);
    expect('pixels that the canvas over the screen has not', other, 0);
    await key('KeyB', 'b');
    let now = [];
    await until('a new picture of the program', async () => (now = await page.eval(SAME))[1] !== was, 15000);
    expect('the same of the new picture', now[0], 0);
  },
  async 'after a reload'() {
    await page.eval('window.__old = 1');
    page.reload().catch(() => {});
    await begin();
    await plain();
    expect('the choice is kept', (await look()).pressed, 'true,false');
    await placed('filled');
    await press('fill');
    await placed('default');
    expect('the default is, too', await page.eval("Object.keys(localStorage).filter((k) => k.startsWith('qbooster:size:')).length"), 0);
  },
  async 'full screen'() {
    for (const before of ['default', 'filled']) {
      await page.eval('__asked.splice(0)');
      await press('full');
      await isWhole('page');
      await sleep(300);
      await asked('the browser is asked to leave Escape to the program', 'page browser');
      const l = await placed('filled');
      expect('the buttons and the focus', [l.pressed, l.focus], ['false,true', '']);
      await mapped('full screen');
      await key('Escape');
      await sleep(500);
      const stays = (await look()).whole === 'page', keys = await got(stays ? 2 : 0);
      notes.push(stays ? 'Escape went to the program' : 'Escape left full screen');
      if (stays) {
        expect('Escape for the program', keys, ['key 41 1', 'key 41 0']);
        // as the browser does it when Escape is held, or its own button pressed
        await page.eval('document.exitFullscreen().then(() => 1)');
      }
      await isWhole('');
      await sleep(300);
      expect('the state before', (await look()).pressed, before === 'default' ? 'false,false' : 'true,false');
      await placed(before);
      await mapped('after full screen');
      // the other way out, to the whole window, and then back in and out by the button
      await press('full');
      await isWhole('page');
      await press(before === 'default' ? 'fill' : 'full');
      await isWhole('');
      await sleep(300);
      expect('after the button', (await look()).pressed, 'true,false');
      await placed('filled');
    }
    await press('fill');
    await placed('default');
  },
  async "the program's own full screen"() {
    const altEnter = async () => { await page.key('keyDown', 'AltLeft', 'Alt', 1); await key('Enter', 'Enter', 1); await page.key('keyUp', 'AltLeft', 'Alt', 0); };
    // the modes of Alt+Enter follow each other, and after the last one there is none (win_alt_enter)
    const through = async (after) => {
      await altEnter();
      await isWhole('program');
      await sleep(300);
      const l = await look();
      expect('no buttons in it', [l.fill, l.full, l.mode > 0, l.sharp], [null, null, true, null]);
      for (let i = 0; i < 6 && (await look()).mode; i++) {
        // as a person who waits for what it does
        await altEnter();
        await sleep(500);
      }
      await isWhole(after);
      await sleep(300);
      await placed(after ? 'filled' : 'default');
    };
    await through('');
    await press('full');
    await isWhole('page');
    await through('page');
    expect('the button for it', (await look()).pressed, 'false,true');
    await press('full');
    await isWhole('');
    await typed('after all of them');
  },
  async 'the keyboard'() {
    const focus = async (what, want) => expect('the focus ' + what, (await look()).focus, want);
    await got();
    await shiftF6();
    await focus('after Shift+F6', 'fill');
    expect('the program sees only Shift', await got(2), ['key 225 1', 'key 225 0']);
    await key('Enter');
    expect('Enter', (await look()).pressed, 'true,false');
    await focus('after Enter', '');
    expect('Enter is not for the program', await got(), []);
    await placed('filled');
    await typed('after Enter');
    await shiftF6();
    await key('Space', ' ');
    expect('the space bar', (await look()).pressed, 'false,false');
    await focus('after the space bar', '');
    await shiftF6();
    await key('Escape');
    await focus('after Escape', '');
    expect('none of them is for the program', (await got()).filter((k) => !k.startsWith('key 225 ')), []);
    for (const k of [['Space', ' '], ['Enter']]) {
      await shiftF6();
      await key('Tab');
      await focus('after Tab', 'full');
      await key(...k);
      await isWhole(k[0] === 'Space' ? 'page' : '');
      await sleep(300);
      await focus('after it', '');
    }
    await typed('at the end');
  },
  async 'a window that the screen fills'() {
    const w = await covered(), at = await spot('fill');
    await page.eval("(window.__when = [], ['pointermove', 'pointerdown'].forEach((type) => addEventListener(type, () => __when.push([type, performance.now()]), true)), 1)");
    // A press soon after the mouse came. One that a slow machine has made late says nothing: again
    for (let left = 3, late = true; late && left; left--) {
      await faint();
      await got();
      await page.eval('__when.splice(0)');
      await page.mouse('mouseMoved', ...at);
      await page.eval(FRAMES);
      await click(...at);
      const all = await presses(2), when = await page.eval('__when');
      late = when.find(([type]) => type === 'pointerdown')?.[1] - when[0]?.[1] > 250;
      if (!late)
        expect('a press at once on a button that was faint is for the program', [...all, (await look()).pressed], [...PRESS, 'false,false']);
      else if (left === 1)
        expect('a press in time', when, 'one within 250 ms');
      else if ((await look()).pressed !== 'false,false')
        await press('fill');
    }
    await there();
    await click(...at);
    await changes('the button that was seen', (l) => l.pressed === 'true,false');
    expect('that press is not for the program', await got(), []);
    await press('fill');
    await changes('the default again', (l) => l.pressed === 'false,false' && near(l.canvas[2] - l.canvas[0], 2 * w));
    await faint();
    await shiftF6();
    const l = await look();
    expect('with the keyboard it is there at once', [l.focus, l.faint, l.takes], ['fill', false, true]);
    await key('Escape');
    await resize(1300, 900, 1);
    await changes('the window before', (l) => near(l.stage[2], 1300));
  },
  async 'what they say'() {
    expect('the titles and the key', await page.eval("[...document.querySelectorAll('.qbrt-size button')].map((b) => [b.getAttribute('aria-keyshortcuts'), /hold Escape/.test(b.title)].join())"), ['Shift+F6,false', 'Shift+F6,true']);
  },
  async 'another size of the window, and zoom'() {
    for (const how of ['default', 'filled']) {
      if (how === 'filled')
        await press('fill');
      for (const [width, height, ratio] of [[1700, 900, 1], [900, 1000, 1], [1100, 620, 1.7], [1500, 850, 0.9]]) {
        await resize(width, height, ratio);
        await changes(`a window of ${width} by ${height}`, (l) => near(l.stage[2], width, 2) && near(l.dpr, ratio, 0.01));
        await sleep(100);
        await placed(how);
      }
      await mapped(how);
    }
  },
};

const phone = {
  async 'on a phone'() {
    for (const [width, height] of [[390, 844], [844, 390]]) {
      await resize(width, height, 3);
      await changes(`a screen of ${width} by ${height}`, (l) => near(l.stage[2], width));
      await sleep(300);
      const l = await placed('default on a phone');
      await mapped('on a phone');
      expect('the button for full screen alone, as the screen fills its part', [l.fill, !!l.full, l.pressed], [null, true, 'false,false']);
      expect('its size', l.full && [l.full[2] - l.full[0], l.full[3] - l.full[1]].map(Math.round), [40, 40]);
      // the same screen as without the button
      const without = await page.eval(`(() => { const e = qbrtPage.display.element, at = e.parentNode, c = Module.qbrtState().canvas, now = () => c.style.cssText; e.remove(); qbrtPage.display.place(); const was = now(); at.append(e); qbrtPage.display.place(); return was === now(); })()`);
      expect('the screen is where it is without the button', without, true);
      await got();
      await page.eval('__asked.splice(0)');
      await press('full');
      await isWhole('page');
      await sleep(300);
      await asked('no keys are asked for', 'page ');
      const f = await look();
      expect('the press is not for the program', (await got()).filter((g) => !g.startsWith('key')), []);
      expect('in full screen', [!!f.full, f.pressed, f.others.length > 0], [true, 'false,true', true]);
      expect('the button is clear', [f.canvas, ...f.others].every((o) => apart(f.full, o)), true);
      await press('full');
      await isWhole('');
      await sleep(300);
      expect('after it', (await look()).pressed, 'false,false');
    }
  },
  async 'with the keys of the phone\'s keyboard shown'() {
    if (!await page.eval('!!Module.qbrtState().touch.view'))
      return;
    await page.eval('(Module.qbrtState().touch.enter("bar"), 1)');
    const l = await look();
    expect('no button', [l.fill, l.full], [null, null]);
    await page.eval('(Module.qbrtState().touch.close(), 1)');
    expect('and again', !!(await look()).full, true);
  },
  // without the controls on the screen, as they leave the buttons a place
  async 'faint buttons by touch'() {
    if (opt.taps !== '1')
      return;
    const url = new URL(opt.url);
    url.searchParams.set('touch', '0');
    await start(browser, '', url.href);
    await plain();
    await covered();
    const at = await spot('fill');
    await faint();
    await got();
    // longer than the buttons need to be there
    await page.finger('start', 1, ...at);
    await until('a button that takes the press', async () => (await look()).takes, 400, 30).catch(() => {});
    expect('they take none while the finger that woke them is down', (await look()).takes, false);
    await page.finger('end', 1);
    expect('the first tap is for the program', [...await presses(2), (await look()).pressed], [...PRESS, 'false,false']);
    await there();
    await tap(...at);
    await changes('the second tap', (l) => l.pressed === 'true,false');
    expect('it is not for the program', await presses(0), []);
  },
};

// a page whose browser has this in place of what it has
const other = {
  async 'storage that is blocked'(browser) {
    await start(browser, "Object.defineProperty(window, 'localStorage', { configurable: true, get() { throw new DOMException('blocked', 'SecurityError'); } })");
    await plain();
    await placed('default');
    await press('fill');
    expect('the button', (await look()).pressed, 'true,false');
    await placed('filled');
    expect('errors', await page.eval('qbrtPage.errors'), '');
  },
  async 'a browser that cannot leave Escape to the program'(browser) {
    await start(browser, "{ const was = Element.prototype.requestFullscreen; Element.prototype.requestFullscreen = function (o) { return o?.keyboardLock ? Promise.reject(new DOMException('no', 'NotSupportedError')) : was.call(this, o); }; }");
    await plain();
    await page.eval('__asked.splice(0)');
    await press('full');
    await isWhole('page');
    await sleep(300);
    await asked('it is asked again without', 'page browser', 'page ');
  },
  async 'no full screen for an element'(browser) {
    await start(browser, 'delete Element.prototype.requestFullscreen; Object.defineProperty(Document.prototype, "fullscreenEnabled", { get: () => false })');
    await plain();
    const l = await placed('default');
    expect('the buttons', [!!l.fill, !!l.full], [true, false]);
    await press('fill');
    await placed('filled');
  },
};

const begun = Date.now(), logs = [];
let browser;
const run = async (name, fn, ...args) => {
  item = name;
  try {
    await fn(...args);
  } catch (e) {
    fails.push(`${name}: ${e.message}`);
  }
};
try {
  const launch = () => (opt.firefox ? Firefox.launch(opt.firefox, { log: (l) => logs.push(l), touch }) : Browser.launch(opt.chrome, { log: (l) => logs.push(l) }));
  browser = await launch();
  item = 'the start';
  await start(browser);
  if (!touch && await plain()) {
    await page.eval('(Module.qbrtState().stretch = true, Module.qbrtState().size?.place(), 1)');
    const l = await look();
    expect('a program that fills its window by itself has the button for full screen alone', [l.fill, !!l.full], [null, true]);
    await plain();
  }
  for (const [name, fn] of Object.entries(touch ? phone : desktop))
    await run(name, fn);
  if (!touch)
    for (const [name, fn] of Object.entries(other)) {
      await browser.close();
      browser = await launch();
      await run(name, fn, browser);
    }
} catch (e) {
  fails.push(`${item}: ${e.message}`);
} finally {
  await browser?.close();
}
for (const f of fails)
  console.log('  ' + f);
if (fails.length)
  console.log(logs.slice(-8).map((l) => '  log: ' + l.slice(0, 300)).join('\n'));
console.log(`web-test-size ${opt.name ?? new URL(opt.url).pathname}${touch ? ' (touch)' : ''} ${opt.wasm ?? ''}: ${fails.length ? 'FAIL ' + fails.length + ' of ' + checks : checks + ' checks passed'}, ${[...new Set(notes)].join(', ')} (${((Date.now() - begun) / 1000).toFixed(1)} s, ${browser?.version.Browser})`);
process.exit(fails.length ? 1 : 0);
