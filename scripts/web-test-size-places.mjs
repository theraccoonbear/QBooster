// Where browser.js puts the screen and the buttons for its size (docs/adr/1959-*.md), without a browser: the layout
// functions of runtime/backends/browser/browser.js with a stand-in for the page. In a browser: scripts/web-test-size.mjs.
// And the sizes that a program with $RESIZE:ON is told, and where its screen is (docs/adr/1701-*.md).
//
// usage: node scripts/web-test-size-places.mjs
// Run by scripts/web-site-test.sh; exits 1 when a check fails.
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
globalThis.window = {};
Object.defineProperty(globalThis, 'navigator', { value: {}, configurable: true });
globalThis.qbrtTouch = require('../runtime/backends/browser/touch.js');

let lib;
new Function('addToLibrary', readFileSync(new URL('../runtime/backends/browser/browser.js', import.meta.url), 'utf8'))((l) => { lib = l; });
for (const name of ['qbrtWeb', 'qbrtWebFit', 'qbrtWebBox', 'qbrtWebApart', 'qbrtWebLayout', 'qbrtWebSpot', 'qbrtWebSharp', 'qbrtWebSharpen', 'qbrtWebPart', 'qbrtWebUnit', 'qbrtWebWanted', 'qbrtWebOwnFull', 'qbrtWebResize', 'qbrtWebResizeAgain', 'qbrtWebFullscreen'])
  globalThis[name] = lib['$' + name];
const s = qbrtWeb;

let checks = 0, failures = 0;
const check = (what, got, want) => {
  checks++;
  if (JSON.stringify(got) !== JSON.stringify(want)) {
    failures++;
    console.log(`FAIL ${what}: ${JSON.stringify(got)}, not ${JSON.stringify(want)}`);
  }
};

// Lays out a screen of sw by sh in a stage of ow by oh with b pixels for a button; credits: the box of that link.
// at: the screen's place, spot: that of the buttons, sharp: how many times the second canvas is as large
function place(sw, sh, ow, oh, { dpr = 1, view = false, whole = false, fsMode = 0, stretch = false, scale = 0, touch = null, credits = null, b = 32, full = true, size = true, strip = b + 8, resizes = false } = {}) {
  const made = [];
  const style = () => ({ style: {} });
  window.devicePixelRatio = dpr;
  const controls = touch && { enabled: true, layout: (w, h) => { controls.L = touch(w, h); return controls.L.game; }, L: null };
  const link = credits && { ...style(), getBoundingClientRect: () => rect(credits) };
  const rect = (r) => ({ left: r.x, top: r.y, width: r.w, height: r.h });
  globalThis.document = {
    fullscreenElement: null,
    getElementById: (id) => (id === 'credits' ? link : null),
    querySelectorAll: () => [...(link ? [credits] : []), ...(controls ? Object.values(controls.L).flat().filter((r) => r.w && r !== controls.L.game) : [])].map((r) => ({ getBoundingClientRect: () => rect(r) })),
    createElement: () => {
      const c = { ...style(), addEventListener() {}, remove() { made.pop(); }, getContext: () => ({ canvas: c, drawImage(from, x, y, w, h) { c.drawn = [this.imageSmoothingEnabled, w, h]; } }) };
      made.push(c);
      return c;
    },
  };
  let spot = 'none', over = null, idle = null;
  const canvas = { ...style(), after() {} };
  Object.assign(s, { w: sw, h: sh, canvas, stage: { clientWidth: ow, clientHeight: oh, getBoundingClientRect: () => ({ left: 0, top: 0, width: ow, height: oh }) },
    fsMode, stretch, scale, touch: controls, sharp: null, smooth: false, resizes,
    size: size ? { filled: () => view || whole, whole: () => whole, strip: () => strip, put: (p) => { spot = p; over = !!p?.over; },
      room: (i) => { idle = i; const n = !i + full; return n ? { long: n * b, short: b } : null; } } : null });
  qbrtWebLayout();
  const px = (k) => +parseFloat(canvas.style[k]).toFixed(2);
  return { at: ['left', 'top', 'width', 'height'].map(px), spot: spot && spot !== 'none' ? [spot.x, spot.y, spot.w, spot.h] : spot, over, idle, sharp: made[0]?.drawn ?? null, rendering: canvas.style.imageRendering, game: controls?.L.game, link: link?.style.visibility };
}
const apart = ([x, y, w, h], [x2, y2, w2, h2]) => x + w <= x2 + 0.01 || x2 + w2 <= x + 0.01 || y + h <= y2 + 0.01 || y2 + h2 <= y + 0.01;

