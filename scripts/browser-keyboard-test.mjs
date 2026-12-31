// The browser backend's phone keyboard (runtime/backends/browser/keyboard.js, docs/adr/1779-*.md) without a
// browser: what edits and key events in the text element give, through keys.js's State, the bar's modifiers,
// the layout, and which controls a config gives.
//
// usage: node scripts/browser-keyboard-test.mjs
// Run by scripts/browser-keyboard-test.sh; exits 1 when a check fails.
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { PHONES } from './phone-keyboards.mjs';

const require = createRequire(import.meta.url);
const keys = require('../runtime/backends/browser/keys.js');
const kb = require('../runtime/backends/browser/keyboard.js');
const manifest = JSON.parse(readFileSync(new URL('../apps/apps.json', import.meta.url), 'utf8'));
const known = (c) => keys.usage(c) !== 0;

let failures = 0, checks = 0;
function check(what, got, want) {
  checks++;
  if (JSON.stringify(got) !== JSON.stringify(want)) {
    failures++;
    console.log('FAIL ' + what + ': ' + JSON.stringify(got) + ', not ' + JSON.stringify(want));
  }
}

// a clock that runs when told to
class Clock {
  constructor() { this.time = 0; this.timers = new Map(); this.next = 1; }
  now() { return this.time; }
  after(ms, fn) { this.timers.set(this.next, { at: this.time + ms, fn }); return this.next++; }
  cancel(h) { this.timers.delete(h); }
  advance(ms) {
    const end = this.time + ms;
    for (;;) {
      const next = [...this.timers].filter(([, t]) => t.at <= end).sort((a, b) => a[1].at - b[1].at)[0];
      if (!next)
        break;
      this.timers.delete(next[0]);
      this.time = next[1].at;
      next[1].fn();
    }
    this.time = end;
  }
}

// an event with properties; stopped tells whether it was kept from the page
function event(type, props) {
  const e = new Event(type, { cancelable: true });
  for (const [k, v] of Object.entries(props))
    Object.defineProperty(e, k, { value: v });
  e.stopped = false;
  e.stopPropagation = () => { e.stopped = true; };
  return e;
}

// the text element: value, selection and events
class Area extends EventTarget {
  value = '';
  setSelectionRange(a, b) { this.selectionStart = a; this.selectionEnd = b; }
  send(type, props = {}) {
    const e = event(type, props);
    this.dispatchEvent(e);
    return e;
  }
}

// What a US keyboard's keys give, from the platform's key events: a character, < for Backspace, a name in
// brackets for another key, with C- and A- before it for Ctrl and Alt; [down] at the end for keys not released.
const byUsage = new Map([...kb.US].map(([c, [code, shift]]) => [keys.usage(code) + (shift ? '+' : ''), c]));
const NAMES = { F5: 0x3E, Left: 0x50, Esc: 0x29, Del: 0x4C };
function read(events) {
  const down = new Set();
  let out = '';
  for (const [u, value, mods] of events) {
    if (!value) {
      down.delete(u);
      continue;
    }
    if (down.has(u))
      out += '[pressed twice]';
    down.add(u);
    if (u >= 0xE0 || u === 0x39)
      continue;
    const letter = u >= 4 && u < 30, shift = !!(mods & keys.MOD_SHIFT) !== (letter && !!(mods & keys.MOD_CAPS));
    const name = Object.keys(NAMES).find((n) => NAMES[n] === u);
    out += (mods & keys.MOD_CTRL ? 'C-' : '') + (mods & keys.MOD_ALT ? 'A-' : '') +
      (u === 0x2A ? '<' : name ? (shift ? '[S-' : '[') + name + ']' : byUsage.get(u + (shift ? '+' : '')) ?? byUsage.get('' + u));
  }
  return out + (down.size ? '[down]' : '');
}

