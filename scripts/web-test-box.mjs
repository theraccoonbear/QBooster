// _MESSAGEBOX in the page (runtime/backends/browser/browser.js, docs/adr/1692-*.md): web-test.mjs --check box.
//   --kind keys   conformance/dialog-tools/box.bas, the program whose box scripts/dialog-test.sh answers on a
//                 desktop, answered the same way: the answers must be the same
//   --kind page   runtime/tests/browser/box.bas: what a box shows, its buttons, and what the program gets of
//                 keys, mouse, controllers and sound around it; with --touch 1 on a phone
//   --kind line   runtime/tests/browser/box_console.bas: a box between two lines of console input
import { sleep, until } from './web-cdp.mjs';

const BOX = 'document.querySelector("dialog.qbrt-box[open]")';
const LABELS = { ok: ['OK'], okcancel: ['OK', 'Cancel'], yesno: ['Yes', 'No'], yesnocancel: ['Yes', 'No', 'Cancel'] };
const VALUES = { ok: [1], okcancel: [1, 0], yesno: [1, 0], yesnocancel: [1, 2, 0] };
const MARKS = { info: ['i', 'Information'], warning: ['!', 'Warning'], error: ['\u{D7}', 'Error'], question: ['?', 'Question'] };

// scripts/dialog-test.sh, box_expect
const DESKTOP = {
  ok: 'default 0  1 \ndefault 1  1 \ndefault 2  1 \nEscape 1 \n',
  okcancel: 'default 0  0 \ndefault 1  1 \ndefault 2  1 \nEscape 0 \n',
  yesno: 'default 0  0 \ndefault 1  1 \ndefault 2  1 \nEscape 0 \n',
  yesnocancel: 'default 0  0 \ndefault 1  1 \ndefault 2  2 \nEscape 0 \n',
};

const LOOK = '(' + (() => {
  const el = document.querySelector('dialog.qbrt-box[open]');
  if (!el)
    return null;
  const [body, foot] = el.children, r = (x) => { const b = x.getBoundingClientRect(); return [b.left, b.top, b.right, b.bottom]; };
  const all = [...foot.children], title = body.querySelector('h2'), mark = body.querySelector('[role=img]');
  return { title: title && title.textContent, text: body.querySelector('p').textContent, mark: [mark.textContent, mark.getAttribute('aria-label')],
    elements: el.querySelectorAll('*').length, labels: all.map((b) => b.textContent), focus: all.indexOf(document.activeElement),
    box: r(el), buttons: all.map(r), body: r(body), see: [innerWidth, innerHeight], top: body.scrollTop, more: body.scrollHeight - body.clientHeight, wide: body.scrollWidth - body.clientWidth,
    // what a pointer in the middle of each button meets
    over: all.every((b) => { const [x1, y1, x2, y2] = r(b); return document.elementFromPoint((x1 + x2) / 2, (y1 + y2) / 2) === b; }) };
}) + ')()';

