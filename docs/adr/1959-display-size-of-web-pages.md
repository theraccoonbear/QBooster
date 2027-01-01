# ADR-1959: Two buttons on a web page choose the display size: default, the whole window, full screen

- **Status:** Accepted (implemented, #959)
- **Date:** 2027-01-01
- **Related:** #959, #701 (more rows and columns for the IDE, not part of this), #704; ADR-1066 (amended: item 6), ADR-1071, ADR-1779, ADR-1731 (amended: one more message to the frame), ADR-1811, ADR-1916 (amended: two more buttons in the strip), ADR-1930

## Context

A page shows a program's screen at the largest whole number of device pixels per screen pixel that fits (ADR-1066). A screen that just misses the next whole number is small: the IDE had about a quarter of the width of a wide window. A person could not change that, and full screen was the program's alone to ask for.

What the browsers do (MDN and its browser-compat-data, read on 2027-01-01):

- `Element.requestFullscreen` is in Firefox from 64, on Android too, and in Chrome from 71. Safari has it on the iPad and not on the iPhone. It needs a recent press or key. `document.fullscreenEnabled` says whether a page or a frame may use it.
- **Firefox from 151 has the option `keyboardLock: "browser"`**: keys that the browser would take, Escape among them, go to the page, and holding Escape leaves full screen. Chrome does not have the option. It has `navigator.keyboard.lock()`, which the page used already and Firefox lacks. A browser that knows the option and cannot do it refuses with `NotSupportedError`.

## Decision

### The states and the buttons

1. **Two buttons, which are on or off:** "Fill the window" and "Full screen". With neither on, the size is the default, that of ADR-1066. Each state is one press away from each other one, but for the way from full screen to the state that was not there before it, which is two.
2. **Default** is as it was. **The whole window** and **full screen** are as large as the page or the screen allows with the aspect ratio kept, so the scale need not be a whole number. `?scale=N` holds for the default only.
3. **The full screen is the whole page's**, not the stage's. So the buttons, the touch controls and, in the IDE, the program that is started there, which lies over the IDE, stay on the screen. Leaving it by Escape, by the browser's own way or by the button gives the state before; a press on "Fill the window" in full screen leaves it for that state.
4. **The program's own `_FULLSCREEN` and Alt+Enter** go on asking for the full screen of the stage, with their own modes. They can lie over the page's full screen: when the program leaves its own, the page's is there again. While the program has the full screen it has all of it, without the buttons, as before; its own ways and the browser's lead out. The program's mode says nothing of the page's full screen, as it says nothing of a maximised window on a desktop. `_FULLSCREEN OFF`, which some programs give at their start, does not end the page's.
5. **Escape stays the program's** in full screen where the browser can do that: by the option above in Firefox, by the lock in Chrome. Many programs and the IDE use that key; holding it leaves. Elsewhere Escape leaves full screen and the program does not get it. A page on a touch device does not ask, as it has no such key.
6. **The choice between the default and the whole window is kept** in the browser for each app, in `localStorage` under `qbooster:size:` and the page's directory, which for the IDE does not change with its version. The default keeps nothing. Full screen is not kept, since a page cannot open it by itself. Where storage is blocked, the choice is good until the page is left.
7. **A state that would do nothing has no button.** Without the Fullscreen API for a page element there is no second button. Where the screen fills its part of the page already, which is so with touch controls (ADR-1071) and `$RESIZE:STRETCH`, there is no first one: on a phone, and on SSS's page, the default is the whole window. (SSS asks for a full screen of its own when it starts, where there are no buttons; they come when the person leaves it.)

### Their place

1. On a game's page they are in the stage, 32 pixels each, 40 on a touch device: at the top right, in a row or, in a narrow bar at the side, one above the other. They are never over the screen, the touch controls or the link to the credits: when that corner is not free, another one is taken.
2. **When no corner is free the screen makes room**, at the side or above, whichever leaves it larger. In the default the rule of whole numbers holds for what is left. In most windows that only moves the screen by a few pixels. In a window that the default fills almost to the edge in both directions, the next smaller whole number is taken.
3. In full screen nothing is taken from the screen: without a free corner the buttons are hidden, and the keys of item 5 above lead out.
4. In a window smaller than the program's, a part of the screen is out of sight in the default, as before, and the buttons lie over what is at the corner. "Fill the window" shows all of it.
5. They are hidden while the page shows the program's console, while the bar of the phone's keyboard is shown (ADR-1779), which leaves no room, and under a message box.
6. In the IDE they are in the strip with Open from this device (ADR-1916), 32 pixels high as its buttons are, and while a program runs in the bar over it, at the other end from Stop. Shift+Tab goes from Stop to them, and Tab from Stop into the program as before.
7. A screen that fills the window ends above the link to the credits, where it would lie under it. In full screen the link is hidden if the screen needs its place, and so is the small name of the build, in both states.

### Use

1. By the mouse and by touch they do not take the focus, and the press is not the program's.
2. **With the keyboard, Shift+F6** goes to them, as it goes to the strip in the IDE, Tab to the next, Enter or the space bar presses, and Escape goes back. After each the program has the keyboard. Shift+F6 is the one key that is taken from a game's program; none of the published ones uses it. Programs in the IDE lose no key: their size is that of the IDE, and is changed by the mouse or before they are started.
3. Positions of the mouse and of a finger are taken from the place of the canvas, in every state.

### Programs in a frame

The frame of a program has no buttons. The page around it says whether the screen is to fill it, with the program and at each change: `{ filled }`, to the IDE inside the IDE and to its programs alike. The sandbox is as it was, and nothing that the frame sends is listened to for this.

### Sharp text at any scale

A scale of 1.96 has to draw some pixels wider than others, or blend them:

| Method | Text at 1.96 |
|---|---|
| The nearest pixel (`image-rendering: pixelated`, as in the default) | sharp edges, but strokes of one pixel are one or two wide, by where they lie: letters look uneven |
| The browser's smooth scaling | even, and blurred over the width of a whole pixel |
| **Each pixel drawn 2 by 2 without smoothing, and that made smaller smoothly** (chosen) | even strokes; an edge is soft by less than one device pixel |

So a second canvas lies over the program's own, with each pixel drawn n by n: n is the next whole number, at most 4, and with at most 16 million pixels in all. The browser scales it. It is there only in the two new states and only when the scale is no whole number; each new frame costs one more copy. A screen that is larger than the window is scaled smoothly. `_SMOOTH` and `$RESIZE:SMOOTH` stay as they are. The program's canvas is not touched.

## Alternatives

- **One button that goes round the three states.** From the whole window back to the default it would pass through full screen.
- **A menu.** It would lie over the program.
- **The stage in full screen**, as for `_FULLSCREEN`. A program started from the IDE would be behind it.
- **A strip for the buttons at all times.** Simpler, but it makes the default smaller in more windows.
- **Whole numbers in the new states too.** The IDE in the window of the issue would have stayed as small as it was.

## Limits

- While a program runs in the IDE, the keyboard reaches the buttons only where it reaches Stop: from a question or a message box (ADR-1830, ADR-1692).
- A program without a window has no buttons: its text fills the page anyway.
- Not shown by the checks: a real phone, the browser's way out of full screen when Escape is held, how the text looks to a person, and the speed on an old machine.

## Evidence

- `scripts/web-test-size-places.mjs`, under node: the places of the screen and the buttons for many screens and windows, with the touch controls of `touch.js`.
- `scripts/web-test-size.mjs`, in Chrome (`web-test.sh`, `web-site-test.sh`) and Firefox (`web-firefox-test.sh`, on SSS's page): each state, presses on the screen and keys in each, what is kept, the way out of full screen, Alt+Enter, the keyboard, other sizes of the window and zoom, blocked storage, no Fullscreen API, and a phone's screen upright and on its side.
- The checks `size` and `phonesize` of `scripts/web-ide-test.mjs` in both browsers, and `own` for the IDE inside the IDE.
