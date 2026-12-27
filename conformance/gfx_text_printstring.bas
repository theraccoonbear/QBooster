' _PRINTSTRING on text images: (column, row) positions, fractional positions, the image argument, text that wraps and scrolls, the cursor put back afterwards (a held cursor comes back unheld), positions outside the image (error 5), an empty string; and on the console, where it writes LOCATE's escape sequences around the text
$CONSOLE:ONLY
DIM SHARED img AS LONG
DIM saved AS LONG, other AS LONG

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
img = _NEWIMAGE(10, 5, 0)
_DEST img
LOCATE 2, 3
_PRINTSTRING (5, 3), "ab"
Cursor "after (5, 3)"
COLOR 14, 2
_PRINTSTRING (1.9, 1.7), "frac"
COLOR 7, 0
_PRINTSTRING (8, 4), "wrapping"
Cursor "after wrapping text"
_PRINTSTRING (9, 5), "scrolls"
Cursor "after scrolling text"
_PRINTSTRING (3, 3), ""
ShowText img, "printed", 5
PRINT STRING$(10, "h");
Cursor "held"
_PRINTSTRING (1, 1), "q"
Cursor "after printstring"
_PRINTSTRING (0, 1), "x"
_PRINTSTRING (11, 1), "x"
_PRINTSTRING (1, 0), "x"
_PRINTSTRING (1, 6), "x"
Cursor "after errors"
other = _NEWIMAGE(6, 3, 0)
_PRINTSTRING (2, 2), "img", other
Cursor "the destination after printing to another image"
ShowText other, "other image", 3
saved = _DEST
_DEST _CONSOLE
PRINT saved = img
_PRINTSTRING (4, 1), "page", 0
ShowText 0, "page 0", 2

PRINT "console"
_PRINTSTRING (3, 2), "on the console"
PRINT
PRINT "end"
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR; "line"; _ERRORLINE
_DEST saved
RESUME NEXT
