// The phone's keyboard in headless Chrome (runtime/backends/browser/keyboard.js, docs/adr/1779-*.md):
// scripts/web-test.mjs --check keyboard|keyswitch, on runtime/tests/browser/typed.bas, which prints every key
// it gets.
//
// Chrome's touch emulation opens no keyboard. So the edits come from DevTools (Input.insertText,
// Input.imeSetComposition), from the browser's own editing commands and from recorded keyboards
// (scripts/phone-keyboards.mjs), and the part of the page that a keyboard covers from a stand-in for
// window.visualViewport (VIEW below; qbCover(n) covers the lowest n pixels). What a real keyboard and a real
// browser do beyond that, only a phone shows.
import { sleep, until } from './web-cdp.mjs';
import { PHONES } from './phone-keyboards.mjs';

export const VIEW = '(' + (() => {
  if (window !== window.top)
    return;
  const v = new EventTarget();
  let cover = 0;
  const props = { width: () => document.documentElement.clientWidth, height: () => document.documentElement.clientHeight - cover,
                  offsetLeft: () => 0, offsetTop: () => 0, scale: () => 1 };
  for (const name in props)
    Object.defineProperty(v, name, { get: props[name] });
  Object.defineProperty(window, 'visualViewport', { get: () => v });
  window.qbCover = (n) => {
    cover = n;
    v.dispatchEvent(new Event('resize'));
  };
}) + ')()';

// what each key of the bar is, not taken from the bar's own table
const BAR = { Esc: 'Escape', Tab: 'Tab', Left: 'ArrowLeft', Up: 'ArrowUp', Down: 'ArrowDown', Right: 'ArrowRight', Del: 'Delete',
              Home: 'Home', End: 'End', PgUp: 'PageUp', PgDn: 'PageDown',
              ...Object.fromEntries(Array.from({ length: 12 }, (_, i) => ['F' + (i + 1), 'F' + (i + 1)])) };

const PORTRAIT = [390, 844, 340], LANDSCAPE = [844, 390, 200];
const T = 'Module.qbrtState().touch';

// the page's state for the checks: boxes as [left, top, right, bottom]
const LOOK = '(' + (() => {
  const s = Module.qbrtState(), t = s.touch, box = (r) => [r.left, r.top, r.right, r.bottom];
  const cv = s.canvas.getBoundingClientRect(), c = t.cursor, k = cv.width / s.canvas.width;
  return { state: t.state, focus: document.activeElement === t.area, keys: t.rects(), canvas: box(cv),
    cursor: c && [cv.left + c[0] * k, cv.top + c[1] * k, cv.left + (c[0] + c[2]) * k, cv.top + (c[1] + c[3]) * k],
    see: [visualViewport.offsetLeft, visualViewport.offsetTop, visualViewport.offsetLeft + visualViewport.width, visualViewport.offsetTop + visualViewport.height],
    scrolled: [scrollX, scrollY, document.scrollingElement.scrollTop] };
}) + ')()';

const within = (a, b) => a[0] >= b[0] - 1 && a[1] >= b[1] - 1 && a[2] <= b[2] + 1 && a[3] <= b[3] + 1;
const apart = (a, b) => a[2] <= b[0] + 1 || b[2] <= a[0] + 1 || a[3] <= b[1] + 1 || b[3] <= a[1] + 1;
const sides = (r) => [r.x, r.y, r.x + r.w, r.y + r.h];
const codes = (text) => [...text].map((c) => 'key ' + (c === '<' ? 8 : c === '\n' ? 13 : c.charCodeAt(0)));

class Phone {
  constructor(page, { say, fail, shot }) {
    Object.assign(this, { page, say, fail, shot, read: 0 });
  }

  check(what, ok, more) {
    if (!ok)
      this.fail(what + (more === undefined ? '' : ': ' + JSON.stringify(more)));
  }

  look() {
    return this.page.eval(LOOK);
  }

  async screen([w, h]) {
    await this.page.touchScreen(w, h);
    await until('the screen of ' + w + ' by ' + h, () => this.page.eval('innerWidth === ' + w + ' && innerHeight === ' + h));
    await sleep(100);
  }

  async cover(n) {
    await this.page.eval('qbCover(' + n + ')');
  }