// the default: the size and the place that a page without the buttons gives
for (const [sw, sh, ow, oh, dpr, want] of [
  [640, 400, 1920, 950, 1, [320, 75, 1280, 800]],
  [320, 200, 1920, 950, 1, [320, 75, 1280, 800]],
  [640, 480, 1366, 650, 1, [363, 85, 640, 480]],
  [960, 640, 1400, 552, 1.7, [417, 87, 564.71, 376.47]],
]) {
  const what = `${sw} by ${sh} in ${ow} by ${oh} at ${dpr}`;
  check(what, place(sw, sh, ow, oh, { dpr }).at, want);
  check(what + ', without the buttons', place(sw, sh, ow, oh, { dpr, size: false }).at, want);
  check(what + ': nothing over it', place(sw, sh, ow, oh, { dpr }).sharp, null);
}
// the buttons: in a row at the top right, or one above the other where the bar at the side is narrow
check('a wide bar', place(640, 400, 1920, 950).spot, [1852, 4, 64, 32]);
check('a narrow bar', place(640, 400, 1370, 800).spot, [1334, 4, 32, 64]);
check('a bar above', place(640, 400, 1280, 880).spot, [1212, 4, 64, 32]);
// a window that the screen fills: it stays as large, and the buttons lie over its corner
for (const [what, args, want] of [
  ['the whole window', [640, 400, 1280, 800], [[0, 0, 1280, 800], [1212, 4, 64, 32], true]],
  ['bars of 10 pixels', [640, 350, 1280, 720], [[0, 10, 1280, 700], [1212, 4, 64, 32], true]],
  ['$RESIZE:STRETCH', [640, 400, 1280, 800, { stretch: true }], [[0, 0, 1280, 800], [1244, 4, 32, 32], true]],
  ['a wide bar', [640, 400, 1920, 950], [[320, 75, 1280, 800], [1852, 4, 64, 32], false]],
]) {
  const r = place(...args);
  check('no smaller in the default: ' + what, [r.at, r.spot, r.over], want);
}
// in every window the default is as large as without the buttons, which are there
for (const [sw, sh] of [[640, 400], [320, 200], [640, 350], [640, 480], [960, 640], [800, 600]])
  for (const stretch of [false, true])
    for (const dpr of [1, 1.5]) {
      const smaller = [], none = [];
      for (let ow = 300; ow <= 2000; ow += 20)
        for (let oh = 200; oh <= 1100; oh += 20) {
          const r = place(sw, sh, ow, oh, { dpr, stretch }), was = place(sw, sh, ow, oh, { dpr, stretch, size: false });
          if (r.at[2] !== was.at[2] || r.at[3] !== was.at[3])
            smaller.push([ow, oh]);
          if (!Array.isArray(r.spot) || !r.over && !apart(r.spot, r.at))
            none.push([ow, oh]);
        }
      const what = `${sw} by ${sh}${stretch ? ' stretched' : ''} at ${dpr}`;
      check(what + ': windows with another size', [smaller.length, smaller[0]], [0, null]);
      check(what + ': windows without the buttons', [none.length, none[0]], [0, null]);
    }
// bars that are too narrow each, and wide enough together: the same size, beside the middle
{
  const r = place(640, 400, 1330, 800);
  check('the same size beside the buttons', [r.at, r.spot], [[5, 0, 1280, 800], [1294, 4, 32, 64]]);
}
// a window smaller than the program's
check('a small window', place(640, 400, 500, 300).at, [-70, -50, 640, 400]);
check('a small window that is filled', place(640, 400, 500, 300, { view: true }).at.slice(2), [480 - 20, 287.5]);

