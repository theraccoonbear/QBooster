' SCREEN(row, column[, colorflag]) after the page scrolls: PRINT past the last row, VIEW PRINT rows scrolling, CLS, and a colour change before the scroll
$CONSOLE:ONLY
DIM SHARED d AS LONG

SUB Row (r AS INTEGER)
    DIM s AS STRING, a AS STRING, c AS INTEGER
    FOR c = 1 TO 6
        s = s + CHR$(SCREEN(r, c))
        a = a + HEX$(SCREEN(r, c, 1)) + " "
    NEXT c
    _DEST _CONSOLE
    PRINT r; "["; s; "]"; a
    _DEST d
END SUB

SCREEN 0
_DEST _DISPLAY: _SOURCE _DISPLAY
d = _DEST
DIM i AS INTEGER
FOR i = 1 TO 25
    COLOR i MOD 16, i MOD 8
    PRINT "row"; i
NEXT i
Row 1
Row 2
Row 24
Row 25
COLOR 2, 1
PRINT "last"
Row 1
Row 24
Row 25
VIEW PRINT 5 TO 8
COLOR 12, 0
FOR i = 1 TO 6
    PRINT "vp"; i
NEXT i
Row 4
Row 5
Row 6
Row 7
Row 8
Row 9
CLS
Row 5
Row 8
Row 4
CLS 2
Row 25
VIEW PRINT
CLS
Row 1
Row 25
SYSTEM
