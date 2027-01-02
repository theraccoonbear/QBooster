# ADR-1811: A few checks of the browser IDE run in Firefox too, over WebDriver BiDi

- **Status:** Accepted
- **Date:** 2026-12-30
- **Related:** issue #811; ADR-1711 and ADR-1767 (the IDE's page), ADR-1779 (the phone's keyboard), ADR-1830, ADR-1692, ADR-1083 (the dev image), ADR-1802 and ADR-1870 (which jobs run)

## Context

Every browser check ran in one engine, Chrome's headless shell, over the DevTools protocol (`scripts/web-cdp.mjs`). The IDE's page is meant for Firefox and Safari too. Nothing would have noticed a change that breaks it there.

What differs in Firefox: its own JSPI, on by default from 153; the events of a text field, from which the phone's keyboard is read; when a page may play sound; and where the focus goes between the page and the frame of a program.

## Decision

1. **The checks are the same, not copies.** `scripts/web-ide-test.mjs` takes `--firefox BIN` in place of `--chrome BIN`. `scripts/web-bidi.mjs` has the calls of `web-cdp.mjs` for Firefox. What a check needed the DevTools for and Firefox can do too became a call of both: text without a key, eval in the frame of a program, reload, the browser's questions, the list of requests. Checks that compose text, hold requests back or grant permissions still send the DevTools' own commands and are Chrome's only.
2. **WebDriver BiDi, straight to Firefox.** It is the standard protocol, it goes over a WebSocket, which node has, and Firefox serves it itself (`--remote-debugging-port`). So there is no geckodriver, no package, and nothing between the check and the browser.
3. **Some of the checks, on the finished page.** The job `web-firefox` takes the artifact that the job `site` publishes, puts it where the site has it, and runs `scripts/web-firefox-test.sh`:

   | Check | What it shows in Firefox |
   |---|---|
   | `run` | the page opens by its button; a typed program is built by F5 and its output is right; a changed and an unchanged one |
   | `saved` | a saved program is there after the page is loaded again, and runs |
   | `unsaved` | a text that was not saved is offered after the page is loaded again, with its name, and is gone after Save, New and Exit (ADR-1762) |
   | `unsavedlarge` | the same for a text of 1 MB (#935) |
   | `unsavedbusy` | the IDE starts when another tab keeps the unsaved texts busy, says so, and the text stays |
   | `leave` | leaving with unsaved text asks first |
   | `asks` | `INPUT` in the window and on the console; Shift+Tab goes from the line to Stop (ADR-1830) |
   | `box` | `_MESSAGEBOX` by the keyboard alone, and Shift+Tab from it to Stop, which Firefox does not do by itself (ADR-1692) |
   | `help` | F1 on a keyword shows its page, which a stand-in for the wiki gives; Update All Pages asks for nothing; six ways in which the wiki fails, and a page after them (ADR-1770) |
   | `phone` | by touch alone: the keyboard's button gives the focus to the field, text typed there, keys of the bar, the keyboard of a program |
   | `phoneclose` | a tap on Close, or on Stop during a build, leaves the phone's keyboard as it was, open or not (ADR-1779) |
   | `device` | Open from this device and Download, by the mouse and by the keyboard: the browser's window for a file opens, also twice for the same file, the bytes and the name of a download on the disk, also with a space and accents (ADR-1916) |
   | `phonedevice` | the same by touch, upright and on its side: the buttons cover nothing, and the keyboard stays open |
   | `phonehelp` | the same as `help` by touch |
   | `hidden` | F5, and then another tab in front: the program is built all the same (ADR-1929) |
   | `own` | the IDE's own source is loaded from a stand-in for its host, changed, built and run, with the time and the memory (ADR-1929), and programs are built and run in that IDE (ADR-1930) |
   | `lookalike` | a program that only has the place and a file name of that source gets nothing by it (ADR-1930) |
   | `size` | the buttons for the display size in the strip and over a program: the whole window, full screen by the keyboard, a program in each, what is kept after a reload (ADR-1959) |
   | `phonesize` | the same by touch: the one button for full screen, also over a program |
   | `sound` | `PLAY` is heard in a program started by touch; a page that nobody has touched stays silent |

   `sound` is new and runs in Chrome too. The page is only the one with JSPI, as the IDE has no other.

   One more is of the run page (ADR-1731), `boxfield` of `scripts/web-run-test.mjs` (#922), which has the same two drivers: `_INPUTBOX$` and `_COLORCHOOSERDIALOG` (ADR-1904). A box that comes leaves the focus to the editor and typing goes on there; the first focus selects the field's text; a colour is taken as it is and typed as `#rrggbb`; Shift+Tab goes to Stop and Tab comes back to the text as it was; Stop ends a program with a box open. It needs a page whose editor stays in reach while a program runs, which the IDE's is not. The run page is not built for it: the artifact has all of it but `index.html` and `page.mjs` of `tools/web-run/`, which the script puts there.

   And `capitals` of the same script (#911): the bar's Ctrl and Alt with a letter of a phone's keyboard that was asked for capitals (ADR-1779). No app that the site publishes takes such keys, so the check gives the program of the run page that setting.

   And `editing` of the same script (#934): while a phone's keyboard is open, a tap on Run or Stop leaves the focus in the editor; it brings no keyboard that is closed.

   The last one, `saves` (#783), is of SSS's page, which the job takes from the job `sss-web-reusable`: the saves that earlier published versions left in the browser are there and read by the game (ADR-1067). It took 30 seconds in run 52950279874. So is `sizes` (#959), the buttons for the display size on a game's page, with a mouse and on a phone's screen (`scripts/web-test-size.mjs`, ADR-1959).
4. **The job fetches Firefox and its libraries; the image stays as it is.** `tools/firefox/firefox.ref` has the address and the SHA-256 of an extended support release, and `scripts/fetch-firefox.sh` checks the sum before it unpacks. `tools/firefox/packages.txt` lists the libraries that Firefox links and the image's stage `emscripten` lacks: `libgtk-3-0t64` and what it needs, 45 packages with exact versions, 86 MB. `scripts/fetch-firefox-libs.sh` gets them from the pinned Ubuntu snapshot that the image was built from. apt checks the signature of its index and the hash of each package. They are unpacked into `build/firefox-libs`, not installed, so no other job and no build sees them. That took 19 seconds in a trial run (52783564447), so nothing of it is cached.

   A download that fails is tried three times within limits. After that the step ends with status 3 and says that it was the network, so that such a red run is not taken for a failure of the project's code. A wrong signature or hash, an address that is gone, or a version that the snapshot does not have, says that instead.

   In the image the packages would be simpler, but a new image is expensive:
   - The name of our own Clang in the Actions cache is a hash over the whole `Containerfile` (`scripts/web-llvm.sh key`). One package more and the workflow `web-llvm` builds LLVM twice, which took 38 to 53 minutes: once each for the pull request, its train and `main`. #909 is about a narrower key.
   - The three images that are cached would be there again under a new name, about 3.3 GB for the pull request, for its train and for `main` each. GitHub removes entries beyond 10 GB for a repository, the one that was not used for the longest time first.
5. **It is moved by hand, with Chrome's version.** Nothing in this repository notices that the support of an extended support release has ended, as nothing does for the other pinned tools. An old one is no danger: it opens pages of this repository only, in a container without a network. But it drifts from what people use. So whoever moves Chrome's version in `install-emscripten-image.sh` moves this one to the newest extended support release too. Whoever moves the Ubuntu snapshot has to renew `packages.txt`: `fetch-firefox-libs.sh --list` prints it, and the job fails until that is done if a version is gone.

## What the driver sets, and why

- **A tab that it opens itself.** The first tab of a headless Firefox can be seen but never has the focus: `document.hasFocus()` stays false and no focus event comes, also after `browsingContext.activate` and a press of the mouse. The phone keyboard then never opens, since it waits for the focus. A tab made by `browsingContext.create` has it. The driver presses the mouse once on that tab while it is still empty, which takes the focus from the address bar; the page that is loaded after it has seen no press.
- **A sound device that is not there** (`media.cubeb.force_mock_context`). A container has no sound device, and without one an `AudioContext` stays `suspended` for ever, whatever was touched. With Firefox's own stand-in it is `suspended` before the first touch and `running` after it. So Firefox's rule about sound without a touch is what the check meets; the preferences that turn that rule off are not used.
- **A touch screen** (`dom.w3c_touch_events.enabled`, `ui.primaryPointerCapabilities`, `ui.allPointerCapabilities`), for the phone's checks only. The page then sees a coarse pointer. Firefox does not know BiDi's `emulation.setTouchOverride`.
- **The question on leaving a page** (`dom.disable_beforeunload` false), so that it does not depend on what automation turns off.
- **No window for a file** (`unhandledPromptBehavior`, `file: 'dismiss'`). Firefox says that the page opened one (`input.fileDialogOpened`), and the check gives the file by `input.setFiles`. The field gets no `cancel` event, and Firefox then takes its window to be open still: in a trial (run 52850184868) a second press on the same field opened none. The IDE's page makes a new field for each press.
- **A folder of its own for downloads** (`browser.download.dir`). The check reads there what Firefox has written. Firefox's own list of downloads stays closed (`browser.download.alwaysOpenPanel`): on a desktop it opens by itself at a download and has the focus until it is closed. The checks are about where the page leaves the focus.
- **Text without a key** by `document.execCommand('insertText')`, since BiDi has no command for it. It gives an `input` event on the field, with a made key event 229 around it, as Android's keyboards send. Every other key is a real key event of Firefox.

## What this does not show

- Firefox for Android on an emulator, which is #902, and a real phone: its keyboard, its window for a file and where it puts a download, the text that it composes, and the part of the screen that it covers, for which the checks have a stand-in (ADR-1779).
- Sound that can be heard. The clock of the sound runs and the program's sound is given to it; nobody listens.
- Safari, and anything on iOS.
- The rest of the browser checks: the games, but for the saves and the display size of SSS, the other checks of the run page, files that do not come, the clipboard.
- The browser's own window of colours, which stays for a check by hand.
