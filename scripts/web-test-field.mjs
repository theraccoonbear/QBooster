// _INPUTBOX$ and _COLORCHOOSERDIALOG in the page (runtime/backends/browser/browser.js, docs/adr/1904-*.md): the box of
// _MESSAGEBOX (scripts/web-test-box.mjs) with a field. web-test.mjs --check field.
//   --kind desktop  conformance/dialog-tools/answers.bas, the program that scripts/dialog-test.sh runs with qb64pe,
//                   answered the same way: its results must be qb64pe's, runtime/tests/dialogs/result.txt
//   --kind page     runtime/tests/browser/box_field.bas: what the box shows, what the program gets of the text, and
//                   that it gets nothing else; with --touch 1 on a phone, whose keyboard covers a part of the page
import { readFileSync } from 'node:fs';
import { sleep, until } from './web-cdp.mjs';

const BOX = 'document.querySelector("dialog.qbrt-box[open]")', FIELD = BOX + '.querySelector("input")';

const LOOK = '(' + (() => {
  const el = document.querySelector('dialog.qbrt-box[open]');
  if (!el)
    return null;
  const r = (x) => { const b = x.getBoundingClientRect(); return [b.left, b.top, b.right, b.bottom]; };
  const [body, row, foot] = el.children, field = row.firstChild, all = [...row.children, ...foot.children], vv = window.visualViewport, title = body.querySelector('h2');
  return { title: title && title.textContent, text: body.querySelector('p').textContent, type: field.type, value: field.value, name: field.getAttribute('aria-label'),
    chosen: field.type === 'color' ? null : [field.selectionStart, field.selectionEnd], labels: [...foot.children].map((b) => b.textContent), code: row.children[1] && [row.children[1].value, row.children[1].getAttribute('aria-invalid')], focus: all.indexOf(document.activeElement),
    elements: el.querySelectorAll('*').length, box: r(el), body: r(body), all: all.map(r), see: [vv.offsetLeft, vv.offsetTop, vv.offsetLeft + vv.width, vv.offsetTop + vv.height] };
}) + ')()';

