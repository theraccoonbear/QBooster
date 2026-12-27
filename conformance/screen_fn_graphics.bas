' SCREEN(row, column[, colorflag]) on graphics screens: the glyph at a cell matched against the 8x8, 8x14 and 8x16 fonts (SCREEN 13, 9, 12, 7, 8, 10, 11, 2 and 1, whose fonts differ), a blank cell (32, flag 1), a cell no character matches, the colour of the first lit pixel, an inverse glyph, a 32-bit image
$CONSOLE:ONLY
DIM SHARED d AS LONG

SUB Q (r AS INTEGER, c AS INTEGER)
    DIM a AS LONG, b AS LONG
    a = SCREEN(r, c): b = SCREEN(r, c, 1)
    _DEST _CONSOLE
    PRINT r; c; a; b
    _DEST d
END SUB

SUB Probe (m AS INTEGER, title AS STRING, c1 AS INTEGER, c2 AS INTEGER)
    SCREEN m
    _DEST _DISPLAY: _SOURCE _DISPLAY
    d = _DEST
    _DEST _CONSOLE
    PRINT title; _WIDTH(0); _HEIGHT(0); _FONT(0)
    _DEST d
    COLOR c1
    PRINT "AZ";
    COLOR c2
    PRINT CHR$(1); CHR$(219); CHR$(177); " ";
    PRINT "e"
    Q 1, 1
    Q 1, 2
    Q 1, 3
    Q 1, 4
    Q 1, 5
    Q 1, 6
    Q 1, 7
    Q 1, 8
    Q 2, 1
    Q 2, 2
END SUB

Probe 13, "13", 4, 2
Probe 9, "9", 4, 2
Probe 12, "12", 4, 2
Probe 7, "7", 4, 2
Probe 8, "8", 4, 2
Probe 10, "10", 3, 2
Probe 11, "11", 1, 1
Probe 2, "2", 1, 1
SCREEN 13
_DEST _DISPLAY: _SOURCE _DISPLAY
d = _DEST
PSET (3, 3), 5
PSET (8, 0), 6
PSET (9, 1), 2
Q 1, 1
Q 1, 2
Q 1, 3
COLOR 1, 9
PRINT "H"
Q 1, 1
LOCATE 1, 1
COLOR 12, 0
PRINT "H"
Q 1, 1
Q 2, 1
_PRINTSTRING (4, 17), "Q"
Q 3, 1
Q 3, 2
_PRINTSTRING (8, 16), "Q"
Q 3, 2
LINE (0, 24)-(7, 31), 9, BF
Q 4, 1
LINE (0, 24)-(7, 31), 0, BF
PSET (0, 24), 3
Q 4, 1
Q 25, 40
SYSTEM