// filled: as large as the window allows, with the aspect ratio kept, and the buttons clear
for (const how of ['view', 'whole'])
  for (const [sw, sh, ow, oh, want] of [
    [640, 480, 1920, 950, [326, 0, 1266.67, 950]],
    [640, 400, 1000, 900, [0, 137, 1000, 625]],
    [1024, 768, 800, 400, [133, 0, 533.33, 400]],
  ]) {
    const r = place(sw, sh, ow, oh, { [how]: true });
    check(`${how}: ${sw} by ${sh} in ${ow} by ${oh}`, r.at, want);
    check(`${how}: the buttons are clear`, apart(r.spot, r.at), true);
  }
{
  const view = place(640, 400, 1280, 800, { view: true }), whole = place(640, 400, 1280, 800, { whole: true });
  check('filled without a bar: a strip for the buttons', [view.at, view.spot], [[0, 12, 1240, 775], [1244, 4, 32, 64]]);
  check('which are not over it', view.over, false);
  check('full screen without a bar: the screen has all of it', [whole.at, whole.spot], [[0, 0, 1280, 800], null]);
  const program = place(720, 480, 1280, 800, { view: true, fsMode: 1 });
  check("the program's own full screen", [program.at, program.spot, program.sharp], [[0, 0, 1280, 800], null, null]);
  check('and with the aspect ratio', place(640, 480, 1280, 800, { fsMode: 2 }).at, [106, 0, 1066.67, 800]);
}
// the link to the credits, at the bottom left
{
  const credits = { x: 5, y: 780, w: 110, h: 15 }, all = (o) => { const r = place(640, 410, 1280, 800, { credits, ...o }); return [r.at, r.link, r.spot]; };
  check('filled above the link', all({ view: true }), [[11, 0, 1217.56, 780], '', [1244, 4, 32, 64]]);
  check('in full screen no link', all({ whole: true }), [[15, 0, 1248.78, 800], 'hidden', null]);
  check('beside a screen that is clear of it', place(320, 400, 1280, 800, { view: true, credits }).at, [320, 0, 640, 800]);
  check('the default is over it as it was', all({}), [[320, 195, 640, 410], '', [1212, 4, 64, 32]]);
}

// over ?scale=
check('?scale=1', place(640, 400, 1280, 800, { scale: 1 }).at, [320, 200, 640, 400]);
check('?scale=1, filled without a bar: the way back is there', place(640, 400, 1280, 800, { scale: 1, view: true }).spot, [1244, 4, 32, 64]);
check('?scale=1, filled', place(640, 480, 1280, 800, { scale: 1, view: true }).at, [106, 0, 1066.67, 800]);

// sharp: the next whole number, and only where the size is none
const sharp = (...a) => { const r = place(...a); return [r.sharp, r.rendering]; };
check('1.98 times', sharp(640, 480, 1920, 950, { view: true }), [[false, 1280, 960], 'pixelated']);
check('1.96 device pixels at a zoom of 170%', sharp(960, 640, 1400, 552, { view: true, dpr: 1.7 }), [[false, 1920, 1280], 'pixelated']);
check('exactly 2', sharp(640, 480, 1920, 960, { view: true }), [null, 'pixelated']);
check('4.75 times', sharp(320, 200, 1920, 950, { view: true }), [[false, 1600, 1000], 'pixelated']);
check('6.6 times', sharp(160, 120, 1920, 790, { view: true }), [[false, 1120, 840], 'pixelated']);
check('smaller than the screen', sharp(1024, 768, 800, 400, { view: true }), [null, 'auto']);
check('not over 16 million pixels', sharp(2560, 1440, 3000, 2000, { view: true }), [[false, 5120, 2880], 'pixelated']);

