# ADR-1343: Platform-limited features follow qb64pe on Linux; a target that cannot act gives qb64pe's no-host result

- **Status:** Accepted; the desktop (Linux and macOS) results of the dialogs other than `_MESSAGEBOX` are superseded by ADR-1710 (a system dialog tool where one is available), which also implements the dialog rows, the browser's excepted (#366); in the browser `_MESSAGEBOX` is ADR-1692's, `_INPUTBOX$` and `_COLORCHOOSERDIALOG` are ADR-1904's; the clipboard rows are implemented by ADR-1709
- **Date:** 2026-12-16
- **Related:** issues #343, #316 (M6), #326, #327, #328, #332, #337, #338, #341, #342, #344, #364, #365, #366; ADR-0009, ADR-0016, ADR-1036, ADR-1059, ADR-1062, ADR-1064, ADR-1066, ADR-1067, ADR-1069, ADR-1072, ADR-1073, ADR-1304, ADR-1317

## Context

`docs/coverage.md` classes 54 of qb64pe 4.5.0's keywords platform-limited: what they do depends on what the host can do. The project brings QB64-PE programs to more platforms and never extends the language or adds program-visible APIs (ADR-1317), so a target that cannot do what qb64pe does needs a decided result that a program written for qb64pe already understands, and the user needs a table of what differs where.

