// An input script's keys through the browser backend's keyboard
// (runtime/backends/browser/keys.js; docs/adr/1066-*.md), for
// scripts/conformance.sh's QBOOSTER_INPUT_FILTER (make TARGET=wasm
// browser-keys-test).
//
// usage: node scripts/browser-keys-filter.mjs <SCRIPT >FILTERED
//
// Each key step of a headless input script (down NAME, up NAME, tap NAME;
// docs/adr/1055-*.md) becomes the KeyboardEvent a browser gives for that
// key of a pc105 keyboard: its code (the W3C "UI Events KeyboardEvent code
// Values" name of the physical key the X keysym NAME is on, with the "us"
// layout), and the modifier flags and lock states a browser reports with it
// (shiftKey and the like include the key's own effect, as browsers set them).
// keys.js's State turns that event into platform key events, written as
// "key USAGE VALUE MODS" steps, which the headless backend hands to the
// runtime as they are. Every other step is copied. So a blessed case run
// with this filter checks the browser's path from KeyboardEvent to the
// program against qb64pe's output.
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const keys = require('../runtime/backends/browser/keys.js');

// the X keysym names of headless.c's input scripts, and the physical key each is on
const codes = {
  Return: 'Enter', Escape: 'Escape', BackSpace: 'Backspace', Tab: 'Tab', space: 'Space',
  minus: 'Minus', equal: 'Equal', bracketleft: 'BracketLeft', bracketright: 'BracketRight',
  backslash: 'Backslash', semicolon: 'Semicolon', apostrophe: 'Quote', grave: 'Backquote',
  comma: 'Comma', period: 'Period', slash: 'Slash', Caps_Lock: 'CapsLock',
  Print: 'PrintScreen', Scroll_Lock: 'ScrollLock', Pause: 'Pause',
  Insert: 'Insert', Home: 'Home', Prior: 'PageUp', Delete: 'Delete', End: 'End', Next: 'PageDown',
  Right: 'ArrowRight', Left: 'ArrowLeft', Down: 'ArrowDown', Up: 'ArrowUp',
  Num_Lock: 'NumLock', KP_Divide: 'NumpadDivide', KP_Multiply: 'NumpadMultiply',
  KP_Subtract: 'NumpadSubtract', KP_Add: 'NumpadAdd', KP_Enter: 'NumpadEnter',
  KP_0: 'Numpad0', KP_Delete: 'NumpadDecimal', less: 'IntlBackslash', Menu: 'ContextMenu',
  Control_L: 'ControlLeft', Shift_L: 'ShiftLeft', Alt_L: 'AltLeft', Super_L: 'MetaLeft',
  Control_R: 'ControlRight', Shift_R: 'ShiftRight', Alt_R: 'AltRight', Super_R: 'MetaRight',
};
for (let i = 1; i <= 12; i++)
  codes['F' + i] = 'F' + i;
for (let i = 1; i <= 9; i++)
  codes['KP_' + i] = 'Numpad' + i;
for (let i = 0; i < 26; i++)
  codes[String.fromCharCode(97 + i)] = 'Key' + String.fromCharCode(65 + i);
for (let i = 0; i <= 9; i++)
  codes[String(i)] = 'Digit' + i;

// the keyboard as a browser sees it
const down = new Set();
let caps = false, num = false;
const state = new keys.State();

function event(type, code) {
  if (type === 'keydown') {
    down.add(code);
    if (code === 'CapsLock')
      caps = !caps;
    if (code === 'NumLock')
      num = !num;
  } else {
    down.delete(code);
  }
  const any = (...c) => c.some((k) => down.has(k));
  return {
    type, code, repeat: false,
    shiftKey: any('ShiftLeft', 'ShiftRight'),
    ctrlKey: any('ControlLeft', 'ControlRight'),
    altKey: any('AltLeft', 'AltRight'),
    getModifierState: (m) => m === 'CapsLock' ? caps : m === 'NumLock' ? num : false,
  };
}

const out = [];
let line = 0;
for (const raw of readFileSync(0, 'utf8').split('\n')) {
  line++;
  const words = raw.replace(/#.*/, '').trim().split(/\s+/);
  if (words.length !== 2 || !['down', 'up', 'tap'].includes(words[0])) {
    out.push(raw);
    continue;
  }
  const code = codes[words[1]];
  if (!code) {
    console.error(`browser-keys-filter: line ${line}: no KeyboardEvent.code for the key ${words[1]}`);
    process.exit(1);
  }
  const types = words[0] === 'tap' ? ['keydown', 'keyup'] : [words[0] === 'down' ? 'keydown' : 'keyup'];
  for (const t of types) {
    const evs = state.event(event(t, code));
    if (!evs.length) {
      console.error(`browser-keys-filter: line ${line}: keys.js gives nothing for ${code}`);
      process.exit(1);
    }
    for (const [u, v, m] of evs)
      out.push(`key 0x${u.toString(16).toUpperCase()} ${v} ${m}  # ${t} ${code}`);
  }
}
process.stdout.write(out.join('\n'));
