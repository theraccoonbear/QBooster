// REVOLUTION (apps/revolution) from its own page: scripts/web-test.mjs --check revolution, with the keys of a
// computer or, with --touch 1, on a phone, by its keyboard, which gives small letters here.
//   - The opening paces itself by SOUND 32000: nothing is heard of it, and it takes the 9.9 s of its 180.5 ticks.
//   - The tune beside the title is heard, and the title takes its time.
//   - A wrong answer brings a Redcoat, who marches in step with his two footsteps: soon after the title, while its
//     sounds still wait in the queue, and long after the tune. E, a capital one, ends the program: on a phone a small e must do, since the
//     page's config asks for capitals (docs/adr/1779-*.md, docs/adr/1899-*.md); a small e would be one more wrong answer.
// The questions come by the clock's chance, so the pictures are told by colours that every game has.
import { sleep, until } from './web-cdp.mjs';
import { Phone } from './web-test-keyboard.mjs';

const OPENING = 180.5 / 18.2;

export async function revolution(page, tools, touch) {
  let good = true;
  const fail = (s) => { good = false; tools.fail(s); };
  const p = new Phone(page, { ...tools, fail }), started = Date.now();
  await page.eval('__sound.record(Module.qbrtState().audio)', { awaitPromise: true });
  // pixels of a colour in the rows y0 to y1 of the screen, which is 320 by 200
  const count = (hex, y0 = 0, y1 = 200) => page.eval(`(() => { const c = document.getElementById('canvas');
    if (c.width !== 320) return 0; const d = c.getContext('2d').getImageData(0, ${y0}, 320, ${y1 - y0}).data; let n = 0;
    for (let i = 0; i < d.length; i += 4) n += (d[i] << 16 | d[i + 1] << 8 | d[i + 2]) === 0x${hex}; return n; })()`);
  const shows = async (what, hex, min, rows = []) => until(what, async () => await count(hex, ...rows) >= min, 30000)
    .catch(async (e) => { throw new Error(`${e.message}: ${await count(hex, ...rows)} pixels of #${hex}, at least ${min} expected`); });
  const heard = () => page.eval('__sound.heard.length');
  const type = async (text) => {
    for (const c of text)
      if (c === '\n')
        await p.press('Enter', 'Enter');
      else if (touch)
        await p.insert(c);
      else
        await p.press(c === ' ' ? 'Space' : 'Key' + c.toUpperCase(), c, /[A-Z]/.test(c) ? 8 : 0);
  };

  // PRESENTS in its last colour, 30, comes 3 ticks before the end of the opening
  await shows('PRESENTS in its last colour', 'e3e3e3', 100, [136, 144]);
  const took = (Date.now() - started) / 1000;
  if (!(took > OPENING - 0.17 - 1 && took < OPENING + 6))
    fail(`the opening takes ${took} s, not about ${OPENING.toFixed(1)}`);
  await sleep(300);
  if (await heard())
    fail('something is heard of the opening, whose SOUND 32000 is silent');
  if (touch) {
    await p.tap('open');
    await p.state('open');
    await p.cover(200);
    const attribute = await page.eval('Module.qbrtState().touch.area.getAttribute("autocapitalize")');
    p.check('the keyboard is asked for capitals', attribute === 'characters', attribute);
  }
  await type(' ');
  await until('the opening to go', async () => !(await count('e3e3e3')), 20000);
  await shows('the title', 'ffffff', 20);
  await type(' ');
  await until('the tune', heard, 20000);
  const tune = Date.now();
  // the title's end, level a, and the page that asks for Caps Lock
  await type(' a ');
  await shows('the city', '393939', 500);
  const title = (Date.now() - tune) / 1000;
  if (!(title > 6.5 && title < 12))
    fail(`the title and the level take ${title} s after the tune begins, not about 7.5`);
  await shows('a question', 'ffffff', 200, [0, 40]);
  if (await count('aa0000', 150, 180))
    fail('a Redcoat is there before an answer');
  if (tools.shot)
    await tools.shot('question');
  // every change of the Redcoat's red in the rows he marches in, by the clock of the sound
  await page.eval(`(() => { const c = document.getElementById('canvas'); window.qbMarch = []; let last = '0,0';
    const look = () => { const d = c.getContext('2d').getImageData(0, 150, 320, 30).data; let n = 0, x = 0;
      for (let i = 0; i < d.length; i += 4) if (d[i] === 0xaa && !d[i + 1] && !d[i + 2]) { n++; x += i / 4 % 320; }
      if (n + ',' + x !== last) { last = n + ',' + x; qbMarch.push([__sound.context.currentTime, n, n && x / n]); }
      requestAnimationFrame(look); }; look(); })()`);
  // Footsteps are the beginnings of sound after a silence. The second is 9.5 ticks after the first; a picture is up to
  // .1 s before its footstep by the program, and shown a frame or two later.
  const steps = [];
  const march = async (when) => {
    const from = await page.eval('qbMarch = [], __sound.context.currentTime');
    await type('no\n');
    await until('two footsteps ' + when, async () => (steps[0] = await page.eval(`(() => { const r = []; let end = -1, rate = __sound.context.sampleRate;
      for (const [at, l] of __sound.heard) if (at / rate > ${from}) for (let i = 0; i < l.length; i++) if (Math.abs(l[i]) > 1e-4) {
        const t = (at + i) / rate; if (t - end > 0.05) r.push(t); end = t; } return r; })()`)).length >= 2, 20000);
    await sleep(500);
    const [one, two] = steps[0], seen = await page.eval('qbMarch'), last = seen[seen.length - 1];
    // he stands there at once; what follows are the moves
    const moves = seen.filter((s) => s[0] > one - 0.12), first = moves[0];
    const all = seen.map(([t, n, x]) => `${(t - one).toFixed(2)} s: ${n} at ${x.toFixed(1)}`).join('; ');
    if (Math.abs(two - one - 9.5 / 18.2) > 0.03)
      fail(`${when}: the footsteps are ${two - one} s apart`);
    if (!first || !last || first === last || first[0] - one > 0.35 || Math.abs(last[0] - two) > 0.15)
      fail(`${when}: the Redcoat is not in step with his footsteps at 0 and ${(two - one).toFixed(2)} s: ${all}`);
    return `${when} held up ${(one - from).toFixed(1)} s, his last step ${((last?.[0] ?? 0) - two).toFixed(2)} s from its footstep`;
  };
  const soon = await march('soon after the title');
  await shows('a Redcoat', 'aa0000', 8, [150, 180]);
  await until('the queue to end', () => page.eval('Module.qbrtState().audio.currentTime > Module.qbrtState().audioEnd + 0.5'), 20000);
  const later = await march('long after the tune');
  await shows('the next question', 'ffffff', 200, [0, 40]);
  await type(touch ? 'e\n' : 'E\n');
  // END waits for a key
  await sleep(1500);
  const waiting = await page.eval('qbrtPage.phase');
  if (waiting !== 'running')
    fail(`the program is ${waiting} after E, whose END waits for a key`);
  await type(' ');
  await until('the program to end', () => page.eval('qbrtPage.phase !== "running"'), 20000).catch((e) => fail(e.message));
  const end = await page.eval('({ phase: qbrtPage.phase, exit: qbrtPage.exitCode, errors: qbrtPage.errors })');
  if (end.phase !== 'ended' || end.exit !== 0 || end.errors)
    fail(`the program is ${end.phase} (status ${end.exit}): ${end.errors}`);
  if (good)
    tools.say(`the opening took ${took.toFixed(1)} s in silence, the tune was heard, the title took ${title.toFixed(1)} s, a Redcoat marched in step (${soon}; ${later}), and ${touch ? 'a small e' : 'E'} ended it`);
}
