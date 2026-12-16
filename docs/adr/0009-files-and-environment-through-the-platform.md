# ADR-0009: Files and the process environment go through platform.h

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #5, ADR-0001

## Context

SSS's console tests open, write, read and delete files, create directories, and read COMMAND$, ENVIRON$ and _STARTDIR$. The runtime may reach the host only through `runtime/platform.h`, and later backends (Emscripten, libretro, consoles) have no POSIX file API.

## Decision

- `platform.h` section 7 declares a small file API with handles and explicit positions:
  - open with READ/WRITE/CREATE/TRUNCATE/APPEND flags; read, write, size, close;
  - path kind (none, file, directory, other), remove, mkdir, rmdir;
  - directory listing.
  It returns portable error kinds (not found, exists, access, other). Section 8 declares argc/argv (argv 0 is the absolute executable path), getenv, setenv (NULL unsets), getcwd and chdir. At startup the runtime records the current directory as `_STARTDIR$` and then makes the executable's directory current, as libqb's `main` does (`startdir_exe`).
- `runtime/core/qbrt_file.c` keeps the QB file table (file numbers, modes, position, PRINT # column, EOF state). It maps platform error kinds to QB error numbers as libqb does on Linux, for example:
  - OPEN for INPUT of a missing file: 53;
  - OPEN in a mode that creates of a bad path: 64;
  - reading past the end: 62;
  - MKDIR of an existing directory: 75;
  - RMDIR of a non-empty directory (`QBRT_PE_NOT_EMPTY`): 75, any other failure: 76.
- WRITE and INPUT # are ports of libqb's field code over the same file table: each INPUT # target is one runtime call, skipped once an error is pending; the digits of a number are shared with READ (`qbrt_number.h`).
- The headless backend implements the API with C stdio and POSIX calls.

## Consequences

A backend without a file system can return "not found" or "access" and programs see the matching QB errors. Modes and statements outside SSS's needs (LOCK, ACCESS, FIELD) are rejected by qbooster with a diagnostic until a case needs them. RANDOM files, GET #, PUT # of any fixed-size variable, SEEK and LOC were added for #232 (ADR-1232).

## Evidence

`conformance/file_io.bas`, `file_errors.bas`, `environ.bas`, `startdir_exe.bas`; `runtime/platform.h`; `runtime/backends/headless/headless.c`; `conformance/errors/open_mode.bas`; `write_file.bas`, `write_console.bas`, `input_strings.bas`, `input_numbers.bas`, `input_junk.bas`, `input_overflow.bas`, `input_eof.bas`, `input_errors.bas`, `input_int_types.bas`, `input_targets.bas`, `prog_ledger.bas`; `INPUT$` of a file over the same table (libqb `func_input`): `input_dollar_binary.bas`, `input_dollar_text.bas`, `input_dollar_errors.bas`, `input_dollar_seek.bas`; RANDOM, GET, PUT, SEEK and LOC: ADR-1232.
