' PRINT on text images (a _NEWIMAGE mode 0 image and SCREEN 0 page 0): strings, numbers, ';' and ',', items moved to the next row when they do not fit, long items wrapping, the cursor held after the last column, scrolling past the last VIEW PRINT row, the row below it, COLOR attributes and their errors, CSRLIN and POS after each
$CONSOLE:ONLY
DIM SHARED img AS LONG
DIM k AS INTEGER, r AS INTEGER, p AS INTEGER, saved AS LONG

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
img = _NEWIMAGE(20, 6, 0)
_DEST img
Cursor "start"
PRINT "hello";
Cursor "after hello;"
PRINT " world"
Cursor "after world"
PRINT 12; -3.5; "x"; 7
Cursor "numbers"
PRINT "a", "b", "c"
Cursor "commas"
ShowText img, "items", 6

CLS
PRINT STRING$(25, "w")
Cursor "wrapped 25"
PRINT "abc"; STRING$(18, "q")
Cursor "moved item"
PRINT "abc"; 123456789012345#
Cursor "moved number"
ShowText img, "fitting", 6

CLS
PRINT STRING$(20, "h");
Cursor "held"
PRINT "z"
Cursor "after held"
PRINT STRING$(20, "k")
Cursor "full row"
PRINT STRING$(19, "m"); 5
Cursor "number at the edge"
PRINT STRING$(20, "n");
PRINT
Cursor "held then newline"
ShowText img, "held cursor", 6

CLS
FOR k = 1 TO 8
    PRINT "line"; k
NEXT k
Cursor "scrolled"
LOCATE 6, 1
PRINT "last";
Cursor "on the last row"
ShowText img, "scrolling", 6
PRINT
Cursor "newline from the last row"
ShowText img, "scrolled from the last row", 6

CLS
COLOR 14, 1
PRINT "col";
COLOR 20, 9
PRINT "blink";
COLOR 31, 15
PRINT "x"
COLOR 7, 0
PRINT ""
PRINT "end"
COLOR 32
COLOR , 16
COLOR 3, 4, 5
PRINT "border";
ShowText img, "colours", 6
PRINT
PRINT
ShowText img, "scrolled in colour", 6
_DEST _CONSOLE
PRINT _DEFAULTCOLOR(img); _BACKGROUNDCOLOR(img)

_DEST 0
PRINT "page"; 1
PRINT "zero",
PRINT "x"
r = CSRLIN: p = POS(0)
ShowText 0, "page 0", 3
_DEST _CONSOLE
PRINT "page cursor"; r; p
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR; "line"; _ERRORLINE
_DEST saved
RESUME NEXT
