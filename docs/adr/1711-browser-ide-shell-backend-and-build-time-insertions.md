# ADR-1711: In a browser build of the QB64-PE IDE, the runtime serves the IDE's SHELL commands and two build-time insertions carry the source text and the error line

- **Status:** Accepted (not implemented: #714)
- **Date:** 2026-12-27
- **Related:** #711, #708, #712, #714, #318, #551; ADR-1343 (amended: the browser's `SHELL`), ADR-1062, ADR-1064, ADR-1066, ADR-1067, ADR-1331, ADR-1592, ADR-1629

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
| `chmod` of the helper scripts | no effect: every compile issues it before `make` (M:13470, 13490), and a page has no use for the scripts |

- A command is recognised by its first word and the operands it needs, not by its whole text, so an added `make` variable does not break it.
- **Any other command is reported visibly on the page**, with its text, and has ADR-1343's result. It is never ignored silently. This includes an `xdg-open` of anything but the log, until that is given a meaning.

### 2. Two insertions carry what does not pass through SHELL

They are made in a scratch copy of the pinned source when the browser build is made. The install tree, the oracle's copy and native builds are never touched.

1. **Source text.** In `GetMakeExecutable$` (`source/utilities/build.bas:20`), which M:13089 calls once for each compile (and the IDE's "Purge" command, where a write does no harm): in the IDE, write the live text, the source folder and the program name to the temp folder. `idesave` is not used, because it clears the "unsaved" flag and saves bookmarks (I:12766-12779). QBooster resolves relative `$INCLUDE` and `$EMBED` paths from that source folder.
2. **Error line.** Where a missing output file is detected (M:13528): when QBooster has left an error with a line, set the IDE's message and line, clear `compfailed` and use the existing error path. A failure without a line, such as one of the C step, keeps the IDE's own message and its link to the log.

### 3. The form of the insertions

- Our code is in its own BASIC file, which is appended to the scratch copy. At each of the two places one line that calls it is inserted.
- An insertion point is given by file name, line number and the SHA-256 of the whole file. A unified diff is not used: with context it repeats upstream lines, and without context it can be applied in the wrong place unnoticed.
- So **the checked-in files carry no upstream lines**. They do name the upstream variables and procedures that they use. The scratch copy, and everything built from it, contains upstream source.

### 4. A change of the source is detected

- The build fails, naming the file, when a hash differs or an insertion point is missing.
- The 56 `SHELL` sites are recorded by file, line number and a hash of the line, without its text. The record is compared on every change of the pin, and each difference is read before the record is renewed.
- Tests press F5 in a browser for a program that runs, for one that QBooster rejects (message and line), and after Undo.

### 5. The pin

QB64-PE stays at 4.5.0, the oracle's version (ADR-1331): tag commit `c8c207fd4553d3bb262eb5f4fcd6327fdaeafd6b`, installed from the release archive whose SHA-256 is in `scripts/install-qb64pe.sh`.

## Alternatives

- **Patches for everything.** About 40 inserted lines by estimate, against about 15, for commands the runtime can serve without touching the source.
- **No insertions.** The unsaved text and its folder are then not available, and an error's line appears only in the log.
- **Reading the text from `settings/undo.bin`.** Wrong after Undo and Redo, as above.
- **Reading the IDE's variables from the runtime.** Depends on the names qbooster gives C variables, which are private.
- **Replacing procedures when qbooster compiles.** Needs a new option, and the compile and its error handling are in the main module, not in a procedure.
- **General hook points upstream.** They would make the insertions unnecessary. A later option, which needs its own go-ahead.

## Open

- How QBooster's C becomes runnable WebAssembly in the browser (#318). The design works with a compiler in the page and with a compile service.
- Where the user's program runs, how it ends and is stopped, how it shares files with the IDE, console programs, `$DEBUG`, and what Make leaves at the output path. They depend on #318, are listed in #714, and are added here when decided.
- The licence question (#708). It gates publishing any build that contains QB64-PE source or files, the Pages previews of pull requests included. That the insertion files carry no upstream lines does not answer it.

## Consequences

- The `SHELL` row of ADR-1343 has an exception for one page. The rule for all other programs stands.
- A `SHELL` that waits for an asynchronous build must be able to yield (ADR-1062, ADR-1064), so it joins the calls listed in `compiler/src/asyncify.c`.
- `internal/temp/tempfoldersearch.bin` must not be among the directories a page keeps (ADR-1067): with a record in it the IDE looks for a process on each visit (M:275-311).
- Moving the pin is work: the insertion points are found again, the `SHELL` record is read and renewed, and the F5 tests run.
- The browser build of the IDE is not the unmodified program, and is not used as evidence for the oracle test of #551.

## Evidence

Read from the 4.5.0 install tree on the development host; no program was run. `qb64pe.bas`, `ide/ide_methods.bas`, `utilities/build.bas` and `utilities/terminal.bas` of that tree equal those of the v4.5.0 tag, line endings aside. #711 has the findings with their line numbers and the inferences to confirm.
