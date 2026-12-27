// The gallery's keyboard games played by touch (docs/adr/1668-*.md), for
// scripts/web-test.mjs (--check deepcable|qtrek|mars-rescue --touch 1): the
// page is on a phone's screen, the program is started with a tap, and
// everything after is Input.dispatchTouchEvent fingers on the on-screen keys.
//
// Every step waits for the program's state, read from the canvas (pixel counts
// of the colours the game draws, or a hash of a region of it), and not for a
// time: a tap is retried while the screen has not changed, and a state is
// waited for with a limit that only ends a hung run. Each tap also checks the
// key events that reached the platform (keys.js's State.event, the path of a
// real key): exactly the HID usage the game's own key list gives, written
// below and not read from the manifest, so that a wrong mapping fails; and the
// game must react. A step that fails ends the check.
import { sleep, until } from './web-cdp.mjs';

// the HID usages (USB keyboard page) of the keys each game is controlled by
const U = { up: 0x52, down: 0x51, left: 0x50, right: 0x4F, enter: 0x28, esc: 0x29, space: 0x2C,
  h: 0x0B, g: 0x0A, n: 0x11, p: 0x13, s: 0x16, m: 0x10, 1: 0x1E, 2: 0x1F, 3: 0x20, 4: 0x21 };

// the page parameter a game is started with (page.js ?args=)
export const ARGS = { deepcable: '--seed 7', artillery: '--seed 5' };

const hex = (n) => n.toString(16);

