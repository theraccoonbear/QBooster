' Text images and their cells: _NEWIMAGE mode 0 (blank cells in attribute 7) and without a mode while _DEST is a text page, _MEMIMAGE fields of a text image, page 0 and the console, _COPYIMAGE copying the cells and cursor, PCOPY between text pages, _FONT resetting the cursor and VIEW PRINT, COLOR on a copy, and the cursor and VIEW PRINT reset of a SCREEN page change
$CONSOLE:ONLY
DIM SHARED img AS LONG
DIM m AS _MEM, cp AS LONG, t AS LONG, r AS INTEGER, p AS INTEGER, saved AS LONG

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
END SUB

ON ERROR GOTO handler
img = _NEWIMAGE(6, 3, 0)
PRINT _WIDTH(img); _HEIGHT(img); _FONT(img); _DEFAULTCOLOR(img); _BACKGROUNDCOLOR(img); _PRINTMODE(img)
m = _MEMIMAGE(img)
PRINT "image mem"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.IMAGE = img
ShowText img, "new text image", 3
m = _MEMIMAGE(0)
PRINT "page mem"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.IMAGE = _DISPLAY
m = _MEMIMAGE(_CONSOLE)
PRINT "console mem"; m.SIZE; m.TYPE; m.ELEMENTSIZE; m.IMAGE = _CONSOLE
ShowText _CONSOLE, "console cells", 1
PRINT "console"; CSRLIN; POS(0)

_DEST img
COLOR 4, 1
PRINT "abc";
_DEST _CONSOLE
t = _NEWIMAGE(5, 2)
PRINT "no mode from the console"; _WIDTH(t); _HEIGHT(t); _FONT(t); _DEFAULTCOLOR(t)
_DEST img
t = _NEWIMAGE(5, 2)
_DEST _CONSOLE
PRINT "no mode from a text image"; _WIDTH(t); _HEIGHT(t); _FONT(t); _DEFAULTCOLOR(t); _BACKGROUNDCOLOR(t)
ShowText t, "adopted image", 2

cp = _COPYIMAGE(img)
_DEST cp
Cursor "copy cursor"
_DEST cp
PRINT "d"
ShowText cp, "copy", 3
ShowText img, "original", 3

_DEST img
LOCATE 2, 2
_FONT 8
Cursor "after _FONT 8"
_DEST img
PRINT "e";
ShowText img, "after _FONT", 3
_DEST cp
COLOR 2, 3
PRINT "f";
_DEST _CONSOLE
PRINT _DEFAULTCOLOR(cp); _BACKGROUNDCOLOR(cp); _DEFAULTCOLOR(img)
ShowText cp, "colour of the copy", 3

SCREEN 0, , 1, 1
PRINT "page one"
VIEW PRINT 3 TO 10
LOCATE 9, 4
PRINT "q";
COLOR 3
SCREEN 0, , 2, 2
r = CSRLIN: p = POS(0)
SCREEN 0, , 1, 1
t = CSRLIN
_DEST _CONSOLE
PRINT "page change"; r; p; t; _DEFAULTCOLOR(1)
_DEST 1
LOCATE 25, 1
PRINT "x";
r = CSRLIN: p = POS(0)
_DEST _CONSOLE
PRINT "row 25 on page 1"; r; p
PCOPY 1, 3
ShowText 3, "pcopy of page 1", 3
_DEST 1
VIEW PRINT 2 TO 5
LOCATE 4, 4
SCREEN 0, , 1, 2
_DEST _CONSOLE
_DEST 1
r = CSRLIN: p = POS(0)
_DEST _CONSOLE
PRINT "visual page change"; r; p
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR; "line"; _ERRORLINE
_DEST saved
RESUME NEXT