  async tapAt(x, y) {
    await this.page.finger('start', 1, x, y);
    await this.page.finger('end', 1);
  }

  // Taps shorter than Chrome keeps the page's timers back after a finger lands (some 100 ms), and two in quick
  // succession: a program that empties _MOUSEINPUT and then reads _MOUSEBUTTON sees each press and release
  async shortTaps(what, x, y) {
    this.read = (await this.page.eval('qbrtPage.output')).split('\n').length - 1;
    for (const [ms, gap] of [[30, 250], [50, 250], [80, 250], [40, 60], [40, 250]]) {
      await this.page.finger('start', 1, x, y);
      await sleep(ms);
      await this.page.finger('end', 1);
      await sleep(gap);
    }
    await this.gives('five short taps, ' + what, Array(5).fill(['state -1', 'state 0']).flat(), ['state']);
  }

  async tap(key) {
    for (let i = 0; i < 6; i++) {
      const { keys } = await this.look(), r = keys[key];
      if (r)
        return this.tapAt(r.x + r.w / 2, r.y + r.h / 2);
      if (!keys.more)
        break;
      await this.tapAt(keys.more.x + keys.more.w / 2, keys.more.y + keys.more.h / 2);
    }
    throw new Error('no key ' + key + ' on the bar');
  }

  async state(want) {
    await until('the state ' + want, async () => (await this.look()).state === want, 5000).catch(async (e) => {
      throw new Error(e.message + '; it is ' + (await this.look()).state);
    });
  }

  // the lines the program printed since the last call, of the kinds asked for
  async lines(kinds) {
    const all = (await this.page.eval('qbrtPage.output')).split('\n').slice(0, -1);
    return all.slice(this.read).filter((l) => kinds.includes(l.split(' ')[0]));
  }

  // the program must print exactly these
  async gives(what, want, kinds = ['key']) {
    const is = async () => JSON.stringify(await this.lines(kinds)) === JSON.stringify(want);
    await until(what, is, 5000).catch(() => {});
    // longer than a typed key is down
    await sleep(120);
    const got = await this.lines(kinds);
    this.check(what, JSON.stringify(got) === JSON.stringify(want), { got: got.join(', '), not: want.join(', ') });
    this.read = (await this.page.eval('qbrtPage.output')).split('\n').length - 1;
  }

  insert(text) {
    return this.page.send('Input.insertText', { text });
  }

  compose(text) {
    return this.page.send('Input.imeSetComposition', { text, selectionStart: text.length, selectionEnd: text.length });
  }

  async press(code, key, modifiers = 0) {
    await this.page.key('keyDown', code, key, modifiers);
    await this.page.key('keyUp', code, key, modifiers);
  }

  // a recorded keyboard's events
  play(steps) {
    return this.page.eval('(' + (async (steps) => {
      const el = document.activeElement;
      let shown = '';
      for (const step of steps) {
        if (typeof step === 'number') {
          await new Promise((r) => setTimeout(r, step));
          continue;
        }
        const [type, { set, ...props }] = step, base = { bubbles: true, cancelable: true, ...props };
        if (set !== undefined) {
          el.value = shown && el.value.endsWith(shown) ? el.value.slice(0, -shown.length) + set : el.value + set.slice(shown.length);
          shown = set;
        }
        const e = type.startsWith('key') ? new KeyboardEvent(type, base) : type.startsWith('comp') ? new CompositionEvent(type, base)
          : new InputEvent(type, { ...base, cancelable: false });
        el.dispatchEvent(e);
        if (type.startsWith('key') && e.keyCode !== props.keyCode)
          throw new Error('this browser makes no key event with a keyCode');
      }
    }) + ')(' + JSON.stringify(steps) + ')');
  }

  // what stands where, with the bar shown
  async layout(what) {
    const v = await this.look(), keys = Object.entries(v.keys).map(([id, r]) => [id, sides(r)]);
    this.check(what + ': the canvas is beside the keys', keys.every(([, r]) => apart(r, [Math.max(v.canvas[0], 0), Math.max(v.canvas[1], 0), v.canvas[2],
      Math.min(v.canvas[3], v.see[3] - this.bar(v))])), v.canvas);
    this.check(what + ': every key can be seen', keys.every(([, r]) => within(r, v.see)), v);
    this.check(what + ': no key covers another', keys.every(([a, r], i) => keys.slice(i + 1).every(([b, q]) => apart(r, q))));
    this.check(what + ': a key is large enough for a finger', keys.every(([, r]) => r[2] - r[0] >= 38 && r[3] - r[1] >= 38), v.keys);
    this.check(what + ': the page has not scrolled', v.scrolled.every((n) => !n), v.scrolled);
    return v;
  }

