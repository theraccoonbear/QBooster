' SCREEN(row, column[, colorflag]) on a 32-bit image: every pixel carries alpha, so a printed glyph reads back as the matching character only when all its pixels are lit; text drawn on a black background matches nothing
$CONSOLE:ONLY
DIM SHARED d AS LONG, im AS LONG

SUB Q (r AS INTEGER, c AS INTEGER)
    DIM a AS LONG, b AS LONG
    a = SCREEN(r, c): b = SCREEN(r, c, 1)
    _DEST _CONSOLE
    PRINT r; c; a; b; HEX$(b)
    _DEST d
END SUB

im = _NEWIMAGE(32, 32, 32)
d = im
_DEST im
_SOURCE im
Q 1, 1
CLS , _RGB32(0, 0, 0, 0)
Q 1, 1
COLOR _RGB32(255, 255, 255), _RGB32(0, 0, 0, 0)
PRINT "A";
Q 1, 1
Q 1, 2
COLOR _RGB32(200, 0, 0), _RGB32(0, 0, 255)
PRINT CHR$(219);
Q 1, 2
Q 2, 4
_DEST _CONSOLE
SYSTEM
