// What phones' keyboards send to a focused text element, for the tests of the phone keyboard
// (scripts/browser-keyboard-test.mjs, scripts/web-test-keyboard.mjs; docs/adr/1779-*.md).
//
// Each sequence is a list of steps. A step is an event, [type, properties], with set, the value of the
// element from that event on, after what the element held at the start, or a pause in milliseconds.
//
// The two Android keyboards are recordings of taps, published in https://github.com/Doenet/DoenetML/pull/2558:
// Gboard in Chrome on an Android 15 emulator, and Samsung Keyboard 5.6 in Chrome 157 on a Galaxy A32 with
// Android 13. The third is the shape reported for keyboards of other makers on iOS, a keydown that names no
// key and the text a few milliseconds later (https://github.com/asakaxgit/xterm.js/issues/1), and the
// insertReplacementText of an iOS correction is that of WebKit's own test
// fast/events/ios/input-events-insert-replacement-text.html. No recording of Apple's keyboard was found.
const none = { key: 'Unidentified', code: '', keyCode: 229 };
const down = ['keydown', none], up = ['keyup', none];
const input = (inputType, data, set, isComposing = false) => ['input', { inputType, data, isComposing, set }];
const composed = (data, set) => [['compositionupdate', { data }], input('insertCompositionText', data, set, true)];
const named = (key, keyCode) => [['keydown', { key, code: '', keyCode }], ['keyup', { key, code: '', keyCode }]];

export const PHONES = [
  { name: 'Gboard: two letters', gives: 'xy', steps: [down, input('insertText', 'x', 'x'), up, down, input('insertText', 'y', 'xy'), up] },
  { name: 'Gboard: characters of Shift', gives: '"A$:?',
    steps: [...'"A$:?'].flatMap((c, i) => [down, input('insertText', c, '"A$:?'.slice(0, i + 1)), up]) },
  { name: 'Gboard: Enter', gives: 'x\n', steps: [down, input('insertText', 'x', 'x'), up, down, up, ...named('Enter', 13)] },
  { name: 'Gboard: two spaces, made a full stop', gives: 'x <  ',
    steps: [down, input('insertText', 'x', 'x'), up, down, input('insertText', ' ', 'x '), up,
      down, input('deleteContentBackward', null, 'x'), up, input('insertText', '. ', 'x. ')] },
  { name: 'Gboard: a deleted letter', gives: 'xy<', steps: [down, input('insertText', 'x', 'x'), up, down, input('insertText', 'y', 'xy'), up,
    down, input('deleteContentBackward', null, 'x'), up] },
  { name: 'Samsung: a composed word, one letter taken back', gives: 'sin<',
    steps: [down, ['compositionstart', { data: '' }], ...composed('s', 's'), up, down, ...composed('si', 'si'), up,
      down, ...composed('sin', 'sin'), up, down, ...composed('si', 'si'), up] },
  { name: 'Samsung: a composition emptied', gives: 's<', steps: [down, ['compositionstart', { data: '' }], ...composed('s', 's'), up,
    down, ['compositionupdate', { data: '' }], input('deleteContentBackward', null, '', true), ['compositionend', { data: '' }], up] },
  { name: 'Samsung: a symbol after a letter', gives: 'x+', steps: [down, ['compositionstart', { data: '' }], ...composed('x', 'x'), up,
    ['compositionend', { data: 'x' }], down, input('insertText', '+', 'x+'), up] },
  { name: 'Samsung: Backspace with nothing composed', gives: '<<', steps: [...named('Backspace', 8), ...named('Backspace', 8)] },
  { name: 'Samsung: Enter after a word', gives: 'x\n', steps: [down, ['compositionstart', { data: '' }], ...composed('x', 'x'), up,
    ['compositionend', { data: 'x' }], ...named('Enter', 13)] },
  { name: 'Samsung: a swiped word', gives: 'print', steps: [['compositionstart', { data: '' }], ...composed('print', 'print')] },
  { name: 'an end of composition that never comes', gives: 'ab c', steps: [down, ['compositionstart', { data: '' }], ...composed('ab', 'ab'), up,
    down, input('insertText', ' ', 'ab '), up, down, input('insertText', 'c', 'ab c'), up] },
  { name: 'another keyboard on iOS: the text comes late', gives: 'xy',
    steps: [down, 10, input('insertText', 'x', 'x'), down, 10, input('insertText', 'y', 'xy')] },
  { name: 'iOS: a word corrected', gives: 'teh<<he ', steps: [...'teh'].map((c, i) => input('insertText', c, 'teh'.slice(0, i + 1)))
    .concat([input('insertReplacementText', 'the', 'the'), input('insertText', ' ', 'the ')]) },
];
