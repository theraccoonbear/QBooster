' TAB, SPC and ',' on a text image, WRITE and PRINT USING there (their text is not moved to the next row when it does not fit, unlike a PRINT item), TAB and SPC past the row end and with the cursor held, and TAB, SPC and ',' on a 22-column image (zones of 14 stop 13 columns before the end)
$CONSOLE:ONLY
DIM SHARED img AS LONG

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

img = _NEWIMAGE(40, 8, 0)
_DEST img
PRINT "a"; TAB(5); "b"; TAB(3); "c"; TAB(45); "d"
PRINT "e"; SPC(4); "f"; SPC(50); "g"; SPC(-2); "h"
PRINT "i"; SPC(36); "jk"
PRINT "x", "y", , "z"
PRINT STRING$(30, "-"), "w"
Cursor "tab spc commas"
ShowText img, "tab, spc and commas on 40 columns", 6

CLS
PRINT STRING$(40, "h");
PRINT TAB(3); "t"
PRINT STRING$(40, "s");
PRINT SPC(2); "u"
PRINT STRING$(40, "c");
PRINT , "v"
Cursor "held cursor"
ShowText img, "tab, spc and comma with the cursor held", 6

CLS
PRINT STRING$(35, ".");
WRITE "abc", 12
PRINT STRING$(35, ".");
PRINT USING "###.##"; 3.14159
PRINT STRING$(35, ".");
PRINT "abcdef"
PRINT STRING$(38, ".");
PRINT USING "##"; 7; 8;
Cursor "write and using"
ShowText img, "write and print using are not fitted", 8

_FREEIMAGE img
img = _NEWIMAGE(22, 4, 0)
_DEST img
PRINT "1", "2", "3"
PRINT TAB(30); "w"; TAB(22); "e"
PRINT SPC(25); "s"
Cursor "22 columns"
ShowText img, "22 columns", 4
SYSTEM