export async function keyTouch(page, name, { say, fail, sizes, shot }) {
  const log = [];
  const step = (s) => log.push(s);
  const fatal = (s) => { throw new Error(s); };

  // ---- the page ---------------------------------------------------------
  // a count of each of these colours in the canvas, and a hash of the pixels of a
  // region (equal hashes: the same picture there)
  const counts = (hexes) => page.eval(`(() => { const c = document.getElementById('canvas');
    const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; const want = ${JSON.stringify(hexes)}.map((h) => parseInt(h, 16));
    const n = want.map(() => 0); for (let i = 0; i < d.length; i += 4) { const k = want.indexOf(d[i] << 16 | d[i + 1] << 8 | d[i + 2]); if (k >= 0) n[k]++; }
    return { w: c.width, h: c.height, n: Object.fromEntries(${JSON.stringify(hexes)}.map((h, k) => [h, n[k]])) }; })()`);
  const region = (x, y, w, h) => page.eval(`(() => { const c = document.getElementById('canvas');
    const d = c.getContext('2d').getImageData(${x}, ${y}, ${w}, ${h}).data; let s = 2166136261;
    for (let i = 0; i < d.length; i += 4) { s = Math.imul(s ^ d[i], 16777619); s = Math.imul(s ^ d[i + 1], 16777619); s = Math.imul(s ^ d[i + 2], 16777619); }
    return s >>> 0; })()`);
  const phase = () => page.eval(`({ phase: qbrtPage.phase, exit: qbrtPage.exitCode, errors: qbrtPage.errors })`);
  // the platform key events of the page's key state, as USAGE:VALUE
  await page.eval(`(() => { const k = Module.qbrtState().keys, f = k.event.bind(k); window.qbKeys = [];
    k.event = (e) => { const r = f(e); for (const x of r) window.qbKeys.push(x[0] + ':' + x[1]); return r; }; })()`);
  const takeKeys = () => page.eval(`window.qbKeys.splice(0)`);

  // ---- the controls -----------------------------------------------------
  const spec = await page.eval('qbrtConfig.touch');
  if (!spec)
    fatal('the page has no touch layout in config.js');
  const rects = () => page.eval('Module.qbrtState().touch.rects()');
  const centre = (r) => [Math.round(r.x + r.w / 2), Math.round(r.y + r.h / 2)];
  let nextId = 1;
  const where = {};
  async function locate() {
    const r = await rects();
    where.dpad = r.dpad;
    spec.buttons.forEach((b, i) => { where[b.label] = r['key' + i]; });
  }
  const dirAt = { up: [0, -0.65], down: [0, 0.65], left: [-0.65, 0], right: [0.65, 0],
    upright: [0.5, -0.5], upleft: [-0.5, -0.5], downright: [0.5, 0.5], downleft: [-0.5, 0.5] };
  const pointOf = (what) => {
    if (what in dirAt) {
      const r = where.dpad, h = r.w / 2;
      return [Math.round(r.x + h + dirAt[what][0] * h), Math.round(r.y + h + dirAt[what][1] * h)];
    }
    if (!where[what])
      fatal(`no control ${what}: the layout has ${spec.buttons.map((b) => b.label).join(', ')}`);
    return centre(where[what]);
  };

  // The usages a tap must give: each key down, in the order given, then each
  // up. A repeat, a release and a press of a key still down, is allowed (a
  // finger held past the repeat delay on a slow run) and is not counted.
  function plain(keys) {
    const out = [];
    for (let i = 0; i < keys.length; i++) {
      const [u, v] = keys[i].split(':');
      if (v === '0' && keys[i + 1] === u + ':1') {
        i++;
        continue;
      }
      out.push(keys[i]);
    }
    return out;
  }
  const want = (usages) => [...usages.map((u) => hex(u) + ':1'), ...usages.map((u) => hex(u) + ':0')];
  const asHex = (got) => got.map((k) => { const [u, v] = k.split(':'); return hex(+u) + ':' + v; });
  const wrongKeys = (got, usages) => JSON.stringify(plain(asHex(got))) !== JSON.stringify(want(usages));

  // a finger on a control for a moment: key down and key up
  async function tap(what, usages) {
    const id = nextId++;
    await takeKeys();
    await page.finger('start', id, ...pointOf(what));
    await sleep(60);
    await page.finger('end', id);
    const got = await takeKeys();
    if (wrongKeys(got, usages))
      fatal(`a tap on ${what} gave the key events [${asHex(got).join(' ')}] (usage:value, hex), not those of ${usages.map(hex).join('+')} down and up`);
  }
  // a click of the mouse on a control (a desktop with the controls on): the same key events
  async function click(what, usages) {
    const [x, y] = pointOf(what);
    await takeKeys();
    await page.mouse('mousePressed', x, y, 'left', { buttons: 1 });
    await sleep(60);
    await page.mouse('mouseReleased', x, y, 'left');
    const got = await takeKeys();
    if (wrongKeys(got, usages))
      fatal(`a click on ${what} gave the key events [${asHex(got).join(' ')}] (usage:value, hex), not those of ${usages.map(hex).join('+')} down and up`);
  }
  // a finger put down and kept: returns the lift
  async function hold(what) {
    const id = nextId++;
    await page.finger('start', id, ...pointOf(what));
    return { id, lift: () => page.finger('end', id) };
  }
  const settle = (what, pred, ms = 30000) => until(what, async () => pred(await probe()), ms, 40).catch(() => fatal(`timed out waiting for ${what}`));
  // taps, again while the screen has not reached the state: a game that is
  // not reading keys yet drops the key (docs/adr/1654-*.md)
  async function tapUntil(what, usages, state, what2, tries = 12) {
    for (let i = 0; i < tries; i++) {
      await tap(what, usages);
      try {
        await until(what2, async () => state(await probe()), 2500, 40);
        return;
      } catch {
        // not yet
      }
    }
    fatal(`${what2}: not reached after ${tries} taps on ${what}`);
  }
  let probe;

  // ---- the layout: in landscape and in portrait -------------------------
  async function layout(label, size) {
    await page.send('Emulation.setDeviceMetricsOverride', { width: size[0], height: size[1], deviceScaleFactor: 3, mobile: true });
    await until(`the ${label} viewport`, () => page.eval(`innerWidth === ${size[0]} && innerHeight === ${size[1]}`), 10000);
    // the controls and the canvas are placed again by the resize
    await until('the controls laid out', async () => {
      const r = await rects();
      const c = await page.eval(`(() => { const b = document.getElementById('canvas').getBoundingClientRect(); return b.width > 0 && b.right <= innerWidth + 0.5 && b.bottom <= innerHeight + 0.5; })()`);
      return c && r.dpad && r.dpad.x + r.dpad.w <= size[0] && r.dpad.y + r.dpad.h <= size[1];
    }, 10000);
    await locate();
    const v = await page.eval(`(() => { const c = document.getElementById('canvas').getBoundingClientRect();
      const text = [...document.querySelectorAll('.qbrt-key')].map((e) => e.textContent);
      return { w: innerWidth, h: innerHeight, c: { x: c.left, y: c.top, w: c.width, h: c.height }, text }; })()`);
    const all = { dpad: where.dpad };
    spec.buttons.forEach((b) => { all[b.label] = where[b.label]; });
    const meet = (p, q) => p.x < q.x + q.w && q.x < p.x + p.w && p.y < q.y + q.h && q.y < p.y + p.h;
    if (JSON.stringify(v.text) !== JSON.stringify(spec.buttons.map((b) => b.label)))
      fail(`${label}: the buttons say ${JSON.stringify(v.text)}, the layout has ${JSON.stringify(spec.buttons.map((b) => b.label))}`);
    const names = Object.keys(all);
    for (const k of names) {
      const r = all[k];
      if (meet(r, v.c))
        fail(`${label}: ${k} covers the canvas`);
      if (r.x < 0 || r.y < 0 || r.x + r.w > v.w || r.y + r.h > v.h)
        fail(`${label}: ${k} is outside the ${v.w} by ${v.h} viewport`);
      if (Math.min(r.w, r.h) < (k === 'dpad' ? 88 : 44))
        fail(`${label}: ${k} is ${r.w.toFixed(0)} by ${r.h.toFixed(0)}, too small for a thumb`);
      for (const k2 of names)
        if (k < k2 && meet(r, all[k2]))
          fail(`${label}: ${k} and ${k2} overlap`);
      // a touch at its centre lands on it: nothing lies over a control
      const hit = await page.eval(`(() => { const e = document.elementFromPoint(${centre(r)[0]}, ${centre(r)[1]});
        return e && e.closest('[data-control]') ? e.closest('[data-control]').dataset.control : null; })()`);
      if (hit !== (k === 'dpad' ? 'dpad' : 'key' + spec.buttons.findIndex((b) => b.label === k)))
        fail(`${label}: a touch at the centre of ${k} lands on ${hit}`);
    }
    const share = (v.c.w * v.c.h) / (v.w * v.h);
    if (share < 0.2)
      fail(`${label}: the canvas takes ${(share * 100).toFixed(0)}% of the viewport`);
    if (shot)
      await shot(label);
    step(`${label} ${v.w} by ${v.h}: canvas ${v.c.w.toFixed(0)} by ${v.c.h.toFixed(0)} (${(share * 100).toFixed(0)}%), ${names.length} controls clear of it and of each other`);
  }

  await until('the touch controls', () => page.eval(`!!(Module.qbrtState().touch && Module.qbrtState().touch.enabled)`));
  // the canvas is 1 by 1 until the program's first frame
  await until('the first frame', () => page.eval(`(() => { const c = document.getElementById('canvas'); return c.width > 1 && c.style.visibility === 'visible'; })()`), 60000);
  await layout('landscape', sizes.landscape);
  await layout('portrait', sizes.portrait);
  await layout('landscape', sizes.landscape);

  // ---- the games --------------------------------------------------------
  await GAMES[name]({ tap, click, hold, tapUntil, settle, counts, region, phase, fatal, step, pointOf, takeKeys,
    setProbe: (f) => { probe = f; }, page, where });
  const p = await phase();
  if (p.errors)
    fail('stderr: ' + p.errors.trim().split('\n').slice(0, 5).join(' | '));
  say(log.join('; '));
}

