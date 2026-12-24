# ADR-1327: VIEW PRINT, WIDTH, ?, _ECHO, _CONTROLCHR, _LOG* and the console window rows follow qb64pe's Linux console

## Status

Accepted (#327).

## Context

#327 lists the console statements and functions that qbooster rejected: `?`, `WIDTH`, `VIEW PRINT`, `_CONTROLCHR`, `_ECHO`, `_LOGTRACE`, `_LOGINFO`, `_LOGWARN`, `_LOGERROR`, `_LOGMINLEVEL` and the console-window rows `_CONSOLETITLE`, `_CONSOLECURSOR`, `_CONSOLEFONT`, `_CONSOLEINPUT`, `_CINP`. Their behaviour was read from qb64pe 4.5.0 in the container (conformance cases `console_question`, `console_width`, `console_width_file`, `console_view_print`, `console_controlchr`, `console_echo`, `console_log`, `console_window`) and not from its sources alone.

## Decision

- `?` is PRINT where a statement starts (after a line start, `:`, `THEN` or `ELSE`); the lexer spells it `PRINT`, so every PRINT form works (`? USING`, `?#f,`).
- `WIDTH [columns] [, [rows] [, ...]]`: the console page is 80 by 25. A call with neither value, or a value that rounds below 1, is error 5. Any other size switches qb64pe to a text page, which qbooster does not implement: it fails fast (`WIDTH to a size other than 80 by 25`, ADR-0016). The third and fourth arguments are accepted and ignored. `WIDTH #file [, columns]` is error 5 for every file number and form, as in qb64pe, and leaves the file as it was; arguments after the width are parsed and not evaluated.
- `VIEW PRINT [top TO bottom]`: the range must satisfy 1 <= top <= bottom <= 25 after rounding, else error 5. On the console the only visible effect is the cursor row, which `CSRLIN` reports: the top row, set only by VIEW PRINT (`VIEW PRINT` alone is row 1); PRINT, LOCATE and CLS never move it (this refines ADR-1272, where the row stayed 1). On a text page or a graphics image it fails fast. `VIEW` without `PRINT` stays rejected.
- `_ECHO text$` writes the text and a newline to the console whatever `_DEST` is and restores `_DEST`.
- `_CONTROLCHR {ON | OFF}` stores a flag that the `_CONTROLCHR` function returns (0 or -1); the Linux console writes control characters unchanged either way.
- `_LOGTRACE`, `_LOGINFO`, `_LOGWARN` and `_LOGERROR` evaluate their text and drop it: qb64pe logs only when `QB64PE_LOG_HANDLERS` names a handler, and the runtime does not read it, so `_LOGMINLEVEL` is 5 (logging off).
- The console-window rows follow ADR-1343 and `docs/platforms.md`: `_CONSOLETITLE`, `_CONSOLECURSOR` and `_CONSOLEFONT` have no effect for any value, `_CONSOLEINPUT` and `_CINP` return 0 (qb64pe's non-Windows result), and `_SHOW` and `_HIDE` are the clause words of `_CONSOLECURSOR`.

## Consequences

`TAB` and `SPC` still count from column 1 on the console (ADR-1272). A program that relies on a window-size change through `WIDTH` stops with a not-implemented message instead of silently printing nowhere, which is what qb64pe's console build does.
