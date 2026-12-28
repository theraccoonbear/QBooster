# ADR-1710: Desktop dialogs are shown through the system's dialog tool; with none, the answer is cancelled

- **Status:** Accepted (implemented: #710)
- **Date:** 2026-12-27
- **Related:** issues #710, #692, #366, #316 (M6), #551, #708; amends ADR-1343

## Context

The dialog keywords are `_MESSAGEBOX`, `_INPUTBOX$`, `_OPENFILEDIALOG$`, `_SAVEFILEDIALOG$`, `_SELECTFOLDERDIALOG$`, `_COLORCHOOSERDIALOG` and `_NOTIFYPOPUP`. All were rejected when translating before #710.

qb64pe 4.5.0 shows them with its bundled tinyfiledialogs, which on Linux runs an external program such as zenity or kdialog; with none installed it prints a banner and asks on the console (ADR-1343, Evidence).

ADR-1343 decided that on Linux and macOS QBooster runs no external program: `_MESSAGEBOX` uses SDL's message box and the other dialogs return the cancelled answer, because what an external program offers depends on what the machine has installed. A program that relies on these dialogs then cannot get an answer on a desktop that could give one: the QB64-PE IDE (#708) calls the file dialogs for Open and Save while its GUI Dialogs option is on, which is the default (`ide/config/cfg_methods.bas`), and treats "" as cancelled (`ide/ide_methods.bas`).

## Decision

This applies to Linux and macOS with the sdl2 backend. How it is done is under Implementation.

1. `_INPUTBOX$`, `_OPENFILEDIALOG$`, `_SAVEFILEDIALOG$`, `_SELECTFOLDERDIALOG$`, `_COLORCHOOSERDIALOG` and `_NOTIFYPOPUP` show a real desktop dialog or notification when a system tool for it is available (for example zenity or kdialog on Linux, osascript on macOS).
2. With no such tool, the answer is the cancelled one: "" or 0, and no effect for `_NOTIFYPOPUP`. QBooster does not print tinyfiledialogs' console fallback.
3. `_MESSAGEBOX` is as ADR-1343 has it: SDL's message box, its buttons mapped to tinyfiledialogs' return values.
4. The values a program sees are qb64pe's.

Requirements that follow from running an outside program:

- **No shell.** The tool is run with an argument vector. Titles, messages, default values, filters and paths are data and can never be interpreted as commands. Where a tool takes a script (osascript), the script is fixed and the program's strings reach it as arguments, never as part of its source.
- **Run-time lookup.** The tool is looked for when the program runs. It is not a build or link dependency, and a program built on a machine without it uses it where it is present.
- **The window stays alive.** The dialog blocks the program (ADR-1343, point 7); the window keeps presenting and handling events while the dialog is open, where the platform allows it.
- **Headless and test runs never open a dialog.** The headless backend answers as cancelled without looking for a tool. No test run opens a dialog on a desktop; tests of the dialog path substitute a stand-in for the tool.

Not changed: the headless backend, libretro, Android, iOS and the browser keep ADR-1343's results, and Windows follows qb64pe on Windows (#365).

**Open:** whether the browser's `_MESSAGEBOX` is `alert`/`confirm` (ADR-1343, #366) or the page's own HTML dialog (#692) is not decided here.

## Implementation

- **The calls.** `runtime/platform.h` section 1c: `qbrt_plat_dialog_start` shows a dialog, `qbrt_plat_dialog_poll` asks for its answer. `runtime/core/qbrt_dialog.c` reads the arguments and checks the answers as qb64pe 4.5.0 does, and waits in `qbrt_wait_ns` between two polls, so the window presents and handles events and a host-driven program yields. Closing the window ends the program and the tool.
- **The tool** (`runtime/backends/sdl2/dialogs.c`) is looked for in the absolute directories of `PATH` at each call and started with `posix_spawn`: zenity, else kdialog, on Linux (kdialog first on KDE and LXQt); for a notification notify-send before them; osascript on macOS. qb64pe tries further programs, and notify-send last. No tool is looked for without a display: the `dummy` and `offscreen` drivers, or on Linux neither `DISPLAY` nor `WAYLAND_DISPLAY`.
- **Strings.** Each one is the value in an `--option=value` argument or comes after `--`, so a leading dash makes no option of it. A backslash is doubled where the tool reads escapes, and a `_` in zenity's entry text, which it would take for an underlined letter; the text shown is the program's. For osascript the strings are arguments after the kind of dialog.
- **Answers.** An open dialog's answer must be a file that can be opened (of several, the ones that cannot are left out), a save dialog's a valid name in a directory that exists, a folder dialog's a directory that can be read; otherwise the program gets "". A colour has alpha 255.
- **`_INPUTBOX$`** asks for a password, with the text hidden, when the initial text is given and is "". qb64pe's zenity call hides the text when the initial text is left out as well.
- **`_MESSAGEBOX`.** SDL shows its message box on the thread of the window and returns when it is answered, so the window does not present meanwhile. Closing the box is a cancel. If SDL cannot show a box, the answer is the cancelled one.
- **Other targets.** Android and iOS show SDL's message box and answer the other dialogs as cancelled; the Switch, the Vita and the Wii U answer all of them as cancelled, as headless, libretro and the browser do.
- **Difference from qb64pe.** The text typed into an input box reaches the program unchanged. qb64pe passes it through a shell command that joins its spaces and expands a `*`.

## Alternatives rejected

- **No external program** (ADR-1343 as accepted): the same result on every machine, but file, folder, colour and text dialogs never work on a desktop.
- **tinyfiledialogs as qb64pe ships it:** it adds the console fallback, whose behaviour depends on what the machine has installed and takes over the program's console.
- **Linking a GUI toolkit:** a build and run-time dependency, against SSS shipping as one binary that needs only the OS's own libraries.
- **Dialogs drawn by the runtime:** not the desktop's dialogs, and a file browser and colour picker of its own to write and maintain.

## Consequences

- What a program gets depends on what the machine has installed: a dialog where there is a tool, the cancelled answer where there is none. A program written for qb64pe already handles the cancelled answer.
- The runtime starts and waits for a child process behind `runtime/platform.h`.
- Answers given by a person cannot be blessed. The cancelled results are blessed with a stand-in that cancels every dialog (`' dialog` cases: `dialog_cancelled`, `dialog_statements`). With no tool qb64pe asks on the console, and at end of input it asks for ever, so that result cannot be blessed.
- `scripts/dialog-test.sh` runs the same program built by qb64pe and by the sdl2 backend against stand-ins for zenity and kdialog and compares the results; it also checks each argument the tools get, dangerous strings, the choice of the tool, no tool, the window while a dialog is open, and SDL's message box answered with keys. `scripts/dialog-osascript-test.sh` checks the AppleScript and its arguments on macOS. Neither opens a dialog on a desktop, so the look of the real tools is for a person to check.
- #692 states that Linux and macOS use the same tool-based approach as qb64pe, `_MESSAGEBOX` included. Point 3 keeps SDL's message box, and point 2 omits qb64pe's console fallback.

## Evidence

ADR-1343 (qb64pe 4.5.0 sources and probes), `docs/coverage.md`, issues #710, #692 and #366.