// ---------------------------------------------------------------------------

// Deepcable: the title, the sound key, the splash, the dive, a pause, a bot that
// steers to the nearest ore core by the d-pad until the score changes, and Esc
// back to the title and out.
async function deepcable(t) {
  const { tap, click, hold, takeKeys, tapUntil, settle, counts, region, phase, fatal, step, pointOf, page } = t;
  const HEX = ['ffcb20', '142834', '49cbe3', '7920ba', '613c28', 'eb7920'];
  t.setProbe(async () => (await counts(HEX)).n);
  const title = (n) => n.ffcb20 >= 2000 && n['142834'] < 100;
  const splash = (n) => n['142834'] >= 20000 && n.ffcb20 < 1000 && n['49cbe3'] < 200;
  const dive = (n) => n['142834'] >= 40000 && n['49cbe3'] >= 100 && n['7920ba'] >= 8;
  await settle('the title screen', title);

  // a key held on the screen is let go when the page loses focus or is hidden, and the finger's own
  // lift is then no event (docs/adr/1498-*.md); the title takes no arrow
  const vis = `document.dispatchEvent(new Event('visibilitychange'))`;
  for (const [what, away, back] of [
    ['the focus was lost', `window.dispatchEvent(new Event('blur'))`, `window.dispatchEvent(new Event('focus'))`],
    ['the page was hidden', `Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => 'hidden' }); ${vis}`,
      `delete document.visibilityState; ${vis}`]]) {
    await takeKeys();
    const finger = await hold('left');
    await page.eval(away);
    const got = await takeKeys();
    if (got[0] !== U.left + ':1' || got.at(-1) !== U.left + ':0')
      fatal(`the d-pad's left held when ${what} gave the key events [${got.join(' ')}]`);
    await finger.lift();
    const late = await takeKeys();
    if (late.length)
      fatal(`the finger lifted after ${what} gave the key events [${late.join(' ')}]`);
    await page.eval(back);
  }
  step('a held key is released on blur and on hiding');

  const sound = () => region(80, 160, 72, 8);
  const s0 = await sound();
  await tap('Sound', [U.m]);
  await settle('SOUND OFF', async () => (await sound()) !== s0);
  const s1 = await sound();
  await tap('Sound', [U.m]);
  await settle('SOUND ON again', async () => (await sound()) === s0);
  if (s0 === s1)
    fatal('the Sound key did not change the title');
  // the same keys from a mouse click on the button
  await click('Sound', [U.m]);
  await settle('SOUND OFF by a click', async () => (await sound()) === s1);
  await click('Sound', [U.m]);
  await settle('SOUND ON by a click', async () => (await sound()) === s0);
  step('Sound toggles the title line by touch and by a mouse click');

  await tapUntil('Enter', [U.enter], splash, 'the splash of chamber 1');
  await tapUntil('Enter', [U.enter], dive, 'the dive');
  const score0 = await region(48, 0, 48, 8);
  const bar0 = await region(132, 11, 178, 2);

  const footer = () => region(0, 192, 320, 8);
  const f0 = await footer();
  await tap('Pause', [U.p]);
  await settle('the pause footer', async () => (await footer()) !== f0);
  await tap('Pause', [U.p]);
  await settle('the footer after the pause', async () => (await footer()) === f0);
  step('Pause shows its footer and a second tap takes it away');

  // the cells of the cave: R rock, C cable, D drone head, O ore core, . floor
  const grid = () => page.eval(`(() => { const c = document.getElementById('canvas');
    const d = c.getContext('2d').getImageData(0, 16, 320, 176).data; const rows = [];
    for (let r = 0; r < 22; r++) { let line = '';
      for (let q = 0; q < 40; q++) { let rock = 0, cable = 0, drone = 0, ore = 0;
        for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) { const i = ((r * 8 + y) * 320 + q * 8 + x) * 4, v = d[i] << 16 | d[i + 1] << 8 | d[i + 2];
          if (v === 0x613c28) rock++; else if (v === 0xeb7920) cable++; else if (v === 0x49cbe3) drone++; else if (v === 0x7920ba) ore++; }
        line += drone >= 6 ? 'D' : ore >= 3 ? 'O' : rock >= 30 ? 'R' : cable >= 6 ? 'C' : '.'; }
      rows.push(line); } return rows; })()`);
  const DIRS = { up: [0, -1], down: [0, 1], left: [-1, 0], right: [1, 0] };
  const first = (rows) => {
    let head = null;
    rows.forEach((l, r) => { const c = l.indexOf('D'); if (c >= 0) head = [c, r]; });
    if (!head)
      return null;
    // breadth first from the head over floor and ore: the first step towards the nearest core
    const seen = new Map([[head.join(), null]]);
    const queue = [head];
    while (queue.length) {
      const [c, r] = queue.shift();
      if (rows[r][c] === 'O') {
        let at = [c, r], step1 = null;
        while (seen.get(at.join())) {
          step1 = seen.get(at.join()).dir;
          at = seen.get(at.join()).from;
        }
        return { head, dir: step1 };
      }
      for (const [d, [dc, dr]] of Object.entries(DIRS)) {
        const c2 = c + dc, r2 = r + dr;
        if (c2 < 0 || r2 < 0 || c2 >= 40 || r2 >= 22 || seen.has([c2, r2].join()) || 'RC'.includes(rows[r2][c2]))
          continue;
        seen.set([c2, r2].join(), { from: [c, r], dir: d });
        queue.push([c2, r2]);
      }
    }
    return { head, dir: null };
  };
  let sentAt = null, turns = 0, heading = null, prev = null;
  const arrow = { up: U.up, down: U.down, left: U.left, right: U.right };
  await until('the score to change by the first ore core', async () => {
    const rows = await grid();
    const f = first(rows);
    if (f && f.dir) {
      const key = f.head.join();
      if (prev && prev !== key) {
        const [a, b] = prev.split(',').map(Number);
        heading = Object.entries(DIRS).find(([, v]) => v[0] === f.head[0] - a && v[1] === f.head[1] - b)?.[0] || heading;
      }
      prev = key;
      if (f.dir !== heading && sentAt !== key) {
        sentAt = key;
        turns++;
        await tap(f.dir, [arrow[f.dir]]);
      }
    }
    return (await region(48, 0, 48, 8)) !== score0;
  }, 120000, 20).catch(() => fatal('the score did not change: no ore core was collected by touch'));
  if ((await region(132, 11, 178, 2)) === bar0)
    fatal('the ore bar did not fill after the score changed');
  step(`the d-pad steered the drone to an ore core (${turns} turns) and the score and the ore bar changed`);

  await tap('Esc', [U.esc]);
  await settle('the title screen after Esc', title);
  await tap('Esc', [U.esc]);
  await until('the program to end', async () => (await phase()).phase !== 'running', 20000).catch(() => fatal('Esc on the title did not end the program'));
  const p = await phase();
  if (p.phase !== 'ended' || p.exit !== 0)
    fatal(`the program is ${p.phase} (status ${p.exit}), not ended with status 0`);
  step('Esc leaves to the title and out');
}

