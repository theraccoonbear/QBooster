# ADR-1710: Desktop dialogs are shown through the system's dialog tool; with none, the answer is cancelled

- **Status:** Accepted
- **Date:** 2026-12-27
- **Related:** issues #710, #692, #366, #316 (M6), #551, #708; amends ADR-1343

## Context

The dialog keywords are `_MESSAGEBOX`, `_INPUTBOX$`, `_OPENFILEDIALOG$`, `_SAVEFILEDIALOG$`, `_SELECTFOLDERDIALOG$`, `_COLORCHOOSERDIALOG` and `_NOTIFYPOPUP`. All are rejected when translating today (`docs/coverage.md`).

qb64pe 4.5.0 shows them with its bundled tinyfiledialogs, which on Linux runs an external program such as zenity or kdialog; with none installed it prints a banner and asks on the console (ADR-1343, Evidence).

ADR-1343 decided that on Linux and macOS QBooster runs no external program: `_MESSAGEBOX` uses SDL's message box and the other dialogs return the cancelled answer, because what an external program offers depends on what the machine has installed. A program that relies on these dialogs then cannot get an answer on a desktop that could give one: the QB64-PE IDE (#708) calls the file dialogs for Open and Save while its GUI Dialogs option is on, which is the default (`ide/config/cfg_methods.bas`), and treats "" as cancelled (`ide/ide_methods.bas`).

## Decision

This applies to Linux and macOS with a window (the sdl2 backend). None of it is implemented yet (#710).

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

## Alternatives rejected

- **No external program** (ADR-1343 as accepted): the same result on every machine, but file, folder, colour and text dialogs never work on a desktop.
- **tinyfiledialogs as qb64pe ships it:** it adds the console fallback, whose behaviour depends on what the machine has installed and takes over the program's console.
- **Linking a GUI toolkit:** a build and run-time dependency, against SSS shipping as one binary that needs only the OS's own libraries.
- **Dialogs drawn by the runtime:** not the desktop's dialogs, and a file browser and colour picker of its own to write and maintain.

## Consequences

- What a program gets depends on what the machine has installed: a dialog where there is a tool, the cancelled answer where there is none. A program written for qb64pe already handles the cancelled answer.
- The runtime starts and waits for a child process behind `runtime/platform.h`.
- Answers given by a person cannot be blessed. The cancelled results are qb64pe-blessed where qb64pe can produce them; accepted, cancelled and no-tool behaviour of the desktop path is checked by the backend's own tests.
- #692 states that Linux and macOS use the same tool-based approach as qb64pe, `_MESSAGEBOX` included. Point 3 keeps SDL's message box, and point 2 omits qb64pe's console fallback.

## Evidence

ADR-1343 (qb64pe 4.5.0 sources and probes), `docs/coverage.md`, issues #710, #692 and #366.