  // the height of the bar
  bar(v) {
    return v.keys.hide ? v.see[3] - v.keys.hide.y : 44;
  }

  // the text cursor is in the part of the screen above the bar
  cursorShown(what, v) {
    this.check(what, within(v.cursor, [v.see[0], v.see[1], v.see[2], v.see[3] - this.bar(v)]), { cursor: v.cursor, see: v.see, bar: this.bar(v) });
  }
}

// without a touch screen: nothing of it is there, and keys are what they were
export async function desktop(page, tools) {
  const p = new Phone(page, tools);
  await p.gives('the program to start', ['ready'], ['ready']);
  const there = await page.eval('({ on: ' + T + '.enabled, el: !!document.querySelector(".qbrt-keys, .qbrt-touch, textarea"), focus: document.activeElement === document.body })');
  p.check('a desktop has no controls', !there.on && !there.el && there.focus, there);
  await p.press('KeyA', 'a');
  await p.press('Digit1', '!', 8);
  await p.gives('keys on a desktop', ['key 97', 'key 33']);
  tools.say('no keyboard on a desktop');
}

// rows of 16 pixels with anything on them, of the 25 of the program's screen, counted from 1
const ROWS = '(' + (() => {
  const c = document.getElementById('canvas'), d = new Uint32Array(c.getContext('2d').getImageData(0, 0, c.width, c.height).data.buffer);
  return Array.from({ length: 25 }, (_, y) => y + 1).filter((y) => d.subarray((y - 1) * 16 * c.width, y * 16 * c.width).some((p) => p !== d[d.length - 1]));
}) + ')()';

// INPUT and INPUT$ in a program (docs/adr/1599-*.md), runtime/tests/browser/ask.bas: answered with the keys of a computer,
// or on a phone, on its side and with half of its screen covered, by its keyboard, with composed text
export async function ask(page, tools, touch) {
  const p = new Phone(page, tools);
  const kinds = ['text', 'image', 'displayed', 'last', 'key', 'keys', 'pressed'];
  const type = async (text) => {
    for (const c of text)
      if (c === '\n')
        await p.press('Enter', 'Enter');
      else if (c === '<')
        await p.press('Backspace', 'Backspace');
      else if (touch)
        await p.insert(c);
      else if (/[A-Z]/.test(c))
        await p.press('Key' + c, c, 8);
      else
        await p.press(c === ' ' ? 'Space' : /\d/.test(c) ? 'Digit' + c : 'Key' + c.toUpperCase(), c);
  };
  const cursorRow = async (what, row) => {
    if (!touch)
      return;
    await until(what + ': the cursor in row ' + row, () => page.eval(`(${T}.cursor ?? [])[1] === ${(row - 1) * 16}`), 5000).catch((e) => tools.fail(e.message));
    await until(what + ': the cursor in view', async () => { const v = await p.look(); return within(v.cursor, [v.see[0], v.see[1], v.see[2], v.see[3] - p.bar(v)]); }, 5000)
      .catch(async (e) => tools.fail(e.message + ': ' + JSON.stringify(await p.look())));
  };
  if (touch) {
    await p.screen(LANDSCAPE);
    await until('the text cursor', async () => (await p.look()).cursor);
    await p.tap('open');
    await p.state('open');
    await p.cover(LANDSCAPE[2]);
  }
  await cursorRow('the first question', 22);
  if (touch) {
    for (const part of ['A', 'Ad', 'Ada'])
      await p.compose(part);
    await p.insert('Ada');
  } else
    await type('Ada');
  await type('x<\n');
  await cursorRow('the second question', 23);
  await type('3x6\n');
  await p.gives('answers on a text page', ['text Ada 36'], kinds);
  await cursorRow('the question on an image', 22);
  if (tools.shot)
    await tools.shot('image');
  if (touch) {
    for (const part of ['helo', 'hello'])
      await p.compose(part);
    await p.insert('hello');
    await p.insert(' ');
  } else
    await type('hello ');
  await type('you\n');
  await p.gives('an answer on an image', ['image hello you', 'displayed'], kinds);
  await cursorRow('the question of a program that uses _DISPLAY', 10);
  await until('the prompt without _DISPLAY', async () => JSON.stringify(await page.eval(ROWS)) === '[1,10]', 5000).catch(async (e) => tools.fail(e.message + ': rows ' + await page.eval(ROWS)));
  await type('ok\n');
  await p.gives('its answer', ['last ok'], kinds);
  p.check('rows shown after INPUT, before _DISPLAY', JSON.stringify(await page.eval(ROWS)) === '[1,10]', await page.eval(ROWS));
  if (touch)
    p.check('no cursor after INPUT on an image', !(await p.look()).cursor);
  await type('q');
  await p.gives('INKEY$ after INPUT', ['key q'], kinds);
  await until('the rest after _DISPLAY', async () => JSON.stringify(await page.eval(ROWS)) === '[1,10,12]', 5000).catch(async (e) => tools.fail(e.message + ': rows ' + await page.eval(ROWS)));
  if (touch) {
    for (const part of ['H', 'Hi'])
      await p.compose(part);
    await p.insert('Hi');
  } else
    await type('Hi');
  await p.gives('INPUT$ with two of its three keys', [], kinds);
  await p.press('ArrowLeft', 'ArrowLeft');
  await p.gives('INPUT$ of two letters and a cursor key', ['keys 72 105 0'], kinds);
  await until('the text page while INPUT$ waits', async () => JSON.stringify(await page.eval(ROWS)) === '[3]', 5000).catch(async (e) => tools.fail(e.message + ': rows ' + await page.eval(ROWS)));
  await type('z');
  await p.gives('INPUT$ of one key', ['pressed z'], kinds);
  await until('the end', () => page.eval('qbrtPage.phase === "ended" || qbrtPage.status !== undefined'), 5000).catch(() => {});
  tools.say('INPUT was answered ' + (touch ? "with the phone's keyboard" : 'with the keyboard'));
}