// Everything goes through a queue that is polled 100 times a second, as browser.js's is; r.at has the time
// of each event the program got.
function rig() {
  const clock = new Clock(), state = new keys.State(), queue = [], out = [], none = [], area = new Area(), pace = new kb.Pace(clock);
  const emit = (e) => queue.push(...state.event(e));
  const typist = new kb.Typist(emit, { mark: (m) => queue.push(m), caps: () => state.caps });
  const r = { clock, state, queue, out, none, typist, area, pasting: false, at: [] };
  r.poll = () => {
    while (!pace.waits(queue) && queue.length) {
      out.push(queue.shift());
      r.at.push([clock.now(), ...out.at(-1)]);
    }
  };
  r.pass = (ms) => {
    r.poll();
    for (let t = 0; t < ms; t += 10) {
      clock.advance(Math.min(10, ms - t));
      r.poll();
    }
  };
  // the keys down for the program
  r.down = () => { const d = new Set(); for (const [, u, v] of r.at) v ? d.add(u) : d.delete(u); return d.size; };
  r.editor = new kb.Editor(area, typist, { clock, pasting: () => r.pasting, none: (chars) => none.push(...chars) });
  r.edit = (inputType, data, change, isComposing = false) => {
    area.value = change(area.value);
    area.send('input', { inputType, data, isComposing });
  };
  r.play = (steps) => {
    let shown = '';     // the end of the value that the steps have put there
    for (const step of steps) {
      if (typeof step === 'number') {
        r.pass(step);
        continue;
      }
      const [type, { set, ...props }] = step;
      if (set !== undefined) {
        // after a real key the element was filled anew: what the steps put there is gone
        const keep = shown && area.value.endsWith(shown) ? area.value.length - shown.length : area.value.length;
        area.value = area.value.slice(0, keep) + (keep === area.value.length ? set.slice(shown.length) : set);
        shown = set;
      }
      area.send(type, type.startsWith('key') ? { ...props, isComposing: false } : props);
    }
  };
  r.give = (ms = 5000) => { r.pass(ms); return read(out.splice(0)); };
  r.type = (text) => { for (const c of text) r.edit('insertText', c, (v) => v + c); };
  r.del = () => r.edit('deleteContentBackward', null, (v) => v.slice(0, -1));
  // A key of a keyboard that names it; true when the element took it, else browser.js gets it, which cancels it
  r.key = (key, code, props = {}) => {
    const got = ['keydown', 'keyup'].map((type) => {
      const e = area.send(type, { key, code, keyCode: 1, isComposing: false, shiftKey: false, ctrlKey: false, altKey: false,
        metaKey: false, repeat: false, getModifierState: () => false, ...props });
      if (!e.stopped)
        emit(e);
      return e.stopped;
    });
    check('both events of the key ' + key + ' go one way', got[0], got[1]);
    return got[0];
  };
  return r;
}

// --- recorded keyboards -----------------------------------------------------
for (const { name, gives, steps } of PHONES) {
  const r = rig();
  r.play(steps);
  check(name, r.give(), gives);
}

