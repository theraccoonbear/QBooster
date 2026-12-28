# ADR-1779: A phone's own keyboard types to the program, the default where a page names no touch controls

- **Status:** Accepted
- **Date:** 2026-12-28
- **Related:** #779, #708, #714, #669, #668, #275; amends ADR-1066 (item 7), ADR-1071 and ADR-1668 (what a page without a setting gets); ADR-1711, ADR-1731, ADR-1709

## Context

The QB64-PE IDE in a page (ADR-1711) needs a whole keyboard, and so does nearly every program that is written in it or in the Run page (ADR-1731). A touch device has only the browser's on-screen keyboard. Until now a page that named no touch controls got the Xbox 360 pad of ADR-1071, which such a program does not read: on a phone it could not be used at all.

ADR-1066 and ADR-1071 ruled the platform's keyboard out since its input methods hide and merge key events (#275). That is true of the key events. It is not true of the text.

What the browsers do (documentation read on 2026-12-28; "BCD" is MDN's browser-compat-data):

- **Key events say little.** Gboard in Chrome sends `keydown` with the key `Unidentified` and keyCode 229 for each letter; Samsung's keyboard writes every word as a composition; a swiped word is one composition update; Enter and, on some keyboards, Backspace are named keys without a `code` (recordings of real taps: Doenet/DoenetML pull request 2558). MDN: keyCode 229 marks a key that an input method handles. The UI Events specification of `code` allows `Unidentified` for virtual keyboards.
- **`beforeinput` can be missing or not cancelable** for input methods and autocorrection (MDN), so it is not used. `input` follows every change of the text.
- **An end of composition can be missing** (reported for SwiftKey; cplieger/web-terminal-ui pull request 378).
- **iOS** replaces a corrected word with `insertReplacementText` (WebKit's test `fast/events/ios/input-events-insert-replacement-text.html`); keyboards of other makers there send an unnamed `keydown` and the text some milliseconds later (asakaxgit/xterm.js issue 1). No recording of Apple's own keyboard was found: **unverified**.
- **Attributes** (BCD): `autocapitalize` in Chrome 43, Firefox 111, Safari on iOS 10.3; `autocorrect` in Chrome 153, Firefox 136, Safari 14.1; `inputmode` in Chrome 66, Firefox for Android 79, Safari on iOS 12.2. A keyboard need not follow them.
- **Opening.** Safari on iOS shows the keyboard for `focus()` only within a touch of the person (WebKit bug 195884; the present behaviour is **unverified**).
- **The visible area.** The keyboard shrinks the visual viewport and not the layout in Chrome for Android from 108 and in Safari on iOS (developer.chrome.com, "viewport-resize-behavior", which puts Firefox with the browsers that resize both). Only the outermost page's `visualViewport` shows it; in a frame it equals the frame (MDN). The `VirtualKeyboard` API is Chromium's alone (BCD) and is not used.
- **JSPI**, which the IDE and the Run page need: Chrome 137, Firefox 153, Safari 27 (BCD, which has no entries of their own for Android and iOS and gives them the desktop's versions).

## Options

1. **The browser's keyboard, read from its text** (chosen). The person's own keyboard, language and size, at no cost in code or screen for the letters.
2. **A whole keyboard drawn by the page.** Every key is ours and no input method is in the way, but 60 keys on a phone are small, take the screen, and work like no other keyboard on the device. ADR-1668's keys remain for games.
3. **The `beforeinput` events.** Not cancelable where it matters, and of several shapes for one word.

## Decision

1. **Text is what changed.** `runtime/backends/browser/keyboard.js` puts a focused, invisible `textarea` in the stage. After each `input` event its text is compared with the text before, by their common beginning. What went is sent as Backspace, once for each character that a key had given, and what came as the keys of a US keyboard, with Shift where the character needs it: the events of ADR-1066, through `keys.js`'s `State`, so `INKEY$`, `_KEYHIT` and `_KEYDOWN` see them. Typing, a composition that grows or shrinks, a swiped word and a corrected one are the same case, and nothing depends on composition events.
   - The element always holds line ends before the text, which Backspace deletes; so it works, and repeats, where the person sees no text of the element.
   - After a key that moves the program's cursor, what was typed before is never deleted by a correction.
   - A `keydown` that names its key is that key, and is cancelled. A keyboard that writes the character all the same is not heard twice. A real keyboard goes its old way, by `code`.
   - A typed key is down for 60 ms or until the next one, so that a program that polls `_KEYDOWN` sees it. Of a long text ten keys go out at once and then one in 35 ms, since `INKEY$` keeps 15.
   - Autocorrection, capitals, completion and the spelling check are turned off by attributes.
   - Typographic quotes, dashes, the ellipsis and the no-break space become their plain characters, and the full stop that a keyboard makes of two spaces becomes two spaces. **A character without a key on a US keyboard is left out**, whether code page 437 has it or not, and the page says which. The platform's keys give no others (ADR-1055).
2. **A bar of keys above it**: Ctrl, Alt, Shift, Esc, Tab, the arrows, Del, Home, End, PgUp, PgDn, F1 to F12, and before these the page's own actions, for the IDE Run (F5), Save (Ctrl+S) and Undo (Ctrl+Z). A tap on a modifier holds it for the next key, two quick taps lock it, a further tap lets go. Other keys repeat while held (`KeyPad` of ADR-1668). The keys are at least 40 pixels wide in up to four rows, or on several pages of one row where the screen needs the height. Stop is the button above a running program.
3. **It opens by a touch only**: on the button Keyboard, or on the row where the program's text cursor stands; a touch elsewhere is the mouse and nothing more. It has three states: the button alone; the bar without the phone's keyboard; both. When the visible area grows again, or the element loses the focus, the person has put the keyboard away, and the bar stays until its ×. The end of the program closes everything.
4. **Layout.** The button has a strip of its own, and the bar stands at the lower edge of the visible area, so neither covers the screen. With the keyboard open, the screen of a program that has shown a text cursor is as wide as the visible area; where it is then too high, the part with the cursor is shown (`qbrt_gfx_window_cursor` gives its place). The key Zoom enlarges the screen by 1.5, 2 and 3; two fingers move and zoom it and are not the mouse.
5. **Frames.** The page around a program's frame keeps to the visible area (`keepVisible` in `tools/web-run/frame.mjs`), and the frame, which has the same `keyboard.js`, with it. In the Run page a running program takes a phone's whole page below the bar with Stop. After a program started from the IDE the focus is in the IDE's text element again if it was there before. A browser that opens its keyboard only for a touch then needs one on the key abc.
6. **Which controls a page has** is `touch` in its config (`web-build.sh --touch`, the manifest; `controls()` in `keyboard.js`):

   | `touch` | on a touch device |
   |---|---|
   | none, `"keyboard"` | the phone's keyboard. **The default**, where the pad was before |
   | `{ "keyboard": { "actions": [...] } }` | the same with more keys on the bar |
   | `"pad"` | the pad of ADR-1071 |
   | `{ "dpad": ..., "buttons": [...] }` | the keys of ADR-1668 |
   | `{ "pad": true, "keyboard": true }`, `{ "dpad": ..., "buttons": ..., "keyboard": true }` | those, and a button that puts the phone's keyboard in their place, as for a name in a list of scores |

   A new game that reads a pad names it. Nothing that is published changes: Super Spaceguy Shooter, which relied on the default, has `"touch": "pad"` in `apps/apps.json`, from where `scripts/sss-web.sh` takes it; Deepcable, Hoverlob, qTrek and Mars Rescue have their keys. `?touch=0` and `?touch=1` do what they did. No published app has the button for the keyboard yet.
7. **Without a touch screen nothing changes.** The element is made when the controls come on, as ADR-1071 has it: at the start on a device with a coarse pointer, elsewhere at the first touch.

## Limits

- **Emulation is not a phone.** Chrome's touch emulation has no on-screen keyboard. The tests give the page recorded events, DevTools' text input and a stand-in for `visualViewport`. How real keyboards, their dismissal and the browsers' scrolling behave together needs a person with a phone; the pull request lists what to try.
- Copying and pasting by the phone's menus is not solved: the element is invisible, and the bar has no keys for it (a follow-up of #779). Text that a keyboard inserts from its own clipboard is typed.
- Characters above 127 cannot be typed (a follow-up of #779).
- A program that lays its text out in a graphics screen has no text cursor: its screen is fitted, and the button opens the keyboard.

## Tests

- `scripts/browser-keyboard-test.sh` (`make TARGET=wasm test`, node only): the recorded sequences (`scripts/phone-keyboards.mjs`, with their sources), every printable character with and without Caps Lock, Backspace in an empty element, corrections, characters without a key, real key events, modifiers, the pace, the layout, every form of `touch` and what each app of the gallery gets.
- `scripts/web-test.sh` (job `web`, both builds): `runtime/tests/browser/typed.bas` on a phone's screen (`scripts/web-test-keyboard.mjs`): the same sequences in the page, `Input.insertText` and `Input.imeSetComposition`, every key of the bar against the same key of a keyboard, modifiers with `_KEYDOWN`, both orientations with a part of the screen covered, zoom and two fingers, the ways to open and close, the end of the program; the same page without a touch screen; the pad with its button.
- `scripts/web-run-test.sh` and `scripts/web-ide-test.sh`, check `phone`: a program written, run, typed to and left by touch alone.
