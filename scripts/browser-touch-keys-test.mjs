// The browser backend's on-screen keys (runtime/backends/browser/touch.js,
// docs/adr/1668-*.md) without a browser: the manifest's touch layouts, the
// d-pad's directions, the key events a touch gives through keys.js's State,
// holds and repeats, and the layout's bands.
//
// usage: node scripts/browser-touch-keys-test.mjs
// Run by scripts/browser-touch-keys-test.sh; exits 1 when a check fails.
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const keys = require('../runtime/backends/browser/keys.js');
const touch = require('../runtime/backends/browser/touch.js');
const manifest = JSON.parse(readFileSync(new URL('../apps/apps.json', import.meta.url), 'utf8'));

let failures = 0, checks = 0;
function check(what, ok, detail = '') {
  checks++;
  if (!ok) {
    failures++;
    console.log(`FAIL ${what}${detail ? ': ' + detail : ''}`);
  }
}
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);

// What each app's controls must send, from the games' own key lists (the HID
// usages of the USB keyboard page): d-pad up, down, left, right, then each
// labelled button. Written here and not read from the manifest, so that a
// wrong mapping in the manifest fails.
const ARROW_USAGES = { up: 0x52, down: 0x51, left: 0x50, right: 0x4F };
const EXPECT = {
  deepcable: { dpad: ARROW_USAGES, Pause: 0x13, Sound: 0x10, Enter: 0x28, Esc: 0x29 },
  artillery: { dpad: ARROW_USAGES, PgUp: 0x4B, PgDn: 0x4E, Fire: 0x2C, Esc: 0x29 },
  qtrek: { dpad: ARROW_USAGES, Phaser: 0x0B, Plasma: 0x0A, Torpedo: 0x11, Space: 0x2C, Pause: 0x13, Sound: 0x16, Esc: 0x29 },
  'mars-rescue': { dpad: ARROW_USAGES, 1: 0x1E, 2: 0x1F, 3: 0x20, 4: 0x21, 'Any key': 0x2C, Esc: 0x29 },
};

// a clock that runs when told to
class Clock {
  constructor() { this.now = 0; this.timers = new Map(); this.next = 1; }
  after(ms, fn) { const h = this.next++; this.timers.set(h, { at: this.now + ms, fn, every: 0 }); return h; }
  every(ms, fn) { const h = this.next++; this.timers.set(h, { at: this.now + ms, fn, every: ms }); return h; }
  cancel(h) { this.timers.delete(h); }
  advance(ms) {
    const end = this.now + ms;
    for (;;) {
      let best = null;
      for (const [h, t] of this.timers)
        if (t.at <= end && (!best || t.at < best[1].at))
          best = [h, t];
      if (!best)
        break;
      this.now = best[1].at;
      if (best[1].every)
        best[1].at += best[1].every;
      else
        this.timers.delete(best[0]);
      best[1].fn();
    }
    this.now = end;
  }
}

// --- the manifest's layouts -------------------------------------------------
const apps = manifest.apps.filter((a) => a.touch && (a.touch.dpad || a.touch.buttons));
check('the manifest has touch layouts', apps.length >= 3, String(apps.length));
for (const a of apps) {
  check(`${a.name}: layout is valid`, touch.checkSpec(a.touch, (c) => keys.usage(c) !== 0) === null,
        String(touch.checkSpec(a.touch, (c) => keys.usage(c) !== 0)));
  const want = EXPECT[a.name];
  check(`${a.name}: expected usages are known here`, !!want);
  if (!want)
    continue;
  const dpad = a.touch.dpad === true ? touch.ARROWS : a.touch.dpad;
  for (const d of ['up', 'down', 'left', 'right'])
    check(`${a.name}: d-pad ${d}`, keys.usage(dpad[d]) === want.dpad[d], `${dpad[d]} is ${keys.usage(dpad[d])}`);
  for (const b of a.touch.buttons) {
    check(`${a.name}: button ${b.label} is listed`, b.label in want);
    check(`${a.name}: button ${b.label}`, keys.usage(b.code) === want[b.label], `${b.code} is ${keys.usage(b.code)}`);
  }
  check(`${a.name}: every listed button is on screen`, Object.keys(want).filter((k) => k !== 'dpad')
    .every((k) => a.touch.buttons.some((b) => b.label === k)));
}

// --- checkSpec --------------------------------------------------------------
const known = (c) => keys.usage(c) !== 0;
const bad = (what, spec) => check(`checkSpec refuses ${what}`, touch.checkSpec(spec, known) !== null);
bad('null', null);
bad('an empty spec', {});
bad('an unknown field', { dpad: true, extra: 1 });
bad('a button with no label', { buttons: [{ code: 'KeyA' }] });
bad('a button with a blank label', { buttons: [{ label: ' ', code: 'KeyA' }] });
bad('an unknown code', { buttons: [{ label: 'A', code: 'KeyAA' }] });
bad('nine buttons', { buttons: Array.from({ length: 9 }, () => ({ label: 'A', code: 'KeyA' })) });
bad('a d-pad missing a direction', { dpad: { up: 'KeyW', down: 'KeyS', left: 'KeyA' } });
bad('a d-pad of false', { dpad: false });
check('checkSpec takes a d-pad of other keys', touch.checkSpec({ dpad: { up: 'KeyW', down: 'KeyS', left: 'KeyA', right: 'KeyD' } }, known) === null);