// --- text -------------------------------------------------------------------
{
  const r = rig();
  check('a named key that an input method handles is not for the program', r.key('a', 'KeyA', { keyCode: 229 }), true);
  r.type('b');
  check('only what it writes', r.give(), 'b');
  check('the key without the input method', r.key('a', 'KeyA'), false);
  check('is down and up again', r.give(), 'a');
}
{
  const all = Array.from({ length: 95 }, (_, i) => String.fromCharCode(32 + i)).join('');
  const r = rig();
  r.type(all);
  check('every printable character of ASCII', r.give(), all);
  r.key('CapsLock', 'CapsLock', { getModifierState: undefined });
  r.give();
  r.type('aB1!');
  check('the same with Caps Lock on', r.give(), 'aB1!');
}
{
  const r = rig();
  for (let i = 0; i < 200; i++)
    r.del();
  check('Backspace in an empty element, 200 times', r.give(8000), '<'.repeat(200));
  r.type('ab');
  r.del();
  r.del();
  r.del();
  check('Backspace past what was typed', r.give(), 'ab<<<');
}
{
  const r = rig();
  r.type('\u{201C}a\u{201D} \u{2018}b\u{2019} \u{2013} \u{2014} \u{2026}\u{A0}');
  check('typographic characters', r.give(), "\"a\" 'b' - -- ... ");
  r.type('\u{E9}x\u{1F600}');
  check('characters without a key are left out', r.give(), 'x');
  check('and told', r.none, ['\u{E9}', '\u{1F600}']);
  r.edit('deleteContentBackward', null, (v) => v.slice(0, -2));
  check('deleting one deletes nothing', r.give(), '');
  r.del();
  check('then the character before it', r.give(), '<');
}
{
  const r = rig();
  r.type('x'.repeat(1000));
  check('a long text', r.give(40000), 'x'.repeat(1000));
  check('is not kept for ever', r.area.value.length < 500, true);
  r.edit('insertText', null, (v) => v + 'PRINT 1\nEND\n');
  check('several lines at once', r.give(), 'PRINT 1\nEND\n');
}
{
  // INKEY$ keeps 15 characters; a program that reads one of them in each frame of 30 a second gets all
  const r = rig();
  let kept = 0, most = 0;
  r.edit('insertText', null, (v) => v + 'x'.repeat(500));
  for (let frame = 0; frame < 900; frame++) {
    kept += r.give(1000 / 30).replace('[down]', '').length;
    most = Math.max(most, kept);
    kept = Math.max(0, kept - 1);
  }
  check('so it never has more than 15 to keep', most <= 15, true);
}
{
  const r = rig();
  r.edit('insertCompositionText', 'teh', (v) => v + 'teh', true);
  r.editor.moved();
  check('a word being composed is kept in the element when the cursor moves', r.area.value, kb.PAD + 'teh');
  r.edit('insertCompositionText', 'the', (v) => v.slice(0, -2) + 'he', true);
  check('after a move a correction deletes nothing and is typed whole', r.give(), 'tehthe');
  r.edit('insertText', ' ', (v) => v + ' ');
  check('and typing goes on', r.give(), ' ');
}
{
  // What a keyboard does with a word after the program's cursor moved: [what is composed, what is typed after
  // the move, the text then, what of it is typed, how many Backspaces]
  for (const [before, after, now, gives] of [
    ["'com", '', "'REM com ", 'REM com '], ['com', '', 'comet ', 'comet '], ['com', '', 'come', 'e'], ['com', '', 'com ', ' '],
    ['com', 'e', 'comet ', 't '], ['com', 'e', 'com', '<'], ['com', 'e', 'co', '<'], ['com', ' x', 'cat x', ''], ['com', ' x', 'cat y', '<<cat y'],
    ['com', '', 'co', '<'], ['com', '', '', ''], ['com', '', 'c', ''],
  ]) {
    const r = rig(), put = (t) => r.edit('insertCompositionText', t, () => kb.PAD + t, true);
    put(before);
    r.editor.moved();
    r.give();
    if (after)
      put(before + after);
    r.give();
    put(now);
    check('composed ' + before + ', a move' + (after && ', then ' + after) + ', then the text ' + now, r.give(), gives);
  }
  const r = rig();
  r.edit('insertCompositionText', 'com', (v) => v + 'com', true);
  r.editor.moved();
  r.give();
  r.area.send('compositionstart', { data: '' });
  r.edit('insertCompositionText', 'end', (v) => v + 'end', true);
  check('a new composition is a new word', r.give(), 'end');
  r.area.send('compositionend', { data: 'end' });
  r.editor.moved();
  r.type('teh');
  r.editor.moved();
  r.give();
  // a keyboard that did not notice takes back what it thinks is there, and writes the word
  r.edit('deleteContentBackward', null, (v) => v.slice(0, -3));
  r.edit('insertText', 'the ', (v) => v + 'the ');
  check('a word replaced in two edits deletes nothing either', r.give(), 'the ');
}
{
  const r = rig();
  r.editor.away = () => true;
  r.edit('insertCompositionText', 's', (v) => v + 's', true);
  r.edit('insertCompositionText', 'save ', (v) => v.slice(0, -1) + 'Save ', true);
  check('a letter without a text cursor, as in a menu, is not taken back', r.give(), 'sSave ');
}
{
  // a held Backspace of some keyboards takes a word at a time after a while
  const r = rig();
  r.del();
  r.pass(100);
  r.edit('deleteWordBackward', null, (v) => v.slice(0, -5));
  r.pass(100);
  r.edit('deleteWordBackward', null, (v) => v.slice(0, -5));
  check('a held Backspace goes on where nothing was typed', r.give(), '<<<');
  r.edit('deleteWordBackward', null, (v) => v.slice(0, -5));
  check('a later deletion of several is not one', r.give(), '');
}
{
  const r = rig();
  r.edit('insertText', 'hello ', (v) => v + 'hello ');
  r.edit('insertText', '. ', (v) => v.slice(0, -1) + '. ');
  check('a full stop after a word and the space the keyboard put behind it', r.give(), 'hello <. ');
  r.type('x ');
  r.edit('insertText', '. ', (v) => v.slice(0, -1) + '. ');
  check('two spaces typed', r.give(), 'x <  ');
  r.edit('insertText', 'hello ', (v) => v + 'hello ');
  r.del();
  r.edit('insertText', '. ', (v) => v + '. ');
  check('the full stop in two edits', r.give(), 'hello <. ');
}
{
  // what was deleted before a move has no part in what comes after it
  const r = rig();
  r.type('x ');
  r.del();
  r.editor.moved();
  r.edit('insertText', '. ', (v) => v + '. ');
  check('a full stop after a move is not one of two spaces', r.give(), 'x <. ');
  r.type(' ');
  r.editor.moved();
  r.del();
  r.editor.moved();
  r.edit('deleteWordBackward', null, (v) => v.slice(0, -5));
  check('nor is a word deleted after a move a held Backspace', r.give(), ' <');
}
{
  // a program that was not typed to for long gets no more at once than any other
  const r = rig();
  r.pass(60000);
  r.type('x'.repeat(100));
  r.poll();
  check('ten keys at once after a long time', r.at.filter(([, , v]) => v).length, 10);
  r.pass(10 * 35 + 20);
  check('then one in 35 ms', r.at.filter(([, , v]) => v).length, 20);
}
{
  // a finger's press and its release are apart as the program gets them, and what comes behind waits
  const clock = new Clock(), pace = new kb.Pace(clock), got = [];
  const queue = [{ finger: true }, 'press', { finger: true }, 'release', { finger: true }, 'press', { finger: true }, 'release', 'key'];
  clock.advance(500);
  for (let t = 0; t <= 200; t += 10, clock.advance(10))
    while (!pace.waits(queue) && queue.length)
      got.push(queue.shift() + ' ' + t);
  check('two short taps', got, ['press 0', 'release 60', 'press 120', 'release 180', 'key 180']);
}
{
  const r = rig();
  r.edit('insertCompositionText', 'teh', (v) => v + 'teh', true);
  r.area.send('blur');
  check('without the focus the element is filled anew', [r.area.value === kb.PAD, r.editor.composing], [true, false]);
  r.give();
  r.type('x');
  check('and what comes then is only that', r.give(), 'x');
  r.type('ab');
  r.area.setSelectionRange(3, 3);
  r.editor.pin();
  check('the cursor of the element stays behind the text', [r.area.selectionStart, r.area.selectionEnd], [r.area.value.length, r.area.value.length]);
  r.editor.composing = true;
  r.area.setSelectionRange(3, 3);
  r.editor.pin();
  check('but where the keyboard has it while it composes', r.area.selectionStart, 3);
}
{
  // everything that comes while a long text goes out waits for its turn, and nothing of it is hurried
  const text = 'abcdefghij'.repeat(10);
  for (const [what, act, gives] of [
    ['Shift of the bar', (r) => { r.typist.modifier('ShiftLeft'); r.type('b'); }, 'B'],
    ['a key of a real keyboard', (r) => r.key('ArrowLeft', 'ArrowLeft'), '[Left]'],
    ['the loss of the focus', (r) => { r.typist.release(); r.area.send('blur'); }, ''],
    ['the loss of the focus with Ctrl held', (r) => { r.typist.modifier('ControlLeft'); r.typist.release(); }, ''],
    ['a chord', (r) => r.typist.press(['ControlLeft', 'KeyA']), 'C-a'],
  ]) {
    const r = rig();
    r.edit('insertText', text, (v) => v + text);
    r.pass(100);
    act(r);
    check('a long text, then ' + what, r.give(), text + gives);
    const presses = r.at.filter(([, u, v]) => v && u < 0xE0).map(([t]) => t);
    check('at its pace', presses.every((t, i) => i < 12 || t - presses[i - 12] >= 60), true);
    check('with no key left down', [r.down(), r.queue.length], [0, 0]);
  }
}
{
  const r = rig();
  r.edit('insertCompositionText', 'nam', (v) => v + 'nam', true);
  r.edit('deleteCompositionText', null, (v) => v.slice(0, -3));
  r.edit('insertFromComposition', 'name', (v) => v + 'name');
  check('Safari puts a composed word in by taking it out first', r.give(), 'name');
}
{
  const r = rig(), paste = () => r.area.send('paste', { clipboardData: { getData: () => 'CLS\n' } });
  check('a paste by the menu of the phone is not for the page', paste().stopped, true);
  check('it is typed', r.give(), 'CLS\n');
  r.pasting = true;
  check('a paste by a key is for the page', paste().stopped, false);
  check('and is not typed', r.give(), '');
}

