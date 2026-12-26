# ADR-1336: _MAPUNICODE, the font metrics and _LOADFONT's checks without a font renderer

- **Status:** Accepted
- **Date:** 2026-12-26
- **Related:** #336, #551; ADR-1042 (PNG through qb64pe's codec), ADR-0016 (fail-fast forms)

## Context

#336 covers fonts and Unicode text, whose acceptance criterion is pixel equality with qb64pe's FreeType rendering. `source/qb64pe.bas` and the IDE sources use `_MAPUNICODE` (statement and function), `_FONTWIDTH`, `_FONTHEIGHT`, `_LOADFONT` and `_FREEFONT`, and the #551 probe's first error was `_MAPUNICODE u TO x` (`ide_methods.bas:215`). The IDE loads a font file only for a user's custom font.

## Decision

- `_MAPUNICODE unicode TO ascii`, `_MAPUNICODE(ascii)`, `_FONTWIDTH [(handle)]`, `_FONTHEIGHT [(handle)]`, `_FREEFONT handle` and `_LOADFONT(file$, size [, requirements$] [, index])` are accepted and behave as libqb's `sub__mapunicode`, `func__mapunicode`, `func__fontwidth`, `func__fontheight`, `sub__freefont` and the argument checks of `func__loadfont`: the code page 437 table (`codepage437_to_unicode16`) is readable and settable, error 5 outside 0 to 65535 and 0 to 255, nothing done while an error is pending; the metrics of the built-in fonts are 8 by 8, 8 by 14, 8 by 16 and twice as wide for 9, 15 and 17, a handle other than 8, 14 and 16 being error 258; `_LOADFONT` returns 0 for an empty name and for a missing, unreadable or empty file, and is error 5 for a size below 1.
- A font file that can be read is not loaded: `_LOADFONT` of one stops with `qbrt: not implemented: _LOADFONT of a readable font file (font rendering, #336)`, whether or not qb64pe would accept its contents (it returns 0 for a file FreeType rejects). Loaded fonts, `_PRINTWIDTH`, `_UPRINTSTRING` and the other `_U*` functions stay open under #336; a renderer for them is a later decision.
- The table is consulted by nothing else yet: qb64pe reads it to draw a character with a loaded font and to turn typed Unicode into a key, and the built-in fonts and the key path here do not use it.

## Consequences

- The translated compiler builds and runs: its font calls are only reached by the IDE's custom-font path.
- A program that loads a real font fails fast instead of drawing differently.

## Evidence

- `conformance/mapunicode_default` (all 256 default entries), `mapunicode_set`, `mapunicode_errors`, `gfx_fontwidth`, `gfx_loadfont_free`, `failfast/loadfont_file`, `failfast/loadfont_memory`, `errors/mapunicode_no_to`, blessed from qb64pe 4.5.0 (the failfast and error cases are expectations on qbooster).
- `internal/c/libqb.cpp` in the qb64pe 4.5.0 install (`codepage437_to_unicode16`, `sub__mapunicode`, `func__mapunicode`, `func__fontwidth`, `func__fontheight`, `func__loadfont`, `sub__freefont`), `source/subs_functions/subs_functions.bas`.