export async function keyboard(page, tools) {
  const p = new Phone(page, tools);
  await p.screen(PORTRAIT);
  await p.gives('the program to start', ['ready'], ['ready']);
  await until('the text cursor', async () => (await p.look()).cursor);

  // closed, whatever the program does
  let v = await p.layout('closed, upright');
  p.check('it does not open by itself', v.state === 'closed' && !v.focus && Object.keys(v.keys).join() === 'open', v);
  p.check('there is no pad', await page.eval('!document.querySelector(".qbrt-touch") && !Module.qbrtState().padIds'));

  // what a keyboard's own keys give, for the bar's to give the same
  const bar = Object.entries(BAR).filter(([id]) => id !== 'F10');
  p.check('the keys of the bar', await page.eval('qbrtKeyboard.KEYS.map((k) => k.id).join()') === Object.keys(BAR).join());
  const wanted = {};
  for (const [id, code] of bar) {
    await p.press(code, code);
    await until('the key ' + code, async () => (await p.lines(['key'])).length === 1, 3000);
    wanted[id] = await p.lines(['key']);
    await p.gives(code, wanted[id]);
  }
  await p.press('F11', 'F11');
  await p.gives('F11', wanted.F11);

  // open, with the lower part covered
  await p.tap('open');
  await p.state('open');
  await p.cover(PORTRAIT[2]);
  v = await p.layout('open, upright');
  p.check('the text element has the focus', v.focus);
  p.check('the screen is as wide as the phone', Math.abs(v.canvas[2] - v.canvas[0] - PORTRAIT[0]) < 1, v.canvas);
  p.check('the bar is at the end of what can be seen', Math.max(...Object.values(v.keys).map((r) => r.y + r.h)) > v.see[3] - 4, v.keys);
  p.check('all keys are on one page', !v.keys.more);
  p.cursorShown('the text cursor is in view', v);
  if (tools.shot)
    await tools.shot('portrait');
  const attributes = await page.eval('(({ attributes }) => Object.fromEntries([...attributes].map((a) => [a.name, a.value])))(' + T + '.area)');
  p.check('nothing is corrected, completed or capitalised', ['autocorrect', 'autocapitalize', 'autocomplete'].every((a) => attributes[a] === 'off') &&
    attributes.spellcheck === 'false', attributes);
  p.check('iOS does not zoom to the element', await page.eval('parseFloat(getComputedStyle(' + T + '.area).fontSize) >= 16'));

  for (const [id] of bar) {
    await p.tap(id);
    await p.gives('the bar\'s key ' + id, wanted[id]);
  }
  await p.tap('F11');
  await p.gives('F11 of the bar', wanted.F11);
  p.check('the keyboard is still open', (await p.look()).focus);

  // text
  const text = 'PRINT "Hi, {you}~" + CHR$(33): a = b\\2 ^ 3';
  for (const c of text)
    await p.insert(c);
  await p.gives('typed text', codes(text));
  for (const { name, gives, steps } of PHONES) {
    await p.play(steps);
    await p.gives(name, codes(gives));
    // to the start for the next one, as after a tap elsewhere
    await page.eval(T + '.editor.moved()');
  }
  for (const part of ['p', 'pri', 'print', 'prin'])
    await p.compose(part);
  await p.insert('print');
  await p.insert(' ');
  await p.gives('a composition', codes('print<t '));
  await p.compose('teh');
  await p.insert('the');
  await p.gives('a composed word replaced', codes('teh<<he'));
  await page.eval('for (let i = 0; i < 60; i++) document.execCommand("delete")');
  await p.gives('Backspace held in an empty element', codes('<'.repeat(60)));
  await p.insert('\u{201C}\u{E9}x\u{201D}');
  await p.gives('characters without a key', codes('"x"'));
  p.check('are named', await page.eval('!' + T + '.none.hidden && ' + T + '.none.textContent.endsWith(" \u{E9}")'));

  // a real keyboard beside it: these are trusted events that write into the element unless they are cancelled
  await p.press('KeyA', 'a');
  await p.press('KeyA', 'A', 8);
  await p.press('Digit7', '&', 8);
  await p.press('Backspace', 'Backspace');
  await p.press('Enter', 'Enter');
  await p.gives('keys of a real keyboard, once each', ['key 97', 'key 65', 'key 38', 'key 8', 'key 13']);
  await page.key('rawKeyDown', '', 'Unidentified', 0, { windowsVirtualKeyCode: 229 });
  await p.insert('z');
  await page.key('keyUp', '', 'Unidentified', 0, { windowsVirtualKeyCode: 229 });
  await p.gives('a hidden key event and its text, once', ['key 122']);

  // The program's cursor moves and the keyboard then replaces the word: nothing is deleted, the word is typed.
  // The cursor stands in row 24 here, and moves between a word composed and its correction.
  await p.press('End', 'End');
  await p.gives('End', wanted.End);
  v = await p.look();
  const [mx, my] = [200, v.canvas[1] + 20];
  const click = async (button) => {
    await page.mouse('mousePressed', mx, my, button);
    await page.mouse('mouseReleased', mx, my, button);
  };
  for (const [what, move, more = []] of [
    ['a tap', () => p.tapAt(mx, my)], ['a click of a mouse', () => click('left')], ['a click of its right button', () => click('right')],
    ['the wheel', () => page.send('Input.dispatchMouseEvent', { type: 'mouseWheel', x: mx, y: my, deltaX: 0, deltaY: 100 })],
    ['a key of the bar', () => p.tap('Left'), wanted.Left],
    // the key is the program's sign to move its cursor a second and a half later
    ['a move by the program', async () => { await page.eval(T + '.typist.press(["ShiftLeft", "Digit2"])'); await sleep(2000); }, codes('@')]]) {
    for (const part of ['t', 'te', 'teh'])
      await p.compose(part);
    await move();
    await sleep(150);
    await p.insert('the ');
    await p.gives(what + ' between a word and its correction', [...codes('teh'), ...more, ...codes('the ')]);
  }
  for (const part of ['t', 'te', 'teh'])
    await p.compose(part);
  await sleep(1500);
  await p.insert('the ');
  await p.gives('a slow correction without a move', codes('teh<<he '));

  await p.shortTaps('the keyboard open', mx, my);

  // a long text, and what is done before all of it is out
  const long = 'abcdefghijklmnopqrstuvwxyz'.repeat(4);
  const whole = async (what, then, more) => {
    await p.insert(long);
    await sleep(100);
    await then();
    await until('the end of ' + what, async () => (await p.lines(['key'])).length >= long.length + more.filter((l) => l.startsWith('key')).length, 15000).catch(() => {});
    await p.gives(what, [...codes(long), ...more]);
  };
  await whole('a long text', async () => {}, []);
  await whole('a long text, then Shift of the bar and a letter', async () => { await p.tap('Shift'); await p.insert('b'); }, codes('B'));
  await whole('a long text, then a key of the bar', () => p.tap('Left'), wanted.Left);
  // held for a second, it does not repeat behind the text
  await whole('a long text, then a key of the bar held', async () => {
    const [kx, ky] = await page.eval('(({ left, top, right, bottom }) => [(left + right) / 2, (top + bottom) / 2])(' + T + '.el.Left.getBoundingClientRect())');
    await page.finger('start', 1, kx, ky);
    await sleep(1000);
    await page.finger('end', 1);
  }, wanted.Left);
  await whole('a long text while the page loses the focus', () => page.eval('window.dispatchEvent(new Event("blur")); window.dispatchEvent(new Event("focus")); 1'), []);
  await p.insert(long);
  await sleep(100);
  await p.tapAt(mx, my);
  await until('the click', async () => (await p.lines(['mouse'])).length === 2, 10000);
  p.check('a tap waits for the text before it', (await p.lines(['key', 'mouse'])).findIndex((l) => l.startsWith('mouse')) === long.length, await p.lines(['key', 'mouse']));
  await p.gives('a long text, then a tap', codes(long));

  // the element's own cursor stays at its end
  await page.eval(T + '.area.setSelectionRange(3, 3)');
  await until('the cursor of the element at its end', () => page.eval(T + '.area.selectionStart === ' + T + '.area.value.length'), 2000).catch(() => {});
  await p.insert('ab');
  await p.gives('text after the element\'s cursor was moved', codes('ab'));

  // modifiers
  const both = ['key', 'held'];
  await p.tap('Ctrl');
  await p.gives('Ctrl is held from its tap', ['held 2'], both);
  await p.insert('s');
  await p.gives('and for one key', ['key 19', 'held 0'], both);
  await p.insert('s');
  await p.gives('not for the next', ['key 115'], both);
  await p.tap('Shift');
  await p.tap('Left');
  await p.gives('Shift with an arrow', ['held 1', 'key 0 75', 'held 0'], both);
  await p.tap('Shift');
  await page.eval('for (const type of ["pointerdown", "pointerup"]) ' + T + '.el.Left.dispatchEvent(new PointerEvent(type, { pointerId: 70, pointerType: "touch", bubbles: true, cancelable: true })); 1');
  await p.gives('also when the tap is over before the program looks', ['held 1', 'key 0 75', 'held 0'], both);
  await p.tap('Alt');
  await p.insert('f');
  await p.gives('Alt with a letter', ['held 4', 'key 0 33', 'held 0'], both);
  await p.tap('Ctrl');
  await p.tap('Ctrl');
  p.check('a double tap locks', await page.eval(T + '.el.Ctrl.classList.contains("qbrt-lock")'));
  await p.insert('a');
  await p.insert('b');
  await p.gives('a locked Ctrl', ['held 2', 'key 1', 'key 2'], both);
  await p.tap('Ctrl');
  await p.gives('until its next tap', ['held 0'], both);
  await p.insert('j');
  await p.gives('a typed key is seen by _KEYDOWN', ['held 8', 'key 106', 'held 0'], both);

  // a key of the bar held down repeats
  const left = (await p.look()).keys.Left;
  await page.finger('start', 1, left.x + 5, left.y + 5);
  await until('the held arrow to repeat', async () => (await p.lines(['key'])).length > 5, 5000);
  await page.finger('end', 1);
  await sleep(120);
  const count = (await p.lines(['key'])).length;
  p.check('all repeats are arrows', (await p.lines(['key'])).every((l) => l === 'key 0 75'));
  await p.gives('and it stops', Array(count).fill('key 0 75'));

  // on its side: 80 columns as wide as the phone, the cursor's row in view
  await p.screen(LANDSCAPE);
  await p.cover(LANDSCAPE[2]);
  for (const [key, row] of [['End', 24], ['Home', 1]]) {
    await p.tap(key);
    await p.gives(key, wanted[key]);
    v = await p.layout('open, on its side, row ' + row);
    p.check('the screen is as wide as the phone on its side', Math.abs(v.canvas[2] - v.canvas[0] - LANDSCAPE[0]) < 1, v.canvas);
    p.cursorShown('row ' + row + ' is in view', v);
    if (tools.shot && row === 24)
      await tools.shot('landscape');
  }
  await p.tap('F9');
  await p.gives('a key of another page of the bar', wanted.F9);
  await p.tap('End');
  await p.gives('End', wanted.End);
  await p.tap('zoom');
  v = await p.look();
  p.check('Zoom makes the screen larger', Math.abs(v.canvas[2] - v.canvas[0] - 1.5 * LANDSCAPE[0]) < 1, v.canvas);
  p.cursorShown('with the cursor in view', v);
  // two fingers move it
  const [x, y] = [400, 60];
  await page.finger('start', 1, x, y);
  await page.finger('start', 2, x + 100, y);
  await page.finger('move', 1, x + 60, y);
  await page.finger('move', 2, x + 160, y);
  await page.finger('end', 2);
  await page.finger('end', 1);
  let w = await p.look();
  p.check('two fingers move the screen', Math.abs(w.canvas[0] - v.canvas[0] - 60) < 2 && Math.abs(w.canvas[2] - w.canvas[0] - (v.canvas[2] - v.canvas[0])) < 2, [v.canvas, w.canvas]);
  await page.finger('start', 1, x, y);
  await page.finger('start', 2, x + 50, y);
  await page.finger('move', 2, x + 100, y);
  await page.finger('end', 2);
  await page.finger('end', 1);
  v = await p.look();
  p.check('apart, they zoom', Math.abs((v.canvas[2] - v.canvas[0]) / (w.canvas[2] - w.canvas[0]) - 2) < 0.1, [v.canvas, w.canvas]);
  await p.gives('no key from them', []);
  await sleep(200);
  await p.lines(['mouse']);
  // Two fingers 50 ms apart, then a touch that the browser takes for itself: by the page's own timers, so that
  // a slow machine does not make the first finger a press of its own
  await page.eval(`new Promise((done) => {
    const at = (type, pointerId, x) => document.getElementById('canvas').dispatchEvent(new PointerEvent(type,
      { pointerId, pointerType: 'touch', isPrimary: pointerId === 71, clientX: x, clientY: ${y}, buttons: 1, bubbles: true, cancelable: true }));
    at('pointerdown', 71, ${x});
    setTimeout(() => { at('pointerdown', 72, ${x + 50}); at('pointerup', 72, ${x + 50}); at('pointerup', 71, ${x}); }, 50);
    setTimeout(() => { at('pointerdown', 73, ${x}); at('pointercancel', 73, ${x}); }, 300);
    setTimeout(done, 600);
  })`);
  await sleep(200);
  await p.gives('no key and no click from two fingers or a touch that is cancelled', [], ['key', 'mouse']);
  // a second finger that comes later takes the click back
  await page.finger('start', 1, x, y);
  await until('the press', async () => (await p.lines(['mouse'])).length === 1, 3000);
  await page.finger('start', 2, x + 50, y);
  await until('the release', async () => (await p.lines(['mouse'])).length === 2, 3000);
  await page.finger('end', 2);
  await page.finger('end', 1);
  p.check('one press, one release', (await p.lines(['mouse'])).map((l) => l.split(' ')[1]).join() === '-1,0', await p.lines(['mouse']));
  await p.gives('and no key', []);

  // the phone puts its keyboard away
  await p.screen(PORTRAIT);
  await p.cover(PORTRAIT[2]);
  p.check('turned upright it stays open', (await p.look()).state === 'open');
  // for a second after a turn a larger visible area is part of the turn
  await sleep(1100);
  await p.cover(0);
  await p.state('bar');
  v = await p.layout('the keys without the phone\'s keyboard');
  p.check('the text element has lost the focus', !v.focus);
  await p.tap('Esc');
  await p.gives('a key of the bar without the keyboard', wanted.Esc);
  p.check('which stays away', (await p.look()).state === 'bar');
  await p.tap('type');
  await p.state('open');
  await p.cover(PORTRAIT[2]);
  await p.tap('type');
  await p.state('bar');
  await p.cover(0);
  await p.tap('Ctrl');
  await p.tap('hide');
  await p.state('closed');
  await p.gives('closing lets go of Ctrl', ['held 2', 'held 0'], ['held']);

  // a tap on the cursor's row opens it, one elsewhere is the mouse alone
  await p.press('Home', 'Home');
  await p.gives('Home', wanted.Home);
  v = await p.look();
  await p.tapAt(200, (v.canvas[1] + v.canvas[3]) / 2);
  await until('the click', async () => (await p.lines(['mouse'])).length === 2, 3000);
  p.check('a tap on the screen is a click', (await p.lines(['mouse']))[0].startsWith('mouse -1 '), await p.lines(['mouse']));
  await p.shortTaps('the controls closed', 200, (v.canvas[1] + v.canvas[3]) / 2);
  p.check('a tap on another row opens nothing', (await p.look()).state === 'closed');
  // a finger is higher than a row: 14 pixels beside its middle are still on it, 24 are not
  const row = (v.cursor[1] + v.cursor[3]) / 2;
  await p.tapAt(200, row + 24);
  await sleep(200);
  p.check('nor does one two rows from the cursor', (await p.look()).state === 'closed');
  for (const off of [0, 14]) {
    await p.tapAt(200, row + off);
    await p.state('open');
    await p.tap('hide');
    await p.state('closed');
  }
  await p.press('F12', 'F12');
  await until('the cursor to go', async () => !(await p.look()).cursor);
  await p.tapAt(200, (v.cursor[1] + v.cursor[3]) / 2);
  await sleep(200);
  p.check('without a cursor a tap opens nothing', (await p.look()).state === 'closed');

  // the end of the program
  await p.tap('open');
  await p.state('open');
  await p.press('F10', 'F10');
  await until('the program to end', () => page.eval('qbrtPage.phase === "ended"'));
  v = await p.look();
  p.check('the keyboard goes with the program', v.state === 'closed' && !v.focus);
  tools.say('typed to by the phone\'s keyboard');
}