// --- key events with a name -------------------------------------------------
{
  const r = rig();
  check('a real key goes the usual way', r.key('a', 'KeyA'), false);
  check('and is one character', r.give(), 'a');
  r.key('b', 'KeyB');
  r.type('b');
  check('its text, written all the same, is not typed again', r.give(), 'b');
  r.key('b', 'KeyB');
  r.pass(200);
  r.type('b');
  check('the same letter typed later is', r.give(), 'bb');
  r.key('A', 'KeyA');
  check('a capital from a screen keyboard that says no Shift', r.give(), 'A');
  r.key('"', 'Quote');
  check('a quote from one', r.give(), '"');
  r.key('q', '');
  check('a character without a code', r.give(), 'q');
  r.key('&', 'Digit1');
  check('a real key goes by its place, whatever the layout', r.give(), '1');
  r.key('Dead', 'Quote');
  check('also when it is a dead key', r.give(), "'");
  r.key('Enter', 'Enter');
  r.edit('insertLineBreak', null, (v) => v + '\n');
  check('Enter, done by the keyboard all the same, is one', r.give(), '\n');
  r.type('a');
  r.key('Backspace', 'Backspace');
  r.del();
  check('so is Backspace', r.give(), 'a<');
}

// --- the bar's modifiers ----------------------------------------------------
{
  const r = rig(), mod = (code, again = false) => r.typist.modifier(code, again);
  mod('ControlLeft');
  r.type('sa');
  check('a modifier holds for one key', r.give(), 'C-sa');
  mod('ControlLeft');
  mod('ControlLeft', true);
  r.type('ab');
  check('a double tap locks it', r.give(), 'C-aC-b[down]');
  mod('ControlLeft');
  r.type('c');
  check('a tap unlocks it', r.give(), 'c');
  mod('AltLeft');
  mod('ControlLeft');
  r.type('x');
  check('two for one key', r.give(), 'C-A-x');
  mod('ShiftLeft');
  r.typist.press(['ArrowLeft']);
  check('Shift with an arrow', r.give(), '[S-Left]');
  mod('ShiftLeft');
  r.type('a1');
  check('Shift with a letter', r.give(), 'A1');
  mod('AltLeft');
  mod('AltLeft');
  check('a second, slow tap takes it back', [r.typist.mods.size, r.give()], [0, '']);
  mod('ControlLeft');
  mod('ControlLeft', true);
  r.typist.release();
  check('all are let go', [r.typist.mods.size, r.give()], [0, '']);
  mod('ControlLeft');
  r.key('s', 'KeyS');
  check('with a key of a real keyboard', r.give(), 'C-s');
  mod('ControlLeft');
  check('Shift of a real keyboard goes the usual way', r.key('Shift', 'ShiftLeft', { shiftKey: undefined, ctrlKey: undefined, altKey: undefined }), false);
  check('and does not use it up', [...r.typist.mods.keys()], ['ControlLeft']);
  r.type('s');
  check('which the next key does', r.give(), 'C-s');
}
{
  const r = rig();
  r.type('j');
  r.pass(50);
  check('a typed key is down for a while', r.down(), 1);
  r.pass(20);
  check('and then up', r.down(), 0);
}