export async function field(page, { say, fail, shot, logs, kind }, touch) {
  const check = (what, ok, more) => { if (!ok) fail(what + (more === undefined ? '' : ': ' + JSON.stringify(more))); };
  const same = (what, got, want) => check(what, JSON.stringify(got) === JSON.stringify(want), { got, not: want });
  const look = () => page.eval(LOOK);
  let since = 0;
  const opened = async (what) => {
    await until(what + ': a box', () => page.eval(`(() => { const el = ${BOX}; if (!el || el.dataset.seen) return false; el.dataset.seen = 1; return true; })()`), 5000, 20);
    await page.eval('new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(() => done(1))))');
    since = Date.now();
    return look();
  };
  const CODES = { Enter: 13, Escape: 27, Tab: 9, Backspace: 8, Home: 36, End: 35, ArrowLeft: 37, F5: 116 };
  const down = (code, key = code, modifiers = 0, extra = {}) => page.key('keyDown', code, key, modifiers, { windowsVirtualKeyCode: CODES[code] ?? key.toUpperCase().charCodeAt(0), ...extra });
  const up = (code, key = code) => page.key('keyUp', code, key);
  const press = async (code, key, modifiers, extra) => { await down(code, key, modifiers, extra); await up(code, key); };
  const insert = (text) => page.send('Input.insertText', { text });
  const all = () => press('KeyA', 'a', 2, { commands: ['selectAll'] });
  const middle = ([x1, y1, x2, y2]) => [(x1 + x2) / 2, (y1 + y2) / 2];
  const point = async ([x, y]) => {
    if (touch) {
      await page.finger('start', 1, x, y);
      await page.finger('end', 1);
    } else {
      await page.mouse('mousePressed', x, y, 'left', { buttons: 1 });
      await page.mouse('mouseReleased', x, y, 'left');
    }
  };
  // a press in the first 300 ms after the first frame of a box does not count
  const waited = () => sleep(Math.max(0, since + 330 - Date.now()));
  const choose = async (label) => {
    await waited();
    const v = await look();
    await point(middle(v.all[v.all.length - v.labels.length + v.labels.indexOf(label)]));
  };
  // what a person's choice in the browser's own window of colours leaves
  const colour = (c) => page.eval(`((f) => { f.value = '${c}'; f.dispatchEvent(new Event('input', { bubbles: true })); f.dispatchEvent(new Event('change', { bubbles: true })); return 1; })(${FIELD})`);

  if (kind === 'desktop') {
    const typed = async (text) => { await all(); await insert(text); await press('Enter'); };
    // scripts/dialog-lib.sh, dialog_answers
    const answers = [
      ['text', '--file="$(touch pwned)"', () => typed('it\'s "typed" $(touch pwned)')],
      ['text', '', () => typed('x')],
      ['password', '', () => typed('secret')],
      ['text', 'd', async () => { await all(); await press('Backspace'); await press('Enter'); }],
      ['text', 'd', async () => { await insert('typed'); await press('Escape'); }],
      ['color', '#102030', async () => { await colour('#0114ff'); await press('Enter'); }],
      ['color', '#000000', async () => { await colour('#0aff12'); await press('Enter'); }],
      ['color', '#ffffff', async () => { await colour('#000000'); await press('Enter'); }],
      ['color', '#0000ff', async () => { await colour('#123456'); await press('Escape'); }],
    ];
    for (const [i, [type, value, act]] of answers.entries()) {
      const v = await opened('box ' + i);
      same('box ' + i, [v.type, v.value, v.focus, v.labels], [type, value, 0, ['OK', 'Cancel']]);
      if (i === 0) {
        same('the title', v.title, 'a "b" \'c\' $(touch pwned) `touch pwned` ; touch pwned & | > pwned');
        same('the text', v.text, '--help \'x\' $HOME\n-second line " \\n 100% a_b <i>&amp;');
      }
      await act();
    }
    await until('the end', () => page.eval('qbrtPage.phase === "ended"'), 5000);
    const ours = (text) => text.replaceAll('\r', '').split('\n').filter((l) => /^(input|colour|end)/.test(l));
    const want = ours(readFileSync(new URL('../runtime/tests/dialogs/result.txt', import.meta.url), 'utf8'));
    same('the results of qb64pe that count', want.length, 10);
    same('the results', ours(await page.eval('FS.readFile("result.txt", { encoding: "utf8" })')), want);
    say('answered as on a desktop: the results are qb64pe\'s');
    return;
  }

  const output = () => page.eval('qbrtPage.output');
  let read = 0;
  const lines = async () => (await output()).split('\n').slice(0, -1).map((l) => l.trim());
  // the program prints exactly these, and nothing more for a moment
  const gives = async (what, want) => {
    await until(what, async () => (await lines()).length >= read + want.length, 3000).catch(() => {});
    await sleep(120);
    const now = await lines();
    same(what, now.slice(read), want);
    read = now.length;
  };
  const bytes = (s) => [...Buffer.from(s, 'utf8')];
  const ask = async (form, initial = '', { title = 'Title', text = 'Text' } = {}) => {
    const file = [...bytes([form, title, text, ''].join('\u{1}')), ...typeof initial === 'string' ? bytes(initial) : initial];
    await page.eval(`Module.qbrtFS.writeFile('/tmp/ask', new Uint8Array(${JSON.stringify(file)}))`);
    return opened(form);
  };
  let clip = 0; // the length of the program's clipboard
  // the program has got exactly this text, or these bytes
  const got = async (what, want) => {
    want = typeof want === 'string' ? bytes(want) : want;
    await gives(what, [`text ${want.length}  ${clip}`]);
    const all = Buffer.from(await page.eval('((b) => { let s = ""; for (const c of b) s += String.fromCharCode(c); return btoa(s); })(FS.readFile("/tmp/answer"))'), 'base64');
    check(what + ': the bytes', all.equals(Buffer.from(want)), [all.subarray(0, 60).toString('latin1')]);
  };
  const inside = (what, v) => {
    const within = (r, [x1, y1, x2, y2]) => r[0] >= x1 && r[1] >= y1 && r[2] <= x2 && r[3] <= y2;
    check(what + ': the box is in the part that can be seen', within(v.box, v.see), v);
    check(what + ': the field and the buttons are in it', v.all.every((r) => within(r, v.box)), v);
  };
  const LONG = Array.from({ length: 2000 }, (_, i) => 'line ' + (i + 1)).join('\n');
  await gives('the start', ['ready']);
  await until('the window', () => page.eval('qbrtPage.frames() > 2'));

  if (touch) {
    const T = 'Module.qbrtState().touch', bar = (key) => page.eval(`${T}.rects().${key}`).then((r) => [r.x + r.w / 2, r.y + r.h / 2]);
    const typing = () => page.eval(`document.activeElement === ${T}.area`), cover = (n) => page.eval(`qbCover(${n}); 1`);
    for (const [name, w, h, keyboard] of [['portrait', 390, 844, 336], ['landscape', 844, 390, 210], ['small', 320, 480, 250]]) {
      await page.touchScreen(w, h);
      await until(name, () => page.eval(`innerWidth === ${w} && innerHeight === ${h}`));
      await sleep(100);
      let v = await ask('initial', 'old', { title: 'Your name?', text: 'It is shown in the list of the best.' });
      inside(name, v);
      check(name + ': large enough for a finger', v.all.every((b) => b[2] - b[0] >= 44 && b[3] - b[1] >= 44), v.all);
      await waited();
      await point(middle(v.all[0]));
      await cover(keyboard);
      v = await look();
      check(name + ': the keyboard covers a part', v.see[3] === h - keyboard, v.see);
      check(name + ': the field has the focus and is in sight above the keyboard', v.focus === 0 && v.all[0][1] >= v.see[1] && v.all[0][3] <= v.see[3] && v.box[3] <= v.see[3], v);
      if (name !== 'landscape')
        inside(name + ' with the keyboard', v);
      if (shot)
        await shot('field-' + name);
      await all();
      await insert('new');
      await cover(0);
      inside(name + ' without the keyboard again', await look());
      await choose('OK');
      await got(name, 'new');
      check(name + ': no keyboard after the box', !await typing());
    }
    // the box over a long text, above a keyboard
    await ask('initial', 'x', { text: LONG });
    await cover(250);
    inside('a long text above the keyboard', await look());
    await cover(0);
    await choose('Cancel');
    await got('Cancel', '');
    // the bar of keys and its hidden field: the box takes the focus from it, and gives it back
    await point(await bar('open'));
    await until('the keyboard', typing);
    await cover(250);
    await ask('alone');
    check('the field has the focus, not the hidden one', !await typing() && (await look()).focus === 0);
    await insert('na\u{ef}ve');
    // Enter of a keyboard that gives no key for it
    await page.eval(`${FIELD}.dispatchEvent(new InputEvent('beforeinput', { inputType: 'insertLineBreak', bubbles: true, cancelable: true })); 1`);
    await got('Enter without a key', 'na\u{ef}ve');
    check('the keyboard is the program\'s again', await typing());
    await insert('a');
    await gives('a letter after the box', ['key 97', 'key-97']);
    // a tap in the first moment does not open the choice of colours
    await page.eval('window.qbClicks = 0; window.addEventListener("click", (e) => { if (e.target.type === "color" && !e.defaultPrevented) { qbClicks++; e.preventDefault(); } }); 1');
    const v = await ask('colour', '255');
    await point(middle(v.all[0]));
    await sleep(80);
    same('a tap in the first moment', await page.eval('qbClicks'), 0);
    await waited();
    await point(middle(v.all[0]));
    await until('a tap to open the choice', () => page.eval('qbClicks === 1'), 2000);
    await choose('OK');
    await gives('the default colour', ['colour FF0000FF']);
    // the colour as text, with the phone's keyboard
    await cover(0);
    const w = await ask('colour', '255', { title: 'Which colour?' });
    inside('the colour', w);
    check('its fields and buttons are large enough for a finger', w.all.every((b) => b[2] - b[0] >= 44 && b[3] - b[1] >= 44), w.all);
    await waited();
    await point(middle(w.all[1]));
    await cover(250);
    inside('the colour above the keyboard', await look());
    if (shot)
      await shot('field-colour');
    await all();
    await insert('#0a0b0c');
    await cover(0);
    await choose('OK');
    await gives('a colour typed on a phone', ['colour FF0A0B0C']);
    say('answered by touch, with the field above the phone\'s keyboard');
    return;
  }

  // what it shows: any text is text
  const TITLE = '</h2><b>"bold"</b> &amp;', TEXT = '<img src=x onerror=qbHacked=1>\nline 2 \u{E9}', VALUE = '"><script>qbHacked=1</script> \u{20AC}';
  let v = await ask('initial', VALUE, { title: TITLE, text: TEXT });
  same('what it shows', [v.title, v.text, v.type, v.value, v.name, v.labels], [TITLE, TEXT, 'text', VALUE, TEXT, ['OK', 'Cancel']]);
  same('the field has the focus and its text is selected', [v.focus, v.chosen], [0, [0, VALUE.length]]);
  same('the elements in the box, none of the program\'s', v.elements, 9);
  check('no script of the program\'s ran', await page.eval('typeof qbHacked === "undefined"'));
  inside('the box', v);
  if (shot)
    await shot('field');
  await choose('OK');
  await got('OK, nothing changed', VALUE);
  v = await ask('bare');
  same('without arguments', [v.title, v.text, v.type, v.value], [null, '', 'text', '']);
  await choose('OK');
  await got('an empty text', '');
  v = await ask('alone');
  same('without an initial text: not a password', v.type, 'text');
  await insert('seen');
  await choose('Cancel');
  await got('Cancel', '');

  // the text arrives as it was typed
  for (const text of ['  two  spaces *  ', '\u{E9}\u{20AC}\u{6F22}\u{5B57}\u{1F600}', '%s \\n \\0 $(x) "\'']) {
    await ask('initial', 'old');
    await insert(text);
    await press('Enter');
    await got('typed: ' + text, text);
  }
  // the program's own bytes, where nobody changed them, also those that are no UTF-8
  const RAW = [0x82, 65, 13, 10, 66, 9, 255];
  v = await ask('initial', RAW);
  same('a line break in the initial text', v.value, '\u{FFFD}A B\t\u{FFFD}');
  await press('Enter');
  await got('bytes that are no text', RAW);
  await ask('initial', RAW);
  await press('End');
  await insert('!');
  await press('Enter');
  await got('the same, changed', '\u{FFFD}A B\t\u{FFFD}!');
  // very long, typed and as the initial text
  const MUCH = 'abc \u{E9}'.repeat(40000);
  await ask('initial', 'x');
  await insert(MUCH);
  await press('Enter');
  await got('a long text', MUCH);
  v = await ask('initial', MUCH);
  same('a long initial text', v.value.length, MUCH.length);
  inside('a long initial text', v);
  await press('Enter');
  await got('a long initial text', MUCH);
  v = await ask('initial', 'x', { title: 'A title '.repeat(100), text: LONG });
  inside('a long question', v);
  await press('Escape');
  await got('Escape', '');

  // keys: those that edit are the field's, the program gets none, and the browser's others do nothing
  await ask('initial', 'bc');
  await press('Home');
  await press('KeyA', 'a');
  await press('End');
  await press('KeyD', 'd');
  await press('Digit1', '1');
  await press('ArrowLeft');
  await press('Backspace');
  await press('F5');
  await press('Enter');
  await got('edited with keys', 'abc1');
  // which keys the browser gets
  await page.eval('{ window.qbHeld = []; const was = Event.prototype.preventDefault; Event.prototype.preventDefault = function () { if (this.type === "keydown") qbHeld.push(this.key); return was.call(this); }; } 1');
  await ask('initial', 'z');
  const CTRL = 2, ALT = 1;
  for (const [code, key, modifiers] of [['F5', 'F5', 0], ['F1', 'F1', 0], ['KeyS', 's', CTRL], ['KeyP', 'p', CTRL], ['KeyW', 'w', CTRL], ['ArrowLeft', 'ArrowLeft', ALT], ['Home', 'Home', ALT], ['PageDown', 'PageDown', 0]])
    await press(code, key, modifiers);
  same('keys that the browser does not get', await page.eval('qbHeld'), ['F5', 'F1', 's', 'p', 'w', 'ArrowLeft', 'Home', 'PageDown']);
  await page.eval('qbHeld = []; 1');
  for (const [code, key, modifiers] of [['KeyC', 'c', CTRL], ['KeyZ', 'z', CTRL], ['KeyZ', 'Z', CTRL + 8], ['KeyX', '\u{447}', CTRL], ['Quote', 'Dead', 0], ['Unidentified', 'Unidentified', 0], ['ArrowLeft', 'ArrowLeft', CTRL]])
    await press(code, key, modifiers);
  same('keys that edit are the browser\'s', await page.eval('qbHeld'), []);
  await down('ArrowRight', 'ArrowRight', 0, { autoRepeat: true });
  await up('ArrowRight');
  same('an arrow held from before the box stays in the field', (await look()).focus, 0);
  await all();
  await press('KeyB', 'b');
  await press('Tab');
  same('Tab goes to OK', (await look()).focus, 1);
  await press('Tab');
  same('Tab goes to Cancel', (await look()).focus, 2);
  await press('Tab');
  same('Tab comes back to the field', (await look()).focus, 0);
  await press('Tab');
  await press('Space', ' ');
  await got('Space on OK', 'b');
  // one that was down before the box types nothing, and does not answer
  for (const [code, key, n] of [['KeyA', 'a', 97], ['Enter', 'Enter', 13]]) {
    await down(code, key);
    await gives(key, ['key ' + n]);
    await ask('initial', '');
    for (let i = 0; i < 4; i++)
      await down(code, key, 0, { autoRepeat: true });
    await sleep(50);
    same(key + ' held into the box', (await look())?.value, '');
    await up(code, key);
    await down('KeyB', 'b');
    await down('KeyB', 'b', 0, { autoRepeat: true });
    await down('Enter');
    await gives(key + ' is up for the program', ['text 2  ' + clip, 'key-' + n]);
    await up('KeyB', 'b');
    await up('Enter');
    await gives('the rest of these keys', []);
  }
  // a text that is being composed: Enter and Escape are the input method's
  await ask('alone');
  await page.send('Input.imeSetComposition', { text: 'ni', selectionStart: 2, selectionEnd: 2 });
  for (const key of ['Enter', 'Escape'])
    await page.key('rawKeyDown', key, 'Process', 0, { windowsVirtualKeyCode: 229 });
  check('a composition does not answer', !!await look());
  await insert('\u{4F60}');
  await press('Enter');
  await got('composed', '\u{4F60}');

  // a pasted text: a line break is a space, and the program's clipboard stays its own
  await page.send('Browser.grantPermissions', { permissions: ['clipboardReadWrite', 'clipboardSanitizedWrite'] });
  for (const [text, want] of [['one \u{20AC}', 'one \u{20AC}'], ['one\r\ntwo\nthree\n', 'one two three']])
    for (const form of ['alone', 'initial']) {
      await page.eval(`navigator.clipboard.writeText(${JSON.stringify(text)}).then(() => 1)`);
      v = await ask(form);
      await press('KeyV', 'v', 2, { commands: ['paste'] });
      await until('the pasted text', async () => (await look()).value !== '', 2000).catch(() => {});
      await press('Enter');
      await got('pasted into a field of type ' + v.type, want);
    }

  // a password is seen by nobody but the program
  const SECRET = 'geheim-73519';
  v = await ask('initial', '');
  same('an empty initial text: a password', [v.type, v.value], ['password', '']);
  if (shot)
    await shot('field-password');
  await insert(SECRET);
  await choose('OK');
  await got('a password', SECRET);
  same('the state after it', await page.eval('[Module.qbrtState().boxText, document.querySelectorAll("dialog").length]'), [null, 0]);
  v = await ask('initial', '');
  same('nothing is offered for it', await page.eval(FIELD + '.autocomplete'), 'new-password');
  await press('Escape');
  await got('a password cancelled', '');
  check('it stands in no log, output or page', ![...logs, await output(), await page.eval('document.documentElement.outerHTML')].some((s) => s.includes(SECRET)));

  // colours: alpha is 255 and that of the default does not count
  await page.eval('window.qbClicks = 0; window.addEventListener("click", (e) => { if (e.target.type === "color" && !e.defaultPrevented) { qbClicks++; e.preventDefault(); } }); 1');
  for (const [form, given, shown, chosen, answer] of [['colour', '&H80FF8000', '#ff8000', null, 'FFFF8000'], ['colour', '&H00000001', '#000001', '#abcdef', 'FFABCDEF'], ['colour alone', '', '#000000', null, 'FF000000'], ['colour alone', '', '#000000', '#010203', 'FF010203']]) {
    v = await ask(form, given);
    same(form + ' ' + given, [v.title, v.type, v.value, v.focus], ['Title', 'color', shown, 0]);
    if (shot && chosen)
      await shot('field-colour');
    if (chosen)
      await colour(chosen);
    await (chosen ? choose('OK') : press('Enter'));
    await gives(form + ' ' + given, ['colour ' + answer]);
  }
  await ask('colour', '255');
  await press('KeyA', 'a');
  same('Enter and letters do not open the choice of colours', await page.eval('qbClicks'), 0);
  await press('Space', ' ');
  same('Space opens it', await page.eval('qbClicks'), 1);
  await colour('#010203');
  await press('Escape');
  await gives('Escape', ['colour 0']);
  await ask('colour', '255');
  await choose('Cancel');
  await gives('Cancel', ['colour 0']);
  // the colour as text, beside the browser's choice
  v = await ask('colour', '&HFF8000');
  same('the text of the colour', v.code, ['#ff8000', null]);
  await colour('#010203');
  same('the text after a choice', (await look()).code, ['#010203', 'false']);
  await press('Tab');
  same('Tab goes to the text', (await look()).focus, 1);
  await insert('ABCDEF');
  v = await look();
  same('typed over', [v.value, v.code], ['#abcdef', ['ABCDEF', 'false']]);
  await press('Enter');
  await gives('a colour typed', ['colour FFABCDEF']);
  await ask('colour', '255');
  await press('Tab');
  await insert('#12 45');
  await press('Enter');
  await choose('OK');
  v = await look();
  same('a text that is no colour is not answered', [v?.value, v?.code, v?.focus], ['#0000ff', ['#12 45', 'true'], 1]);
  if (shot)
    await shot('field-no-colour');
  await insert('#123456');
  await choose('OK');
  await gives('mended', ['colour FF123456']);
  await ask('colour', '255');
  await press('Tab');
  await insert('red');
  await press('Escape');
  await gives('Escape with a text that is no colour', ['colour 0']);
  await page.eval('navigator.clipboard.writeText("#00ff7f\\r\\n").then(() => 1)');
  await ask('colour', '255');
  await press('Tab');
  await press('KeyV', 'v', 2, { commands: ['paste'] });
  await until('the pasted colour', async () => (await look()).value === '#00ff7f', 2000);
  await press('Enter');
  await gives('a colour pasted', ['colour FF00FF7F']);

  // a controller: A is OK in the field, the d-pad moves, B cancels
  await page.eval(`fp.make(0, 'Test pad (STANDARD GAMEPAD Vendor: 045e Product: 028e)', 'standard', 17, 4)`);
  await sleep(200);
  const tap = async (i) => { for (const n of [1, 0]) { await page.eval(`fp.button(0, ${i}, ${n})`); await sleep(50); } };
  await tap(0);
  await gives('a button of the controller', ['pad-1', 'pad 0']);
  for (const [buttons, want] of [[[0], 'x'], [[15, 0], 'x'], [[15, 15, 0], ''], [[14, 0], ''], [[1], '']]) {
    await ask('initial', 'x');
    await sleep(50);
    for (const i of buttons)
      await tap(i);
    await got('controller ' + buttons, want);
  }
  await page.eval('fp.drop(0)');
  await sleep(100);
  read = (await lines()).length;

  // small stages, and full screen that comes over the box: the text typed stays
  for (const [w, h] of [[320, 180], [240, 135]]) {
    await page.send('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 1, mobile: false });
    await until(w + ' by ' + h, () => page.eval(`innerWidth === ${w} && innerHeight === ${h}`));
    v = await ask('initial', 'x', { title: 'Your name?', text: 'It is shown in the list of the best.' });
    if (shot)
      await shot('field-' + w);
    check(w + ': the field is in sight', v.all[0][1] >= 0 && v.all[0][3] <= h && v.all[0][3] - v.all[0][1] >= 30, v);
    if (w > 300)
      inside(w + ' by ' + h, v);
    await press('Enter');
    await got(w + ' by ' + h, 'x');
  }
  await page.send('Emulation.clearDeviceMetricsOverride');
  await until('the size as before', () => page.eval('innerWidth > 1000'));
  await ask('initial', 'x');
  await insert('typed');
  await page.send('Runtime.evaluate', { expression: 'Module.qbrtState().stage.requestFullscreen()', awaitPromise: true, userGesture: true });
  await until('full screen', () => page.eval('!!document.fullscreenElement'));
  await sleep(100);
  v = await look();
  same('the field in full screen', [v.value, v.focus], ['typed', 0]);
  inside('in full screen', v);
  await insert('!');
  await press('Enter');
  await got('full screen', 'typed!');
  say('texts of 1 to ' + MUCH.length + ' characters, passwords and colours reached the program as they were; it got no key of them');
}