export async function box(page, { say, fail, shot, begin, kind }, touch) {
  const check = (what, ok, more) => { if (!ok) fail(what + (more === undefined ? '' : ': ' + JSON.stringify(more))); };
  const same = (what, got, want) => check(what, JSON.stringify(got) === JSON.stringify(want), { got, not: want });
  const look = () => page.eval(LOOK);
  const output = () => page.eval('qbrtPage.output');
  // a box that no earlier call has given
  let since = 0;
  const opened = async (what) => {
    await until(what + ': a box', () => page.eval(`(() => { const el = ${BOX}; if (!el || el.dataset.seen) return false; el.dataset.seen = 1; return true; })()`), 5000, 20);
    await page.eval('new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(() => done(1))))');
    since = Date.now();
    return look();
  };
  const down = (code, key, extra) => page.key('keyDown', code, key, 0, extra);
  const up = (code, key) => page.key('keyUp', code, key);
  const press = async (code, key = code) => { await down(code, key); await up(code, key); };
  const repeat = async (code, key = code) => { for (let i = 0; i < 4; i++) await down(code, key, { autoRepeat: true }); };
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
  const choose = async (label) => {
    const v = await look();
    await sleep(Math.max(0, since + 330 - Date.now()));
    await point(middle(v.buttons[v.labels.indexOf(label)]));
  };

  if (kind === 'keys') {
    // a page that may not read gamepads, as in a frame that is not allowed them
    await page.eval('navigator.getGamepads = () => { throw new DOMException("not allowed", "SecurityError"); }; 1');
    const type = await page.eval('qbrtConfig.args.concat(new URLSearchParams(location.search).get("args") || []).pop()');
    for (const [i, act] of [() => press('Enter'), () => press('Enter'), () => press('Enter'), () => press('Escape'), () => page.eval(`${BOX}.requestClose()`), () => press('Enter')].entries()) {
      const v = await opened('box ' + i);
      check('the program has asked for box ' + i, await page.eval(`FS.analyzePath('ask${i}').exists`));
      same('the buttons', v.labels, i === 5 ? ['OK'] : LABELS[type]);
      await act();
    }
    await until('the end', () => page.eval('qbrtPage.phase === "ended"'), 5000);
    same('the answers', (await page.eval('FS.readFile("result.txt", { encoding: "utf8" })')).replaceAll('\r', ''), DESKTOP[type] + 'closed 0 \nstatement\n');
    say('answered as on a desktop');
    return;
  }

  if (kind === 'line') {
    const field = () => page.eval('((f) => ({ asks: qbrtPage.asks(), focus: !!f && document.activeElement === f, value: f && f.value }))(document.querySelector("#console input"))');
    const asked = (what) => until(what, async () => (await field()).asks, 5000);
    await asked('the first question');
    if (touch)
      await point([300, 300]);
    await until('the field to have the focus', async () => (await field()).focus, 3000);
    await page.send('Input.insertText', { text: 'abc' });
    // Enter ends the line and is still down when the box comes: it does not answer it
    await down('Enter', 'Enter');
    const v = await opened('after a line');
    same('the text', v.text, 'abc');
    await repeat('Enter');
    check('a key that was down does not answer', !!await look());
    await up('Enter', 'Enter');
    await press('KeyX', 'x');
    if (touch) {
      await choose('OK');
    } else {
      await down('Enter', 'Enter');
      await asked('the second question');
      await repeat('Enter');
      await up('Enter', 'Enter');
    }
    await asked('the second question');
    await sleep(150);
    same('the field after the box', await field(), { asks: true, focus: true, value: '' });
    // the same key is the line's again, its repeats too, also after a finger on the box's button
    await down('KeyX', 'x');
    await repeat('KeyX', 'x');
    await up('KeyX', 'x');
    await press('Enter');
    await until('the end', () => page.eval('qbrtPage.phase === "ended"'), 5000);
    same('the output', await output(), 'first: answer 1 \nsecond: [xxxxx]\n');
    // In a frame of a page that is not of tools/web-run/, Shift+Tab is left to the browser
    if (!touch) {
      await page.eval(`(() => {
        const frame = document.createElement('iframe');
        frame.src = location.href;
        document.body.innerHTML = '<button>Before</button>';
        document.body.appendChild(frame);
      })()`);
      const inner = 'document.querySelector("iframe").contentWindow', first = `${inner}.${BOX}?.querySelector('button')`;
      await until('the page in the frame', () => page.eval(inner + '.qbrtPage?.phase === "ready"'), 60000);
      await page.eval(`${inner}.focus(); ${inner}.document.getElementById('overlay').click()`);
      await until('the question in the frame', () => page.eval(`${inner}.qbrtPage.asks() && ${inner}.document.hasFocus() && ${inner}.document.activeElement.matches('#console input')`), 5000);
      await press('Enter');
      await until('the box in the frame', () => page.eval(`!!${first} && ${inner}.document.activeElement === ${first}`), 5000);
      same('the title of its first button', await page.eval(first + '.title'), '');
      for (const type of ['rawKeyDown', 'keyUp'])
        await page.key(type, 'Tab', 'Tab', 8, { windowsVirtualKeyCode: 9 });
      await until('the button before the frame to have the focus', () => page.eval('document.activeElement.textContent === "Before"'), 5000);
    }
    say('between two lines of input, which kept their keys and the focus');
    return;
  }

  let read = 0;
  const lines = async () => (await output()).split('\n').slice(0, -1).map((l) => l.trim());
  // the program prints exactly these, and nothing more for a moment
  const gives = async (what, want) => {
    await until(what, async () => (await lines()).length >= read + want.length, 3000).catch(() => {});
    await sleep(120);
    const all = await lines();
    same(what, all.slice(read), want);
    read = all.length;
  };
  const ask = async (type, { icon = 'info', chosen = 1, n = 1, title = 'Title', text = 'Text' } = {}) => {
    await page.eval(`Module.qbrtFS.writeFile('/tmp/ask', ${JSON.stringify([type, icon, chosen, n, title, text].join('\u{1}'))})`);
    return opened(type);
  };
  const answered = (n) => ['answer ' + n, 'down 0  0'];
  const inside = (what, v) => {
    check(what + ': the box is in sight', v.box[0] >= 0 && v.box[1] >= 0 && v.box[2] <= v.see[0] && v.box[3] <= v.see[1], v);
    check(what + ': its buttons are in the box', v.buttons.every((b) => b[0] >= v.box[0] && b[1] >= v.box[1] && b[2] <= v.box[2] && b[3] <= v.box[3]), v);
    check(what + ': a pointer meets the buttons', v.over);
    check(what + ': nothing is beside its text', v.wide === 0, v.wide);
  };
  const LONG = Array.from({ length: 2000 }, (_, i) => 'line ' + (i + 1)).join('\n') + '\n' + 'x'.repeat(5000);
  await gives('the start', ['ready']);
  await until('the window', () => page.eval('qbrtPage.frames() > 2'));

  if (touch) {
    const T = 'Module.qbrtState().touch', bar = (key) => page.eval(`${T}.rects().${key}`).then((r) => [r.x + r.w / 2, r.y + r.h / 2]);
    const typing = () => page.eval(`document.activeElement === ${T}.area`);
    for (const [name, w, h] of [['portrait', 390, 844], ['landscape', 844, 390], ['small', 320, 480]]) {
      await page.touchScreen(w, h);
      await until(name, () => page.eval(`innerWidth === ${w} && innerHeight === ${h}`));
      await sleep(100);
      const v = await ask('yesnocancel', { icon: 'question', title: 'Save the program?', text: 'It has changed since it was last saved.' });
      inside(name, v);
      check(name + ': the buttons are large enough for a finger', v.buttons.every((b) => b[2] - b[0] >= 44 && b[3] - b[1] >= 44), v.buttons);
      if (shot)
        await shot('box-' + name);
      await choose('No');
      await gives(name + ': No', answered(2));
    }
    // a finger that was down before the box came does not answer it, wherever it is lifted
    for (const ms of [0, 60, 200]) {
      const asks = { text: 'Unseen' };
      const at = middle((await ask('yesnocancel', asks)).buttons[0]);
      await choose('Cancel');
      await gives('a box where the finger will be', answered(0));
      await page.finger('start', 4, ...at);
      await gives('a finger on the canvas', ['mouse-1']);
      const v = await ask('yesnocancel', asks);
      check('Yes is under the finger', at[0] > v.buttons[0][0] && at[0] < v.buttons[0][2] && at[1] > v.buttons[0][1] && at[1] < v.buttons[0][3], [at, v.buttons]);
      await sleep(ms);
      await page.finger('end', 4);
      await sleep(150);
      check('a finger lifted ' + ms + ' ms after the box came does not answer', !!await look());
      await choose('No');
      await gives('a new tap does', [...answered(2), 'mouse 0']);
    }
    // nor does a tap in its first moment, nor the second of two taps the box that comes after the first
    await ask('ok', { n: 2 });
    await point(middle((await look()).buttons[0]));
    await sleep(100);
    check('a tap in the first moment does not answer', !!await look() && await page.eval(BOX + '.dataset.seen') === '1');
    await choose('OK');
    await sleep(100);
    await point(middle((await opened('the second box')).buttons[0]));
    await sleep(100);
    check('a double tap answers one box', !!await look());
    await choose('OK');
    await gives('two boxes', ['answer 1', 'answer 1', 'down 0  0']);
    // the phone's keyboard goes with the focus, and comes back with it
    await point(await bar('open'));
    await until('the keyboard', typing);
    await ask('okcancel');
    check('the keyboard has gone', !await typing());
    await choose('Cancel');
    await gives('Cancel', answered(0));
    check('the keyboard is back', await typing());
    await page.send('Input.insertText', { text: 'a' });
    await gives('a letter after the box', ['key 97', 'key-97']);
    // a key of the bar that a finger holds
    await page.finger('start', 2, ...await bar('Enter'));
    await gives('a key of the bar', ['key 13']);
    await ask('ok');
    await page.finger('end', 2);
    await choose('OK');
    await gives('it is up after the box', [...answered(1), 'key-13']);
    // a finger scrolls a long text
    const v = await ask('ok', { text: LONG });
    inside('a long text', v);
    const [x, y] = middle(v.body);
    await page.finger('start', 3, x, y + 60);
    for (let d = 40; d >= -100; d -= 20)
      await page.finger('move', 3, x, y + d);
    await page.finger('end', 3);
    await until('a finger to scroll the text', async () => (await look()).top > 20, 3000).catch((e) => fail(e.message));
    // a tap while it still moves would only stop it
    let top = -1;
    await until('the text to stay', async () => { const was = top; top = (await look()).top; return top === was; }, 5000);
    await choose('OK');
    await gives('OK under a long text', answered(1));
    say('answered by touch, the phone\'s keyboard away and back');
    return;
  }

  // what it shows: any text is text
  const TITLE = '</h2><b>"bold"</b> &amp; \\n `x` ${1}', TEXT = '<img src=x onerror=qbHacked=1><script>qbHacked=1</script>\'"\nline 2\r\n  line 3\rline 4 \u{E9}\u{20AC}';
  let v = await ask('yesno', { title: TITLE, text: TEXT });
  same('the title', v.title, TITLE);
  same('the text', v.text, TEXT.replace(/\r\n?/g, '\n'));
  same('the elements in the box, none of the program\'s', v.elements, 7);
  check('no script of the program\'s ran', await page.eval('typeof qbHacked === "undefined"'));
  inside('the box', v);
  if (shot)
    await shot('box');
  await choose('Yes');
  await gives('Yes', answered(1));
  v = await ask('ok', { title: '', text: '' });
  same('with neither title nor text', [v.title, v.text], [null, '']);
  await choose('OK');
  await gives('OK', answered(1));

  // every type, icon, button and default button
  for (const type in LABELS)
    for (const [i, label] of LABELS[type].entries()) {
      v = await ask(type, { chosen: VALUES[type][i] });
      same(type + ': the buttons', v.labels, LABELS[type]);
      same(type + ': the default button of ' + VALUES[type][i], v.focus, i);
      await choose(label);
      await gives(type + ': ' + label, answered(VALUES[type][i]));
    }
  for (const icon in MARKS) {
    v = await ask('statement', { icon });
    same('the icon ' + icon, v.mark, MARKS[icon]);
    same('the buttons of the statement', v.labels, ['OK']);
    await choose('OK');
    await gives('the statement', ['shown', 'down 0  0']);
  }

  // keys: they move between the buttons and choose one, the others do nothing, and the program gets none
  for (const [keys, want] of [[['Tab'], 2], [['Tab', 'Tab'], 0], [['Tab', 'Tab', 'Tab'], 1], [['ArrowRight'], 2], [['ArrowLeft'], 0], [['KeyA', 'F5', 'Digit1'], 1]]) {
    await ask('yesnocancel');
    for (const k of keys)
      await press(k, { KeyA: 'a', Digit1: '1' }[k]);
    await press(...want === 0 ? ['Space', ' '] : ['Enter']);
    await gives('the keys ' + keys.join(' '), answered(want));
  }
  await ask('yesnocancel');
  await page.key('keyDown', 'Tab', 'Tab', 8);
  await page.key('keyUp', 'Tab', 'Tab', 8);
  await press('Enter');
  await gives('Shift+Tab', answered(0));
  // with the focus on none of them, as after a click beside them, Enter is the default button
  v = await ask('yesnocancel', { chosen: 2 });
  await point(middle(v.body));
  await press('Enter');
  await gives('Enter after a click on the text', answered(2));

  // keys that are down as the box comes, and the one that closes it
  await down('KeyA', 'a');
  await gives('a key', ['key 97']);
  await ask('okcancel');
  await repeat('KeyA', 'a');
  await down('Enter', 'Enter');
  await gives('a key held before the box is up', [...answered(1), 'key-97']);
  await repeat('Enter');
  await up('Enter', 'Enter');
  await repeat('KeyA', 'a');
  await up('KeyA', 'a');
  await gives('the rest of these keys', []);
  await press('KeyA', 'a');
  await press('Enter');
  await gives('the same keys pressed again', ['key 97', 'key-97', 'key 13', 'key-13']);
  for (const [code, key] of [['Enter', 'Enter'], ['Space', ' '], ['Escape', 'Escape']]) {
    await down(code, key);
    await sleep(50);
    await ask('okcancel');
    await repeat(code, key);
    await up(code, key);
    await sleep(50);
    check(key + ', down before the box, does not answer it', !!await look());
    await press('Escape');
    const n = { Enter: 13, ' ': 32, Escape: 27 }[key];
    await gives(key + ' held into a box', ['key ' + n, ...answered(0), 'key-' + n]);
  }

  // several boxes in a row, and a key held down through them answers one
  await ask('okcancel', { n: 3 });
  await down('Enter', 'Enter');
  await opened('the second of three');
  await repeat('Enter');
  await up('Enter', 'Enter');
  check('the second box waits for a new press', !!await look());
  await press('Escape');
  await opened('the third of three');
  await choose('OK');
  await gives('three boxes', ['answer 1', 'answer 0', 'answer 1', 'down 0  0']);

  // the mouse, or a pen: a button that is down as the box comes is up for the program, and stays so until it is pressed again
  const [x, y] = await page.eval('((r) => [r.left + 5, r.top + 5])(Module.qbrtState().canvas.getBoundingClientRect())');
  for (const pointerType of ['mouse', 'pen']) {
    const hold = () => page.mouse('mousePressed', x, y, 'left', { buttons: 1, pointerType });
    const move = (d, buttons) => page.mouse('mouseMoved', x + d, y + d, buttons ? 'left' : 'none', { buttons, pointerType });
    const release = () => page.mouse('mouseReleased', x, y, 'left', { pointerType });
    await hold();
    await gives(pointerType + ': a button', ['mouse-1']);
    await ask('ok');
    await press('Enter');
    await gives(pointerType + ': it is up after the box', [...answered(1), 'mouse 0']);
    await move(3, 1);
    await release();
    await gives(pointerType + ': its release', []);
    await ask('ok');
    await hold();
    await move(2, 1);
    await press('Enter');
    await move(4, 1);
    await release();
    await gives(pointerType + ': a button that went down beside the box', answered(1));
    await hold();
    await release();
    await gives(pointerType + ': the next click', ['mouse-1', 'mouse 0']);
  }

  // a double click answers one of two boxes at the same place; a click without a pointer, as a screen reader's, counts at once
  let u = await ask('ok', { n: 2 });
  await choose('OK');
  await sleep(60);
  for (const type of ['mousePressed', 'mouseReleased'])
    await page.mouse(type, ...middle(u.buttons[0]), 'left', { clickCount: 2 });
  await opened('the second box after a double click');
  await sleep(100);
  check('a double click answers one box', !!await look());
  await page.eval(BOX + '.querySelector("button").click()');
  await gives('a click without a pointer', ['answer 1', 'answer 1', 'down 0  0']);

  // a text that takes long to lay out: a click before the first frame does not answer
  await page.eval(`(() => {
    const dialog = HTMLDialogElement.prototype, show = dialog.showModal;
    dialog.showModal = function () {
      dialog.showModal = show;
      show.call(this);
      for (const end = performance.now() + 400; performance.now() < end;);
      setTimeout(() => {
        for (const type of ['pointerdown', 'pointerup', 'click'])
          this.querySelector('button').dispatchEvent(new PointerEvent(type, { bubbles: true, cancelable: true, pointerId: 9, pointerType: 'mouse', detail: 1 }));
        window.qbEarly = true;
      });
    };
    return 1;
  })()`);
  await ask('yesno');
  await until('the early click', () => page.eval('!!window.qbEarly'), 3000);
  await sleep(50);
  check('a click before the box could be seen does not answer', !!await look());
  await choose('No');
  await gives('a click after it', answered(0));

  // the wheel is not the program's under a box, on the canvas beside it either
  const wheel = () => page.mouse('mouseWheel', x, y, 'none', { deltaX: 0, deltaY: 100 });
  await wheel();
  await gives('the wheel', ['wheel 1']);
  await ask('ok');
  await wheel();
  await sleep(100);
  await press('Enter');
  await gives('the wheel beside the box', answered(1));

  // a controller
  await page.eval(`fp.make(0, 'Test pad (STANDARD GAMEPAD Vendor: 045e Product: 028e)', 'standard', 17, 4)`);
  await sleep(200);
  await page.eval('fp.button(0, 0, 1)');
  await until('a button of the controller', async () => (await lines()).pop() === 'pad-1', 3000);
  read = (await lines()).length;
  await ask('ok');
  await page.eval('fp.button(0, 0, 0)');
  await sleep(60);
  await press('Enter');
  await gives('the controller is let go when the box comes', [...answered(1), 'pad 0']);
  // it answers a box: A is Enter, B Escape, the d-pad and the stick move, and the program gets none of it
  const pad = async (...sets) => { for (const js of sets) { await page.eval(js); await sleep(50); } };
  const set = (i, v) => `fp.button(0, ${i}, ${v})`, tap = (i) => [set(i, 1), set(i, 0)];
  for (const [what, moves, want] of [['A', [], 1], ['right, A', tap(15), 2], ['left, A', tap(14), 0], ['right twice, A', [...tap(15), ...tap(15)], 0],
    ['the stick right, A', ['fp.axis(0, 0, 1)', 'fp.axis(0, 0, 0)'], 2], ['the stick left, A', ['fp.axis(0, 0, -1)', 'fp.axis(0, 0, 0)'], 0]]) {
    await ask('yesnocancel');
    await pad('1', ...moves, ...tap(0));
    await gives('controller: ' + what, answered(want));
  }
  await ask('okcancel');
  await pad('1', ...tap(1));
  await gives('controller: B', answered(0));
  // A is down before the box: the press that answers is a new one, and the program gets that only when it is a newer one
  await pad(set(0, 1));
  await gives('A', ['pad-1']);
  await ask('ok', { n: 2 });
  await sleep(100);
  check('A held into a box does not answer', !!await look());
  await pad(set(0, 0), set(0, 1));
  await opened('the second box');
  await sleep(100);
  check('A held on does not answer the next box', !!await look());
  await pad(set(0, 0), set(0, 1));
  await gives('A held after the boxes', ['answer 1', 'answer 1', 'down 0  0', 'pad 0']);
  await pad(set(0, 0));
  await gives('its release', []);
  await pad(set(0, 1), set(0, 0));
  await gives('A again', ['pad-1', 'pad 0']);
  // a stick that trembles moves once
  await ask('yesnocancel');
  await pad('1', ...[0.53, 0.47, 0.53, 0.47, 0.53].map((v) => `fp.axis(0, 0, ${v})`));
  same('the button with the focus after a trembling stick', (await look()).focus, 1);
  await pad('fp.axis(0, 0, 0)', ...tap(0));
  await gives('the stick, A', answered(2));
  // A held through a box that a key closes, and the d-pad held when A closes one, are not the program's until they are up
  await pad(set(0, 1));
  await gives('A once more', ['pad-1']);
  await ask('ok');
  await sleep(100);
  await press('Enter');
  await gives('A held through a box', [...answered(1), 'pad 0']);
  await pad(set(0, 0));
  await gives('its release after the box', []);
  await pad(...tap(0));
  await gives('A pressed anew', ['pad-1', 'pad 0']);
  await pad(...tap(15));
  await gives('the d-pad', ['hat 1', 'hat 0']);
  await ask('yesnocancel');
  await pad('1', set(15, 1), ...tap(0));
  await gives('the d-pad held as A answers', answered(2));
  await pad(set(15, 0));
  await gives('its release after A', []);
  await pad(...tap(15));
  await gives('the d-pad pressed anew', ['hat 1', 'hat 0']);
  // a trigger is a position: the program's again at once
  for (const [i, n] of [[6, 1], [7, 2]]) {
    await pad(set(i, 1));
    await gives('trigger ' + n, ['trigger ' + n]);
    await ask('ok');
    await pad('1', ...tap(0));
    await gives('trigger ' + n + ' held through a box', [...answered(1), 'trigger 0', 'trigger ' + n]);
    await pad(set(i, 0));
    await gives('the release of trigger ' + n, ['trigger 0']);
  }
  await ask('ok', { text: LONG });
  await pad('1', set(13, 1), set(13, 0));
  check('the d-pad scrolls', (await look()).top > 10, (await look()).top);
  await pad(...tap(0));
  await gives('A in a long text', answered(1));
  await page.eval('fp.drop(0)');
  await sleep(100);
  read = (await lines()).length;

  // long texts
  v = await ask('okcancel', { title: 'A title '.repeat(100), text: LONG });
  inside('a long text', v);
  check('it scrolls', v.top === 0 && v.more > 10000, [v.top, v.more]);
  if (shot)
    await shot('box-long');
  await press('End');
  v = await look();
  check('End shows its end', v.top > v.more - 2, [v.top, v.more]);
  await press('PageUp');
  await press('ArrowUp');
  check('PageUp and Up go back', (await look()).top < v.top - 200, (await look()).top);
  await press('Home');
  check('Home shows its beginning', (await look()).top === 0, (await look()).top);
  await press('PageDown');
  await press('ArrowDown');
  check('PageDown and Down go on', (await look()).top > 200, (await look()).top);
  await press('Escape');
  await gives('Escape in a long text', answered(0));

  // small stages, as in a page around: every button and a part of the text is there
  for (const [w, h] of [[320, 180], [240, 135], [160, 90]]) {
    await page.send('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 1, mobile: false });
    await until(w + ' by ' + h, () => page.eval(`innerWidth === ${w} && innerHeight === ${h}`));
    v = await ask('yesnocancel', { title: 'Save the program?', text: 'It has changed since it was last saved.' });
    if (shot)
      await shot('box-' + w);
    if (w > 200) {
      inside(w + ' by ' + h, v);
      check(w + ': the buttons are in one row', v.buttons[0][1] === v.buttons[2][1], v.buttons);
      check(w + ': three lines', v.body[3] - v.body[1] >= 60, v.body);
    }
    await press('Tab');
    await press('Tab');
    v = await look();
    check(w + ': Cancel comes into sight', v.focus === 2 && v.buttons[2][0] >= 0 && v.buttons[2][1] >= 0 && v.buttons[2][2] <= w && v.buttons[2][3] <= h, v.buttons);
    await press('Enter');
    await gives(w + ' by ' + h, answered(0));
  }
  await page.send('Emulation.clearDeviceMetricsOverride');
  await until('the size as before', () => page.eval('innerWidth > 1000'));

  // the page is idle while the program waits, and sound goes on
  await page.eval('__sound.record(Module.qbrtState().audio)');
  await until('the recorder', () => page.eval('!!__sound.node'));
  await ask('ok', { n: 'tone' });
  await page.send('Performance.enable');
  const busy = async () => (await page.send('Performance.getMetrics')).metrics.find((m) => m.name === 'TaskDuration').value;
  const before = await busy();
  await sleep(1000);
  const used = await busy() - before;
  check('the page is idle under a box, not busy for ' + used + ' s of 1', used < 0.3);
  await sleep(1300);
  const heard = await page.eval('((h) => h.length ? (h[h.length - 1][0] - h[0][0]) / __sound.context.sampleRate : 0)(__sound.heard)');
  check('a tone of 2 s plays to its end under a box, not ' + heard + ' s', heard > 1.8 && heard < 2.2);
  await press('Enter');
  await gives('OK after the tone', answered(1));

  // full screen: before a box, and coming while one is open
  const full = () => page.eval('!!document.fullscreenElement');
  const fill = () => page.send('Runtime.evaluate', { expression: 'Module.qbrtState().stage.requestFullscreen()', awaitPromise: true, userGesture: true });
  await fill();
  await until('full screen', full);
  inside('in full screen', await ask('yesno'));
  await choose('No');
  await gives('No in full screen', answered(0));
  await page.eval('document.exitFullscreen()');
  await until('the end of full screen', async () => !await full());
  await ask('yesno');
  await fill();
  await until('full screen under a box', full);
  await sleep(100);
  inside('full screen came after the box', await look());
  await choose('Yes');
  await gives('Yes in full screen', answered(1));
  await page.eval('document.exitFullscreen()');
  await until('the end of full screen', async () => !await full());
  // the default button keeps the focus when the focus was on the text
  v = await ask('yesno', { chosen: 0 });
  await point(middle(v.body));
  await fill();
  await until('full screen under a box again', full);
  await sleep(100);
  same('the button with the focus in full screen', (await look()).focus, 1);
  await press('Enter');
  await gives('No, the default', answered(0));
  await page.eval('document.exitFullscreen()');
  await until('the end of full screen', async () => !await full());
  // the program's own request waits for the end of the box
  v = await ask('yesno');
  await page.eval('Module.qbrtState().fsReq = 2; 1');
  await point(middle(v.body));
  await sleep(300);
  check('no full screen under a box', !await full());
  await choose('Yes');
  await gives('Yes before full screen', answered(1));
  await until('full screen after the box', full, 3000).catch((e) => fail(e.message));

  // leaving the page with a box open asks nothing
  await ask('yesno');
  await page.send('Page.enable');
  let asks = 0;
  page.on((m) => { if (m.method === 'Page.javascriptDialogOpening') asks++; });
  await page.send('Page.reload');
  await until('the page again', () => page.eval('window.qbrtPage && qbrtPage.phase === "ready"').catch(() => false));
  same('questions of the browser', asks, 0);
  await begin(page);
  await until('the program again', async () => await output() === 'ready\n', 5000);
  say(`every type, icon and button; the program got no key, click or controller of a box; idle for ${(1 - used).toFixed(2)} s of 1, a tone of ${heard.toFixed(2)} s under it`);
}