// --- the layout --------------------------------------------------------------
// the part of a stage that can be seen, when the page has a strip above it or beside it
{
  const seen = (stage, view) => {
    globalThis.window = { visualViewport: { offsetLeft: 0, offsetTop: 0, scale: 1, ...view } };
    const [left, top, width, height] = stage;
    const { x, y, w, h } = kb.KeyboardControls.prototype.box.call({ stage: { clientWidth: width, clientHeight: height, getBoundingClientRect: () => ({ left, top }) } });
    delete globalThis.window;
    return [x, y, w, h].join();
  };
  check('all of a page', seen([0, 0, 390, 844], { width: 390, height: 844 }), '0,0,390,844');
  check('above a phone\'s keyboard', seen([0, 0, 390, 844], { width: 390, height: 504 }), '0,0,390,504');
  check('below a strip', seen([0, 40, 390, 804], { width: 390, height: 844 }), '0,0,390,804');
  check('below a strip and above the keyboard', seen([0, 40, 390, 804], { width: 390, height: 504 }), '0,0,390,464');
  check('the page moved up by the keyboard', seen([0, 40, 390, 804], { width: 390, height: 504, offsetTop: 100 }), '0,60,390,504');
  check('beside a strip', seen([0, 0, 724, 390], { width: 844, height: 190 }), '0,0,724,190');
}
for (const [w, spare, count] of [[390, 220, 24], [390, 0, 27], [360, 180, 27], [320, 100, 27], [320, 340, 24], [844, -300, 24], [844, -300, 27], [200, 0, 27]]) {
  const L = kb.barLayout(w, spare, count), what = 'a bar ' + w + ' wide, ' + spare + ' spare, ' + count + ' keys: ';
  check(what + 'every key is on a page', L.pages * L.each >= count, true);
  check(what + 'no more than its cells', kb.FIXED.length + Math.min(count, L.each) + (L.pages > 1 ? 1 : 0) <= L.cols * L.rows, true);
  check(what + 'cells for a finger', w / L.cols >= 40, true);
}
// a program's own keys and with the IDE's three more
check('phones upright show all keys at once', [430, 412, 390, 375, 360].flatMap((w) => [24, 27].map((n) => kb.barLayout(w, 220, n).pages)).join(), Array(10).fill(1).join());
check('the narrowest ones those of a program, and two pages in the IDE', [24, 27].map((n) => kb.barLayout(320, 220, n).pages).join(), '1,2');
check('on its side the bar is one row', kb.barLayout(844, -300, 27).rows, 1);
check('cells stay wide where narrower ones save no page', kb.barLayout(390, 220, 24).cols, 8);
// Esc beside, above or below Enter, or at a corner of it, would be hit for it: in a program's bar and with the IDE's
// three actions, on any page and at any width
{
  const touching = [];
  for (let w = 160; w <= 932; w++)
    for (const spare of [-300, 60, 100, 140, 220])
      for (const more of [0, 3]) {
        const ids = [...Array(more).fill(''), ...kb.KEYS.map((k) => k.id)], L = kb.barLayout(w, spare, ids.length);
        const at = (id) => { const i = ids.indexOf(id), n = kb.FIXED.length + i % L.each; return [Math.floor(i / L.each), n % L.cols, Math.floor(n / L.cols)]; };
        const [a, b] = [at('Enter'), at('Esc')];
        if (a[0] === b[0] && Math.abs(a[1] - b[1]) < 2 && Math.abs(a[2] - b[2]) < 2)
          touching.push([w, spare, more]);
      }
  check('Esc never touches Enter', touching.slice(0, 3), []);
}
{
  const g = { x: 0, y: 0, w: 844, h: 160 }, k = 844 / 640;
  const at = (row, pan = [0, 0]) => kb.viewLayout(g, 640, 400, k, pan, [8, row * 16, 8, 16]);
  for (let row = 0; row < 25; row++) {
    const v = at(row), top = v.y + row * 16 * k;
    check('the cursor in row ' + (row + 1) + ' is in view', top >= -0.01 && top + 16 * k <= 160.01, true);
    check('with no edge of the screen in the box', v.y <= 0.01 && v.y + v.h >= 159.99, true);
  }
  const mid = [0, -100];
  check('a cursor in view moves nothing', at(9, mid).pan, mid);
  const small = kb.viewLayout({ x: 10, y: 20, w: 300, h: 300 }, 100, 50, 2, [-40, -40], null);
  check('a screen that fits is in the middle', [small.x, small.y], [60, 120]);
}