// touch: the screen fills its part anyway, so the first button is idle, and the other is clear of all controls
for (const [name, spec] of [['the pad', null], ['keys', { dpad: true, buttons: Array.from({ length: 7 }, (_, i) => ({ label: 'K' + i, code: 'KeyA' })) }], ['a few keys', { dpad: true, buttons: [{ label: 'A', code: 'KeyA' }] }]])
  for (const [w, h] of [[390, 844], [844, 390], [320, 568], [568, 320], [1024, 768], [768, 1024]])
    for (const [sw, sh] of [[640, 400], [320, 200], [640, 480], [320, 600]]) {
      const what = `${name} on ${w} by ${h}, a screen of ${sw} by ${sh}`, touch = (ow, oh) => (spec ? qbrtTouch.keyLayout(ow, oh, spec) : qbrtTouch.layout(ow, oh));
      const r = place(sw, sh, w, h, { touch, b: 40 }), was = place(sw, sh, w, h, { touch, size: false });
      check(what + ': idle', r.idle, true);
      check(what + ': there', Array.isArray(r.spot), true);
      if (!Array.isArray(r.spot))
        continue;
      check(what + ': on the screen', r.spot[0] >= 0 && r.spot[1] >= 0 && r.spot[0] + r.spot[2] <= w && r.spot[1] + r.spot[3] <= h, true);
      check(what + ': clear', [r.at, ...Object.values(touch(w, h)).flat().filter((b) => b.w && !(b.w === r.game.w && b.h === r.game.h)).map((b) => [b.x, b.y, b.w, b.h])].every((b) => apart(r.spot, b)), true);
      check(what + ': the screen as large as without it', r.at.slice(2), was.at.slice(2));
    }
// controls that leave the screen no bar: the button is over the screen, and over none of them
{
  const pad = (w, h) => ({ game: { x: 0, y: 0, w, h: h - 200 }, key: { x: 0, y: h - 200, w, h: 200 } }), r = place(640, 400, 400, 450, { touch: pad, b: 40 });
  check('touch without a bar', [r.at, r.spot, r.over], [[0, 0, 400, 250], [356, 4, 40, 40], true]);
}
check('$RESIZE:STRETCH', place(640, 400, 1920, 950, { stretch: true }).idle, true);
check('no full screen and nothing to fill', place(640, 400, 1920, 950, { stretch: true, full: false }).spot, 'none');

// --- a program whose window can change its size: the sizes that it is told ---
let timers = [];
globalThis.setTimeout = (fn, ms) => timers.push([fn, ms]);
globalThis.clearTimeout = (id) => { if (id) timers[id - 1] = null; };
const events = [];
globalThis.HEAP32 = { set: (e) => events.push(e) };
const poll = () => { const n = events.length; lib.qbrt_browser_js_poll_input(0); return events[n] ?? null; };
const fire = () => { const due = timers.filter(Boolean); timers = []; due.forEach(([fn]) => fn()); return due.map(([, ms]) => ms); };
const begin = (w, h) => { timers = []; Object.assign(s, { base: { w, h }, told: [w, h], next: null, sizes: [], events: [], sizesGiven: 0, shell: null, pace: { waits: () => true } }); };
const IDE = { resizes: true, strip: 0 };
// what a program with a first screen of sw by sh is told in a stage of ow by oh, and the place of a screen of that size
function told(sw, sh, ow, oh, o = {}) {
  begin(sw, sh);
  place(sw, sh, ow, oh, { ...IDE, ...o });
  fire();
  const e = poll(), size = e ? e.slice(4) : null;
  return [size, size && place(...size, ow, oh, { ...IDE, ...o }).at];
}
for (const [what, args, want] of [
  ['as large as the stage', [960, 640, 1160, 800], [[1160, 800], [0, 0, 1160, 800]]],
  ['a zoom changes the stage only', [960, 640, 1450, 1000, { dpr: 0.8 }], [[1450, 1000], [0, 0, 1450, 1000]]],
  ['the size that it has', [960, 640, 960, 640], [null, null]],
  ['a stage narrower than the first screen', [960, 640, 480, 640], [[960, 1280], [0, 0, 480, 640]]],
  ['a stage of the same shape as the first screen, and smaller', [960, 640, 480, 320], [null, null]],
  ['?scale=2', [960, 640, 2400, 1600, { scale: 2 }], [[1200, 800], [0, 0, 2400, 1600]]],
  ['?scale=2 in a small stage: never below the first', [960, 640, 1160, 800, { scale: 2 }], [null, null]],
  ['a strip at the side for the buttons', [640, 400, 1280, 700, { strip: 40 }], [[1240, 700], [0, 0, 1240, 700]]],
  ['a strip above', [640, 400, 1000, 900, { strip: 40 }], [[1000, 860], [0, 40, 1000, 860]]],
  ['above the credits', [640, 400, 1280, 800, { credits: { x: 5, y: 780, w: 110, h: 15 } }], [[1280, 780], [0, 0, 1280, 780]]],
  ['all of it in full screen', [640, 400, 1280, 800, { strip: 40, whole: true, credits: { x: 5, y: 780, w: 110, h: 15 } }], [[1280, 800], [0, 0, 1280, 800]]],
  ['4 million pixels', [960, 640, 2500, 1600], [[2500, 1600], [0, 0, 2500, 1600]]],
  ['four times as many: each twice as large', [960, 640, 5000, 3200], [[2500, 1600], [0, 0, 5000, 3200]]],
  ['a small window', [960, 640, 900, 560], [[1028, 640], [0, 0, 899.5, 560]]],
  ['the lowest at which the first is seen whole', [960, 640, 1700, 320], [[3400, 640], [0, 0, 1700, 320]]],
  ['lower: letters of the normal size', [960, 640, 1700, 319], [[1700, 640], [0, -161, 1700, 640]]],
  ['very low', [960, 640, 1700, 100], [[1700, 640], [0, -270, 1700, 640]]],
  ['lower still', [960, 640, 1700, 60], [[1700, 640], [0, -290, 1700, 640]]],
  ['very narrow', [960, 640, 100, 1700], [[960, 1700], [-430, 0, 960, 1700]]],
  ['low, and too wide for the limit', [960, 640, 5000, 330], [[6250, 640], [888, 0, 3222.66, 330]]],
  ['narrow, and too high for it', [960, 640, 500, 5000], [[960, 4166], [0, 1415, 500, 2169.79]]],
  ['very low, and too wide for it', [960, 640, 9000, 100], [[6250, 640], [1375, -270, 6250, 640]]],
  ['as high as the first screen, and too wide for it', [960, 640, 9000, 640], [[6250, 640], [1375, 0, 6250, 640]]],
  ['a first screen over the limit', [2500, 1700, 5000, 1700], [null, null]],
  ['and only its other side grows no more', [2500, 1700, 9000, 3000], [null, null]],
  ['no room beside the strip', [960, 640, 30, 10, { strip: 40 }], [null, null]],
  ['no room below the strip', [960, 640, 40, 40, { strip: 40 }], [null, null]],
  ['no room above the credits', [960, 640, 800, 100, { credits: { x: 0, y: 0, w: 110, h: 15 } }], [null, null]],
])
  check('told: ' + what, told(...args), want);