// a pad with a button for the keyboard
export async function keySwitch(page, tools) {
  const p = new Phone(page, tools);
  await p.gives('the program to start', ['ready'], ['ready']);
  for (const size of [LANDSCAPE, PORTRAIT]) {
    await p.screen(size);
    const pad = () => page.eval('(() => { const r = document.querySelector(".qbrt-touch [data-control=a]").getBoundingClientRect(); return [r.left, r.top, r.right, r.bottom]; })()');
    let v = await p.look(), a = await pad();
    p.check('the pad is there with a button for the keyboard', v.keys.open && a[2] > a[0] && within(a, v.see) && apart(a, sides(v.keys.open)), [a, v.keys]);
    await p.shortTaps('beside a pad', (v.canvas[0] + v.canvas[2]) / 2, (v.canvas[1] + v.canvas[3]) / 2);
    p.check('and covers no part of the screen', apart(a, v.canvas) && apart(sides(v.keys.open), v.canvas), [a, v]);
    // with a button of the pad still held
    await page.finger('start', 1, (a[0] + a[2]) / 2, (a[1] + a[3]) / 2);
    const held = () => page.eval('((o) => [o.held.size, o.pad.buttons[0]].join())(' + T + '.own)');
    await until('the button of the pad', async () => await held() === '1,1', 3000);
    // (Chrome gives no click for a second finger)
    await page.eval(T + '.open()');
    await p.state('open');
    p.check('the pad lets go of what it held', await held() === '0,0', await held());
    await page.finger('end', 1);
    await p.cover(size[2]);
    a = await pad();
    p.check('the keyboard takes its place', a[2] === a[0], a);
    await p.insert('A');
    await p.gives('a letter for a list of names', ['key 65']);
    await p.tap('hide');
    await p.state('closed');
    await p.cover(0);
    a = await pad();
    p.check('and gives it back', a[2] > a[0], a);
  }
  tools.say('the pad and the keyboard take turns');
}