// qTrek: the title, Space to the first level, the ship moved by each direction and a
// diagonal (8 pixels per key), the three weapons (each changes the score), Pause
// twice, Esc back to the title and out.
async function qtrek(t) {
  const { tap, tapUntil, settle, counts, region, phase, fatal, step, page } = t;
  const HEX = ['ffff00', 'aaaaaa', 'ff4100', '0000ff', '000071', 'ffbe00'];
  t.setProbe(async () => (await counts(HEX)).n);
  const title = (n) => n.ffff00 >= 200 && n.aaaaaa >= 500;
  const game = (n) => n['0000ff'] >= 100 && n['000071'] >= 100 && n.ffbe00 >= 150 && n.ff4100 >= 10 && n.aaaaaa < 100;
  await settle('the title screen', title);
  await tapUntil('Space', [U.space], game, 'the first level');

  // the player's ship: the top is the first row of the left part of the screen that holds a ship's
  // width of pixels (a star is one or two), the left the first column with two lit pixels in the
  // rows below it (a star beside the ship is one); the enemy is further right at first
  const ship = () => page.eval(`(() => { const d = document.getElementById('canvas').getContext('2d').getImageData(0, 0, 130, 170).data;
    const lit = (x, y) => (d[(y * 130 + x) * 4] | d[(y * 130 + x) * 4 + 1] | d[(y * 130 + x) * 4 + 2]) !== 0; let top = -1;
    for (let y = 0; y < 170 && top < 0; y++) { let n = 0; for (let x = 0; x < 130; x++) if (lit(x, y)) n++; if (n >= 6) top = y; }
    if (top < 0) return [-1, -1];
    for (let x = 0; x < 130; x++) { let n = 0; for (let y = top; y < top + 9; y++) if (lit(x, y)) n++; if (n >= 2) return [x, top]; }
    return [-1, top]; })()`);
  const at0 = await ship();
  let at = at0;
  const move = async (what, usages, dx, dy) => {
    await tap(what, usages);
    const goal = [at[0] + dx, at[1] + dy];
    await settle(`the ship at ${goal} after ${what}`, async () => { const s = await ship(); return s[0] === goal[0] && s[1] === goal[1]; });
    at = goal;
  };
  await move('up', [U.up], 0, -8);
  await move('up', [U.up], 0, -8);
  await move('down', [U.down], 0, 8);
  await move('left', [U.left], -8, 0);
  await move('right', [U.right], 8, 0);
  await move('upright', [U.up, U.right], 8, -8);
  step(`the ship moved 8 pixels per tap: up, up, down, left, right, up and right together, from ${at0} to ${at}`);

  const score = () => region(50, 186, 34, 14);
  for (const [label, key] of [['Phaser', U.h], ['Plasma', U.g], ['Torpedo', U.n]]) {
    const s0 = await score();
    await tap(label, [key]);
    await settle(`the score to change after ${label}`, async () => (await score()) !== s0);
  }
  step('Phaser, Plasma and Torpedo each changed the score');

  // a pause waits for any key: the second tap is that key, so the game plays on
  await tap('Pause', [U.p]);
  await tap('Pause', [U.p]);
  await move('down', [U.down], 0, 8);
  step('Pause and a second tap resume the game');

  await tap('Sound', [U.s]);
  await move('up', [U.up], 0, -8);
  await tap('Esc', [U.esc]);
  await settle('the title screen after Esc', title);
  await tap('Esc', [U.esc]);
  await until('the program to end', async () => (await phase()).phase !== 'running', 20000).catch(() => fatal('Esc on the title did not end the program'));
  const p = await phase();
  if (p.phase !== 'ended' || p.exit !== 0)
    fatal(`the program is ${p.phase} (status ${p.exit}), not ended with status 0`);
  step('Esc leaves to the title and out');
}

