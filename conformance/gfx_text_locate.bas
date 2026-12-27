' LOCATE on a text image: row only, column only, both, the cursor, start and stop arguments, every range error (a row above VIEW PRINT, between its bottom and the last row, past the last row, a column outside, cursor, start and stop outside), LOCATE with no position while the cursor is held, CSRLIN and POS of a held cursor
$CONSOLE:ONLY
DIM SHARED img AS LONG
DIM saved AS LONG

SUB ShowText (im AS LONG, title AS STRING, nrows AS INTEGER)
    DIM m AS _MEM, r AS INTEGER, c AS INTEGER, w AS INTEGER, s AS STRING, a AS STRING, ch AS INTEGER, at AS INTEGER, plain AS INTEGER, sv AS LONG
    sv = _DEST
    m = _MEMIMAGE(im)
    w = _WIDTH(im)
    _DEST _CONSOLE
    PRINT title
    FOR r = 0 TO nrows - 1
        s = "": a = "": plain = -1
        FOR c = 0 TO w - 1
            ch = _MEMGET(m, m.OFFSET + (r * w + c) * 2, _UNSIGNED _BYTE)
            at = _MEMGET(m, m.OFFSET + (r * w + c) * 2 + 1, _UNSIGNED _BYTE)
            IF ch < 32 OR ch > 126 THEN s = s + "~" ELSE s = s + CHR$(ch)
            a = a + RIGHT$("0" + HEX$(at), 2)
            IF at <> 7 THEN plain = 0
        NEXT c
        IF plain THEN PRINT "|"; s; "|" ELSE PRINT "|"; s; "| "; a
    NEXT r
    _DEST sv
END SUB

SUB Cursor (title AS STRING)
    DIM r AS INTEGER, p AS INTEGER
    r = CSRLIN: p = POS(0)
    _DEST _CONSOLE
    PRINT title; r; p
    _DEST img
END SUB

ON ERROR GOTO handler
SCREEN 0, , 0, 0
img = _NEWIMAGE(10, 6, 0)
_DEST img
LOCATE 3
Cursor "row 3"
PRINT "a";
LOCATE , 7
Cursor "column 7"
PRINT "b";
LOCATE 2, 2
PRINT "c";
LOCATE 6, 10
Cursor "last row, last column"
PRINT "d";
Cursor "printed at the last cell"
LOCATE 1, 1, 1
LOCATE 1, 1, 0, 3, 7
LOCATE , , 1
LOCATE , , , 0, 31
Cursor "cursor arguments"
ShowText img, "placed", 6

Cursor "error forms"
LOCATE 0
LOCATE 7
LOCATE 1, 0
LOCATE 1, 11
LOCATE , , 2
LOCATE , , -1
LOCATE , , , 32
LOCATE , , , , 32
LOCATE , , , -1
LOCATE 1, 11, 1
Cursor "after errors"

VIEW PRINT 2 TO 4
LOCATE 1
LOCATE 5
LOCATE 6
Cursor "view print 2 to 4, row 6"
LOCATE 4, 1
Cursor "row 4"
VIEW PRINT

CLS
LOCATE 2, 1
PRINT STRING$(10, "h");
Cursor "held"
LOCATE
Cursor "held after LOCATE with no position"
PRINT "x";
Cursor "printed"
LOCATE 5, 1
PRINT STRING$(10, "j");
Cursor "held on the bottom view row"
LOCATE , , 1
PRINT "y";
Cursor "printed after LOCATE , , 1"
LOCATE 3, 1
PRINT STRING$(10, "k");
LOCATE , 4
Cursor "held, then a column"
PRINT "z"
ShowText img, "held", 6
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR; "line"; _ERRORLINE
_DEST saved
RESUME NEXT
