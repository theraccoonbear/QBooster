' SCREEN's page arguments and PCOPY on graphics screens: pages made on first use with page 0's size, mode and shared palette, the active and visual page, the drawing state kept per page, PCOPY between pages and images and its errors
$CONSOLE:ONLY
DIM SHARED k AS INTEGER, m AS INTEGER, saved AS LONG, a AS LONG, b AS LONG, c AS LONG
DIM modes(7) AS INTEGER

SUB Show (title AS STRING)
    DIM d AS LONG, s AS STRING, i AS INTEGER, v AS LONG, w AS LONG, r AS LONG
    d = _DEST: v = _DISPLAY: w = _DEST: r = _SOURCE
    _DEST _CONSOLE
    PRINT title; "dest"; w; "source"; r; "display"; v; _WIDTH(w); _HEIGHT(w); _DEFAULTCOLOR(w); _BACKGROUNDCOLOR(w)
    _DEST d
END SUB

ON ERROR GOTO handler
modes(0) = 1: modes(1) = 2: modes(2) = 7: modes(3) = 8: modes(4) = 9: modes(5) = 10: modes(6) = 11: modes(7) = 12
FOR k = 0 TO 7
    m = modes(k)
    SCREEN m
    Show "mode" + STR$(m)
    PSET (1, 1), 1
    SCREEN m, , 1, 0
    Show "apage 1"
    PSET (2, 2), 2
    _SOURCE _DISPLAY
    _DEST _CONSOLE
    PRINT "page0 sees"; POINT(1, 1); POINT(2, 2)
    _SOURCE 1
    PRINT "page1 sees"; POINT(1, 1); POINT(2, 2)
    SCREEN m, , 1, 1
    Show "vpage 1"
    SCREEN m, , 0
    Show "apage 0"
    PCOPY 0, 1
    _SOURCE 1
    _DEST _CONSOLE
    PRINT "copied"; POINT(1, 1); POINT(2, 2)
    PCOPY 1, 1
    PCOPY 0, 5
    PCOPY 5, 0
    PCOPY 0, -9999
    PCOPY -9999, 0
    SCREEN m, , -1
    SCREEN m, , 0, -1
    SCREEN m, , 2, 3
    Show "pages 2 3"
    SCREEN m
    Show "unchanged mode"
    SCREEN m, , 0, 0
    PALETTE 1, 5
    SCREEN m, , 1, 1
    _DEST _CONSOLE
    IF m <> 10 THEN PRINT "shared"; HEX$(_PALETTECOLOR(1, 1)); HEX$(_PALETTECOLOR(1, 0)); HEX$(_PALETTECOLOR(1, 3))
    SCREEN m, , 0, 0
NEXT k
_DEST _CONSOLE
PRINT "images"
a = _NEWIMAGE(320, 200, 256)
b = _NEWIMAGE(320, 200, 32)
c = _NEWIMAGE(100, 100, 256)
SCREEN 7
_DEST a
PSET (5, 5), 3
_DEST 0
PCOPY a, 0
PCOPY 0, a
_DEST _CONSOLE
_SOURCE 0
PRINT "from 256"; POINT(5, 5)
PCOPY b, 0
PCOPY 0, b
PCOPY c, 0
PCOPY -9999, a
SCREEN 13
PCOPY a, 0
PCOPY 0, a
SCREEN b
_DEST _CONSOLE
PRINT "32-bit screen"; _DISPLAY = b
SCREEN b, , 1, 1
PCOPY 0, 1
PCOPY 0, b
SCREEN 0
_DEST _CONSOLE
PRINT "done"
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR
_DEST saved
RESUME NEXT