// Mars-Rescue: the intro, a key to the difficulty choice, 2 to wave 1, each thrust key
// spends fuel, a held diagonal repeats, a second finger leaves the wave while the first
// holds, and the way out through END.
async function marsRescue(t) {
  const { tap, hold, tapUntil, settle, counts, region, phase, fatal, step, page } = t;
  const HEX = ['ff5555', '55ff55', 'ffff55', 'aa0000', 'aaaaaa', 'ffffff', 'aa00aa'];
  t.setProbe(async () => (await counts(HEX)).n);
  const intro = (n) => n.ff5555 >= 500 && n['55ff55'] >= 200;
  const choose = (n) => n.ffff55 >= 500 && n['55ff55'] < 20 && n.ff5555 < 20;
  const wave = (n) => n.aa0000 >= 5000 && n['55ff55'] >= 100;
  await settle('the intro', intro);
  await tapUntil('Any key', [U.space], choose, 'the difficulty choice');
  await tapUntil('2', [U[2]], wave, 'wave 1');

  const fuel = () => region(48, 0, 24, 8);
  for (const [what, usages] of [['up', [U.up]], ['right', [U.right]], ['left', [U.left]]]) {
    const f0 = await fuel();
    await tap(what, usages);
    await settle(`the fuel to drop after ${what}`, async () => (await fuel()) !== f0);
  }
  step('thrust up, right and left each spent fuel');

  // a held key repeats like a real key: the fuel keeps dropping under one finger
  const f1 = await fuel();
  const seen = new Set([f1]);
  const finger = await hold('upright');
  await settle('the fuel to drop again and again under a held d-pad', async () => { seen.add(await fuel()); return seen.size >= 5; });
  step(`a held d-pad (up and right) kept spending fuel: ${seen.size} readings`);

  // a second finger while the first holds
  await tap('Esc', [U.esc]);
  await settle('the score screen of the wave', (n) => n.aaaaaa >= 1000 && n.aa0000 < 1000);
  await finger.lift();
  step('Esc by a second finger, with the d-pad held, left the wave');

  await tapUntil('Any key', [U.space], intro, 'the intro again');
  // the thanks screen is a text page (80 by 25 cells): END waits there for a key
  await tapUntil('Esc', [U.esc], (n) => n.ff5555 >= 100 && n.ffffff >= 100 && n['55ff55'] >= 150 && n.aa0000 < 1, 'the thanks screen');
  await tap('Any key', [U.space]);
  await until('the program to end', async () => (await phase()).phase !== 'running', 20000).catch(() => fatal('a key at END did not end the program'));
  const p = await phase();
  if (p.phase !== 'ended' || p.exit !== 0)
    fatal(`the program is ${p.phase} (status ${p.exit}), not ended with status 0`);
  step('Esc and a key leave through END');
}

