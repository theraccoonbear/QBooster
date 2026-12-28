' A program with a window trades text with another program through the X11 clipboard
' (scripts/clipboard-test.sh; docs/adr/1709-*.md)
SCREEN _NEWIMAGE(200, 100, 32)
_DISPLAY
OPEN "set.bin" FOR BINARY AS #1
t$ = SPACE$(LOF(1))
GET #1, , t$
CLOSE #1
keep "got-first.bin", _CLIPBOARD$
_CLIPBOARD$ = t$
keep "got-own.bin", _CLIPBOARD$
keep "ready", ""
DO
    _DELAY .01
LOOP UNTIL _FILEEXISTS("done")
keep "got-second.bin", _CLIPBOARD$
keep "images.txt", STR$(_CLIPBOARDIMAGE)
SYSTEM

SUB keep (f$, s$)
    OPEN f$ FOR BINARY AS #1
    PUT #1, , s$
    CLOSE #1
END SUB
