# ADR-1711: In a browser build of the QB64-PE IDE, the runtime serves the IDE's SHELL commands and two build-time insertions carry the source text and the error line

- **Status:** Accepted (implemented, #714, but for `$DEBUG` and an Asyncify build, #724)
- **Date:** 2026-12-27
- **Related:** #711, #708, #712, #714, #318, #551; ADR-1343 (amended: the browser's `SHELL`), ADR-1062, ADR-1064, ADR-1066, ADR-1067, ADR-1331, ADR-1592, ADR-1629, ADR-1709, ADR-1710, ADR-1731, ADR-1762, ADR-1770

## Context

#708 tracks running the QB64-PE IDE, part of `source/qb64pe.bas`, as a program built by QBooster. In a browser there is no shell and no C++ compiler, and Run and Make are to build the user's program with QBooster.

The facts below were read from the QB64-PE 4.5.0 source and not run. **M** is `source/qb64pe.bas`, **I** is `source/ide/ide_methods.bas`. What the source only implies is listed in #711 as inferences I1 to I9, each of which is confirmed by running before code relies on it.

- **Start.** `idezgetroot$` (I:15110-15129, called at I:512) has the shell write the current directory to `internal/temp/root.txt` and reads that file. Every operating system's branch does this.
- **`SHELL` sites.** The source has 56: 53 `SHELL` and 3 `_SHELLHIDE`. Without a shell most are harmless. The start directory, the IDE's own file and folder lists (I:15041-15202), the compile (M:13495) and the launch (M:999, 1018) are not.
- **Compile.** The `make` command names the output file and not the source (M:13089-13102). Its exit status is not used: the compile succeeded when the output file exists (M:13524-13529).
- **Source text.** The compiler takes its lines from the IDE's memory (M:810; I:35-80), and nothing on the Run path saves them. `settings/undo.bin` gets the whole text after each change (I:1249-1357), but Undo and Redo write nothing (`idenoundo`, I:3623, 3684) and record the entry in use only in a variable (`ideundopos`, I:3607, 3668). After an Undo its newest entry is the undone text.
- **Errors.** The compiler reports an error to the IDE as a message and a line number (M:1060), and the IDE shows a link to the line (I:1074-1104). A failed C++ compile sets `compfailed`, and then the line is dropped (I:1068-1073).
- **QBooster.** `SHELL` reaches the host only through `qbrt_plat_shell` and `qbrt_plat_shell_nowait` (`runtime/backends/headless/headless.c`), which return -1 in a browser, as ADR-1343 decides. qbooster has no option that replaces a program's procedures.

## Decision

This applies to browser builds of the IDE only. Native builds use the unmodified source and qb64pe's own C++ build.

### 1. The browser runtime serves the commands the IDE needs

A switch per page, off by default, turns it on. A page without it keeps ADR-1343's `SHELL`, so no other browser program changes.

| Command | Served as |
|---|---|
| `pwd` into a file | the program's current directory is written to that file |
| `find` of files or folders into a file | the listing is made from the page's file system, sorted where the command sorts, and written to that file |
| `command -v` | succeeds for one terminal name and fails for the others, so that the IDE has a form for launching console programs |
| `make` with `EXE=` | QBooster builds the program; its messages are appended to the log the command names; the output file is written only on success; the call returns when the build has ended |
| the path of a built program, alone or after that terminal name | the program is started; `SHELL` waits for its end and `SHELL _DONTWAIT` does not |
| `xdg-open` of the compile log | the page shows the log |
| `curl`, for the IDE's help | `--version` succeeds; a page of the IDE's wiki that a person opens is fetched into the file that the command names (ADR-1770) |
| `chmod` of the helper scripts | no effect: every compile issues it before `make` (M:13470, 13490), and a page has no use for the scripts |

- A command is recognised by its first word and the operands it needs, not by its whole text, so an added `make` variable does not break it.
- **Any other command is reported visibly on the page**, with its text, and has ADR-1343's result, and so is one that fails with an exception, with the error. Neither is ignored silently. This includes an `xdg-open` of anything but the log, until that is given a meaning.

### 2. Three insertions carry what does not pass through SHELL

They are made in a scratch copy of the pinned source when the browser build is made. The install tree, the oracle's copy and native builds are never touched.

1. **Source text.** In `GetMakeExecutable$` (`source/utilities/build.bas:20`), which M:13089 calls once for each compile (and the IDE's "Purge" command, where a write does no harm): in the IDE, write the live text, the source folder and the program name to the temp folder. `idesave` is not used, because it clears the "unsaved" flag and saves bookmarks (I:12766-12779). QBooster resolves relative `$INCLUDE` and `$EMBED` paths from that source folder.
2. **Error line.** Where a missing output file is detected (M:13528): when QBooster has left an error with a line, set the IDE's message and line, clear `compfailed` and use the existing error path. A failure without a line, such as one of the C step, keeps the IDE's own message and its link to the log.
3. **A build that can be tried again.** At the same place: when the page says that the same text may give a program the next time, clear `compfailed` and be ready without a program. That is so after Stop, a download that failed, no memory, the time limit, a tool that crashed and an exception in the page; not after an error in the program or in the C made from it. After a compile that failed the IDE ignores Run and Make until the text changes, so without this F5 did nothing after a download that failed (#832). The IDE then shows OK, and the page the reason.
   The IDE reads the keys that were pressed during a build after it, and each F5 among them would start another one, so that one Stop did not stop. So Run and Make are still ignored until all of those keys are read or the text changes, for which four more lines are inserted: the variable for it, its reset where the IDE resets its own flag of a failed compile, the test before a start, and, where the IDE looks for a key and there is none, the question to the page whether some still wait (`web-ide-keys`; the page holds back the keys of a phone, one at a time). All other keys do what they always do.

Another insertion, in `source/ide/wiki/wiki_methods.bas`, skips three tries of the network that a page does not have, 3.3 seconds each, before the IDE uses `curl` for its help, and tells the page the address of the wiki (ADR-1770). Four more keep the text that is not saved across the loss of the page (ADR-1762), and two open a file of the person's device (ADR-1916). Three more show where the IDE is in a long program before the build and let Stop work there (ADR-1929). Four of all these also go into the IDE's source that a person builds in the page (ADR-1930).

### 3. The form of the insertions

- Our code is in its own BASIC file, which is appended to the scratch copy. At each place one line is inserted, which calls it or uses its variable.
- An insertion point is given by file name, line number and the SHA-256 of the whole file. A unified diff is not used: with context it repeats upstream lines, and without context it can be applied in the wrong place unnoticed.
- So **the checked-in files carry no upstream lines**. They do name the upstream variables and procedures that they use. The scratch copy, and everything built from it, contains upstream source.

### 4. A change of the source is detected

- The build fails, naming the file, when a hash differs or an insertion point is missing.
- The 56 `SHELL` sites are recorded by file, line number and a hash of the line, without its text. The record is compared on every change of the pin, and each difference is read before the record is renewed.
- Tests press F5 in a browser for a program that runs, for one that QBooster rejects (message and line), and after Undo.

### 5. Stand-ins for missing keywords

qbooster does not translate every keyword of the source yet. Until it does, the same script puts a value in place of each such keyword in the scratch copy: `_RESIZE` is 0 (#701), `_WINDOWHASFOCUS` -1 (#702), the `TCP/IP` calls 0 (#342), and so on for #329, #332, #335 and #341. `tools/web-ide/standins.mjs` has the keyword, the value, the issue and how often each file uses it; another count fails the build. **A stand-in goes when its issue is done**, and the list is empty in the end. It holds no upstream lines either.

### 6. The program of the user

- **Where it is built.** By the Builder of ADR-1731, in web workers of the IDE's page. It gets the text of insertion 1 under the program's own path and every `$INCLUDE`, `$EMBED` and `$EXEICON` file that this names, found as qbooster finds them. A file that is not there is qbooster's error.
- **What Make leaves at the output path:** a line of text that says where the program is. The module stays in the memory of the page, by that path, until the IDE deletes the file or the page is left, so Make offers no download. The IDE itself decides when a program is built again.
- **An error in an included file** has no line in the editor. The message names the file and its line, and the IDE's link goes to the `$INCLUDE` line in the program that names the file, or nowhere when another included file has it.
- **A failure without a line** (a defect of QBooster, a download, no memory) is shown on the page with its text. When the C that qbooster wrote is rejected, the IDE shows its own message and its link to the log. After the others it is ready, and the next F5 or F11 builds again.
- **A message of the page that was not closed** gives its box to a build, or to a check of the program that takes long, and comes back after it, also after Stop or an error, and above the reason of a failed build. While a program is over the page no message is, and all of them are there after it. The reason of a failed build and the compiler's log go when the next build begins; the log, which has the reason too, takes its place and that of no other message.
- **Where it runs:** in the sandboxed frame of ADR-1731 (`tools/web-run/frame.mjs`), over the whole page, with an origin of its own. It shares no files with the IDE and gets none but its `$EMBED`ed ones; that needs a decision of its own. The IDE built from its own source gets a few files of the install (ADR-1929), and can run programs (ADR-1930).
- **How it ends.** The window of a program with a screen goes at its end, as on a desktop. The text of a console program, or of one that ends with a status, stays until a key or Close. Stop removes the frame, whatever the program does. The IDE then has the keyboard.
- **Stop during a build** ends the build without an error of the program, and the next F5 or F11 builds again.
- **One program at a time:** another start removes the running one.
- **The clipboard** is ADR-1709's, for the editor and for a program each. The editor's copy and cut offer their text to the system; Ctrl+V and Shift+Insert bring the system's text; the Paste of its menu gives the text that was copied or pasted last. The page never asks to read the clipboard. A program's frame has no permission to write it, so a program's own copy stays in the program.
- **System dialogs** are answered as cancelled (ADR-1710). The page therefore starts with the IDE's option GUI Dialogs off, and Open and Save are the IDE's own. With the option on, Open, Save and Save As do nothing, and the text stays as it is. Files of the device come in and go out by two buttons of the page (ADR-1916).
- **The browser's own keys.** F5 also loads a page again, and with it goes what was built and the last second of typing. So the page and the program's frame take the keys from the browser at every moment: the frame from its first script on, and it cannot have the focus before that. Two kinds are left to the browser on purpose: Space, Enter and Tab while the focus is on the bar with Stop, which they work, and the keys that paste (ADR-1709), in the editor and in a running program. Any other way out of the page asks first. When the page is left all the same, the next visit offers the text (ADR-1762); a file saved in the start folder stays (ADR-1067).

### 7. The pin

QB64-PE stays at 4.5.0, the oracle's version (ADR-1331): tag commit `c8c207fd4553d3bb262eb5f4fcd6327fdaeafd6b`, installed from the release archive whose SHA-256 is in `scripts/install-qb64pe.sh`.

### 8. What a failed build may show

The compilers quote the source that they reject, and CI's logs are public. So `scripts/web-ide.sh` keeps all output of the IDE's build in `build/web-ide/build.log` and shows only the file, the line and the message of each error, without what can come from the source (`scripts/web-ide-log.mjs`).

## Alternatives

- **Patches for everything.** About 40 inserted lines by estimate, against about 15, for commands the runtime can serve without touching the source.
- **No insertions.** The unsaved text and its folder are then not available, and an error's line appears only in the log.
- **Reading the text from `settings/undo.bin`.** Wrong after Undo and Redo, as above.
- **Reading the IDE's variables from the runtime.** Depends on the names qbooster gives C variables, which are private.
- **Replacing procedures when qbooster compiles.** Needs a new option, and the compile and its error handling are in the main module, not in a procedure.
- **General hook points upstream.** They would make the insertions unnecessary. A later option, which needs its own go-ahead.

## Open

- Files shared between the program and the IDE, arguments of the program from the IDE's Run menu (they are passed, no test covers them), and `$DEBUG`, which needs a connection between the two.
- An Asyncify build of the IDE, for browsers without JSPI (#724). The page is built for JSPI only.
- Outside the one place where the IDE may be published, the guards know its files by name and by a few strings, not by content (#763).

## Consequences

- The page is published on the repository's Pages site under the conditions of ADR-1767, and nowhere else. Source, translated C and logs are not.
- The `SHELL` row of ADR-1343 has an exception for one page. The rule for all other programs stands.
- A `SHELL` that waits for an asynchronous build must be able to yield (ADR-1062, ADR-1064), so it joins the calls listed in `compiler/src/asyncify.c`.
- `internal/temp/tempfoldersearch.bin` must not be among the directories a page keeps (ADR-1067): with a record in it the IDE looks for a process on each visit (M:275-311).
- Moving the pin is work: the insertion points are found again, the `SHELL` record is read and renewed, and the F5 tests run.
- The browser build of the IDE is not the unmodified program, and is not used as evidence for the oracle test of #551.

## Evidence

For the Context: read from the 4.5.0 install tree on the development host; no program was run. `qb64pe.bas`, `ide/ide_methods.bas`, `utilities/build.bas` and `utilities/terminal.bas` of that tree equal those of the v4.5.0 tag, line endings aside. #711 has the findings with their line numbers and the inferences to confirm.

`scripts/web-ide-test.sh` confirmed by running, in headless Chrome: that the IDE starts when `pwd` is served, that it starts a build with `make` and takes the output file as success, that the inserted error line leads to the IDE's message with its link, that the text built is the one on the screen after Undo and Redo, and that a console program is started through the terminal.