// Hoverlob: the title, Space to the first aim, each direction and each power key changes the
// ANGLE and POWER line, Space fires and the turn passes, Esc quits.
async function artillery(t) {
  const { tap, tapUntil, settle, counts, region, phase, fatal, step } = t;
  t.setProbe(async () => (await counts(['000000'])).n);
  // the title is a black box over the dusk scene (21000 pixels), the aim has little black
  await settle('the title screen', (n) => n['000000'] >= 20000);
  await tapUntil('Fire', [U.space], (n) => n['000000'] < 15000, 'the first aim');
  const line = () => region(8, 184, 292, 8);
  for (const [what, usages] of [['left', [U.left]], ['right', [U.right]], ['up', [U.up]], ['down', [U.down]],
    ['PgUp', [0x4B]], ['PgDn', [0x4E]]]) {
    const l0 = await line();
    await tap(what, usages);
    await settle(`the angle and power line to change after ${what}`, async () => (await line()) !== l0);
  }
  step('left, right, up, down, PgUp and PgDn each changed the angle and power line');
  const l1 = await line();
  await tap('Fire', [U.space]);
  await settle('the turn to pass after the shot', async () => (await line()) !== l1);
  step('Fire shot and the turn passed');
  await tap('Esc', [U.esc]);
  await until('the program to end', async () => (await phase()).phase !== 'running', 20000).catch(() => fatal('Esc did not end the program'));
  const p = await phase();
  if (p.phase !== 'ended' || p.exit !== 0)
    fatal(`the program is ${p.phase} (status ${p.exit}), not ended with status 0`);
  step('Esc quits');
}

const GAMES = { deepcable, artillery, qtrek, 'mars-rescue': marsRescue };
export const KEY_GAMES = Object.keys(GAMES);
