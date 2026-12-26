' Control characters PRINTed to a text image: 28 to 31 (cursor right, left, up, down, at the edges and VIEW PRINT limits), 9 (tab stops of 8), 11 (home), 12 (form feed clears), 13 and 10 (new rows), 7 (bell, nothing printed), and all of them as glyphs under _CONTROLCHR OFF
$CONSOLE:ONLY
DIM SHARED img AS LONG
DIM k AS INTEGER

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

img = _NEWIMAGE(12, 5, 0)
_DEST img
PRINT "ab"; CHR$(28); "c"; CHR$(29); CHR$(29); "d";
Cursor "right and left"
PRINT CHR$(31); "e"; CHR$(30); CHR$(30); "f";
Cursor "down and up"
LOCATE 1, 1
PRINT CHR$(29); CHR$(30); "g";
Cursor "left and up at the top left"
LOCATE 2, 12
PRINT CHR$(28); "h";
Cursor "right at the last column"
LOCATE 4, 12
PRINT CHR$(28);
Cursor "right at the end of the last view row"
LOCATE 5, 3
PRINT CHR$(31); CHR$(30);
Cursor "down and up below the view"
LOCATE 3, 1
PRINT CHR$(29);
Cursor "left at a row start"
ShowText img, "cursor moves", 5

CLS
PRINT "a"; CHR$(9); "b"; CHR$(9); CHR$(9); "c"
PRINT "1234567"; CHR$(9); "x"
PRINT "12345678"; CHR$(9); "y";
Cursor "tabs"
ShowText img, "tabs", 5

CLS
PRINT "one"; CHR$(13); "two"; CHR$(10); "three";
Cursor "cr lf"
PRINT CHR$(11); "H";
Cursor "home"
PRINT CHR$(7); "bell";
Cursor "bell"
ShowText img, "cr lf home bell", 5
PRINT "q"; CHR$(12); "after ff";
Cursor "form feed"
ShowText img, "form feed", 5
PRINT CHR$(13)
Cursor "cr then newline"
PRINT "abcdefghijk"; CHR$(13)
Cursor "cr at the edge"

_CONTROLCHR OFF
CLS
FOR k = 7 TO 13
    PRINT CHR$(k);
NEXT k
FOR k = 28 TO 31
    PRINT CHR$(k);
NEXT k
Cursor "controlchr off"
ShowText img, "glyphs", 2
_CONTROLCHR ON
_DEST _CONSOLE
PRINT _CONTROLCHR
SYSTEM
