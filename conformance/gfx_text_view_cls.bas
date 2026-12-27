' VIEW PRINT and CLS on a text image: the range and its errors, printing that scrolls only the VIEW PRINT rows, VIEW PRINT with no range, CLS with no method (the view and the last row), methods 0, 1 and 2, a background (kept as 0 to 7 in the attribute), its range error, a method outside 0 to 2, and the cursor each leaves
$CONSOLE:ONLY
DIM SHARED img AS LONG
DIM k AS INTEGER, saved AS LONG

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

SUB Fill
    DIM r AS INTEGER
    VIEW PRINT
    FOR r = 1 TO 6
        LOCATE r, 1
        PRINT STRING$(8, CHR$(64 + r));
    NEXT r
END SUB

ON ERROR GOTO handler
img = _NEWIMAGE(8, 6, 0)
_DEST img
Fill
VIEW PRINT 2 TO 4
Cursor "view print 2 to 4"
FOR k = 1 TO 4
    PRINT "v"; k
NEXT k
Cursor "after scrolling"
ShowText img, "scrolled inside the view", 6
VIEW PRINT 0 TO 3
VIEW PRINT 3 TO 2
VIEW PRINT 1 TO 7
VIEW PRINT 7 TO 7
VIEW PRINT 6 TO 6
Cursor "view print 6 to 6"
PRINT "s";
PRINT
ShowText img, "one-row view", 6
VIEW PRINT
Cursor "view print"
FOR k = 1 TO 7
    PRINT "w"; k
NEXT k
ShowText img, "view print with no range scrolls every row", 6

Fill
VIEW PRINT 2 TO 4
LOCATE 3, 5
CLS
Cursor "cls"
ShowText img, "cls: the view and the last row", 6
Fill
VIEW PRINT 2 TO 4
LOCATE 3, 5
CLS 2
Cursor "cls 2"
ShowText img, "cls 2: the view", 6
Fill
VIEW PRINT 2 TO 4
LOCATE 3, 5
CLS 1
Cursor "cls 1"
ShowText img, "cls 1: nothing", 6
Fill
VIEW PRINT 2 TO 4
LOCATE 3, 5
COLOR 2, 0
CLS 0, 3
Cursor "cls 0, 3"
ShowText img, "cls 0 with background 3", 6
Fill
VIEW PRINT 2 TO 4
CLS , 13
ShowText img, "cls with background 13", 6
Fill
VIEW PRINT 2 TO 4
CLS 2, 65535
ShowText img, "cls 2 with background 65535", 6
CLS 3
CLS -1
CLS 0, 65536
Cursor "after errors"
_DEST _CONSOLE
PRINT _BACKGROUNDCOLOR(img)
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR; "line"; _ERRORLINE
_DEST saved
RESUME NEXT
