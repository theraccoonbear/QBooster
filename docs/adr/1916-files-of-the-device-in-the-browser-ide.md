# ADR-1916: Two buttons of the browser IDE's page open a file of the device and download the program

- **Status:** Accepted (implemented, #916)
- **Date:** 2026-12-30
- **Amended by:** ADR-1959: the two buttons for the display size are in the strip too
- **Related:** #916, #692, #917, #900, #708; ADR-1711 (amended: two more insertions), ADR-1762 (amended: what the IDE says of a saved text), ADR-1067, ADR-1767, ADR-1779, ADR-1811

## Context

The files of the browser IDE are in the browser. A program came in from the device by pasting its text and went out by copying it.

Read in the QB64-PE 4.5.0 source (`source/ide/ide_methods.bas`, **I**):

- A file dropped on the window is opened: its path goes into `IdeOpenFile$`, and the code of Open runs (I:1440-1447). That asks whether to save unsaved text (I:6620-6642) and then loads the file without a window for a name (I:12406).
- The first save of a program asks for a name, the later ones do not. So a file dialog of the system would see only the first.
- On loading, the IDE takes memory for eight times the file, turns tabs into spaces and drops carriage returns. A save writes line feeds.

## Decision

### Buttons of the page, not the option GUI Dialogs

1. The page has two buttons, **Open from this device** and **Download NAME**. The IDE's own Open and Save, which show the files kept in the browser, stay as they are, and GUI Dialogs stays off. `_OPENFILEDIALOG$` and `_SAVEFILEDIALOG$` of other programs are #692.
2. **Their place** is a strip of the page that the stage leaves free, so they cover nothing: at the right where the window is wider than 8 to 5, else at the top. The IDE's screen is 3 to 2, so that is where room is left. The strip is there from the start and does not move. A program that runs covers it; the buttons for the display size (ADR-1959) are in the bar over the program then.
3. **They do not take the focus**, so a phone's keyboard stays open. What the browser itself does at a download is its own: Firefox on a desktop opens its list of downloads, which has the keys until it is closed.
4. **With the keyboard**, Shift+F6 goes to the strip, Tab to the next button, those of the page's boxes too, and Escape or a press of a button, with the mouse too, goes back to the IDE. The runtime takes every other key of the page for the IDE. The IDE itself does the same for F6 with Shift as without, so nothing of it is lost.
5. The page's messages are in a live region (`role=status`).

### Open from this device (`tools/web-ide/files.mjs`)

1. The browser's own window gives one file. There is no filter for types: a browser that does not know `.bas` could make every file unavailable.
2. The page leaves the path for the IDE. Where the IDE looks for a dropped file, an insertion looks for it too and goes the same way, with the IDE's question about unsaved text.
3. **The copy is made after that question**, by a second insertion before the file is loaded. With Cancel nothing has changed. When the answer is a save to the same name, that text is there before the copy is made, and falls under the next rule.
4. **A file of that name with other content is kept beside it** as `NAME-copyN.EXT`, the rule of two tabs (ADR-1067, amendment #900), and the page says so. The same content makes no copy. What the page keeps of a text until its file is stored (ADR-1762) follows the file to that name. Where a folder has the name it stays, and the new file gets the other name.
5. **The bytes are copied as they are**, into the folder that the browser keeps and the IDE starts in. The IDE changes line ends when it saves.
6. **The name** loses its path, control and format characters and what is over 255 bytes, whole characters with the extension kept. What is then no name is `untitled.bas`.
7. **At most 2 MB.** An empty file is refused, and so is a program in the binary form of QuickBASIC 4.5, QBX or VBDOS, by the marks that the IDE goes by: the IDE needs a converter for it that is not in this build. Each refusal says why, and is made before anything is written. The largest file of the IDE's own source has 1.2 MB. A file of 2 MB with 41,000 lines was in the editor after 8.2 s in CI, in headless Chrome.
8. While the IDE is in a menu or a window of its own it does not look. The page says after 1.5 seconds that the file is opened when that is closed. Of several files chosen meanwhile the last one is opened, and the page names the one that is not. The one that the IDE is asking about is kept beside it.
9. The page shows `Opening NAME` before the IDE loads the file, and waits until that is drawn.
10. The file goes nowhere but into this browser.

### Download

1. It gives the program on the screen under its name, or `untitled.bas`: **the newest text, saved or not**. Text that is not saved comes from the entry that the page keeps anyway (ADR-1762), a saved program from its file, byte for byte.
2. So that the page knows the file of a program that was opened and not changed, the IDE now names it when it says that nothing is unsaved.
3. Nothing is downloaded without a press, and there is one button, not an offer for each save.
4. The address of the bytes is good until the next download, as the browser may ask where to put the file for as long as the person likes.

## Alternatives

- **The file dialogs with GUI Dialogs on.** The page would have to list the kept files itself, a save after the first has no dialog, and unsaved text cannot be downloaded.
- **The copy at once, before the IDE's question.** A save to the same name would then replace the new file.
- **A menu or a box over the IDE.** It covers part of the IDE's menus on a small screen.
- **Writing into the chosen file** where a browser allows it: #917.

## Consequences

- Each time a changed file of one name is opened, another copy stays. They are the person's to delete.
- The current line of an unsaved text is as it was typed, not as the IDE lays it out.
- The stage no longer begins at the page's edge. The phone's keyboard bar reckoned with that and now takes the stage's place into account (`KeyboardControls.box`, ADR-1779).
- When the pin moves (ADR-1711, section 7), the two places are found again.

## Evidence

- `scripts/web-ide-files-test.mjs` and `scripts/web-ide-unsaved-test.mjs`, under node: names, copies, order, refusals, storage that is refused, and what Download gives.
- The checks `device` and `phonedevice` of `scripts/web-ide-test.mjs`, in headless Chrome and headless Firefox (ADR-1811) with the IDE itself. They read the download from the disk. Not covered: the windows of a phone's browser for choosing a file and for a download.
