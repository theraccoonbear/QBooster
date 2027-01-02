# Platform differences

What a QB64-PE program gets on each QBooster target where the targets differ. The decisions are in [ADR-1343](adr/1343-platform-limited-features-follow-qb64pe-on-linux.md), for the desktop dialogs in [ADR-1710](adr/1710-desktop-dialogs-through-system-tools.md), for the browser's boxes in [ADR-1692](adr/1692-message-box-in-the-page.md) and [ADR-1904](adr/1904-input-box-and-colour-chooser-in-the-page.md) and for the clipboard in [ADR-1709](adr/1709-clipboard.md); every keyword here is a platform-limited row of [coverage.md](coverage.md).

The rule, in short:

- **Results follow qb64pe 4.5.0 on Linux** on every target but Windows, macOS included (`_OS$` is `[LINUX][64BIT]` everywhere). Where qb64pe does something only on Windows, these targets do what it does on Linux.
- **A target that can do what qb64pe does on Linux, does it**, with its own means (SDL, the browser's APIs), and gives qb64pe's values.
- **A target that cannot gives qb64pe's own result for a host without the feature**: no display, no shell, no dialog program, a connection that cannot be made. QBooster adds no error code, no function and no `_OS$` value for it: a program detects a missing feature as it would under qb64pe, from the result (0 from `_DESKTOPWIDTH`, a 0 handle from `_OPENCLIENT`, "" from a dialog).
- A platform-limited keyword translates the same for every target; nothing is rejected for one target only. Straight-through and host-driven runs give the same results.

The targets:

| Column | Targets |
|---|---|
| Desktop | Linux and macOS, sdl2 backend (a window) |
| Headless | Linux and macOS, headless backend (no window; as qb64pe with no display) |
| Browser | a web page, JSPI or Asyncify build ([ADR-1066](adr/1066-browser-page.md)) |
| libretro | a libretro core ([ADR-1069](adr/1069-libretro-core-over-the-headless-backend.md)) |
| Steam Deck | SteamOS x86_64: a Linux tarball with SDL2 bundled, built in the Steam Runtime SDK, sdl2 backend ([ADR-1380](adr/1380-steam-deck-tarball-built-in-the-steam-runtime-sdk.md)) |
| Mobile | Android ([ADR-1072](adr/1072-android-build.md)) and iOS ([ADR-1073](adr/1073-ios-app-through-the-sdl2-backend.md)), sdl2 backend |

Windows builds with MinGW-w64 gcc, headless backend ([ADR-1344](adr/1344-windows-build-with-mingw-w64-gcc.md)). Until #365 it behaves as the Headless column, as qb64pe on Linux: `_OS$` is `[LINUX][64BIT]`, console and file output end lines as on Linux, `/dev/stdin`, `/dev/stdout` and `/dev/stderr` name the standard streams, and reported paths use `/` (with a drive letter: `D:/a/...`). #365 makes it follow qb64pe on Windows instead, including the features qb64pe has only there.

**Most of these rows are not implemented yet.** The columns give the decided behaviour; the "Today" column gives what QBooster does now, the same on every target, and "Tracked" the issue that closes the gap. "No effect" means the statement returns with nothing done, after checking its arguments as qb64pe does.

## Processes

| Keyword | Desktop | Headless | Browser | libretro | Mobile | Today | Tracked |
|---|---|---|---|---|---|---|---|
| <a id="kw-shell"></a>`SHELL` (statement and function, `_HIDE`), <a id="kw-shellhide"></a>`_SHELLHIDE` | runs the command as qb64pe on Linux does: the function returns its exit status, `_SHELLHIDE` the raw wait status | as Desktop | no shell: the statement has no effect, `SHELL(...)` and `_SHELLHIDE(...)` return -1; a page built with `scripts/web-build.sh --shell` serves the commands itself (ADR-1711) | as Browser | as Browser | as decided (`shell_stmt`; a page's own: `runtime/tests/browser/shell.bas`) | #396 |
| <a id="kw-dontwait"></a>`SHELL _DONTWAIT` | runs the command as qb64pe on Linux does, without waiting (`_HIDE` in either order; no command is error 5 with `_HIDE`, a translation error without it, where qb64pe crashes); Windows through `cmd.exe /c` | as Desktop | no shell: no effect | as Browser | as Browser | as decided (`shell_dontwait_*`; the Switch, the Vita and the Wii U have no processes: no effect) | #332 |
| <a id="kw-chain"></a>`CHAIN` | no effect (qb64pe chains on Windows only) | no effect | no effect | no effect | no effect | rejected when translating | #332 |
| <a id="kw-run"></a>`RUN file$` | runs `file$`, then the program ends | as Desktop | the program ends | the program ends | the program ends | rejected when translating | #332 |

## Window and desktop

| Keyword | Desktop | Headless | Browser | libretro | Mobile | Today | Tracked |
|---|---|---|---|---|---|---|---|
| <a id="kw-screenmove"></a>`_SCREENMOVE`, <a id="kw-middle"></a>`_MIDDLE` | moves the window | no effect | no effect | no effect | no effect | as decided (`screenmove_*`, `window-text/screenmove`; error 5 under `$SCREENHIDE` until `_SCREENSHOW`, on every target) | #700 |
| <a id="kw-screenx"></a>`_SCREENX`, <a id="kw-screeny"></a>`_SCREENY` | 0 | 0 | 0 | 0 | 0 | as decided (`window_place_*`) | #699 |
| <a id="kw-screenicon"></a>`_SCREENICON` | statement minimises the window; function 0 | no effect; 0 | no effect; 0 | no effect; 0 | no effect; 0 | as decided (`screenmove_*`; error 5 under `$SCREENHIDE` until `_SCREENSHOW`, on every target) | #700 |
| <a id="kw-desktopwidth"></a>`_DESKTOPWIDTH`, <a id="kw-desktopheight"></a>`_DESKTOPHEIGHT` | the display's size | 0 in a `$CONSOLE:ONLY` program; in a window program, what qb64pe reports under the test X server | the screen's size | 0 | the display's size | as decided, but 0 in a headless window program (`desktop_size_console`) | #337, #366 |
| <a id="kw-icon"></a>`_ICON` | sets the window icon | no effect | sets the page's icon | no effect | no effect | as decided (`icon_*`, `window-text/icon*`) | #691 |
| <a id="kw-windowhandle"></a>`_WINDOWHANDLE` | 0 | 0 | 0 | 0 | 0 | as decided (`window_place_*`) | #699 |
| <a id="kw-screenimage"></a>`_SCREENIMAGE` | a blank image of the desktop's size (no capture) | error 5 | a blank image of the screen's size | error 5 | a blank image of the display's size | rejected when translating | #337, #366 |
| <a id="kw-screenclick"></a>`_SCREENCLICK`, <a id="kw-screenprint"></a>`_SCREENPRINT` | no effect | no effect | no effect | no effect | no effect | rejected when translating | #337 |
| <a id="kw-mousemove"></a>`_MOUSEMOVE` | moves the pointer | moves the runtime's pointer as qb64pe's window does | no effect | no effect | no effect | rejected when translating | #338 |

`_RESIZE`, `_RESIZEWIDTH`, `_RESIZEHEIGHT`, `_SCALEDWIDTH` and `_SCALEDHEIGHT` read the real window on the desktop: the user's resizes, the program's own `SCREEN` changes, and full screen, where the window's size is the display's and the scaled size that of the picture. One value differs from qb64pe's there: a `$RESIZE:STRETCH` or `:SMOOTH` window opens at a multiple of the screen's size, gets that size or its user's back after full screen, and the functions report it ([ADR-1054](adr/1054-sdl2-backend-as-a-window-over-the-headless-backend.md)). The headless backend counts with the window there would be; it has no full screen, and a user's resize comes from its input script. In the browser the window is the part of the page that the program can have: with `$RESIZE:ON` the page reports that size soon after the first screen and after each change, but not with touch controls, and it is never smaller than the first screen. Mobile and console windows, which are the whole display, report none (#701, [ADR-1701](adr/1701-resize-events-and-the-browser-grid.md)).

## Clipboard, dialogs, drag and drop

| Keyword | Desktop | Headless | Browser | libretro | Mobile | Today | Tracked |
|---|---|---|---|---|---|---|---|
| <a id="kw-clipboard"></a>`_CLIPBOARD$` | the system clipboard | the program's own clipboard | the program's own clipboard; text set is also copied to the system clipboard where the browser allows it, and Ctrl+V, Command+V or Shift+Insert brings the system's text | the program's own clipboard | the system clipboard | as decided (`clipboard_*`) | #709, #751 |
| <a id="kw-clipboardimage"></a>`_CLIPBOARDIMAGE` | the program's own clipboard | the same | the same | the same | the same | as decided (`clipboard_image`, `clipboard_window`) | #709 |
| <a id="kw-messagebox"></a>`_MESSAGEBOX` | a message box | answered as cancelled (function: 0) | a box in the page | answered as cancelled | a message box | as decided (`dialog_*`) | #710, #692 |
| <a id="kw-inputbox"></a>`_INPUTBOX$` | the system's dialog tool; "" (cancelled) with none | "" | a box in the page with a text field, hidden for a password; "" when cancelled | "" | "" | as decided (`dialog_*`) | #710, #904 |
| <a id="kw-openfiledialog"></a>`_OPENFILEDIALOG$`, <a id="kw-savefiledialog"></a>`_SAVEFILEDIALOG$`, <a id="kw-selectfolderdialog"></a>`_SELECTFOLDERDIALOG$` | the system's dialog tool; "" (cancelled) with none | "" | "" | "" | "" | as decided (`dialog_*`) | #710 |
| <a id="kw-colorchooserdialog"></a>`_COLORCHOOSERDIALOG` | the system's dialog tool; 0 (cancelled) with none | 0 | a box in the page with a colour field; 0 when cancelled | 0 | 0 | as decided (`dialog_*`) | #710, #904 |
| <a id="kw-notifypopup"></a>`_NOTIFYPOPUP` | the system's notification tool; no effect with none | no effect | no effect | no effect | no effect | as decided (`dialog_*`) | #710 |
| <a id="kw-acceptfiledrop"></a>`_ACCEPTFILEDROP`, <a id="kw-totaldroppedfiles"></a>`_TOTALDROPPEDFILES`, <a id="kw-droppedfile"></a>`_DROPPEDFILE$`, <a id="kw-finishdrop"></a>`_FINISHDROP` | no effect; 0 and "" (qb64pe takes drops on Windows only) | the same | the same | the same | the same | as decided (`filedrop_*`) | #699 |

A page never asks for permission to read the clipboard: a program sees what another program copied only after the user pastes ([ADR-1709](adr/1709-clipboard.md)).

On a Linux desktop with zenity or a similar program installed, qb64pe shows its dialogs through it, and with none it asks on the console. QBooster shows SDL's message box for `_MESSAGEBOX`; the other dialogs go through a system tool (zenity or kdialog on Linux, osascript on macOS) looked for when the program runs, and are answered as cancelled when there is none ([ADR-1710](adr/1710-desktop-dialogs-through-system-tools.md)). Two results of `_INPUTBOX$` differ from qb64pe's on purpose: the text typed reaches the program unchanged, where qb64pe joins its spaces and replaces a `*` with file names, and it is hidden only when the initial text is given as "", where qb64pe with zenity also hides it when the initial text is left out.

## Console window

| Keyword | Every target but Windows | Today | Tracked |
|---|---|---|---|
| <a id="kw-consoletitle"></a>`_CONSOLETITLE`, <a id="kw-consolecursor"></a>`_CONSOLECURSOR`, <a id="kw-consolefont"></a>`_CONSOLEFONT` | no effect (the Windows console API) | as decided (no effect) | #327 |
| <a id="kw-consoleinput"></a>`_CONSOLEINPUT`, <a id="kw-cinp"></a>`_CINP` | 0 | as decided (0) | #327, #338 |

## Files and folders

| Keyword | Every target but Windows | Today | Tracked |
|---|---|---|---|
| <a id="kw-dir"></a>`_DIR$` | under `$HOME` by qb64pe's Linux names (`Desktop`, `Documents`, `Downloads`, `.config`, ...), `$HOME` when that folder does not exist; `$HOME` is `/home/web_user` in the browser (kept across visits), the app's storage on Android and the app's container on iOS (so `_DIR$("documents")` is its `Documents`) | as decided (Windows: the same names under %USERPROFILE%) | #328 |
| <a id="kw-com"></a>`OPEN "COMn:..."` | an ordinary file of that name, as qb64pe on Linux | as decided (an ordinary file) | #342 |
| <a id="kw-lock"></a>`LOCK`, `UNLOCK`, `OPEN ... SHARED` and `LOCK READ \| WRITE` | the checks of qb64pe and no lock (libqb locks only on Windows) | the same on every target | #328 |
| <a id="kw-files"></a>`FILES` | qb64pe's listing; the free space is `statvfs` where there is one, else 0 | the same | #328 |

## Printers

| Keyword | Every target but Windows | Today | Tracked |
|---|---|---|---|
| <a id="kw-lprint"></a>`LPRINT` | prints nothing | rejected when translating | #364 |
| <a id="kw-lpos"></a>`LPOS` | the column `LPRINT` has reached | wrong: an implicit array (#272) | #364 |
| <a id="kw-printimage"></a>`_PRINTIMAGE` | no effect | rejected when translating | #364 |

## Emulated ports

| Keyword | Every target | Today | Tracked |
|---|---|---|---|
| <a id="kw-inp"></a>`INP`, <a id="kw-out"></a>`OUT`, <a id="kw-wait"></a>`WAIT` | qb64pe's emulated ports (VGA palette, keyboard), the same everywhere | `INP` wrong (an implicit array, #272); `OUT`, `WAIT` rejected when translating | #341 |

## Networking

| Keyword | Desktop and Headless | Browser | libretro | Mobile | Today | Tracked |
|---|---|---|---|---|---|---|
| <a id="kw-openclient"></a>`_OPENCLIENT("TCP/IP:...")`, <a id="kw-openhost"></a>`_OPENHOST`, <a id="kw-openconnection"></a>`_OPENCONNECTION`, <a id="kw-connected"></a>`_CONNECTED`, <a id="kw-connectionaddress"></a>`_CONNECTIONADDRESS$` | TCP/IP sockets | no sockets: `_OPENCLIENT` and `_OPENHOST` return 0, as when a connection cannot be made | sockets | sockets | `_OPENCLIENT` stops the program (`qbrt: not implemented`); the others rejected when translating | #342 |
| `_OPENCLIENT("HTTP:...")`, <a id="kw-statuscode"></a>`_STATUSCODE` | HTTP and HTTPS on native Linux (sockets and a vendored Mbed TLS, [ADR-1505](adr/1505-linux-https-with-vendored-mbed-tls.md)), on macOS (the SDK's libcurl) and Windows (WinHTTP) by default ([ADR-1509](adr/1509-http-on-by-default-where-the-os-has-a-backend.md)), and in a `make HTTP=curl` build; otherwise as a connection that cannot be made | HTTP through `fetch` (other origins only where their server allows CORS) | as a connection that cannot be made | as a connection that cannot be made | as above | #342 |

## Executable resources

| Keyword | Every target but Windows | Today | Tracked |
|---|---|---|---|
| <a id="kw-exeicon"></a>`$EXEICON` | the icon file must exist; no other effect | accepted on every target with qb64pe's checks and messages (the file, a second `$EXEICON`); no icon is embedded, the Windows build does not use it yet | #326 |
| <a id="kw-versioninfo"></a>`$VERSIONINFO` | no effect | accepted on every target with qb64pe's checks and messages (the key, the four numbers of `FILEVERSION#` and `PRODUCTVERSION#`); nothing is embedded, and qb64pe's warning for a string value without quotes is not given | #326 |

## Other differences between targets

These are implemented today and described in the ADRs linked.

- **END in a shown window.** END and falling off the end of a program with a shown window print `Press any key to continue` and wait for a key, as qb64pe does ([ADR-1628](adr/1628-end-waits-for-a-key-in-a-shown-window.md)). Where no key can ever arrive (the headless backend with no input script, or one whose steps are used up) the program stops with `qbrt: END in a program without $CONSOLE: no key can arrive to end its wait` and status 1, where qb64pe waits forever. A window, a page and a core always can receive a key.
- **INPUT on the screen.** `INPUT` and `LINE INPUT` on a page or an image read the keyboard, a phone's included, on every backend, as qb64pe does ([ADR-1599](adr/1599-input-on-a-page-or-an-image.md)). Where no key can ever arrive, as for END, the program stops with `qbrt: INPUT on the screen: no key can arrive` and status 1. `INPUT$` from the keyboard does the same, with a message of its own; in a console program outside a page no key ever arrives.
- **Console input.** In the browser a line is typed into the page, behind the program's text, and END's prompt waits for Enter ([ADR-1830](adr/1830-a-line-of-console-input-in-the-page.md)). In a libretro core there is no console input: a read is at the end of input at once, so END's prompt finishes straight away ([ADR-1069](adr/1069-libretro-core-over-the-headless-backend.md)). Under node, the console is the process's own ([ADR-1064](adr/1064-emscripten-target.md)). `INPUT` and `LINE INPUT` in a console program read the same stream ([ADR-1290](adr/1290-console-input-and-line-input-from-stdin.md)); at the end of input, which is all a core has, the program stops with `qbrt: console input: end of input` and exit status 1, where qb64pe waits forever.
- **Where console output goes.** In the browser, on the page (`?console=1` keeps it over the frames); on Android, in `stdout.txt` and `stderr.txt` in the app's storage ([ADR-1072](adr/1072-android-build.md)).
- **HTTP** (the `curl_qb64` library of SSS, [ADR-1059](adr/1059-http-through-platform-and-optional-libcurl.md)): sockets and a vendored Mbed TLS in a native Linux build and in the Android APK by default (`HTTP=mbedtls`, HTTP/1.1, system root certificates read at run time, [ADR-1505](adr/1505-linux-https-with-vendored-mbed-tls.md); on Android the APK asks for the `INTERNET` permission and reads Android's own store, [ADR-1520](adr/1520-android-https-with-mbed-tls-and-the-system-ca-store.md)), the OS's own libcurl on macOS and WinHTTP on Windows by default ([ADR-1509](adr/1509-http-on-by-default-where-the-os-has-a-backend.md)), libcurl in a native `make HTTP=curl` build, `fetch` in the browser, none in the other native builds. The iOS app has the same Mbed TLS backend with the server's certificate chain judged by the OS (Security.framework, [ADR-1521](adr/1521-ios-https-with-mbed-tls-and-the-systems-trust-evaluation.md)).
- **Files.** In the browser, files live in memory except under `$HOME` (`/home/web_user`), in the program's folder when the build packages nothing there, and in each `web-build.sh --persist` folder, which are kept in the browser's IndexedDB ([ADR-1067](adr/1067-browser-storage-and-http.md)); `_STARTDIR$` is `/home/web_user` unless `web-build.sh --start-dir` names another folder, and the current folder is the program's, `/app`. A libretro core's program folder is the content's folder and `_STARTDIR$` a folder under the frontend's save folder ([ADR-1069](adr/1069-libretro-core-over-the-headless-backend.md)). On Android the program, its start folder and `$HOME` are the app's storage; on iOS `_STARTDIR$` is the app's `Documents` and the current folder is the app bundle ([ADR-1073](adr/1073-ios-app-through-the-sdl2-backend.md)). On the PS Vita, paths are the C library's `drive:/path` (`ux0:data/...`), `NAME` onto an empty folder or a file replaces it, `RMDIR "."` names the current folder's full path, and `_WRITEFILE` to a folder gives error 75, not 76 (vitasdk's newlib, measured off the device with `make TARGET=vita-linux`; [ADR-1430](adr/1430-vita-libretro-core-in-retroarch-vpk.md)). The native Vita app has the program's data in the `.vpk`'s `app0:/` (read-only, the current folder) and `_STARTDIR$` at `ux0:data/NAME` ([ADR-1442](adr/1442-vita-native-sdl2-vpk.md)).
- **Process id.** `getpid&` from an unnamed `DECLARE LIBRARY` block ([ADR-1592](adr/1592-unnamed-declare-library-allowlist.md)) is the process's id on Linux, macOS, Android, iOS and Windows, and 1 in the browser and on the Switch, the PS Vita and the Wii U, which have no process of their own to name.
- **Closing.** A page has no close button: `_EXIT` never reports a close request, and closing the tab ends the program without SYSTEM. A libretro core runs its program once per process; reset and save states are not supported.
- **Full screen.** In the browser, full screen needs a recent click or key, and the page has buttons of its own for it and for filling the window ([ADR-1959](adr/1959-display-size-of-web-pages.md)), which `_FULLSCREEN` does not report; on Android and iOS the window is always full screen and `_FULLSCREEN` changes only the scaling.
- **Keys, game controllers and touch.** Keys are the codes of a US pc105 keyboard whatever the layout, on every backend. Game controllers are numbered as qb64pe on Linux does on the desktop, and as the browser numbers them in a page. The browser, Android and iOS add on-screen touch controls, reported as an Xbox 360 pad ([ADR-1071](adr/1071-touch-controls-as-a-virtual-xpad.md)).
- **The queue of `SOUND` and `PLAY`** is the same on every target: after `PLAY "MB"` it has no limit, as in qb64pe, and with `qbooster --qbasic-sound` that of a DOS build ([ADR-1914](adr/1914-qbasic-sound-a-queue-of-limited-size-on-request.md)).
- **Text screens** (`SCREEN 0`) are not drawn in a window (sdl2 backend, browser).
- **`_FLOAT` on wasm32** is binary128, not x87's 80-bit format, so its last digits differ from qb64pe's in the browser and under node ([ADR-1064](adr/1064-emscripten-target.md)). On the PS Vita it is `double` ([ADR-1430](adr/1430-vita-libretro-core-in-retroarch-vpk.md)). Transcendental functions use each host's libm ([ADR-1065](adr/1065-host-libm-stays-sss-gameplay-identical-on-every-target.md)).