check('a screen where there is no room', [[30, 10, { strip: 40 }], [0, 0, {}], [800, 100, { credits: { x: 0, y: 0, w: 110, h: 15 } }]].map(([w, h, o]) => { begin(960, 640); return place(960, 640, w, h, { ...IDE, ...o }).at; }),
  [[-465, -315, 960, 640], [-480, -320, 960, 640], [-80, -270, 960, 640]]);
{
  const wrong = [];
  for (let ow = 200; ow <= 6000; ow += 97)
    for (let oh = 200; oh <= 3500; oh += 89)
      for (const scale of [0, 1, 2, 1.5]) {
        begin(960, 640);
        place(960, 640, ow, oh, { ...IDE, scale });
        const c = qbrtWebUnit(qbrtWebPart()), [w, h] = qbrtWebWanted(qbrtWebPart()), whole = ow >= 480 && oh >= 320, at = place(w, h, ow, oh, { ...IDE, scale }).at;
        if (w < 960 || h < 640 || w > 960 && (w * c > ow + 0.02 * c || (w + 1) * h <= 4e6 && (w + 1) * c <= ow - 0.02 * c) || h > 640 && (h * c > oh + 0.02 * c || w * (h + 1) <= 4e6 && (h + 1) * c <= oh - 0.02 * c) || w * h > 4e6 || (!scale && whole || w > 960 && h > 640) && (at[2] > ow + 0.5 || at[3] > oh + 0.5))
          wrong.push([ow, oh, scale, w, h, at]);
      }
  check('in every window: the largest size that fits, not below the first nor over 4 million pixels, seen whole where that leaves it a half', [wrong.length, wrong[0]], [0, null]);
}
// when it is told
{
  begin(960, 640);
  const at = (ow, oh, o) => { place(s.w ?? 960, s.h ?? 640, ow, oh, { ...IDE, ...o }); };
  s.w = 960, s.h = 640;
  at(1100, 700);
  at(1160, 800);
  at(1160, 800);
  check('not at once', [poll(), timers.filter(Boolean).length], [null, 1]);
  check('after 100 ms', fire(), [100]);
  s.events.push([1, 2, 3, 0, 0, 0]);
  check('the newest only, and before a key', [poll(), poll(), poll()], [[5, 0, 0, 0, 1160, 800], [1, 2, 3, 0, 0, 0], null]);
  // whatever it answers, it is not told anything again
  for (const [w, h] of [[1160, 800], [640, 400], [3000, 2000], [1, 1], [960, 640]]) {
    s.w = w, s.h = h;
    at(1160, 800);
    check(`the answer ${w} by ${h}`, [fire(), poll(), s.sizesGiven], [[], null, 1]);
  }
  at(1300, 900);
  at(1160, 800);
  check('back before it was told', [fire(), poll()], [[], null]);
  at(1300, 900);
  fire();
  at(1160, 800);
  check('back before it asked', [poll(), fire(), poll()], [null, [], null]);
  for (const [what, o] of [['_RESIZE OFF', { resizes: false }], ['its own full screen', { fsMode: 1 }], ['touch controls', { touch: (w, h) => ({ game: { x: 0, y: 0, w, h: h / 2 } }) }]]) {
    at(1300, 900);
    at(1300, 900, o);
    check('not with ' + what, [fire(), poll()], [[], null]);
    at(1300, 900);
    check('but afterwards: ' + what, [fire(), poll()], [[100], [5, 0, 0, 0, 1300, 900]]);
    at(1160, 800);
    fire();
    poll();
  }
  at(0, 0);
  check('not in a stage that is not shown', [fire(), poll()], [[], null]);
  let asked = 0;
  s.shell = { resized: () => asked++ };
  s.w = 960, s.h = 640;
  qbrtWebResizeAgain();
  check('once more: by way of the size it has', [poll(), poll(), poll(), asked], [[5, 0, 0, 0, 960, 640], [5, 0, 0, 0, 1160, 800], null, 0]);
  at(1300, 900);
  qbrtWebResizeAgain();
  check('not once more while a new one waits', [poll(), fire(), poll(), asked], [null, [100], [5, 0, 0, 0, 1300, 900], 1]);
}
// the program's own full screen, which takes the browser longer than the 100 ms; the full screen is 1920 by 1080
{
  let answer = null, left = 0;
  const begins = () => {
    begin(960, 640);
    Object.assign(s, { fsReq: -1, fsComing: 0 });
    left = 0;
    place(960, 640, 1280, 760, IDE);
    document.exitFullscreen = async () => { left++; };
    s.stage.requestFullscreen = () => new Promise((yes, no) => { answer = { yes, no }; });
    return given();
  };
  // what the program gets when 100 ms have gone, and its frames ask for the full screen again
  const given = () => { fire(); const sizes = []; for (let e; (e = poll());) sizes.push(e.slice(4).join(' by ')); return sizes; };
  const stage = (w, h, full) => { Object.assign(s.stage, { clientWidth: w, clientHeight: h }); document.fullscreenElement = full ? s.stage : null; qbrtWebLayout(); return given(); };
  const asks = (mode) => { lib.qbrt_browser_js_fullscreen_request(mode, 0); qbrtWebFullscreen(); return given(); };
  const answers = async (how) => { answer[how](); await new Promise(setImmediate); return given(); };
  const enters = async () => { asks(1); stage(1920, 1080, true); await answers('yes'); };

  check('the window', begins(), ['1280 by 760']);
  check('slow to enter', [asks(1), stage(1920, 1080, false), stage(1920, 1080, true), await answers('yes'), s.fsMode], [[], [], [], [], 1]);
  check('slow to leave', [asks(0), s.fsMode, left, stage(1920, 1080, true), stage(1280, 760, true), stage(1280, 760, false)], [[], 0, 1, [], [], []]);
  await enters();
  asks(0);
  check('another window after it', [stage(1300, 820, true), stage(1300, 820, false)], [[], ['1300 by 820']]);

  begins();
  check('refused', [asks(1), stage(1300, 820, false), await answers('no'), s.fsMode], [[], [], ['1300 by 820'], 0]);
  stage(1400, 900, false);
  Object.assign(s.stage, { clientWidth: 1500 });
  qbrtWebLayout();
  timers.filter(Boolean).forEach(([fn]) => fn());
  check('a size that waits for the program when it asks', [asks(1), await answers('no')], [[], ['1500 by 900']]);
  navigator.userActivation = { isActive: false };
  check('asked for without a key or a click', [asks(1), stage(1300, 820, false)], [[], ['1300 by 820']]);
  await answers('no');
  check('and refused', s.fsComing, 0);
  delete navigator.userActivation;

  begins();
  asks(1);
  asks(0);
  check('no longer wanted when it comes', [left, stage(1920, 1080, true), await answers('yes'), left, s.fsMode, s.fsReq], [0, [], [], 1, 0, -1]);
  check('and gone', [stage(1280, 760, false), stage(1300, 820, false)], [[], ['1300 by 820']]);
  asks(1);
  asks(0);
  check('no longer wanted, and refused', [await answers('no'), s.fsReq, stage(1400, 820, false)], [[], -1, ['1400 by 820']]);

  begins();
  Object.assign(s.stage, { clientWidth: 1920, clientHeight: 1080 });
  document.fullscreenElement = document.documentElement = {};
  qbrtWebLayout();
  check("the full screen of the page's button", given(), ['1920 by 1080']);

  const again = () => { qbrtWebResizeAgain(); return given(); };
  begins();
  check('once more', again(), ['960 by 640', '1280 by 760']);
  asks(1);
  check('not once more while it comes', [again(), await answers('no')], [[], []]);
  await enters();
  check('nor in it', again(), []);
  asks(0);
  check('nor while it goes', again(), []);
  check('but afterwards', [stage(1280, 760, false), again()], [[], ['960 by 640', '1280 by 760']]);
  qbrtWebResizeAgain();
  check('nor when it was asked for before', [asks(1), stage(1920, 1080, true), await answers('yes')], [[], [], []]);
  Object.assign(s, { fsMode: 0, fsReq: -1 });
}
// where the screen is that does not follow: as without the sizes, or larger; and when filling the window is of use
for (const [what, args, want] of [
  ['too small for twice', [960, 640, 1400, 900, IDE], [[220, 130, 960, 640], false]],
  ['at twice, without room for the strip: as ever', [640, 400, 1280, 800, { ...IDE, strip: 40 }], [[0, 0, 1280, 800], false]],
  ['at twice', [640, 400, 1400, 900, IDE], [[60, 50, 1280, 800], false]],
  ['as large as the stage', [1160, 800, 1160, 800, IDE], [[0, 0, 1160, 800], true]],
  ['a little smaller', [1152, 800, 1160, 800, IDE], [[4, 0, 1152, 800], true]],
  ['larger than the stage', [1300, 900, 1160, 800, IDE], [[-70, -50, 1300, 900], false]],
  ['without _RESIZE ON', [1160, 800, 1160, 800, {}], [[0, 0, 1160, 800], false]],
]) {
  begin(...(args[0] === 640 ? [640, 400] : [960, 640]));
  const r = place(...args);
  check('the place: ' + what, [r.at, r.idle], want);
}
begin(1160, 790);
check('_RESIZE OFF for a time', [1, 0].map((given) => { s.sizesGiven = given; return place(1160, 784, 1160, 800, { strip: 0, credits: { x: 5, y: 790, w: 110, h: 10 } }).at[1]; }), [3, 8]);
begin(960, 640);
check('filled, when asked for', place(960, 640, 1400, 900, { ...IDE, view: true }).at.slice(2).map(Math.round), [1350, 900]);
check('sharp at 1.25 device pixels', [place(1160, 800, 1160, 800, { ...IDE, dpr: 1.25 }).sharp, place(1160, 800, 1160, 800, IDE).sharp], [[false, 2320, 1600], null]);

console.log(`web-test-size-places: ${checks} checks, ${failures} failed`);
process.exit(failures ? 1 : 0);
