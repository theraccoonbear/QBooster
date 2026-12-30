// The console text of a page (scripts/web-test.mjs --check text; docs/adr/1842-*.md): runtime/tests/browser/long_text.bas
// prints much of it, in the ways of --kind:
//   rows     100,000 lines, all of them there, to be selected and in time, with the question behind them
//   cut      more than are kept, 100,000 on a computer and 20,000 on a phone: the oldest go, and a person who has scrolled up keeps the place
//   line     one long line of characters of 1 to 4 bytes: in pieces, and no character lost
//   near     a question, short or long, that begins where a piece is nearly full: its line stays whole
//   wide     more text than qbrtPage.output keeps: reading it fails
//   endless, endline  the program prints for ever, with and without line ends: a button of the page around it
//            removes its frame, as Stop does (docs/adr/1731-*.md), at once
import { sleep, until } from './web-cdp.mjs';

const CON = 'document.getElementById("console")';
const ASKS = 'qbrtPage.asks()';

export async function text(page, { say, fail, kind, url }, touch) {
  const check = (what, got, want) => got === want || fail(what + ': got ' + JSON.stringify(got) + ', not ' + JSON.stringify(want));
  const file = (name) => page.eval('Module.qbrtFS.writeFile("/tmp/' + name + '", ""); 1');
  const drawn = () => page.eval('new Promise((r) => requestAnimationFrame(() => setTimeout(r)))');
  // whether the console's text is want, and what selecting all of it gives is selected, both expressions
  const whole = async (want, selected) => {
    check('the text', await page.eval(CON + '.textContent === ' + want), true);
    check('what is selected', await page.eval('(() => { getSelection().selectAllChildren(' + CON + '); const s = String(getSelection()); getSelection().removeAllRanges(); return s === ' + selected + '; })()'), true);
  };
  // the field for the answer: behind the question and in sight
  const behind = async () => {
    const at = await page.eval(`(() => { const field = document.querySelector('#console input'), f = field.getBoundingClientRect(), r = document.createRange();
      r.selectNodeContents(field.previousSibling); const t = [...r.getClientRects()].pop();
      return [Math.abs(t.bottom - f.bottom) < 6, Math.abs(t.right - f.left) < 2, f.bottom <= innerHeight && f.top >= 0]; })()`);
    check('the field on the line of the question, behind it and in sight', at.join(), 'true,true,true');
  };

  if (kind === 'endless' || kind === 'endline') {
    if (touch)
      await page.touchScreen(390, 844);
    await page.eval(`(() => {
      document.body.innerHTML = '<button style="position:fixed;left:0;top:0;width:100px;height:50px">Stop</button><iframe style="position:fixed;left:0;top:50px;width:380px;height:600px"></iframe>';
      const frame = document.querySelector('iframe');
      frame.src = ${JSON.stringify(url(kind))};
      document.querySelector('button').onclick = () => { frame.remove(); requestAnimationFrame(() => setTimeout(() => { window.stopped = Date.now(); })); };
    })()`);
    const inner = 'document.querySelector("iframe").contentWindow';
    await until('the page in the frame', () => page.eval(inner + '.qbrtPage?.phase === "ready"'), 60000);
    await page.eval(inner + '.document.getElementById("overlay").click()');
    await until('its text', () => page.eval(inner + '.document.getElementById("console").textContent.length > 200000'), 20000);
    await sleep(3000); // it goes on
    const size = await page.eval(inner + '.document.getElementById("console").textContent.length');
    check('it still prints', await page.eval(inner + '.qbrtPage.phase'), 'running');
    const at = Date.now();
    if (touch) {
      await page.finger('start', 0, 50, 25);
      await page.finger('end', 0);
    } else {
      await page.mouse('mousePressed', 50, 25, 'left', { buttons: 1 });
      await page.mouse('mouseReleased', 50, 25, 'left');
    }
    await until('Stop', () => page.eval('window.stopped'), 10000);
    const ms = await page.eval('window.stopped') - at;
    check('the frames after Stop', await page.eval('document.querySelectorAll("iframe").length'), 0);
    if (ms > 1000)
      fail('Stop took ' + ms + ' ms');
    say('stopped in ' + ms + ' ms, with ' + size + ' characters in the console');
    return;
  }

  const start = Date.now();
  if (kind === 'rows') {
    await file('go');
    await file('ask');
    await until('the question', () => page.eval(ASKS), 20000);
    say('100,000 lines in ' + (Date.now() - start) + ' ms');
    const rows = 'Array.from({ length: 100000 }, (_, i) => "row " + (i + 1) + " \\n").join("") + "rows printed\\n"';
    check('the output', await page.eval('qbrtPage.output === ' + rows), true);
    await whole(rows + ' + "done: "', rows + ' + "done: "');
    await behind();
    // keys are answered at once with all that text above
    const key = Date.now();
    for (const c of 'abcdefghij')
      await page.send('Input.insertText', { text: c });
    await drawn();
    if (Date.now() - key > 1500)
      fail('10 characters took ' + (Date.now() - key) + ' ms');
    await page.key('keyDown', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13 });
    await page.key('keyUp', 'Enter', 'Enter', 0, { windowsVirtualKeyCode: 13 });
    await until('the end', () => page.eval('qbrtPage.phase === "ended"'));
    check('the answer', await page.eval('qbrtPage.output.endsWith("[abcdefghij]\\n")'), true);
  } else if (kind === 'cut') {
    const keep = touch ? 20000 : 100000, first = touch ? 21500 : 109000;
    await until('the first lines', () => page.eval('qbrtPage.output.endsWith("row ' + first + ' \\n")'), 30000);
    const NOTE = 'Only the end of the text is kept here: about ' + keep / 1000 + ',000 lines, or fewer long ones.';
    const kept = async (what) => {
      const v = await page.eval(`(() => { const t = ${CON}.textContent, note = ${JSON.stringify(NOTE)}, rest = t.slice(note.length), lines = rest.split('\\n');
        return { note: t.startsWith(note) && t.lastIndexOf(note) === 0, end: qbrtPage.output.endsWith(rest), lines: lines.length, first: lines[0] }; })()`);
      check(what + ': the first line says so, once', v.note, true);
      check(what + ': the rest is the end of the output', v.end, true);
      check(what + ': it begins with a whole line', /^row \d+ $/.test(v.first), true);
      if (v.lines < keep * 0.99 || v.lines > keep * 1.1 + 600)
        fail(what + ': ' + v.lines + ' lines are kept');
    };
    check('all of the first ' + first + ' lines', await page.eval(CON + '.textContent === qbrtPage.output'), true);
    // the line of text near the top of what is seen
    const seen = () => page.eval(`(() => { const r = document.caretRangeFromPoint(30, 40), t = r.startContainer.data, i = r.startOffset;
      return [t.slice(t.lastIndexOf('\\n', i - 1) + 1).split('\\n')[0], Math.round(${CON}.scrollTop)]; })()`);
    await page.eval(`${CON}.scrollTop = ${CON}.scrollHeight / 2; 1`);
    await drawn();
    const before = await seen();
    check('a line is seen', /^row \d+ $/.test(before[0]), true);
    await file('go');
    await until('the other lines', () => page.eval('qbrtPage.output.endsWith("rows printed\\n")'), 30000);
    await drawn();
    const after = await seen();
    check('the line that is seen once lines above it went', after[0], before[0]);
    if (after[1] > before[1] - 1000)
      fail('nothing above it went: ' + JSON.stringify([before, after]));
    await kept('6000 more lines');
    check('over a picture the line at the top has the ground of the text', await page.eval(`(() => { const stage = document.getElementById('stage'), ground = (e) => getComputedStyle(${CON}.querySelector(e)).backgroundColor;
      stage.classList.add('asking'); const same = ground('p') === ground('span') && ground('p') !== 'rgba(0, 0, 0, 0)'; stage.classList.remove('asking'); return same; })()`), true);
    await file('ask');
    await until('the question', () => page.eval(ASKS));
    check('the question is in sight', await page.eval('(() => { const r = document.querySelector("#console input").getBoundingClientRect(); return r.top >= 0 && r.bottom <= innerHeight; })()'), true);
  } else if (kind === 'line') {
    const want = '"a\u{e4}\u{20ac}\u{1f600}".repeat(40000)';
    const pieces = '[...' + CON + '.children].filter((e) => e.tagName !== "INPUT").map((e) => e.textContent)';
    await until('the question', () => page.eval(ASKS), 20000);
    check('the output', await page.eval('qbrtPage.output === ' + want + ' + "\\n"'), true);
    const sizes = await page.eval(pieces + '.map((t) => t.length)');
    if (sizes.length < 14 || Math.max(...sizes) > 14000)
      fail('the pieces are ' + sizes);
    // a selection has a line end between two pieces
    await whole(want + ' + "\\ndone: "', pieces + '.map((t) => t.replace(/\\n$/, "")).join("\\n")');
  } else if (kind === 'near') {
    await until('the question', () => page.eval(ASKS), 20000);
    const [, n, m] = await page.eval('new URLSearchParams(location.search).get("args").split(" ")');
    const want = `Array.from({ length: ${n} }, (_, i) => "w " + (i + 1) + " " + "x".repeat(72) + "\\n").join("") + "y".repeat(${m * 100}) + "done: "`;
    await whole(want, want);
    check('the line of the question', await page.eval(CON + '.querySelector("input").previousSibling.textContent.split("\\n").pop() === "y".repeat(' + m * 100 + ') + "done: "'), true);
    if (m === '0')
      await behind();
  } else if (kind === 'wide') {
    await until('the question', () => page.eval(ASKS), 30000);
    check('the output', await page.eval('(() => { try { return qbrtPage.output.length; } catch (e) { return e.message; } })()'),
      'The program has printed more than 16 million characters: its output is not kept');
    const size = await page.eval(CON + '.textContent.length');
    if (size < 7e6 || size > 8.8e6)
      fail('the console has ' + size + ' characters');
    check('its end', await page.eval(CON + '.textContent.endsWith("x\\ndone: ")'), true);
  } else {
    throw new Error('no kind ' + kind);
  }
}
