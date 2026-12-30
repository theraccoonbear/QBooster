// The browser backend's keyboard (docs/adr/1066-*.md): a KeyboardEvent as
// the platform's key events (platform.h section 3, QBRT_EV_KEY).
//
// The only table here is KeyboardEvent.code to the key's USB HID usage
// (keyboard page 7), the numbering the platform uses and SDL2's scancodes
// follow. The code names a physical key whatever the user's layout is (W3C
// "UI Events KeyboardEvent code Values"), and the HID usages are those of the
// USB HID Usage Tables, keyboard page; the runtime's tables then give the
// qb64pe codes for a pc105 keyboard with the X server's "us" layout
// (runtime/core/qbrt_keys.c), as for every backend. KeyboardEvent.key, the
// layout's character, is not used, and there is no text input or IME path
// here: an input method hides or merges key events (PR #275). What one writes
// on a touch device, keyboard.js makes into such events.
//
// Modifiers follow the X server's key state, as the sdl2 backend and the
// headless input script give it: each event carries the modifier and lock
// state from just before it. A modifier is on while one of its keys is down;
// Caps Lock and Num Lock toggle on each press. The state is tracked from the
// page's own key events and brought back in line with the browser's flags
// (shiftKey, ctrlKey, altKey, getModifierState) on the event of any other
// key, where before and after are the same: a modifier released, or a lock
// changed, while the page did not have the focus is then corrected. A held
// key that repeats is a release and a press, a modifier's repeat is dropped
// (sdl2.c's key_event).
//
// Loaded by the page's program (--pre-js) and by node for the tests
// (scripts/browser-keys-filter.mjs).
var qbrtKeys = (() => {
  const MOD_SHIFT = 1, MOD_CTRL = 2, MOD_ALT = 4, MOD_CAPS = 8, MOD_NUM = 16;

  const usages = {
    Enter: 0x28, Escape: 0x29, Backspace: 0x2A, Tab: 0x2B, Space: 0x2C,
    Minus: 0x2D, Equal: 0x2E, BracketLeft: 0x2F, BracketRight: 0x30,
    // the US \| and the UK #~ key report the same code (UI Events code
    // values, "Backslash"); a US keyboard's is usage 0x31
    Backslash: 0x31, Semicolon: 0x33, Quote: 0x34, Backquote: 0x35,
    Comma: 0x36, Period: 0x37, Slash: 0x38, CapsLock: 0x39,
    F1: 0x3A, F2: 0x3B, F3: 0x3C, F4: 0x3D, F5: 0x3E, F6: 0x3F,
    F7: 0x40, F8: 0x41, F9: 0x42, F10: 0x43, F11: 0x44, F12: 0x45,
    PrintScreen: 0x46, ScrollLock: 0x47, Pause: 0x48,
    Insert: 0x49, Home: 0x4A, PageUp: 0x4B, Delete: 0x4C, End: 0x4D, PageDown: 0x4E,
    ArrowRight: 0x4F, ArrowLeft: 0x50, ArrowDown: 0x51, ArrowUp: 0x52,
    NumLock: 0x53, NumpadDivide: 0x54, NumpadMultiply: 0x55, NumpadSubtract: 0x56,
    NumpadAdd: 0x57, NumpadEnter: 0x58,
    Numpad1: 0x59, Numpad2: 0x5A, Numpad3: 0x5B, Numpad4: 0x5C, Numpad5: 0x5D,
    Numpad6: 0x5E, Numpad7: 0x5F, Numpad8: 0x60, Numpad9: 0x61, Numpad0: 0x62,
    NumpadDecimal: 0x63, IntlBackslash: 0x64, ContextMenu: 0x65, NumpadEqual: 0x67,
    F13: 0x68, F14: 0x69, F15: 0x6A, F16: 0x6B, F17: 0x6C, F18: 0x6D,
    F19: 0x6E, F20: 0x6F, F21: 0x70, F22: 0x71, F23: 0x72, F24: 0x73,
    NumpadComma: 0x85, IntlRo: 0x87, KanaMode: 0x88, IntlYen: 0x89,
    Convert: 0x8A, NonConvert: 0x8B, Lang1: 0x90, Lang2: 0x91,
    ControlLeft: 0xE0, ShiftLeft: 0xE1, AltLeft: 0xE2, MetaLeft: 0xE3,
    ControlRight: 0xE4, ShiftRight: 0xE5, AltRight: 0xE6, MetaRight: 0xE7,
    // the names Firefox gave the meta keys before it followed the spec
    OSLeft: 0xE3, OSRight: 0xE7,
  };
  for (let i = 0; i < 26; i++)
    usages['Key' + String.fromCharCode(65 + i)] = 0x04 + i;
  for (let i = 1; i <= 9; i++)
    usages['Digit' + i] = 0x1E + i - 1;
  usages.Digit0 = 0x27;

  const usage = (code) => usages[code] || 0;

  // which modifier each modifier key's usage sets
  const modOf = { 0xE0: MOD_CTRL, 0xE4: MOD_CTRL, 0xE1: MOD_SHIFT, 0xE5: MOD_SHIFT,
                  0xE2: MOD_ALT, 0xE6: MOD_ALT };

  // Key state: feed it the page's keydown and keyup events; each call returns
  // the platform events, [usage, value (1 pressed, 0 released), mods].
  class State {
    constructor() {
      this.down = new Set();  // usages down
      this.caps = false;
      this.num = false;
    }

    mods() {
      let m = (this.caps ? MOD_CAPS : 0) | (this.num ? MOD_NUM : 0);
      for (const u of this.down)
        m |= modOf[u] || 0;
      return m;
    }

    // e: { type: 'keydown' | 'keyup', code, repeat, shiftKey, ctrlKey,
    //      altKey, getModifierState(name) }
    event(e) {
      const u = usage(e.code);
      const press = e.type === 'keydown';
      if (!u)
        return [];
      if (!(u in modOf) && u !== 0x39 && u !== 0x53)
        this.sync(e);
      const m = this.mods();
      const out = [];
      if (press && e.repeat) {
        if (u >= 0xE0 && u <= 0xE7)
          return out;
        out.push([u, 0, m]);
        out.push([u, 1, m]);
        return out;
      }
      if (press) {
        this.down.add(u);
        if (u === 0x39)
          this.caps = !this.caps;
        if (u === 0x53)
          this.num = !this.num;
      } else {
        this.down.delete(u);
      }
      out.push([u, press ? 1 : 0, m]);
      return out;
    }

    // the codes of the keys that are down
    held() {
      return Object.keys(usages).filter((code) => this.down.has(usages[code]));
    }

    // The browser's flags on another key's event are the state before it.
    sync(e) {
      const want = [[MOD_SHIFT, e.shiftKey, [0xE1, 0xE5]], [MOD_CTRL, e.ctrlKey, [0xE0, 0xE4]],
                    [MOD_ALT, e.altKey || (e.getModifierState && e.getModifierState('AltGraph')), [0xE2, 0xE6]]];
      for (const [, on, keys] of want) {
        if (on === undefined)
          continue;
        const held = keys.some((k) => this.down.has(k));
        if (on && !held)
          this.down.add(keys[0]);
        else if (!on && held)
          keys.forEach((k) => this.down.delete(k));
      }
      if (e.getModifierState) {
        this.caps = !!e.getModifierState('CapsLock');
        this.num = !!e.getModifierState('NumLock');
      }
    }
  }

  return { usage, State, MOD_SHIFT, MOD_CTRL, MOD_ALT, MOD_CAPS, MOD_NUM };
})();

if (typeof module !== 'undefined' && module.exports)
  module.exports = qbrtKeys;
