' SCREEN(row, column[, colorflag]) errors: rows and columns outside the page (0, one past, negative, large) on text and graphics pages and on a _NEWIMAGE mode 0 image, the 40-column fonts of SCREEN 1 and 2 (error 5), the console
$CONSOLE:ONLY
DIM SHARED d AS LONG, im AS LONG, v AS LONG, r AS LONG, c AS LONG, a AS LONG

SUB Q (rr AS LONG, cc AS LONG)
    r = rr: c = cc
    v = -7
    a = SCREEN(r, c, 1)
    _DEST _CONSOLE
    PRINT r; c; a; v
    _DEST d
END SUB

ON ERROR GOTO handler
SCREEN 0
_DEST _DISPLAY: _SOURCE _DISPLAY
d = _DEST
Q 0, 1
Q 1, 0
Q 26, 1
Q 25, 1
Q 25, 80
Q 25, 81
Q -1, 1
Q 1, -1
Q 2147483647, 1
Q 1, 2147483647
Q -2147483647, 1
im = _NEWIMAGE(10, 3, 0)
_SOURCE im
Q 4, 1
Q 3, 10
Q 3, 11
Q 0, 0
SCREEN 13
_DEST _DISPLAY: _SOURCE _DISPLAY
d = _DEST
Q 25, 40
Q 26, 40
Q 25, 41
Q 0, 1
SCREEN 1
_DEST _DISPLAY: _SOURCE _DISPLAY
d = _DEST
Q 1, 1
SCREEN 2
_DEST _DISPLAY: _SOURCE _DISPLAY
d = _DEST
Q 1, 1
SCREEN 9
_DEST _DISPLAY: _SOURCE _DISPLAY
d = _DEST
Q 25, 80
Q 26, 80
Q 25, 81
SCREEN 0
_SOURCE _CONSOLE
d = _CONSOLE
Q 1, 1
Q 26, 1
Q 1, 81
SYSTEM

handler:
_DEST _CONSOLE
PRINT r; c; "error"; ERR
_DEST d
RESUME NEXT