// --- capitals, for a program that wants Caps Lock on ---------------------------
for (const [caps, want] of [[false, ['ShiftLeft KeyA', 'ShiftLeft KeyB', 'Digit1', 'Space']], [true, ['KeyA', 'KeyB', 'Digit1', 'Space']]]) {
  let codes = [];
  const t = new kb.Typist((e) => e.type === 'keydown' && codes.push(e.code), { caps: () => caps, capitals: true });
  const got = [...'aB1 '].map((c) => { codes = []; t.type(c); return codes.join(' '); });
  check('small and capital letters in capitals, Caps Lock ' + (caps ? 'on' : 'off'), got, want);
  // a keyboard that is asked for capitals gives C for the key C
  for (const held of [['ControlLeft'], ['AltLeft'], ['ShiftLeft', 'ControlLeft'], ['ShiftLeft']])
    for (const c of ['c', 'C']) {
      codes = [];
      for (const code of held)
        t.modifier(code, false);
      t.type(c + c);
      check(`${held.join(' and ')} held for the first of ${c + c}, Caps Lock ${caps ? 'on' : 'off'}`, codes, [...held, 'KeyC', ...(caps ? [] : ['ShiftLeft']), 'KeyC']);
    }
  codes = [];
  t.modifier('ControlLeft', false);
  t.modifier('ControlLeft', true);
  t.type('Cc');
  check('a locked Ctrl, Caps Lock ' + (caps ? 'on' : 'off'), codes, ['ControlLeft', 'KeyC', 'KeyC']);
}

