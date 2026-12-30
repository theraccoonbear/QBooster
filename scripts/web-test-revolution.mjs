// REVOLUTION (apps/revolution) from its own page: scripts/web-test.mjs --check revolution, with the keys of a
// computer or, with --touch 1, on a phone, by its keyboard, which gives small letters here.
//   - The opening paces itself by SOUND 32000: nothing is heard of it, and it takes the 9.9 s of its 180.5 ticks.
//   - The tune after the title is heard.
//   - A wrong answer brings a Redcoat. E, a capital one, ends the program: on a phone a small e must do, since the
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
  // the title's end, level a, and the page that asks for Caps Lock
  await type(' a ');
  await shows('the city', '393939', 500);
  await shows('a question', 'ffffff', 200, [0, 40]);
  if (await count('aa0000', 150, 180))
    fail('a Redcoat is there before an answer');
  if (tools.shot)
    await tools.shot('question');
  await type('no\n');
  await shows('a Redcoat', 'aa0000', 8, [150, 180]);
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
    tools.say(`the opening took ${took.toFixed(1)} s in silence, the tune was heard, a wrong answer brought a Redcoat, and ${touch ? 'a small e' : 'E'} ended it`);
}