// --- the d-pad's directions -------------------------------------------------
const dirs = (dx, dy) => touch.dpadDirs(dx, dy).join('+');
check('d-pad: centre', dirs(0, 0) === '');
check('d-pad: dead zone', dirs(0.1, 0.1) === '');
for (const [dx, dy, want] of [[0, -0.8, 'up'], [0, 0.8, 'down'], [-0.8, 0, 'left'], [0.8, 0, 'right'],
  [0.6, -0.6, 'up+right'], [-0.6, -0.6, 'up+left'], [0.6, 0.6, 'down+right'], [-0.6, 0.6, 'down+left'],
  [0.8, -0.2, 'right'], [0.2, -0.8, 'up'], [0.9, 0.9, 'down+right']])
  check(`d-pad: ${dx}, ${dy}`, dirs(dx, dy) === want, dirs(dx, dy));

// --- the key events of a touch, through keys.js -----------------------------
function rig() {
  const clock = new Clock(), state = new keys.State(), out = [];
  const pad = new touch.KeyPad((e) => { for (const k of state.event(e)) out.push(k.slice(0, 2).join(':')); }, clock);
  return { clock, pad, out, take: () => out.splice(0) };
}
{
  const r = rig();
  r.pad.set(1, ['Space']);
  check('a press is a key down', same(r.take(), ['44:1']));
  r.pad.set(1, []);
  check('a release is a key up', same(r.take(), ['44:0']));
}
{
  const r = rig();
  r.pad.set(1, ['ArrowUp']);
  r.pad.set(2, ['Space']);
  check('two fingers hold two keys', same(r.take(), ['82:1', '44:1']));
  r.pad.set(1, []);
  check('one lifts, the other holds', same(r.take(), ['82:0']));
  r.pad.releaseAll();
  check('releaseAll', same(r.take(), ['44:0']) && r.pad.down.size === 0);
}
{
  const r = rig();
  r.pad.set(1, ['ArrowLeft']);
  r.take();
  r.clock.advance(499);
  check('no repeat before the delay', r.take().length === 0);
  r.clock.advance(1);
  check('the first repeat is a release and a press', same(r.take(), ['80:0', '80:1']));
  r.clock.advance(33 * 3);
  check('then one per interval', r.take().length === 6);
  r.pad.set(1, []);
  r.take();
  r.clock.advance(1000);
  check('no repeat after the release', r.take().length === 0 && r.clock.timers.size === 0);
}
{
  const r = rig();
  r.pad.set(1, ['ArrowUp']);
  r.pad.set(2, ['ArrowUp']);
  check('a key held by two fingers is pressed once', same(r.take(), ['82:1']));
  r.pad.set(1, []);
  check('and stays down while one holds it', r.take().length === 0);
  r.pad.set(2, []);
  check('and is released with the last', same(r.take(), ['82:0']));
}
{
  const r = rig();
  r.pad.set(1, ['ArrowUp']);
  r.pad.set(1, ['ArrowUp', 'ArrowRight']);
  r.pad.set(1, ['ArrowRight']);
  check('a finger sliding on the d-pad changes its keys', same(r.take(), ['82:1', '79:1', '82:0']));
}

// --- the layout -------------------------------------------------------------
const meet = (p, q) => p.x < q.x + q.w && q.x < p.x + p.w && p.y < q.y + q.h && q.y < p.y + p.h;
const sizes = [[844, 390], [390, 844], [915, 412], [412, 915], [667, 375], [375, 667], [1024, 768], [768, 1024], [568, 320], [320, 568]];
for (const a of apps)
  for (const [w, h] of sizes) {
    const L = touch.keyLayout(w, h, a.touch);
    const at = `${a.name} at ${w} by ${h}`;
    const boxes = [['d-pad', L.dpad], ...L.buttons.map((b, i) => [a.touch.buttons[i].label, b])];
    const g = L.game;
    check(`${at}: game box in the stage`, g.x >= 0 && g.y >= 0 && g.x + g.w <= w && g.y + g.h <= h && g.w > 0 && g.h > 0);
    check(`${at}: game keeps a fair part`, g.w * g.h >= 0.35 * w * h, `${((g.w * g.h) / (w * h) * 100).toFixed(0)}%`);
    for (const [n, b] of boxes) {
      check(`${at}: ${n} inside the stage`, b.x >= 0 && b.y >= 0 && b.x + b.w <= w && b.y + b.h <= h);
      check(`${at}: ${n} clear of the game`, !meet(b, g));
      check(`${at}: ${n} large enough for a thumb`, Math.min(b.w, b.h) >= 44, `${b.w} by ${b.h}`);
    }
    for (const [i, [n, b]] of boxes.entries())
      for (const [m, c] of boxes.slice(i + 1))
        check(`${at}: ${n} and ${m} apart`, !meet(b, c));
  }

console.log(`browser-touch-keys-test: ${checks - failures} of ${checks} checks passed`);
process.exit(failures ? 1 : 0);