// --- which controls a config gives -------------------------------------------
const use = (spec) => {
  try {
    const c = kb.controls(spec, known);
    return [c.own === 'pad' ? 'pad' : c.own ? 'keys' : '', (c.keyboard ? 'keyboard' : '') + (c.capitals ? ' in capitals' : ''), c.actions.length];
  } catch {
    return 'refused';
  }
};
const fire = { dpad: true, buttons: [{ label: 'Fire', code: 'Space' }] }, runs = { label: 'Run', keys: ['F5'] };
check('no setting', use(undefined), ['', 'keyboard', 0]);
check('"keyboard"', use('keyboard'), ['', 'keyboard', 0]);
check('"pad"', use('pad'), ['pad', '', 0]);
check('on-screen keys', use(fire), ['keys', '', 0]);
check('a pad and the keyboard', use({ pad: true, keyboard: true }), ['pad', 'keyboard', 0]);
check('on-screen keys and the keyboard', use({ ...fire, keyboard: true }), ['keys', 'keyboard', 0]);
check('actions', use({ keyboard: { actions: [runs] } }), ['', 'keyboard', 1]);
check('capitals', use({ keyboard: { capitals: true } }), ['', 'keyboard in capitals', 0]);
check('actions and capitals', use({ keyboard: { actions: [runs], capitals: true } }), ['', 'keyboard in capitals', 1]);
for (const spec of ['stick', {}, [], 1, true, { pad: false }, { pad: true, ...fire }, { ...fire, keyboard: false }, { keyboard: {} }, { keyboard: false },
  { ...fire, keyboard: { actions: [runs] } }, { keyboard: { actions: [{ label: 'Run' }] } }, { keyboard: { actions: [runs, runs] } },
  { keyboard: { actions: [{ label: 'Esc', keys: ['F5'] }] } }, { keyboard: { actions: [{ label: 'Run', keys: ['F55'] }] } },
  { keyboard: { actions: [{ label: 'Run', keys: [] }] } }, { keyboard: { capitals: false } }, { keyboard: { capitals: true, small: true } }, { buttons: [] }])
  check('refused: ' + JSON.stringify(spec), use(spec), 'refused');
// Every published app and what a touch screen gives it. An app without a setting gets the keyboard: a new
// entry is added here with what was chosen for it.
check('the apps of the gallery', Object.fromEntries(manifest.apps.map((a) => [a.name, use(a.touch).slice(0, 2).join('')])),
  { sss: 'pad', deepcable: 'keys', artillery: 'keys', qtrek: 'keys', 'mars-rescue': 'keys', revolution: 'keyboard in capitals', ide: 'keyboard' });

console.log('browser-keyboard-test: ' + (checks - failures) + ' of ' + checks + ' checks passed');
process.exit(failures ? 1 : 0);