The targets: native Linux and macOS with the headless or the sdl2 backend, straight through or host-driven (ADR-1062, ADR-1222, ADR-1304); the browser, JSPI or Asyncify (ADR-1064, ADR-1066, ADR-1067); a libretro core (ADR-1069); Android and iOS, both on the sdl2 backend (ADR-1072, ADR-1073). Windows is planned (#344).

### What qbooster does today

qbooster's translation does not depend on the target: `build/qbooster` is always native and a program is translated once for every build (ADR-1064 item 2, ADR-1066 item 2). So a keyword that qbooster rejects is rejected for every target alike, and today each of the 54 rows behaves the same on every target. Probes as in `docs/coverage.md` (`build/qbooster` at `bedd015`):

| Rows | Today, every target |
|---|---|
| 50 rows | rejected when translating (the message is in `docs/coverage.md`) |
| `_OPENCLIENT` | translated; at run time fails fast with `qbrt: not implemented: _OPENCLIENT (no network on this backend)` (`conformance/failfast/openclient.bas`, ADR-0016) |
| `INP`, `LPOS` | translated as implicit arrays (#272): wrong |
| `COM` (`OPEN "COM1:9600,N,8,1" FOR RANDOM AS #1`) | an ordinary file named `COM1:9600,N,8,1` through `platform.h` section 7 (`PUT` writes to it), as qb64pe on Linux (below) |

`_OS$` is `[LINUX][64BIT]` on every target, macOS and wasm32 included, and `$IF LINUX` holds while `$IF WIN` and `$IF MAC` do not (`runtime/core/qbrt_file.c` `qbrt_os`, `compiler/src/lexer.c` `meta_init`; ADR-1064 item 8).

### What qb64pe 4.5.0 does where the host cannot

libqb implements most of these features only on Windows, or only through its GLUT window; elsewhere each returns a fixed value. Read from `internal/c/libqb.cpp`, `libqb/src/shell.cpp`, `libqb/src/filesystem.cpp`, `libqb/src/gfs.cpp`, `parts/os/clipboard/clipboard.cpp`, `parts/gui/gui.cpp` and the generated `qbx.cpp` of the 4.5.0 install, and run where marked "probe" (qb64pe 4.5.0 in the dev image, `$CONSOLE:ONLY`, no `DISPLAY`, stdin from `/dev/null`; the programs and output are under Evidence):

| Feature | qb64pe on Linux |
|---|---|
| `SHELL cmd$` statement and function, `_HIDE` | `system(cmd$)`; the function returns the exit status (`SHELL("exit 3")` is 3, an unknown command 127, probe), -1 when `system` cannot start a shell; `SHELL ""` and `SHELL` do nothing and `SHELL("")` is 0 (probe) |
| `_SHELLHIDE(cmd$)` | `system(cmd$)`'s raw wait status: `_SHELLHIDE("exit 4")` is 1024 (probe) |
| `SHELL _DONTWAIT` | `fork`, then `system` in the child; the program goes on |
| `CHAIN file$` | nothing: `sub_chain` is all inside `#ifdef QB64_WINDOWS`; `CHAIN "no_such_343.bas"` continues with no error (probe) |
| `RUN file$` | `system(file$)`, then the program ends whatever the result: nothing after `RUN "true"` is printed (probe) |
| `_SCREENMOVE`, `_MIDDLE` | moves the GLUT window; no effect without one (probe) |
| `_SCREENX`, `_SCREENY` | 0 (the position is read on Windows and macOS only) |
| `_SCREENICON` statement / function | iconifies the GLUT window / 0 (the function reads the state on Windows only) |
| `_DESKTOPWIDTH`, `_DESKTOPHEIGHT` | GLUT's screen size; 0 with no display (probe) |
| `_ICON` | sets the window icon; image handle errors 258 and 5 |
| `_WINDOWHANDLE` | 0 |
| `_SCREENIMAGE` | a blank 32-bit image of `_DESKTOPWIDTH` by `_DESKTOPHEIGHT` (the capture is Windows only); with no display, error 5 (probe) |
| `_SCREENCLICK`, `_SCREENPRINT` | nothing (Windows and macOS only) (probe) |
| `_MOUSEMOVE` | warps the pointer in the GLUT window, error 5 outside the screen; nothing without a window (probe) |
| `_CLIPBOARD$`, `_CLIPBOARDIMAGE` | the X clipboard through the `clip` library; with no display, text set is read back from the program's own store and `_CLIPBOARDIMAGE` is -1 (probe) |
| Dialogs (`_MESSAGEBOX`, `_INPUTBOX$`, `_OPENFILEDIALOG$`, `_SAVEFILEDIALOG$`, `_SELECTFOLDERDIALOG$`, `_COLORCHOOSERDIALOG`, `_NOTIFYPOPUP`) | tinyfiledialogs: an external program (zenity, kdialog, yad, Xdialog and others); with none, it prints a banner to the console and asks for console input (probe); a cancelled dialog gives "" or 0 |
| `_ACCEPTFILEDROP`, `_TOTALDROPPEDFILES`, `_DROPPEDFILE$`, `_FINISHDROP` | nothing; every function 0 or "" (Windows only) (probe) |
| `_CONSOLETITLE`, `_CONSOLECURSOR`, `_CONSOLEFONT`, `_CONSOLEINPUT`, `_CINP` | nothing; the functions 0 (Windows console API only) (probe) |
| `_DIR$(kind$)` | `$HOME/Desktop`, `Documents`, `Pictures`, `Music`, `Videos`, `Downloads`, `.config`, `.local/share`, `/usr/share/fonts`, `/var/tmp`, `/opt` and so on, each only if the directory exists, else `$HOME`, else `./`; always with a trailing `/`; an unknown kind is the desktop (`_DIR$("nonsense")` with no `~/Desktop` is `$HOME/`, probe) |
| `LPRINT`, `LPOS`, `_PRINTIMAGE` | `LPRINT` draws into a hidden page and prints nothing; `LPOS` follows its column (4 after `LPRINT "abc";`, 1 after a new line, probe); `_PRINTIMAGE` does nothing (printing is Windows only) |
| `OPEN "COMn:..."` | an ordinary file of that name (probe: the file `COM1:9600,N,8,1` is created and `PUT` writes to it) |
| `INP`, `OUT`, `WAIT` | libqb's emulated ports (VGA palette, keyboard), the same on every OS (#341) |
| `$EXEICON:'file'` | the file must exist when compiling (`File '...' not found`); any content is accepted on Linux (probe) |
| `$VERSIONINFO` | accepted, no effect (probe) |
| TCP/IP (`_OPENCLIENT`, `_OPENHOST`, `_OPENCONNECTION`, `_CONNECTED`, `_CONNECTIONADDRESS$`) | sockets; a connection that cannot be made gives handle 0 (`_OPENCLIENT("TCP/IP:1:127.0.0.1")` is 0, probe) |
| HTTP (`_OPENCLIENT("HTTP:url")`, `_STATUSCODE`) | libcurl |

The decision has to cover both: what each target can do, and which of qb64pe's behaviours is the spec for it.

## Decision

1. **The reference is qb64pe 4.5.0 on Linux, for every target but Windows.** A platform-limited feature gives, on Linux, macOS, the browser, libretro, Android and iOS, the results qb64pe gives on Linux x86-64: the spec of ADR-1036, the one the oracle can bless, and the OS `_OS$` already reports on all of them. Where qb64pe does something only on Windows (or on Windows and macOS), these targets do what it does on Linux. The Windows target (#344) follows qb64pe on Windows (#365).
2. **A target that can act, acts.** Where qb64pe on Linux acts on the host (a process, its window, the desktop, the clipboard, a dialog, the network), a target that can do the same does it, with its own means where they differ (SDL in place of GLUT, `fetch` in place of libcurl). The values a program sees are qb64pe's.
3. **A target that cannot act gives qb64pe's no-host result.** That is the result qb64pe on Linux gives when the host has no such thing: no display (`$CONSOLE:ONLY` with no X server), no shell, no dialog program, a connection that cannot be made. It is a value or an error a program written for qb64pe already handles. QBooster adds no error code, no capability function and no fail-fast for it.
4. **Never a translation-time difference.** qbooster translates once for every target, so a platform-limited keyword is accepted (with qb64pe's own translation-time checks, such as `$EXEICON`'s file) or rejected alike everywhere. The difference is made at run time, by the backend behind `runtime/platform.h`.
5. **Fail-fast is for gaps only.** `qbrt_unimplemented` (ADR-0016) stays the marker of a form not implemented yet, as `_OPENCLIENT` is today. It is never a decided per-target result, and it goes away when the row's issue lands.
6. **Arguments are checked the same everywhere.** A form that does nothing on a target still raises the errors qb64pe raises for its arguments (an invalid image handle for `_ICON`, a position outside the screen for `_MOUSEMOVE` in a window program), so a program that is wrong is wrong on every target.
7. **Straight-through and host-driven runs give the same results** (ADR-1062). A blocking call (a `SHELL` that waits, a dialog) blocks the program; under host-driven execution it runs on the program side.
8. **Detection** is only what qb64pe offers: the results themselves (0 from `_DESKTOPWIDTH`, a 0 handle from `_OPENCLIENT`, "" from a dialog), `_SCREENEXISTS` and `_OS$`. No target-specific value is added to `_OS$` or to `$IF`.

### Per feature

The columns: **desktop**, native Linux and macOS with the sdl2 backend; **headless**, native with the headless backend (no window, as qb64pe with no display); **browser**; **libretro**; **mobile**, Android and iOS. "No effect" means the statement returns with nothing done, after its argument checks.

| Feature | desktop | headless | browser | libretro | mobile |
|---|---|---|---|---|---|
| `SHELL`, `_SHELLHIDE`, `_HIDE`, `_DONTWAIT` | as qb64pe: `system` (through a new `platform.h` call) | as desktop | no shell: statement no effect, `SHELL(...)` and `_SHELLHIDE(...)` -1 (exception: ADR-1711 has the page of the QB64-PE IDE, by a switch per page, serve a fixed list of commands) | as browser | as browser |
| `CHAIN` | no effect | no effect | no effect | no effect | no effect |
| `RUN file$` | runs `file$` as qb64pe does, then ends | as desktop | ends the program as after a command that cannot run | as browser | as browser |
| `_SCREENMOVE`, `_MIDDLE` (error 5 on every target under `$SCREENHIDE` until `_SCREENSHOW`: ADR-1700) | moves the window | no effect | no effect | no effect | no effect |
| `_SCREENX`, `_SCREENY` | 0 | 0 | 0 | 0 | 0 |
| `_SCREENICON` statement (error 5 as `_SCREENMOVE`: ADR-1700) | minimises the window | no effect | no effect | no effect | no effect |
| `_SCREENICON` function | 0 | 0 | 0 | 0 | 0 |
| `_DESKTOPWIDTH`, `_DESKTOPHEIGHT` | the display's size | 0 for a `$CONSOLE:ONLY` program; a window program sees what qb64pe sees under the conformance X server (ADR-1041, pinned by #337) | the screen's size (`screen.width`, `screen.height`) | 0 | the display's size |
| `_ICON` | sets the window icon | no effect | sets the page's icon | no effect | no effect |
| `_WINDOWHANDLE` | 0 | 0 | 0 | 0 | 0 |
| `_SCREENIMAGE` | a blank 32-bit image of the desktop's size | error 5 (no desktop) | a blank image of the screen's size | error 5 | a blank image of the display's size |
| `_SCREENCLICK`, `_SCREENPRINT` | no effect | no effect | no effect | no effect | no effect |
| `_MOUSEMOVE` | warps the pointer | moves the runtime's pointer as a warp under the conformance X server does (pinned by #338) | no effect (a page cannot move the pointer) | no effect | no effect |
| `_CLIPBOARD$` | the host clipboard (SDL's text clipboard) | the program's own store | the program's own store; text set is also offered to `navigator.clipboard.writeText` where the browser allows it; reading never asks for permission (ADR-1709: a paste by the user brings the system's text) | the program's own store | the host clipboard (SDL) |
| `_CLIPBOARDIMAGE` | the program's own store (SDL 2's clipboard carries text only) | the program's own store | the program's own store | the program's own store | the program's own store |
| `_MESSAGEBOX` | SDL's message box, its buttons mapped to tinyfiledialogs' return values | the cancelled answer: statement no effect, function 0 | a box of the page's for every set of buttons (ADR-1692; before it `alert` / `confirm`, which a sandboxed frame blocks and which lack a third button) | the cancelled answer | SDL's message box |
| `_INPUTBOX$` | the cancelled answer, "" (superseded for native Linux and macOS with a window by ADR-1710: the system's dialog tool; "" with none) | "" | a box of the page's with a text field (ADR-1904; before it `prompt`, which a sandboxed frame blocks and which cannot hide a password); cancelled: "" | "" | "" |
| `_OPENFILEDIALOG$`, `_SAVEFILEDIALOG$`, `_SELECTFOLDERDIALOG$` | "" (superseded for native Linux and macOS with a window by ADR-1710: the system's dialog tool; "" with none) | "" | "" | "" | "" |
| `_COLORCHOOSERDIALOG` | 0 (superseded for native Linux and macOS with a window by ADR-1710: the system's dialog tool; 0 with none) | 0 | a box of the page's with a colour field; cancelled: 0 (ADR-1904; before it 0) | 0 | 0 |
| `_NOTIFYPOPUP` | no effect (superseded for native Linux and macOS with a window by ADR-1710: the system's notification tool; no effect with none) | no effect | no effect | no effect | no effect |
| `_ACCEPTFILEDROP`, `_TOTALDROPPEDFILES`, `_DROPPEDFILE$`, `_FINISHDROP` | no effect; 0 and "" | the same | the same | the same | the same |
| `_CONSOLETITLE`, `_CONSOLECURSOR`, `_CONSOLEFONT` | no effect | no effect | no effect | no effect | no effect |
| `_CONSOLEINPUT`, `_CINP` | 0 | 0 | 0 | 0 | 0 |
| `_DIR$` | qb64pe's POSIX rules over `platform.h` section 8 (`HOME`) and `qbrt_plat_path_kind` | as desktop | as desktop (`HOME` is `/home/web_user`, kept across visits, ADR-1067) | as desktop (the frontend's `HOME`) | as desktop (Android: the app's storage, ADR-1072; iOS: the app's container, so `_DIR$("documents")` is its `Documents`, ADR-1073) |
| `LPRINT`, `LPOS`, `_PRINTIMAGE`, `WIDTH LPRINT` | as qb64pe on Linux: nothing printed, `LPOS` follows the column | the same | the same | the same | the same |
| `OPEN "COMn:..."` | an ordinary file of that name | the same | the same (in the page's file system) | the same | the same |
| `INP`, `OUT`, `WAIT` | libqb's emulated ports | the same | the same | the same | the same |
| `$EXEICON` | the file must exist when translating; no other effect | the same | the same | the same | the same |
| `$VERSIONINFO` | accepted, no effect | the same | the same | the same | the same |
| TCP/IP | sockets (new `platform.h` calls) | as desktop | no sockets: every `_OPENCLIENT("TCP/IP:...")` and `_OPENHOST` gives 0, as a connection that cannot be made; other calls only ever get handles qb64pe calls invalid | sockets, as desktop | sockets, as desktop (what the Android manifest must declare for network use is established by #342) |
| HTTP (`_OPENCLIENT("HTTP:...")`, `_STATUSCODE`) | `platform.h` section 5 (ADR-1059): libcurl with `HTTP=curl`; with `HTTP=none`, the result of a connection that cannot be made (superseded for native Linux by ADR-1505: sockets and a vendored Mbed TLS are the default there; for macOS and Windows by ADR-1509: libcurl of the SDK and WinHTTP are the defaults) | as desktop | `fetch` (ADR-1067) | as desktop with `HTTP=none` | as desktop with `HTTP=none` until a mobile HTTP backend exists |

### Known differences from qb64pe, kept

- qb64pe on macOS reads `_SCREENX`, `_SCREENY` and does `_SCREENCLICK` and `_SCREENPRINT`; on macOS QBooster follows Linux (point 1), as its `_OS$` already does.
- On a Linux desktop qb64pe's dialogs run an external program when one is installed. QBooster shows SDL's message box and answers the other dialogs as cancelled; it does not run external programs or print tinyfiledialogs' console fallback, whose output depends on what the machine has installed. (Superseded by ADR-1710 for the refusal to run external programs: the dialogs other than `_MESSAGEBOX` use a system tool where one is available. SDL's message box and the omission of the console fallback stand.)
- `_CLIPBOARDIMAGE` uses the program's own store on every target but Windows: SDL 2's clipboard (`SDL_clipboard.h`, 2.30 in the dev image) has text calls only.
- `_DIR$` uses the Linux directory names on macOS too (`Videos`, not `Movies`; `/usr/share/fonts`); a name whose directory does not exist falls back to `$HOME`, as on Linux.

## Consequences

- No row is ever rejected or failed fast as a decided per-target result. Today's rejections and `_OPENCLIENT`'s fail-fast are gaps, tracked by the M6 issues below; once each lands, the row's behaviour on every target is the table above.
- Every decided value has a qb64pe source on Linux, so each implementing issue blesses its cases with qb64pe as usual: the headless results under `$CONSOLE:ONLY`, window results under Xvfb (ADR-1041). A target-specific result that qb64pe cannot produce (the browser's `prompt`, the display's size on a phone, SDL's message box) is checked by that target's own test (`scripts/web-test.sh`, `scripts/android-emu-test.sh`, `scripts/ios-sim-test.sh`), not blessed.
- `SHELL` and TCP/IP need new `platform.h` calls; `_DIR$`, `LPRINT`, `COM` and the console API need none.
- `docs/platforms.md` is the user-facing form of this table; `docs/coverage.md` links every platform-limited row to it, and `scripts/coverage.sh` fails when a platform-limited keyword has no entry there.
- Where today's behaviour differs from the table, the gap belongs to:
  - #332: `SHELL`, `_SHELLHIDE`, `_DONTWAIT`, `CHAIN`, `RUN file$`;
  - #337: the window, desktop, clipboard, dialog and drag-and-drop rows on the desktop, headless, libretro and mobile targets;
  - #366: the browser's own means for `_ICON`, `_DESKTOPWIDTH`, `_DESKTOPHEIGHT`, `_SCREENIMAGE`, `_MESSAGEBOX`, `_INPUTBOX$` and `_CLIPBOARD$`;
  - #327: the console API; #338: `_MOUSEMOVE`, `_CINP`; #328: `_DIR$`; #341: `INP`, `OUT`, `WAIT`; #326: `$EXEICON`, `$VERSIONINFO`;
  - #342: TCP/IP, HTTP and `COM`;
  - #364: `LPRINT`, `LPOS`, `_PRINTIMAGE`, `WIDTH LPRINT`;
  - #365: the Windows target's behaviour for every row (#344).
- The rule may be revisited for one feature at a time by a later ADR (for example, if a target gains a file dialog); it never adds a program-visible API.

## Evidence

- `docs/coverage.md` and `scripts/coverage-probes.tsv` (today's qbooster results); `conformance/failfast/openclient.bas`; `runtime/core/qbrt_file.c` (`qbrt_os`, `qbrt_openclient`); `compiler/src/lexer.c` (`meta_init`).
- qb64pe 4.5.0 sources: `internal/c/libqb.cpp` (`func_lpos`, `qbs_lprint`, `func__windowhandle`, `sub__mousemove`, `sub_run`, `sub__icon`, `func__desktopwidth`, `func_screenicon`, `func__openclient`, `func__screenimage`, `sub__screenclick`, `sub__screenprint`, `sub__printimage`, `func__screenx`, `sub__screenmove`, `sub__consoletitle`, `sub__filedrop`, `func__droppedfile`, `sub__consolefont`, `sub__console_cursor`, `func__getconsoleinput`, `func__cinp`), `libqb/src/shell.cpp` (`func_shell`, `func__shellhide`, `sub_shell`, `sub_shell3`), `libqb/src/filesystem.cpp` (`func__dir`, `FS_GetKnownDirectory`), `libqb/src/gfs.cpp` (the COM branch is in `GFS_WINDOWS` only), `parts/os/clipboard/clipboard.cpp`, `parts/gui/gui.cpp`, `internal/c/qbx.cpp` (`sub_chain`).
- Probes, each a `$CONSOLE:ONLY` program compiled with qb64pe 4.5.0 in the dev image (`scripts/dev.sh`, no `DISPLAY`) and run with stdin from `/dev/null`; the output follows the arrow:
  - `PRINT SHELL("exit 3")`, `SHELL "echo hi"`, `PRINT _SHELLHIDE("exit 4")`, `SHELL _HIDE "echo hidden"`, `SHELL _DONTWAIT "true"`, `PRINT SHELL("no_such_cmd_343 2>/dev/null")` → ` 3`, `hi`, ` 1024`, `hidden`, ` 127`;
  - `SHELL ""`, `SHELL`, `PRINT SHELL("")`, `_SCREENMOVE _MIDDLE` → nothing, nothing, ` 0`, nothing;
  - `ON ERROR` handler, `CHAIN "no_such_343.bas"`, `PRINT "after chain"` → `after chain`;
  - `PRINT "before"`, `RUN "true"`, `PRINT "after run"` → `before`, exit status 0;
  - `_SCREENMOVE 10, 10`, `_SCREENICON`, `PRINT _SCREENICON`, `_SCREENCLICK 1, 1`, `_SCREENPRINT "a"`, `_MOUSEMOVE 1, 1` → ` 0`;
  - `PRINT _WINDOWHANDLE`, `_SCREENX; _SCREENY`, `_DESKTOPWIDTH; _DESKTOPHEIGHT`, `_ACCEPTFILEDROP; _TOTALDROPPEDFILES`, `"["; _DROPPEDFILE$; "]"`, then `_FINISHDROP`, `_ACCEPTFILEDROP ON`, `PRINT _ACCEPTFILEDROP` → ` 0`, ` 0  0`, ` 0  0`, ` 0  0`, `[]`, ` 0`;
  - `i& = _SCREENIMAGE` → `Illegal function call` (error 5) on line 2;
  - `_CLIPBOARD$ = "x"`, `PRINT "["; _CLIPBOARD$; "]"`, `PRINT _CLIPBOARDIMAGE` → `[x]`, `-1`;
  - `_INPUTBOX$("t", "m", "d")` → tinyfiledialogs' "missing software! (we will try basic console input)" banner and a console prompt;
  - `_CONSOLETITLE "t"`, `_CONSOLECURSOR _HIDE`, `_CONSOLEFONT "x", 16`, `PRINT _CINP`, `PRINT _CONSOLEINPUT` → ` 0`, ` 0`;
  - `_DIR$("desktop")`, `_DIR$("temp")`, `_DIR$("nonsense")` with `HOME=/tmp/home` and no `Desktop` there → `/tmp/home/`, `/var/tmp/`, `/tmp/home/`;
  - `LPRINT "abc";`, `PRINT LPOS(0); LPOS(1)`, `LPRINT "x"`, `PRINT LPOS(0)` → ` 4  4`, ` 1`;
  - `OPEN "COM1:9600,N,8,1" FOR RANDOM AS #1`, `PUT #1, , x%` under `ON ERROR` → no error; the file `COM1:9600,N,8,1` (2 bytes) is created; the qbooster build of the same program (`build/qbooster` at `bedd015`, native) creates the same file;
  - `h& = _OPENCLIENT("TCP/IP:1:127.0.0.1")`, `PRINT h&` → ` 0`;
  - `$EXEICON:'./no_such_343.ico'` → compile error `File '.../no_such_343.ico' not found`; `$EXEICON:'./junk343.ico'` (a 4-byte file that is not an icon) and `$VERSIONINFO:CompanyName=x`, `$VERSIONINFO:FILEVERSION#=1,2,3,4` → compile and run.
- Target facts: ADR-1064 (wasm32 `_OS$`, one native qbooster), ADR-1066 (one translation per page), ADR-1830 (console input in a page), ADR-1067 (`HOME` and kept directories, `fetch`), ADR-1069 (libretro has no console input, files and start directory), ADR-1072 (Android `HOME`), ADR-1073 (iOS `Documents`, no HTTP), `Makefile` (`HTTP` per target).

## Implementation note (#490)

`_DESKTOPWIDTH` and `_DESKTOPHEIGHT` are implemented first, because SSS's system_info telemetry (`src/sys/sysinfo.bas`, pin b71bee6) reads them. `qbrt_plat_desktop_size` (`runtime/platform.h`) gives 0 and 0 in the headless backend, SDL's desktop display mode in the sdl2 backend once the window's video is up (0 before it, and for a program without a window), and `screen.width` and `screen.height` in the browser. `conformance/desktop_size_console.bas` pins the `$CONSOLE:ONLY` rows (0, 0) from qb64pe 4.5.0. The window-program rows stay with #337: qb64pe's values under the conformance X server are not reproducible by the headless backend.
