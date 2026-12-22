// The browser backend's touch controls (docs/adr/1071-*.md): an on-screen
// gamepad that the program sees as a game controller, through the platform's
// controller events (platform.h, qbrt_pad_event), like any other pad.
//
// The pad is the one SSS already knows and the libretro core's RetroPad
// reports (docs/adr/1069-*.md): "Microsoft X-Box 360 pad", vendor 045e,
// product 028e, 11 buttons and 8 axes, numbered as qb64pe numbers that pad
// under Linux's xpad driver (docs/adr/1056-*.md; SSS src/3d/input.bas,
// tests/input/pads/xbox360_xpad.txt):
//   buttons 1 A, 2 B, 3 X, 4 Y, 5 LB, 6 RB, 7 Back, 8 Start, 9 Guide, 10 LS, 11 RS
//   axes 1, 2 the left stick, 3 the left trigger, 4, 5 the right stick,
//   6 the right trigger, 7, 8 the d-pad
// On screen: the left stick (axes 1 and 2), A, B, X, Y, Back and Start. The
// rest stay at rest. An axis value is the xpad driver's raw value scaled as
// libstem scales it, in single precision as the libretro core computes it
// (scaled() in libretro.c): a stick deflection d from -1 to 1 is the raw
// value round(d * 32767) of -32768 to 32767, so a stick at rest reads
// (32768 / 65535) * 2 - 1, not 0. Like libstem, the pad reports nothing
// until a value changes.
//
// Layout: the controls take a band of the stage that the screen is not
// placed in, so they never cover the game: the side columns in landscape,
// a band at the bottom in portrait. layout() gives that split; browser.js
// places the canvas in the part left for the game.
//
// Loaded by the page's program (--pre-js), after keys.js.
var qbrtTouch = (() => {
  const NAME = 'Microsoft X-Box 360 pad', VENDOR = 0x045e, PRODUCT = 0x028e;
  const BUTTONS = 11, AXES = 8;
  const f = Math.fround;

  // libstem's scaling of an evdev value (runtime/backends/sdl2/pads.c), in
  // single precision
  const scaled = (value, min, max) => f(f(f(f(value - min) / f(max - min)) * 2) - 1);
  const stickAxis = (d) => scaled(Math.max(-32768, Math.min(32767, Math.round(d * 32767))), -32768, 32767);
  const REST = stickAxis(0);
  const rest = () => [REST, REST, scaled(0, 0, 255), REST, REST, scaled(0, 0, 255), 0, 0];

  // The face buttons and the small ones: label, button index from 0.
  const FACE = { a: ['A', 0], b: ['B', 1], x: ['X', 2], y: ['Y', 3] };
  const SMALL = { back: ['Back', 6], start: ['Start', 7] };

  const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));

  // A browser gamepad whose mapping is "standard" (W3C Gamepad, "Standard
  // Gamepad" layout) as the pad above: the same buttons and axes in the same
  // numbers (docs/adr/1056-*.md, amended by docs/adr/1498-*.md). Buttons are
  // the native ones, 0 or 1: the standard index -> the native one. The
  // triggers (standard buttons 6 and 7, analog 0 to 1) are the native axes 2
  // and 5, the raw value round(v * 255) of 0 to 255 scaled as libstem scales
  // it; the sticks the native axes 0, 1, 3, 4; the d-pad (standard buttons 12
  // up, 13 down, 14 left, 15 right) the hat axes 6 (x, left -1, right 1) and
  // 7 (y, up -1, down 1), -1, 0 or 1.
  const STANDARD_BUTTONS = [[0, 0], [1, 1], [2, 2], [3, 3], [4, 4], [5, 5], [8, 6], [9, 7], [16, 8], [10, 9], [11, 10]];
  const STANDARD_STICKS = [[0, 0], [1, 1], [2, 3], [3, 4]];
  const STANDARD_TRIGGERS = [[6, 2], [7, 5]];
  const down = (g, i) => !!(g.buttons[i] && g.buttons[i].pressed);
  const triggerAxis = (g, i) => {
    const b = g.buttons[i];
    const v = b ? (typeof b.value === 'number' ? b.value : b.pressed ? 1 : 0) : 0;
    return scaled(Math.round(clamp(v, 0, 1) * 255), 0, 255);
  };
  function fromStandard(g) {
    const buttons = new Array(BUTTONS).fill(0), axes = new Array(AXES).fill(0);
    for (const [s, n] of STANDARD_BUTTONS)
      buttons[n] = down(g, s) ? 1 : 0;
    for (const [s, n] of STANDARD_STICKS)
      axes[n] = stickAxis(clamp(+g.axes[s] || 0, -1, 1));
    for (const [s, n] of STANDARD_TRIGGERS)
      axes[n] = triggerAxis(g, s);
    axes[6] = (down(g, 15) ? 1 : 0) - (down(g, 14) ? 1 : 0);
    axes[7] = (down(g, 13) ? 1 : 0) - (down(g, 12) ? 1 : 0);
    return { buttons, axes };
  }

  // The split of a stage of ow by oh CSS pixels: game is where the screen
  // goes; the rest are the controls' boxes (x, y, w, h; a face button's box
  // is its circle's bounding square).
  function layout(ow, oh) {
    const bd = Math.round(clamp(Math.min(ow, oh) * 0.16, 44, 76));
    const gap = Math.round(bd * 0.15);
    const sw = Math.round(bd * 1.2), sh = Math.round(bd * 0.55);
    let game, left, right;
    if (ow > oh) {
      const cw = Math.min(3 * bd + 4 * gap, Math.floor(ow * 0.3));
      game = { x: cw, y: 0, w: ow - 2 * cw, h: oh };
      left = { x: 0, y: 0, w: cw, h: oh };
      right = { x: ow - cw, y: 0, w: cw, h: oh };
    } else {
      const bh = Math.min(3 * bd + sh + 5 * gap, Math.floor(oh * 0.45));
      game = { x: 0, y: 0, w: ow, h: oh - bh };
      left = { x: 0, y: oh - bh, w: Math.floor(ow / 2), h: bh };
      right = { x: Math.floor(ow / 2), y: oh - bh, w: ow - Math.floor(ow / 2), h: bh };
    }
    const top = 2 * gap + sh;
    const out = { game, bd, stickR: Math.round(bd * 0.9) };
    out.back = { x: left.x + Math.round((left.w - sw) / 2), y: left.y + gap, w: sw, h: sh };
    out.start = { x: right.x + Math.round((right.w - sw) / 2), y: right.y + gap, w: sw, h: sh };
    out.stick = { x: left.x, y: left.y + top, w: left.w, h: left.h - top };
    // the face buttons in a diamond, as on the pad: Y over A, X left of B,
    // shrunk to fit the column
    const room = Math.min(right.w, right.h - top) - gap;
    const fd = Math.max(24, Math.min(bd, Math.floor(room / 2.6)));
    const s = Math.round(fd * 0.8);
    const cx = right.x + Math.round(right.w / 2), cy = right.y + top + Math.round((right.h - top) / 2);
    const at = (dx, dy) => ({ x: cx + dx - Math.round(fd / 2), y: cy + dy - Math.round(fd / 2), w: fd, h: fd });
    out.y = at(0, -s);
    out.a = at(0, s);
    out.x = at(-s, 0);
    out.b = at(s, 0);
    return out;
  }

  // The virtual pad's state; push(event) gets the platform's controller
  // events as browser.js's pad queue holds them: [type, pad, index, value,
  // buttons, axes, vendor, product, name], type 1 added, 3 button, 4 axis.
  class Pad {
    constructor(push) {
      this.push = push;
      this.id = -1;
      this.buttons = new Array(BUTTONS).fill(0);
      this.axes = rest();
    }

    attach(id) {
      if (this.id >= 0)
        return;
      this.id = id;
      this.push([1, id, 0, 0, BUTTONS, AXES, VENDOR, PRODUCT, NAME]);
    }

    button(i, down) {
      const v = down ? 1 : 0;
      if (this.id < 0 || this.buttons[i] === v)
        return;
      this.buttons[i] = v;
      this.push([3, this.id, i, v, 0, 0, 0, 0]);
    }

    axis(i, v) {
      if (this.id < 0 || this.axes[i] === v)
        return;
      this.axes[i] = v;
      this.push([4, this.id, i, v, 0, 0, 0, 0]);
    }

    // the left stick deflected by dx, dy (each -1 to 1, within the unit circle)
    stick(dx, dy) {
      this.axis(0, stickAxis(dx));
      this.axis(1, stickAxis(dy));
    }
  }

  const CSS = `
.qbrt-touch { position: absolute; inset: 0; pointer-events: none; touch-action: none;
  -webkit-user-select: none; user-select: none; -webkit-touch-callout: none; }
.qbrt-touch[hidden] { display: none; }
.qbrt-touch > div { position: absolute; pointer-events: auto; touch-action: none; box-sizing: border-box; }
.qbrt-touch .qbrt-btn { border: 2px solid rgba(255,255,255,0.45); background: rgba(255,255,255,0.10);
  color: rgba(255,255,255,0.75); display: flex; align-items: center; justify-content: center;
  font: bold 18px sans-serif; }
.qbrt-touch .qbrt-face { border-radius: 50%; }
.qbrt-touch .qbrt-small { border-radius: 999px; font-size: 13px; font-weight: normal; }
.qbrt-touch .qbrt-btn.qbrt-on { background: rgba(255,255,255,0.35); color: #fff; }
.qbrt-touch .qbrt-stick > div { position: absolute; border-radius: 50%; pointer-events: none; box-sizing: border-box; }
.qbrt-touch .qbrt-base { border: 2px solid rgba(255,255,255,0.30); background: rgba(255,255,255,0.05); }
.qbrt-touch .qbrt-knob { background: rgba(255,255,255,0.35); }
.qbrt-touch .qbrt-stick:not(.qbrt-on) > div { opacity: 0.5; }
`;

  // The controls on a stage: the DOM, the pointers that hold them, the pad.
  // onEnable() is called when the controls come on (browser.js lays the
  // stage out again).
  class Controls {
    constructor(stage, pad, onEnable) {
      this.stage = stage;
      this.pad = pad;
      this.onEnable = onEnable;
      this.enabled = false;
      this.boxes = null;
      this.held = new Map();   // pointerId -> button key or 'stick'
      this.origin = null;      // the stick's centre while it is held
    }

    // mode 'on': now; 'off': never; 'auto': now on a device whose primary
    // pointer is coarse (a phone, a tablet), else at the first touch
    start(mode) {
      if (mode === 'on' || mode === 'auto' && window.matchMedia && matchMedia('(pointer: coarse)').matches) {
        this.enable();
      } else if (mode === 'auto') {
        const first = (e) => {
          if (e.pointerType !== 'touch')
            return;
          window.removeEventListener('pointerdown', first, true);
          this.enable();
        };
        window.addEventListener('pointerdown', first, true);
      }
    }

    enable() {
      if (this.enabled)
        return;
      this.enabled = true;
      this.build();
      this.onEnable();
    }

    build() {
      const style = document.createElement('style');
      style.textContent = CSS;
      document.head.appendChild(style);
      const root = this.root = document.createElement('div');
      root.className = 'qbrt-touch';
      this.el = {};
      const add = (key, cls, label) => {
        const d = document.createElement('div');
        d.className = cls;
        d.dataset.control = key;
        if (label)
          d.textContent = label;
        root.appendChild(d);
        this.el[key] = d;
        return d;
      };
      const stick = add('stick', 'qbrt-stick');
      this.base = document.createElement('div');
      this.base.className = 'qbrt-base';
      this.knob = document.createElement('div');
      this.knob.className = 'qbrt-knob';
      stick.append(this.base, this.knob);
      for (const k in SMALL)
        add(k, 'qbrt-btn qbrt-small', SMALL[k][0]);
      for (const k in FACE)
        add(k, 'qbrt-btn qbrt-face', FACE[k][0]);
      this.stage.appendChild(root);

      root.addEventListener('pointerdown', (e) => this.down(e));
      window.addEventListener('pointermove', (e) => this.move(e));
      window.addEventListener('pointerup', (e) => this.up(e));
      window.addEventListener('pointercancel', (e) => this.up(e));
      root.addEventListener('contextmenu', (e) => e.preventDefault());
    }

    // lays the controls out on a stage of ow by oh; returns the game's box
    layout(ow, oh) {
      const L = this.boxes = layout(ow, oh);
      for (const k in this.el)
        Object.assign(this.el[k].style, { left: L[k].x + 'px', top: L[k].y + 'px',
                                          width: L[k].w + 'px', height: L[k].h + 'px' });
      for (const k in FACE)
        this.el[k].style.fontSize = Math.round(L[k].w * 0.4) + 'px';
      this.place(null);
      return L.game;
    }

    // the stick's base and knob: at the zone's centre at rest, else where it
    // was touched, the knob moved by the deflection
    place(knob) {
      const L = this.boxes, r = L.stickR, kr = Math.round(L.bd * 0.4);
      const o = this.origin || [L.stick.w / 2, L.stick.h / 2];
      const k = knob || [0, 0];
      Object.assign(this.base.style, { left: o[0] - r + 'px', top: o[1] - r + 'px', width: 2 * r + 'px', height: 2 * r + 'px' });
      Object.assign(this.knob.style, { left: o[0] + k[0] * r - kr + 'px', top: o[1] + k[1] * r - kr + 'px',
                                       width: 2 * kr + 'px', height: 2 * kr + 'px' });
    }

    // a pointer position relative to the stick zone
    inStick(e) {
      const r = this.el.stick.getBoundingClientRect();
      return [e.clientX - r.left, e.clientY - r.top];
    }

    down(e) {
      const key = e.target.dataset && e.target.dataset.control;
      if (!key || this.held.has(e.pointerId))
        return;
      e.preventDefault();
      if (key === 'stick') {
        if (this.origin)
          return;
        this.held.set(e.pointerId, key);
        this.origin = this.inStick(e);
        this.el.stick.classList.add('qbrt-on');
        this.place(null);
        this.pad.stick(0, 0);
        return;
      }
      this.held.set(e.pointerId, key);
      this.press(key);
    }

    // a button is down while any pointer that went down on it is held
    press(key) {
      const n = [...this.held.values()].filter((k) => k === key).length;
      const i = (FACE[key] || SMALL[key])[1];
      this.el[key].classList.toggle('qbrt-on', n > 0);
      this.pad.button(i, n > 0);
    }

    move(e) {
      if (this.held.get(e.pointerId) !== 'stick')
        return;
      e.preventDefault();
      const p = this.inStick(e), r = this.boxes.stickR;
      let dx = (p[0] - this.origin[0]) / r, dy = (p[1] - this.origin[1]) / r;
      const m = Math.hypot(dx, dy);
      if (m > 1) {
        dx /= m;
        dy /= m;
      }
      this.place([dx, dy]);
      this.pad.stick(dx, dy);
    }

    up(e) {
      const key = this.held.get(e.pointerId);
      if (!key)
        return;
      this.held.delete(e.pointerId);
      if (key === 'stick') {
        this.origin = null;
        this.el.stick.classList.remove('qbrt-on');
        this.place(null);
        this.pad.stick(0, 0);
      } else {
        this.press(key);
      }
    }

    // every control let go, as when the page loses focus: the pointers held
    // are forgotten and the pad reports the release
    release() {
      if (!this.enabled)
        return;
      this.held.clear();
      this.origin = null;
      for (const k in this.el)
        this.el[k].classList.remove('qbrt-on');
      if (this.boxes)
        this.place(null);
      for (let i = 0; i < BUTTONS; i++)
        this.pad.button(i, false);
      this.pad.stick(0, 0);
    }

    // where each control is, in client coordinates, for tests
    rects() {
      const out = {};
      for (const k in this.el) {
        const r = this.el[k].getBoundingClientRect();
        out[k] = { x: r.left, y: r.top, w: r.width, h: r.height };
      }
      out.stickR = this.boxes.stickR;
      return out;
    }
  }

  return { NAME, VENDOR, PRODUCT, BUTTONS, AXES, REST, scaled, stickAxis, fromStandard, layout, Pad, Controls };
})();

if (typeof module !== 'undefined' && module.exports)
  module.exports = qbrtTouch;
