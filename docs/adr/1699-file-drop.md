# ADR-1699: File drops, _SCREENX, _SCREENY and _WINDOWHANDLE answer as qb64pe on Linux does

- **Status:** Accepted
- **Date:** 2026-12-27
- **Related:** issues #699, #337, #316 (M6), #551, #686; ADR-1343, ADR-1691

## Context

qb64pe 4.5.0 (`internal/c/libqb.cpp` `sub__filedrop`, `func__filedrop`, `sub__finishdrop`, `func__totaldroppedfiles`, `func__droppedfile`, `func__screenx`, `func__screeny`, `func__windowhandle`; `source/subs_functions/subs_functions.bas`):

- The bodies are compiled on Windows only (`_SCREENX` and `_SCREENY` also on macOS). On Linux `_ACCEPTFILEDROP [{ON|OFF}]` and `_FINISHDROP` do nothing, `_ACCEPTFILEDROP`, `_TOTALDROPPEDFILES`, `_SCREENX`, `_SCREENY` and `_WINDOWHANDLE` are 0 and `_DROPPEDFILE$[(index&)]` is "", with a shown window, a hidden one or none.
- `_DROPPEDFILE` may be written without its `$`. `_WINDOWHANDLE` is an `_UNSIGNED _OFFSET`.
- The messages for rejected forms are in `errors/acceptfiledrop_*`, `finishdrop_*`, `totaldroppedfiles_*`, `droppedfile_*`, `screenx_*`, `screeny_*` and `windowhandle_*`.

ADR-1343 already decided these values for every target. Before this change qbooster rejected the words; `_ACCEPTFILEDROP` was the next error of the unmodified `qb64pe.bas` after `_ICON` (#551).

## Decision

1. The functions and statements are runtime functions with those results (`runtime/gfx/qbrt_window.c`). No platform call: no backend reports a drop, the window's place or its handle.
2. The diagnostics are qb64pe's texts (`parse_acceptfiledrop`, `type_droppedfile`, `parse_no_args` and `type_no_args` in `compiler/src/bi_gfx.c`).

## Consequences

- A program that polls `_TOTALDROPPEDFILES` runs on every target and never sees a file. Giving drops to programs on the desktop or in the browser would be an extension beyond qb64pe on Linux and needs a decision of its own that amends ADR-1343.
- A function without arguments written as a statement, empty parentheses and a comma before the closing parenthesis are rejected or accepted as for every other such function; their messages still differ from qb64pe's (#686).

## Evidence

`conformance/filedrop_console`, `filedrop_window`, `filedrop_hidden`, `window_place_console`, `window_place_window`, `window_place_hidden`; the `conformance/errors/` cases above.
