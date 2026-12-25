# ADR-1573: File and directory names take backslash as a separator on every host but Windows

- **Status:** Accepted
- **Date:** 2026-12-25
- **Related:** #573, #551, ADR-1036, ADR-1343

## Context

qb64pe opens its own files with backslash paths. On Linux and macOS libqb turns every `\` in the name of a file or directory into `/` before it reaches the C library: `filepath_fix_directory` in `internal/c/libqb/src/filepath.cpp` (three overloads: `char *`, `qbs *`, `std::string &`), which on `QB64_WINDOWS` turns `/` into `\` instead. qbooster used the name literally, except in the image loader and saver, so `OPEN d$ + "\f.txt"` made a file whose name held a backslash and `_FILEEXISTS(d$ + "/f.txt")` was 0 (#573).

The call sites of `filepath_fix_directory` in qb64pe 4.5.0 (container) are:

| statement or function | libqb |
|---|---|
| `OPEN` (every form) | `gfs_open` in `libqb/src/gfs.cpp` |
| `_FILEEXISTS`, `_DIREXISTS` | `func__fileexists`, `func__direxists` in `libqb/src/filesystem.cpp` |
| `KILL`, `NAME`, `MKDIR`, `RMDIR`, `CHDIR` | `sub_kill`, `sub_name` (both names), `sub_mkdir`, `sub_rmdir`, `sub_chdir` |
| `FILES`, `_FILES$` | `sub_files`, `func__files` (the file spec) |
| `_FULLPATH$` | `func__fullpath` |
| `_READFILE$`, `_WRITEFILE` | `func__readfile`, `sub__writefile` in `libqb.cpp` |
| `_LOADIMAGE`, `_SAVEIMAGE` | `func__loadimage`, `sub__saveimage` in `parts/video/image/image.cpp` |
| `BLOAD`, `BSAVE`, `_LOADFONT`, `RUN`, `_MIDISOUNDBANK`, the program's own name at start | `sub_bsave`, `sub_bload`, `func__loadfont` (all in `libqb.cpp`), `sub_run`, the sound bank loader of `parts/audio/audio.cpp`, the start-up code of `qbx.cpp` |

Names that are not file names are not converted: `ENVIRON`, `SHELL`, `COMMAND$`, string values.

## Decision

`qbrt_plat_path_fix(char *)` in `runtime/platform.h` converts a name in place; the headless backend turns `\` into `/` and leaves the name alone on Windows (where `\` is native and `/` is accepted, so the conversion libqb makes there changes nothing observable). `runtime/core/qbrt_file.c` takes every name through `path_cstr`, which applies it: OPEN, KILL, NAME (both names), MKDIR, RMDIR, CHDIR, FILES and _FILES$, _FILEEXISTS, _DIREXISTS, _FULLPATH$, _READFILE$ and _WRITEFILE. `runtime/gfx/qbrt_imagefile.c` uses the same call in place of its own loop.

The statements of the last table row do not exist in qbooster yet; whoever adds one takes its name through `path_cstr` (or `qbrt_plat_path_fix` outside `qbrt_file.c`).

## Consequences

- A Linux file name cannot hold a backslash through BASIC, as in qb64pe. `"C:\x\y"` is the relative path `C:/x/y`.
- The cases `path_bs_*` need the host property `posix-paths` (ADR-1036): they are skipped on Windows, where the same names work through the native separator. `path_bs_drive` also needs the new property `plain-colons` (`scripts/probe-platform.c`): on the Switch and the Wii U (libsysbase) a leading `name:` is a device prefix, so `"C:\x"` is not the relative path `C:/x` there but a path on a device no one registered, and the case's results differ from qb64pe's; the Vita and Windows have drives.
- On a libsysbase target a name with a colon no registered device owns fails like any other missing path, with a QB error and no file created (libsysbase's `ENODEV`); it is never a crash. The case `path_bs_drive` ended with status 139 on the Switch and Wii U harness targets (#594): libsysbase's `mkdir()` indexes `devoptab_list` with `FindDevice()`'s result without testing it for -1, and `_rename_r()` only compares the two results with each other, so `MKDIR "C:\x"` and `NAME "C:\x" AS "C:\y"` dereferenced `devoptab_list[-1]` (null pointer, offsets 0x68 and 0x60), which a real console build would hit as well. `qbrt_plat_mkdir` and `qbrt_plat_rename` in `runtime/backends/headless/headless.c` test `FindDevice()` first under `__SWITCH__` and `__WIIU__` and return the error. `conformance/path_bs_colon_fail` holds the part of the behaviour that is the same everywhere (each such statement raises an error; nothing is found) and runs on every target with `posix-paths`.
- The FILES statement converts its spec in the same code as `_FILES$`; it has no case of its own because its output carries the absolute path and the free space of the host.

## Evidence

`conformance/path_bs_open`, `path_bs_exists`, `path_bs_kill`, `path_bs_name`, `path_bs_dirs`, `path_bs_files`, `path_bs_fullpath`, `path_bs_readwritefile`, `path_bs_drive` (drive paths, trailing backslashes, runs of backslashes) and `path_bs_not_converted` and `path_bs_colon_fail`, blessed with `scripts/dev.sh scripts/bless.sh`; `img_save` for the image functions.
