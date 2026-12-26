' SCREEN(row, column[, colorflag]) on SCREEN 0: the character and attribute after PRINT, LOCATE, COLOR (foreground to 31, background to 7), a numeric colorflag (zero, non-zero, an expression), a fractional row and column, use in expressions and as an argument
$CONSOLE:ONLY
DIM SHARED d AS LONG

SUB Q (r AS INTEGER, c AS INTEGER)
    DIM a AS LONG, b AS LONG, k AS LONG
    a = SCREEN(r, c): b = SCREEN(r, c, 1): k = SCREEN(r, c, 0)
    _DEST _CONSOLE
    PRINT r; c; a; b; k
    _DEST d
END SUB

SCREEN 0
_DEST _DISPLAY: _SOURCE _DISPLAY
d = _DEST
PRINT "AB";
COLOR 14, 1
PRINT "CD"
COLOR 31, 7
LOCATE 5, 10
PRINT "x";
COLOR 20, 3
LOCATE 25, 80
PRINT "z";
COLOR 7, 0
LOCATE 7, 1
PRINT CHR$(1); CHR$(127); CHR$(200); CHR$(255); CHR$(0);
Q 1, 1
Q 1, 2
Q 1, 3
Q 1, 4
Q 1, 5
Q 2, 1
Q 5, 10
Q 25, 80
Q 7, 1
Q 7, 2
Q 7, 3
Q 7, 4
Q 7, 5
Q 7, 6
_DEST _CONSOLE
PRINT SCREEN(1, 1, 1) + 1; SCREEN(1, 1, 5); SCREEN(1, 1, -1); SCREEN(1, 3, 2 - 2); SCREEN(1.4, 2.6); SCREEN(0.6, 1)
PRINT CHR$(SCREEN(1, 1)); CHR$(SCREEN(1, 2)); HEX$(SCREEN(1, 3, 1)); SCREEN(1 + 1, 1) * 2
PRINT LEN(STR$(SCREEN(1, 1))); VAL(STR$(SCREEN(1, 3, 1)))
SYSTEM
