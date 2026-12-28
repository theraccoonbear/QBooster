// The browser backend's phone keyboard (docs/adr/1779-*.md): on a touch device,
// a program without touch controls of its own is typed to through the browser's
// own on-screen keyboard, with a bar of the keys such a keyboard does not have.
//
// The text comes from edits, not from key events: a phone's input methods hide
// and merge those (#275). A focused, invisible textarea takes what the keyboard
// writes; after each input event its text is compared with the text before.
// What went is Backspace, what came the keys of a US keyboard that give it. So
// plain typing, a composition that grows, a swiped word and a word replaced by
// autocorrect are one case. A keydown that names its key is taken as that key,
// and is cancelled, so that it writes nothing.
//
// Keys go out as { type, code, repeat }, what keys.js's State.event takes from
// a keyboard's own events.
//
// Loaded by the page's program (--pre-js), after keys.js and touch.js, and by
// node for scripts/browser-keyboard-test.mjs.
var qbrtKeyboard = ((touch, keys) => {
  // the US keyboard: character -> [KeyboardEvent.code, with Shift]
  const US = new Map([[' ', ['Space', false]], ['\n', ['Enter', false]], ['\t', ['Tab', false]]]);
  for (let i = 0; i < 26; i++) {
    const c = String.fromCharCode(97 + i), code = 'Key' + c.toUpperCase();
    US.set(c, [code, false]);
    US.set(c.toUpperCase(), [code, true]);
  }
  [...'1234567890'].forEach((c, i) => {
    US.set(c, ['Digit' + c, false]);
    US.set('!@#$%^&*()'[i], ['Digit' + c, true]);
  });
  ['Minus', 'Equal', 'BracketLeft', 'BracketRight', 'Backslash', 'Semicolon', 'Quote', 'Comma', 'Period', 'Slash', 'Backquote']
    .forEach((code, i) => {
      US.set('-=[]\\;\',./`'[i], [code, false]);
      US.set('_+{}|:"<>?~'[i], [code, true]);
    });

  // what a phone's "smart" punctuation makes of plain characters
  const SMART = { '\u{201C}': '"', '\u{201D}': '"', '\u{201E}': '"', '\u{2018}': "'", '\u{2019}': "'", '\u{201A}': "'",
                  '\u{2013}': '-', '\u{2014}': '--', '\u{2026}': '...', '\u{A0}': ' ', '\u{202F}': ' ', '\r': '' };
  const plain = (text) => [...text].map((c) => SMART[c] ?? c).join('');
  // the characters of a text that keys give
  const typed = (text) => [...plain(text)].filter((c) => US.has(c));

  const real = { after: (ms, fn) => setTimeout(fn, ms), every: (ms, fn) => setInterval(fn, ms),
                 cancel: (h) => { clearTimeout(h); clearInterval(h); }, now: () => performance.now() };
  // A key typed as text is down this long, unless the next one comes first: a
  // phone's keyboard does not say how long, and a program that polls _KEYDOWN
  // must see it.
  const HOLD = 60;
  // INKEY$ keeps 15 characters that the program has not read. A longer text (a
  // swiped word, a paste, lines a keyboard puts in) goes out at this pace, in
  // milliseconds for one key, after so many at once.
  const PACE = 35, BURST = 10;

  // Key presses out of characters and the bar, with the bar's modifiers: off,
  // 'next' (held until the next key is up) or 'locked'.
  class Typist {
    constructor(emit, { caps = () => false, clock = real, onchange = () => {} } = {}) {
      Object.assign(this, { emit, caps, clock, onchange });
      this.mods = new Map();
      this.down = null;     // { codes, timer } of the press not released yet
      this.queue = [];      // the codes of the presses that wait for their turn
      this.waiting = null;
      this.room = BURST;
      this.at = clock.now();
    }

    // everything typed so far is out, before a key that comes another way
    finish() {
      for (const codes of this.queue.splice(0))
        this.strike(codes);
      this.flush();
    }

    // the last press ends, and with it the modifiers held for one key
    flush() {
      if (!this.down)
        return;
      const { codes, timer } = this.down;
      this.down = null;
      this.clock.cancel(timer);
      for (const code of [...codes].reverse())
        this.emit({ type: 'keyup', code, repeat: false });
      this.used();
    }

    used() {
      for (const [code, state] of [...this.mods])
        if (state === 'next')
          this.lift(code);
    }

    lift(code) {
      this.mods.delete(code);
      this.emit({ type: 'keyup', code, repeat: false });
      this.onchange();
    }

    press(codes) {
      this.queue.push(codes);
      this.turn();
    }

    turn() {
      const now = this.clock.now();
      this.room = Math.min(BURST, this.room + (now - this.at) / PACE);
      this.at = now;
      for (; this.queue.length && this.room >= 1; this.room--)
        this.strike(this.queue.shift());
      if (this.queue.length && this.waiting === null)
        this.waiting = this.clock.after(PACE, () => {
          this.waiting = null;
          this.turn();
        });
    }

    strike(codes) {
      this.flush();
      codes = codes.filter((code) => !this.mods.has(code));
      for (const code of codes)
        this.emit({ type: 'keydown', code, repeat: false });
      this.down = { codes, timer: this.clock.after(HOLD, () => this.flush()) };
    }

    // a tap on a modifier of the bar; again: one soon after the last
    modifier(code, again) {
      this.finish();
      const state = this.mods.get(code);
      if (state === undefined) {
        this.emit({ type: 'keydown', code, repeat: false });
        this.mods.set(code, 'next');
      } else if (state === 'next' && again) {
        this.mods.set(code, 'locked');
      } else {
        this.lift(code);
      }
      this.onchange();
    }

    // the characters as key presses; returns those that no key gives
    type(text) {
      const none = [];
      for (const c of plain(text)) {
        const key = US.get(c);
        if (!key) {
          none.push(c);
          continue;
        }
        const shift = /[A-Za-z]/.test(c) ? key[1] !== this.caps() : key[1];
        this.press(shift ? ['ShiftLeft', key[0]] : [key[0]]);
      }
      return none;
    }

    release() {
      this.finish();
      for (const code of [...this.mods.keys()])
        this.lift(code);
    }
  }

  // What stands before the text in the textarea, for Backspace to delete: with
  // nothing there, Android's keyboard gives no edit for it. Line ends, which are
  // no part of a word that a keyboard could correct.
  const PAD = '\n'.repeat(48);
  const LONG = 400;

  // One edit, from the text seen to the text now. The first fixed characters
  // are none the program's cursor stands behind: the pad, and what was typed
  // before a key that moved the cursor. back is how many Backspaces, add the
  // text after them. An edit that only deletes fixed characters is one Backspace.
  function edit(seen, fixed, now) {
    let same = 0;
    while (same < seen.length && same < now.length && seen[same] === now[same])
      same++;
    const from = Math.max(same, fixed);
    const cut = seen.slice(from), add = now.slice(from);
    if (!cut && !add && now.length < seen.length)
      return { back: 1, cut, add, fixed: now.length };
    return { back: typed(cut).length, cut, add, fixed: Math.min(fixed, now.length) };
  }

  // The textarea: its edits and its key events, for a Typist.
  class Editor {
    // pasting(): the paste event under way is a key's, which the program answers;
    // none(characters): no key gives these
    constructor(el, typist, { pasting = () => false, none = () => {}, clock = real } = {}) {
      Object.assign(this, { el, typist, pasting, none, clock });
      this.composing = false;
      this.taken = new Set();       // keys whose keyup is not for the page
      this.expect = null;           // { text, until }: a cancelled key's own text
      this.lost = { text: '', at: -Infinity };
      this.fill();
      const on = (type, fn) => el.addEventListener(type, fn);
      on('keydown', (e) => this.keydown(e));
      on('keyup', (e) => this.keyup(e));
      on('compositionstart', () => { this.composing = true; });
      on('compositionend', () => {
        this.composing = false;
        this.read();
      });
      on('input', (e) => {
        // an end of composition can be missing: this flag is the one to go by
        this.composing = !!e.isComposing;
        // Safari takes a composition out before it puts the final text in
        if (e.inputType !== 'deleteCompositionText')
          this.read();
      });
      on('paste', (e) => {
        e.preventDefault();
        if (this.pasting())
          return;
        e.stopPropagation();
        this.write(e.clipboardData ? e.clipboardData.getData('text/plain') : '');
      });
      on('blur', () => {
        this.composing = false;
        this.fill();
      });
    }

    fill() {
      this.el.value = this.seen = PAD;
      this.fixed = PAD.length;
      this.el.setSelectionRange(PAD.length, PAD.length);
    }

    // The program's cursor is no longer behind the text: what is there stays
    // out of it. Not cleared while the keyboard composes, which would cut it short.
    moved() {
      this.fixed = this.seen.length;
      if (!this.composing)
        this.fill();
    }

    write(text) {
      const none = this.typist.type(text);
      if (none.length)
        this.none(none);
    }

    read() {
      const now = this.el.value;
      if (now === this.seen)
        return;
      const e = edit(this.seen, this.fixed, now), time = this.clock.now();
      const modified = this.typist.mods.size > 0;
      this.seen = now;
      this.fixed = e.fixed;
      if (this.expect && time < this.expect.until && !e.back && e.add === this.expect.text) {
        // a keyboard can write a key's text although its keydown was cancelled
        this.expect = null;
        this.moved();
        return;
      }
      for (let i = 0; i < e.back; i++)
        this.typist.press(['Backspace']);
      // two spaces that the keyboard makes a full stop, in one edit or in two
      const space = e.cut || (time - this.lost.at < 150 ? this.lost.text : '');
      this.write(e.add === '. ' && space === ' ' ? '  ' : e.add);
      this.lost = { text: e.cut, at: time };
      if (modified || e.add.includes('\n'))
        this.moved();
      else if (!this.composing && (this.fixed < PAD.length / 4 || now.length > LONG))
        this.fill();
    }

    keydown(e) {
      const id = e.code || e.key;
      this.expect = null;
      this.taken.delete(id);
      if (e.isComposing || e.keyCode === 229 || e.key === 'Unidentified' || e.key === 'Process') {
        // the keyboard's own: its text, if it has any, comes as an edit
        e.stopPropagation();
        this.taken.add(id);
        return;
      }
      const known = keys.usage(e.code) !== 0;
      const code = known ? e.code : keys.usage(e.key) ? e.key : '';
      const char = [...e.key].length === 1 && !e.ctrlKey && !e.altKey && !e.metaKey ? e.key : '';
      const caps = !!(e.getModifierState && e.getModifierState('CapsLock'));
      const us = US.get(char);
      // of a keyboard on the screen: no code, or a character of Shift without it
      const soft = char && (!known || us && us[1] && us[0] === e.code && !e.shiftKey && !(caps && /[A-Z]/.test(char)));
      if (soft && !typed(char).length) {
        e.stopPropagation();
        return;
      }
      if (char)
        this.expect = { text: char, until: this.clock.now() + 100 };
      if (soft || code && (!known || this.typist.mods.size)) {
        e.preventDefault();
        e.stopPropagation();
        this.taken.add(id);
        if (soft)
          this.typist.type(char);
        else
          this.typist.press([code]);
      } else {
        // a key of a real keyboard goes the way of every page (browser.js)
        this.typist.finish();
      }
      this.moved();
    }

    keyup(e) {
      if (this.taken.delete(e.code || e.key) || !keys.usage(e.code))
        e.stopPropagation();
    }

    // the keyboard moved its own cursor, or a finger did: back behind the text
    pin() {
      const n = this.el.value.length;
      if (!this.composing && (this.el.selectionStart !== n || this.el.selectionEnd !== n))
        this.el.setSelectionRange(n, n);
    }
  }

  // --- the bar ----------------------------------------------------------------

  const key = (id, label, code, title) => ({ id, label, codes: [code], title: title || label });
  const mod = (id, code) => ({ id, label: id, mod: code, title: id });
  const FIXED = [
    { id: 'hide', label: '\u{D7}', title: 'Hide the keys' }, { id: 'type', label: 'abc', title: 'Keyboard' },
    mod('Ctrl', 'ControlLeft'), mod('Alt', 'AltLeft'), mod('Shift', 'ShiftLeft'),
    { id: 'zoom', label: 'Zoom', title: 'Zoom' },
  ];
  const KEYS = [
    key('Esc', 'Esc', 'Escape', 'Escape'), key('Tab', 'Tab', 'Tab'),
    key('Left', '\u{2190}', 'ArrowLeft', 'Left'), key('Up', '\u{2191}', 'ArrowUp', 'Up'),
    key('Down', '\u{2193}', 'ArrowDown', 'Down'), key('Right', '\u{2192}', 'ArrowRight', 'Right'),
    key('Del', 'Del', 'Delete', 'Delete'), key('Home', 'Home', 'Home'), key('End', 'End', 'End'),
    key('PgUp', 'PgUp', 'PageUp', 'Page up'), key('PgDn', 'PgDn', 'PageDown', 'Page down'),
    ...Array.from({ length: 12 }, (_, i) => key('F' + (i + 1), 'F' + (i + 1), 'F' + (i + 1))),
  ];
  const MORE = { id: 'more', label: '\u{2026}', title: 'More keys' };
  const CELL = 44, STRIP = 44, COLUMN = 52;
  const ZOOMS = [1, 1.5, 2, 3];

  // The rows and pages of a bar as wide as w for count keys beside the fixed
  // ones, where the screen would leave the height spare
  function barLayout(w, spare, count) {
    const cols = Math.max(5, Math.floor(w / CELL)), fixed = FIXED.length;
    const least = cols > 10 ? 1 : 2;
    const most = Math.max(least, Math.min(4, Math.floor(spare / CELL)));
    if (fixed + count <= cols * most)
      return { cols, rows: Math.max(least, Math.ceil((fixed + count) / cols)), pages: 1, each: count };
    const each = cols * most - fixed - 1;
    return { cols, rows: most, pages: Math.ceil(count / each), each };
  }

  // Where the screen goes: size and place of sw by sh pixels, k times as large,
  // in the box g. A side that fits is centred, of a longer one a part is shown,
  // from pan. cursor, a box in screen pixels, is brought into that part.
  function viewLayout(g, sw, sh, k, pan, cursor) {
    const out = [];
    for (const [at, room, size, c, len, margin] of [[g.x, g.w, sw * k, 0, 2, 2], [g.y, g.h, sh * k, 1, 3, 1]]) {
      let p = pan[c];
      if (size <= room + 0.01) {
        p = (room - size) / 2;
      } else {
        if (cursor) {
          const more = margin * cursor[len] * k;
          p = Math.max(p, more - cursor[c] * k);
          p = Math.min(p, room - more - (cursor[c] + cursor[len]) * k);
        }
        p = Math.min(0, Math.max(room - size, p));
      }
      out.push([at + p, size, p]);
    }
    const [[x, w, px], [y, h, py]] = out;
    return { x, y, w, h, pan: [px, py] };
  }

  const CSS = `
.qbrt-keys { position: absolute; inset: 0; pointer-events: none; -webkit-user-select: none; user-select: none; -webkit-touch-callout: none; }
.qbrt-keys > textarea { position: absolute; width: 2px; height: 20px; padding: 0; margin: 0; border: 0; resize: none; overflow: hidden;
  opacity: 0; font-size: 16px; }
.qbrt-keys > div { position: absolute; box-sizing: border-box; touch-action: none; }
.qbrt-keys .qbrt-bar { background: #222; pointer-events: auto; }
.qbrt-keys [data-control] { pointer-events: auto; touch-action: none; display: flex; align-items: center; justify-content: center;
  border: 1px solid #555; border-radius: 6px; background: #3a3a3a; color: #eee; font: 14px sans-serif; box-sizing: border-box;
  position: absolute; cursor: pointer; }
.qbrt-keys [data-control].qbrt-on { background: #777; }
.qbrt-keys [data-control].qbrt-lock { background: #ddd; color: #111; }
.qbrt-keys .qbrt-none { background: #611; color: #fff; font: 13px sans-serif; padding: 4px 8px; }
.qbrt-keys [hidden] { display: none; }
`;

  // The keyboard on a stage, with the interface of touch.js's Controls (start,
  // enable, layout, release, rects). closed: a button only; bar: the keys above
  // without the phone's keyboard; open: both.
  class KeyboardControls extends touch.Controls {
    // host: emit(e), caps(), pasting(), letGo() (the mouse button a finger
    // holds), place() (lays the stage out); own: other controls that this
    // stands beside, shown while it is closed
    constructor(stage, canvas, host, actions, own, onEnable) {
      super(stage, null, onEnable);
      Object.assign(this, { canvas, host, own });
      this.typist = new Typist(host.emit, { caps: host.caps, onchange: () => this.show() });
      this.keypad = new touch.KeyPad(host.emit);
      this.keys = actions.map((a) => ({ id: a.label, label: a.label, codes: a.keys, chord: true, title: a.label })).concat(KEYS);
      this.state = 'closed';
      this.page = 0;
      this.zoom = 1;
      this.pan = [0, 0];
      this.cursor = null;
      this.follow = null;       // the cursor, until the screen is placed for it
      this.text = false;        // the program has shown a text cursor
      this.seenBox = null;
      this.fingers = new Map();
      this.pinch = null;
      this.tapped = { id: '', at: 0 };
    }

    build() {
      const style = document.createElement('style');
      style.textContent = CSS;
      document.head.appendChild(style);
      this.stage.style.overflow = 'hidden';
      const root = this.root = document.createElement('div');
      root.className = 'qbrt-keys';
      const area = this.area = document.createElement('textarea');
      for (const [name, value] of Object.entries({ autocapitalize: 'off', autocorrect: 'off', autocomplete: 'off', spellcheck: 'false',
        writingsuggestions: 'false', inputmode: 'text', tabindex: '-1', 'aria-label': 'Keyboard input for the program' }))
        area.setAttribute(name, value);
      this.bar = document.createElement('div');
      this.bar.className = 'qbrt-bar';
      this.bar.hidden = true;
      this.none = document.createElement('div');
      this.none.className = 'qbrt-none';
      this.none.setAttribute('role', 'status');
      this.none.hidden = true;
      this.el = {};
      const add = (parent, k) => {
        const d = this.el[k.id] = document.createElement('div');
        d.dataset.control = k.id;
        d.textContent = k.label;
        d.setAttribute('role', 'button');
        d.setAttribute('aria-label', k.title);
        parent.appendChild(d);
      };
      add(root, { id: 'open', label: 'Keyboard', title: 'Keyboard' });
      for (const k of [...FIXED, ...this.keys, MORE])
        add(this.bar, k);
      root.append(area, this.bar, this.none);
      this.stage.appendChild(root);
      if (this.own)
        this.own.enable();

      this.editor = new Editor(area, this.typist, { pasting: this.host.pasting, none: (chars) => this.say(chars) });
      root.addEventListener('pointerdown', (e) => this.down(e));
      window.addEventListener('pointerup', (e) => this.up(e));
      window.addEventListener('pointercancel', (e) => this.up(e));
      root.addEventListener('contextmenu', (e) => e.preventDefault());
      // A tap on a key leaves the focus, and with it the phone's keyboard, where
      // it is. The two buttons that open it need the click, which a browser
      // takes for the person's wish to have a keyboard.
      const opens = (e) => ['open', 'type'].includes(e.target.dataset && e.target.dataset.control);
      root.addEventListener('touchstart', (e) => opens(e) || e.preventDefault(), { passive: false });
      root.addEventListener('mousedown', (e) => e.preventDefault());
      root.addEventListener('click', (e) => opens(e) && this.toggle());

      area.addEventListener('focus', () => {
        const v = this.box();
        this.low = { w: v.w, h: v.h, top: v.h, shrunk: false, turned: -Infinity };
        this.enter('open');
      });
      area.addEventListener('blur', () => this.state === 'open' && this.enter('bar'));
      document.addEventListener('selectionchange', () => document.activeElement === area && this.editor.pin());
      window.addEventListener('resize', () => this.watch());
      if (window.visualViewport)
        for (const type of ['resize', 'scroll'])
          visualViewport.addEventListener(type, () => this.watch());
      this.gestures();
    }

    // the phone's keyboard on or off
    toggle() {
      const on = document.activeElement === this.area;
      if (on)
        this.area.blur();
      if (!on || !this.low.shrunk)
        this.open();
    }

    open() {
      this.area.focus({ preventScroll: true });
    }

    close() {
      if (!this.enabled)
        return;
      this.enter('closed');
      this.area.blur();
    }

    enter(state) {
      if (state === this.state)
        return;
      if (state === 'closed') {
        this.zoom = 1;
        this.release();
      }
      if (this.own && this.state === 'closed')
        this.own.release();
      this.state = state;
      this.follow = this.cursor;
      this.host.place();
    }

    // The part of the stage that can be seen, in the stage's pixels. A page that
    // is zoomed all the same keeps the part it had.
    box() {
      const w = this.stage.clientWidth, h = this.stage.clientHeight, vv = window.visualViewport;
      if (!vv)
        return { x: 0, y: 0, w, h };
      if (Math.abs(vv.scale - 1) > 0.01)
        return this.seenBox || { x: 0, y: 0, w, h };
      const r = this.stage.getBoundingClientRect();
      const x = Math.max(0, vv.offsetLeft - r.left), y = Math.max(0, vv.offsetTop - r.top);
      return this.seenBox = { x, y, w: Math.min(vv.width, w - x), h: Math.min(vv.height, h - y) };
    }

    // The visible area changed. While the textarea has the focus, an area that
    // shrank and grows again is the phone's keyboard put away by its own key,
    // which leaves the focus where it is. Not so for a moment after the phone was
    // turned, when the page and its keyboard find their new sizes one by one.
    watch() {
      const v = this.box(), low = this.low, now = performance.now();
      if (this.state === 'open') {
        if (v.w !== low.w)
          low.turned = now;
        if (now - low.turned < 1000)
          Object.assign(low, { w: v.w, h: v.h, top: Math.max(v.h, this.stage.clientHeight) });
        low.h = Math.min(low.h, v.h);
        low.shrunk = v.h < low.top - 100;
        if (v.h > low.h + 100) {
          this.area.blur();
          return;
        }
      }
      this.follow = this.cursor;
      this.host.place();
    }

    // lays the keys out on a stage of ow by oh; returns the box for the screen
    layout(ow, oh) {
      const v = this.box(), put = (el, x, y, w, h) =>
        Object.assign(el.style, { left: x + 'px', top: y + 'px', width: w + 'px', height: h + 'px' });
      const closed = this.state === 'closed';
      this.el.open.hidden = !closed;
      this.bar.hidden = closed;
      if (this.own)
        this.own.root.hidden = !closed;
      if (closed) {
        const open = this.el.open;
        if (this.own || ow <= oh) {
          put(open, v.x + Math.round((v.w - 120) / 2), v.y + v.h - STRIP + 2, 120, STRIP - 4);
          open.style.writingMode = '';
          return this.own ? this.own.layout(ow, oh - STRIP) : { x: v.x, y: v.y, w: v.w, h: v.h - STRIP };
        }
        put(open, v.x + v.w - COLUMN + 4, v.y + Math.round((v.h - 120) / 2), COLUMN - 8, 120);
        open.style.writingMode = 'vertical-rl';
        return { x: v.x, y: v.y, w: v.w - COLUMN, h: v.h };
      }
      const spare = v.h - v.w * this.canvas.height / this.canvas.width;
      const { cols, rows, pages, each } = barLayout(v.w, spare, this.keys.length);
      this.page %= pages;
      const now = this.keys.slice(this.page * each, (this.page + 1) * each), all = [...FIXED, ...now, ...pages > 1 ? [MORE] : []];
      const height = rows * CELL, width = v.w / cols;
      put(this.bar, v.x, v.y + v.h - height, v.w, height);
      put(this.none, v.x, v.y + v.h - height - 28, Math.min(v.w, 260), 28);
      Object.assign(this.area.style, { left: v.x + 'px', top: v.y + v.h - height + 'px' });
      for (const k of [...this.keys, MORE])
        this.el[k.id].hidden = !all.includes(k);
      all.forEach((k, i) => {
        const place = k === MORE ? cols * rows - 1 : i;
        put(this.el[k.id], Math.round(place % cols * width) + 1, Math.floor(place / cols) * CELL + 2, Math.floor(width) - 2, CELL - 4);
        this.el[k.id].style.fontSize = k.label.length > 4 ? '11px' : k.label.length > 3 ? '12px' : '14px';
      });
      return { x: v.x, y: v.y, w: v.w, h: v.h - height };
    }

    // The screen's place in the box g, for browser.js; scale: page pixels per
    // screen pixel, 0 for as large as fits. With the phone's keyboard open the
    // screen of a program with a text cursor takes the whole width.
    view(g, sw, sh, scale) {
      const fit = Math.min(g.w / sw, g.h / sh);
      const base = scale > 0 ? scale : this.state === 'open' && this.text ? g.w / sw : fit;
      const v = viewLayout(g, sw, sh, base * this.zoom, this.pan, this.follow);
      this.follow = null;
      this.pan = v.pan;
      this.placed = g;
      return v;
    }

    // the program's text cursor in screen pixels, x, y, w, h, or null
    cursorAt(box) {
      const old = this.cursor;
      if (box ? old && box.every((n, i) => n === old[i]) : !old)
        return;
      this.cursor = box;
      if (!box)
        return;
      const first = !this.text;
      this.text = true;
      this.follow = box;
      if (this.enabled && (first || this.state !== 'closed'))
        this.host.place();
    }

    down(e) {
      const id = e.target.dataset && e.target.dataset.control;
      const k = [...FIXED, ...this.keys, MORE].find((x) => x.id === id);
      if (!k || id === 'type' || this.held.has(e.pointerId))
        return;
      e.preventDefault();
      const again = this.tapped.id === id && e.timeStamp - this.tapped.at < 400;
      this.tapped = { id, at: e.timeStamp };
      if (k.mod) {
        this.typist.modifier(k.mod, again);
      } else if (k.chord) {
        this.typist.press(k.codes);
        this.editor.moved();
      } else if (k.codes) {
        this.typist.finish();
        this.held.set(e.pointerId, id);
        this.keypad.set(e.pointerId, k.codes);
        this.editor.moved();
      } else if (id === 'zoom') {
        this.zoom = ZOOMS.find((z) => z > this.zoom + 0.01) || 1;
        this.follow = this.cursor;
        this.host.place();
      } else if (id === 'more') {
        this.page++;
        this.host.place();
      } else {
        this.close();
      }
      this.show();
    }

    up(e) {
      if (!this.held.delete(e.pointerId))
        return;
      this.keypad.set(e.pointerId, []);
      this.typist.used();
      this.show();
    }

    show() {
      const held = new Set(this.held.values());
      for (const k of [...FIXED, ...this.keys]) {
        const state = k.mod && this.typist.mods.get(k.mod);
        this.el[k.id].classList.toggle('qbrt-on', held.has(k.id) || state === 'next');
        this.el[k.id].classList.toggle('qbrt-lock', state === 'locked');
      }
    }

    // characters without a key, said above the bar for a moment
    say(chars) {
      this.none.textContent = 'No key for ' + [...new Set(chars)].slice(0, 8).join(' ');
      this.none.hidden = false;
      clearTimeout(this.saying);
      this.saying = setTimeout(() => { this.none.hidden = true; }, 3000);
    }

    // Fingers on the screen, where one is the mouse (browser.js). A tap on the
    // text cursor's line also opens the keyboard; two fingers move the screen
    // and zoom it while the keys are shown, and are not the mouse.
    gestures() {
      let tap = null;
      const cv = this.canvas, f = this.fingers;
      cv.addEventListener('touchstart', (e) => {
        const t = e.changedTouches[0];
        tap = e.touches.length === 1 ? { x: t.clientX, y: t.clientY, at: e.timeStamp } : null;
      }, { passive: true });
      cv.addEventListener('touchend', (e) => {
        const t = e.changedTouches[0], c = this.cursor, was = tap;
        tap = null;
        if (!was || !c || this.state === 'open' || e.timeStamp - was.at > 500 || Math.hypot(t.clientX - was.x, t.clientY - was.y) > 10)
          return;
        const r = cv.getBoundingClientRect(), k = r.height / cv.height;
        if (Math.abs(t.clientY - r.top - (c[1] + c[3] / 2) * k) <= Math.max(16, c[3] * k / 2))
          this.open();
      });
      const middle = () => {
        const [a, b] = f.values();
        return [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, Math.max(1, Math.hypot(a[0] - b[0], a[1] - b[1]))];
      };
      const on = (type, fn) => window.addEventListener(type, (e) => {
        if (e.pointerType === 'touch' && fn(e))
          e.stopImmediatePropagation();
      }, true);
      on('pointerdown', (e) => {
        if (e.target !== cv || this.state === 'closed')
          return false;
        f.set(e.pointerId, [e.clientX, e.clientY]);
        if (f.size === 2 && !this.pinch) {
          this.host.letGo();
          this.pinch = { from: middle(), zoom: this.zoom, pan: this.pan };
        }
        return !!this.pinch;
      });
      on('pointermove', (e) => {
        if (!f.has(e.pointerId))
          return false;
        f.set(e.pointerId, [e.clientX, e.clientY]);
        if (this.pinch && f.size === 2)
          this.pinched(middle());
        return !!this.pinch;
      });
      const end = (e) => {
        const was = !!this.pinch && f.has(e.pointerId);
        f.delete(e.pointerId);
        if (!f.size)
          this.pinch = null;
        return was;
      };
      on('pointerup', end);
      on('pointercancel', end);
    }

    pinched([x, y, d]) {
      const { from, zoom, pan } = this.pinch, g = this.placed, r = this.stage.getBoundingClientRect();
      this.zoom = Math.max(1, Math.min(4, zoom * d / from[2]));
      const k = this.zoom / zoom, left = r.left + g.x, top = r.top + g.y;
      // the point of the screen under the fingers stays under them
      this.pan = [x - left - (from[0] - left - pan[0]) * k, y - top - (from[1] - top - pan[1]) * k];
      this.follow = null;
      this.host.place();
    }

    release() {
      if (!this.enabled)
        return;
      this.held.clear();
      this.keypad.releaseAll();
      this.typist.release();
      this.show();
      if (this.own)
        this.own.release();
    }

    // for tests: where each key shown is, in client coordinates
    rects() {
      const out = {};
      for (const k in this.el) {
        const r = this.el[k].getBoundingClientRect();
        if (r.width)
          out[k] = { x: r.left, y: r.top, w: r.width, h: r.height };
      }
      return out;
    }
  }

  // --- which controls a program gets --------------------------------------------
  //
  // config.js's touch, which web-build.sh --touch and the manifest give:
  //   none, or "keyboard"     the phone's keyboard: the default
  //   "pad"                   the pad (docs/adr/1071-*.md)
  //   { "dpad": ..., "buttons": [...] }  on-screen keys (docs/adr/1668-*.md)
  //   { "pad": true, "keyboard": true }, { "dpad": ..., "buttons": [...], "keyboard": true }
  //                           the same with a button for the phone's keyboard
  //   { "keyboard": { "actions": [ { "label": TEXT, "keys": [CODE, ...] }, ... ] } }
  //                           the phone's keyboard with more keys on its bar, each a press of all its codes
  // controls() gives { own: null, 'pad' or the keys' layout, keyboard, actions }, or throws.
  function controls(spec, known) {
    const wrong = (what) => { throw new Error('the touch layout: ' + what); };
    if (spec === undefined || spec === null || spec === 'keyboard')
      return { own: null, keyboard: true, actions: [] };
    if (spec === 'pad')
      return { own: 'pad', keyboard: false, actions: [] };
    if (typeof spec !== 'object' || Array.isArray(spec))
      wrong('not "pad", "keyboard" or an object');
    const { pad, keyboard, ...layout } = spec, hasKeys = Object.keys(layout).length > 0;
    if (pad !== undefined && pad !== true)
      wrong('pad must be true');
    if (pad && hasKeys)
      wrong('a pad and on-screen keys');
    const why = hasKeys && touch.checkSpec(layout, known);
    if (why)
      wrong(why);
    const own = pad ? 'pad' : hasKeys ? layout : null;
    if (own ? keyboard === undefined || keyboard === true : keyboard === true)
      return { own, keyboard: keyboard === true, actions: [] };
    if (own)
      wrong('keyboard must be true beside other controls');
    if (!keyboard || typeof keyboard !== 'object' || Object.keys(keyboard).join() !== 'actions' || !Array.isArray(keyboard.actions))
      wrong('keyboard must be true or have actions');
    const names = new Set(['open', ...[...FIXED, ...KEYS, MORE].map((k) => k.id)]);
    for (const a of keyboard.actions) {
      if (!a || Object.keys(a).sort().join() !== 'keys,label' || typeof a.label !== 'string' || !a.label.trim())
        wrong('an action needs a label and keys');
      if (names.has(a.label))
        wrong('two keys named ' + a.label);
      names.add(a.label);
      if (!Array.isArray(a.keys) || !a.keys.length || !a.keys.every((c) => typeof c === 'string' && known(c)))
        wrong('action ' + a.label + ': keys must be key codes');
    }
    return { own: null, keyboard: true, actions: keyboard.actions };
  }

  return { US, Typist, PAD, edit, Editor, FIXED, KEYS, MORE, CELL, barLayout, viewLayout, KeyboardControls, controls };
})(typeof qbrtTouch !== 'undefined' ? qbrtTouch : require('./touch.js'), typeof qbrtKeys !== 'undefined' ? qbrtKeys : require('./keys.js'));

if (typeof module !== 'undefined' && module.exports)
  module.exports = qbrtKeyboard;
