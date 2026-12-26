' PRINT on 32-bit images: glyphs of fonts 8, 14 and 16 at the cursor, numbers, items moved to the next row, wrapping, the cursor held after the last column, scrolling the VIEW PRINT rows with the background colour, the last row, _PRINTMODE, alpha colours blended or not (_DONTBLEND), ',' TAB and SPC by character columns, CSRLIN and POS
$CONSOLE:ONLY
DIM SHARED img AS LONG
DIM k AS INTEGER

SUB Dump (im AS LONG, title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, p AS _UNSIGNED LONG, n AS INTEGER, j AS INTEGER, f AS INTEGER, sv AS LONG, ss AS LONG
    DIM seen(25) AS _UNSIGNED LONG
    sv = _DEST: ss = _SOURCE
    _SOURCE im
    _DEST _CONSOLE
    PRINT title
    n = 0
    FOR y = 0 TO _HEIGHT(im) - 1
        s = ""
        FOR x = 0 TO _WIDTH(im) - 1
            p = POINT(x, y)
            f = -1
            FOR j = 0 TO n - 1
                IF seen(j) = p THEN f = j
            NEXT j
            IF f < 0 AND n < 26 THEN seen(n) = p: f = n: n = n + 1
            IF f < 0 THEN s = s + "?" ELSE s = s + CHR$(97 + f)
        NEXT x
        PRINT s
    NEXT y
    FOR j = 0 TO n - 1
        PRINT CHR$(97 + j); "="; HEX$(seen(j)); " ";
    NEXT j
    PRINT
    _DEST sv: _SOURCE ss
END SUB

SUB Cursor (title AS STRING)
    DIM r AS INTEGER, p AS INTEGER
    r = CSRLIN: p = POS(0)
    _DEST _CONSOLE
    PRINT title; r; p
    _DEST img
END SUB

img = _NEWIMAGE(40, 32, 32)
_DEST img
Cursor "font 16 start"
_FONT 8
COLOR &HFFFFFF00~&, &HFF0000FF~&
PRINT "ab";
Cursor "ab"
PRINT 1;
Cursor "number"
PRINT "cdefgh"
Cursor "wrapped"
PRINT "xy"; "pqrs"
Cursor "moved item"
Dump img, "items, font 8"

CLS
FOR k = 1 TO 5
    PRINT k
NEXT k
Cursor "scrolled"
LOCATE 4, 2
PRINT "zz";
Dump img, "scrolled, the last row printed"
PRINT
Cursor "scrolled from the last row"
Dump img, "after the new line"

CLS , &HFF00FF00~&
PRINT "abcde";
Cursor "held"
PRINT "f";
Cursor "after held"
PRINT "1", "2"
PRINT TAB(3); "t"; SPC(1); "s"
Cursor "tab spc"
Dump img, "held cursor, comma, tab and spc"

LINE (0, 0)-(39, 31), &HFF336699~&, BF
LOCATE 1, 1
_PRINTMODE _KEEPBACKGROUND
PRINT "k";
_PRINTMODE _ONLYBACKGROUND
PRINT "o";
_PRINTMODE _FILLBACKGROUND
COLOR &H80FF0000~&, &H40000000
PRINT "a";
_DONTBLEND
PRINT "d"
_BLEND
Dump img, "print modes and alpha"

_FREEIMAGE img
img = _NEWIMAGE(24, 36, 32)
_DEST img
PRINT "AB"
Cursor "font 16"
_FONT 14
PRINT "CD"
Cursor "font 14"
Dump img, "fonts 16 then 14"
SYSTEM
