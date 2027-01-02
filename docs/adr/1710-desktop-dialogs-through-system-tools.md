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
4. The values a program sees are qb64pe's, with two deliberate exceptions to the rule that qb64pe is the oracle, both for `_INPUTBOX$`:
   - **The text typed reaches the program unchanged.** qb64pe passes it through an unquoted shell `echo`, which joins its spaces and replaces a `*` with the names of the files in the current directory. The purpose of the dialog is to give the program what a person typed, and qb64pe's result depends on what the directory holds.
   - **The text is hidden only when the program asks for a password**, by giving "" as the initial text. qb64pe's zenity call also hides it when the initial text is left out, so that a person cannot see what they type. The value the program gets is the same.

Requirements that follow from running an outside program:

- **No shell.** The tool is run with an argument vector. Titles, messages, default values, filters and paths are data and can never be interpreted as commands. Where a tool takes a script (osascript), the script is fixed and the program's strings reach it as arguments, never as part of its source.
- **Run-time lookup.** The tool is looked for when the program runs. It is not a build or link dependency, and a program built on a machine without it uses it where it is present.
- **The window stays alive.** The dialog blocks the program (ADR-1343, point 7); the window keeps presenting and handling events while the dialog is open, where the platform allows it.
- **Headless and test runs never open a dialog.** The headless backend answers as cancelled without looking for a tool. No test run opens a dialog on a desktop; tests of the dialog path substitute a stand-in for the tool.

Not changed: the headless backend, libretro, Android, iOS and the browser keep ADR-1343's results (the browser's `_MESSAGEBOX` until ADR-1692, its `_INPUTBOX$` and `_COLORCHOOSERDIALOG` until ADR-1904), and Windows follows qb64pe on Windows (#365).

The browser's `_MESSAGEBOX` was left open here; ADR-1692 makes it a box of the page's own.

## Implementation

- **The calls.** `runtime/platform.h` section 1c: `qbrt_plat_dialog_start` shows a dialog, `qbrt_plat_dialog_poll` asks for its answer. `runtime/core/qbrt_dialog.c` reads the arguments and checks the answers as qb64pe 4.5.0 does, and waits in `qbrt_wait_ns` between two polls, so the window presents and handles events and a host-driven program yields. Closing the window ends the program and the tool.
- **The exit status.** An answer counts when the tool ends with status 0; a tool that fails or is cancelled ends with another, whatever it printed. A program started with SIGCHLD ignored would get no status from its children, and nothing the tool printed could replace it. So the status is not allowed to be lost: when the signal is ignored it has its default action while a dialog is open, when the program only waits, and is ignored again after it. SDL's message box, a child process under X11, is asked the same way.
- **Open files.** The tool gets standard input and error on `/dev/null`, its output on the pipe, and none of the program's other open files. They are closed for the tool alone, because the commands of `SHELL` have them, as with qb64pe.
- **The tool** (`runtime/backends/sdl2/dialogs.c`) is looked for in the absolute directories of `PATH` at each call and started with `posix_spawn`: zenity, else kdialog, on Linux (kdialog first on KDE and LXQt); for a notification notify-send before them; osascript on macOS. qb64pe tries further programs, and notify-send last. No tool is looked for without a display: the `dummy` and `offscreen` drivers, or on Linux neither `DISPLAY` nor `WAYLAND_DISPLAY`.
- **Strings.** Each one is the value in an `--option=value` argument or comes after `--`, so the tool takes none for an option because of a leading dash. One case remains with kdialog: Qt looks for its own options (`-reverse`, `-style=`, `-stylesheet=` and others) in every argument, also after `--`, and kdialog takes the initial text of an input box and the file filter only as such arguments. A program's text there that is one of Qt's options is taken by Qt and not shown; kdialog has no other form for them. It can change how the dialog looks, not run a command. The start path is always absolute, so never such an option. A backslash is doubled where the tool reads escapes, and a `_` in zenity's entry text, which it would take for an underlined letter; the text shown is the program's. For osascript the strings are arguments after the kind of dialog.
- **Answers.** An open dialog's answer must be a file that can be opened, a save dialog's a valid name in a directory that exists, a folder dialog's a directory that can be read; otherwise the program gets "". When several files are allowed and more than one is given, the ones that cannot be opened are left out; when none can, the program gets the name before the last one, not "" (measured with two, three and four names). An empty name counts there: of missing files, `n1|` gives `n1`, and `|n1` and `n1||n2` give "". The answers are separated by `|`, so there a name that contains one is taken for two names; where one file is allowed it can be opened, and a save dialog refuses it. A save dialog's answer is the name as the tool gives it: no extension is added for the patterns, an existing file and the name of a directory are accepted, and a name that ends in `/` gives "". Names that are not ASCII and spaces at the end are kept. `_CWD$` is the same after every dialog that returns a value. All this is measured from qb64pe with `conformance/dialog-tools/answers.bas`; what a real tool does to a name before it answers, such as adding an extension, is not. A colour has alpha 255.
- **`_INPUTBOX$`** asks for a password, with the text hidden, when the initial text is given and is "" (Decision, point 4).
- **`_MESSAGEBOX`.** SDL shows its message box on the thread of the window and returns when it is answered, so the window does not present meanwhile. Closing the box is a cancel. If SDL cannot show a box, the answer is the cancelled one.
- **Other targets.** Android and iOS show SDL's message box and answer the other dialogs as cancelled; the Switch, the Vita and the Wii U answer all of them as cancelled, as headless and libretro do, and the browser but for `_MESSAGEBOX` (ADR-1692), `_INPUTBOX$` and `_COLORCHOOSERDIALOG` (ADR-1904).

## Alternatives rejected

- **No external program** (ADR-1343 as accepted): the same result on every machine, but file, folder, colour and text dialogs never work on a desktop.
- **tinyfiledialogs as qb64pe ships it:** it adds the console fallback, whose behaviour depends on what the machine has installed and takes over the program's console.
- **Linking a GUI toolkit:** a build and run-time dependency, against SSS shipping as one binary that needs only the OS's own libraries.
- **Dialogs drawn by the runtime:** not the desktop's dialogs, and a file browser and colour picker of its own to write and maintain.

## Consequences

- What a program gets depends on what the machine has installed: a dialog where there is a tool, the cancelled answer where there is none. A program written for qb64pe already handles the cancelled answer.
- The runtime starts and waits for a child process behind `runtime/platform.h`.
- Answers given by a person cannot be blessed. The cancelled results are blessed with a stand-in that cancels every dialog (`' dialog` cases: `dialog_cancelled`, `dialog_statements`). With no tool qb64pe asks on the console, and at end of input it asks for ever, so that result cannot be blessed.
- `scripts/dialog-test.sh` runs the same program built by qb64pe and by the sdl2 backend against stand-ins for zenity and kdialog and compares the results; it also checks each argument the tools get, dangerous strings, the files open in the tool, a program started with SIGCHLD ignored, the choice of the tool, no tool, the window while a dialog is open, and SDL's message box answered with keys. `scripts/dialog-osascript-test.sh` checks the AppleScript and its arguments on macOS. Neither opens a dialog on a desktop, so the look of the real tools is for a person to check.
- #692 states that Linux and macOS use the same tool-based approach as qb64pe, `_MESSAGEBOX` included. Point 3 keeps SDL's message box, and point 2 omits qb64pe's console fallback.

## Evidence

ADR-1343 (qb64pe 4.5.0 sources and probes), `docs/coverage.md`, issues #710, #692 and #366.
