// The sizes of its window that a program with $RESIZE:ON gets in the page (docs/adr/1701-*.md), with
// runtime/tests/browser/resize.bas: in Chrome on a page of scripts/web-build.sh (scripts/web-test.mjs, check resize), and
// in Chrome and Firefox as a program of the IDE (scripts/web-ide-test.mjs, check answers). The rule at many sizes is in
// scripts/web-test-size-places.mjs, without a browser.
//
//   await resizes({ eval, size, key, click }, fail): eval in the page of the program; size(width, height) the browser's
//     window; key(letter); click(x, y) at a place of the program's page; always: size() works in full screen too, which
//     it does not in Firefox, whose driver waits for a size that does not come
import { sleep, until } from './web-cdp.mjs';

// In the page of the program. want: what it is to be told, from the stage, the strip for the buttons and its first screen
const LOOK = `(() => { const s = Module.qbrtState(), [n, w, h, x, y, keys] = document.title.trim().split(/ +/).map(Number), c = s.canvas.getBoundingClientRect();
  let W = s.stage.clientWidth, H = s.stage.clientHeight;
  if (s.stage.querySelector('.qbrt-size')) { if (W > 1.6 * H) W -= 40; else H -= 40; }
  const unit = Math.max(Math.min(1, W / 640, H / 400), Math.sqrt(W * H / 4e6));
  return { n, keys, told: [w, h].join(), press: [x, y], want: [Math.max(640, Math.floor(W / unit + .01)), Math.max(400, Math.floor(H / unit + .01))].join(), given: s.sizesGiven, screen: [s.w, s.h].join(),
    at: [c.left, c.top, c.width, c.height], stage: [s.stage.clientWidth, s.stage.clientHeight], full: s.fsMode, frames: s.frames }; })()`;

export async function resizes(on, fail) {
  const look = () => on.eval(LOOK), told = [];
  const same = (what, got, want) => JSON.stringify(got) === JSON.stringify(want) || fail(`${what}: ${JSON.stringify(got)}, not ${JSON.stringify(want)}`);
  // the nth size has come and is the one wanted; and it stays at that, although the program answers
  const comes = async (what, n) => {
    await until(what, async () => { const l = await look(); return l.n >= n && l.told === l.want; }, 10000, 20).catch(async (e) => { throw new Error(e.message + ': ' + JSON.stringify(await look())); });
    await stays(what, n);
    told.push((await look()).told.replace(',', ' by '));
  };
  const stays = async (what, n) => {
    const { frames } = await look();
    await sleep(400);
    await until(what + ': 10 frames more', async () => (await look()).frames > frames + 10, 10000, 20);
    const l = await look();
    same(what + ': sizes that the program got', [l.n, l.given], [n, n]);
  };
  const follows = (what) => until(what, async () => { const l = await look(); return l.screen === l.want; }, 5000, 20).catch(async (e) => fail(e.message + ': ' + JSON.stringify(await look())));
  // a key, until the program says that it has done what the key is for
  const key = async (k) => {
    const { keys } = await look();
    await on.key(k);
    await until('the program to take the key ' + k, async () => (await look()).keys > keys, 5000, 20);
  };
  let n = 1;
  await comes('a size at the start', n);
  for (const [w, h] of [[1100, 900], [1400, 760], [700, 500]]) {
    await on.size(w, h);
    await comes(`a window of ${w} by ${h}, answered with another size`, ++n);
  }
  await on.size(700, 500);
  await stays('the same window again', n);

  await key('t');
  await on.size(1300, 860);
  await comes('a window of 1300 by 860', ++n);
  await follows('a screen of the size of the window');
  const { at: [x, y, w, h], stage, screen } = await look();
  same('each pixel of the screen is one of the page', [w, h].map(Math.round).join(), screen);
  same('it is in the stage', x >= 0 && y >= 0 && x + w <= stage[0] + 1 && y + h <= stage[1] + 1, true);
  for (const [px, py] of [[w - 2, h - 2], [1, 1], [700, 500]]) {
    await on.click(x + px, y + py);
    await until(`a press at ${px}, ${py}`, async () => { const { press } = await look(); return Math.abs(press[0] - px) <= 1 && Math.abs(press[1] - py) <= 1; }, 5000, 20).catch(async (e) => fail(e.message + ': ' + (await look()).press));
  }

  await key('n');
  await on.size(1200, 800);
  await stays('_RESIZE OFF', n);
  await key('y');
  await comes('_RESIZE ON', ++n);

  await key('f');
  await until('the full screen of the program', async () => (await look()).full, 5000);
  if (on.always)
    await on.size(1250, 830);
  await stays('another window in full screen', n);
  await key('w');
  await until('the end of it', async () => !(await look()).full, 5000);
  if (!on.always)
    await on.size(1250, 830);
  await comes('that window after full screen', ++n);

  // a program that does not follow is seen as ever
  await key('i');
  const was = (await look()).screen;
  await on.size(1290, 850);
  await comes('a program that stays as it is', ++n);
  const l = await look();
  same('its screen', l.screen, was);
  same('whole and in the middle', l.at.map(Math.round), [...l.at.slice(0, 2).map(Math.round), ...was.split(',').map(Number)]);
  return told.join(', ');
}

// For the limit of the pixels (docs/adr/1701-*.md): the milliseconds that the page needs for a frame, the middle of those
// of 1.5 s: from the use of the picture to its end, in qbrt_browser_js_present
export const COST = `new Promise((done) => { const s = Module.qbrtState(), all = [], reads = []; let { image, drawn } = s;
  Object.defineProperty(s, 'image', { configurable: true, get() { reads.push(performance.now()); return image; }, set(v) { image = v; } });
  Object.defineProperty(s, 'drawn', { configurable: true, get: () => drawn, set(v) { drawn = v; all.push(performance.now() - reads.at(-2)); } });
  setTimeout(() => { for (const [k, v] of [['image', image], ['drawn', drawn]]) Object.defineProperty(s, k, { configurable: true, writable: true, enumerable: true, value: v });
    all.sort((a, b) => a - b); done(s.w + ' by ' + s.h + ': ' + (all[all.length >> 1] ?? 0).toFixed(1) + ' ms, ' + all.length + ' frames'); }, 1500); })`;
