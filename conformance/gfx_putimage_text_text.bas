' _PUTIMAGE of a text image onto a text image: cells are copied (the character and the attribute), cell units for every coordinate, copy only (a size that would scale is error 5); whole image, a point, an exact rectangle (also reversed), a source rectangle (also reversed), clipping, the destination's VIEW PRINT rows, and the image onto itself; the destination's cells read back with SCREEN
$CONSOLE:ONLY
DIM SHARED errv AS LONG
DIM src AS LONG, dst AS LONG
src = _NEWIMAGE(6, 4, 0)
dst = _NEWIMAGE(20, 10, 0)
FillText src
ClearText dst
_PUTIMAGE , src, dst
Report "whole", dst
ClearText dst
_PUTIMAGE (3, 2), src, dst
Report "point", dst
ClearText dst
_PUTIMAGE (3, 2)-(8, 5), src, dst
Report "rect", dst
ClearText dst
_PUTIMAGE (8, 5)-(3, 2), src, dst
Report "rect reversed", dst
ClearText dst
_PUTIMAGE (8, 2)-(3, 5), src, dst
Report "rect mirrored", dst
ClearText dst
_PUTIMAGE (0, 1), src, dst, (1, 1)-(3, 2)
Report "source rect", dst
ClearText dst
_PUTIMAGE (0, 1), src, dst, (3, 2)-(1, 1)
Report "source rect reversed", dst
ClearText dst
_PUTIMAGE (-2, -1), src, dst
Report "clipped top left", dst
ClearText dst
_PUTIMAGE (17, 8), src, dst
Report "clipped bottom right", dst
ClearText dst
_PUTIMAGE (30, 3), src, dst
Report "off the image", dst
ClearText dst
_PUTIMAGE (3, 2), src, dst, (-2, -1)-(8, 6)
Report "source rect past the cells", dst
ClearText dst
_DEST dst
VIEW PRINT 4 TO 6
_DEST _CONSOLE
_PUTIMAGE (2, 1), src, dst
Report "VIEW PRINT 4 to 6", dst
_DEST dst
VIEW PRINT
_DEST _CONSOLE
ClearText dst
errv = 0
ON ERROR GOTO oops
_PUTIMAGE (0, 0)-(9, 9), src, dst
ON ERROR GOTO 0
PRINT "scaling: error"; errv
Report "after the error", dst
ClearText dst
_PUTIMAGE (5, 3), src, src
Report "onto itself (source cells unchanged)", src
SYSTEM

oops:
errv = ERR
RESUME NEXT

SUB FillText (img AS LONG)
    DIM r AS LONG, c AS LONG
    _DEST img
    _CONTROLCHR OFF
    FOR r = 1 TO _HEIGHT(img)
        FOR c = 1 TO _WIDTH(img)
            COLOR (r * 3 + c * 5) AND 31, (r + c * 2) AND 7
            LOCATE r, c
            PRINT CHR$(65 + (r * 9 + c * 4) MOD 50);
        NEXT c
    NEXT r
    _DEST _CONSOLE
END SUB

SUB ClearText (img AS LONG)
    DIM r AS LONG, c AS LONG
    _DEST img
    _CONTROLCHR OFF
    COLOR 15, 1
    FOR r = 1 TO _HEIGHT(img)
        FOR c = 1 TO _WIDTH(img)
            LOCATE r, c
            PRINT ".";
        NEXT c
    NEXT r
    _DEST _CONSOLE
END SUB

SUB Report (label AS STRING, img AS LONG)
    DIM r AS LONG, c AS LONG, s AS STRING, a AS STRING
    _SOURCE img
    PRINT label; ":"
    FOR r = 1 TO _HEIGHT(img)
        s = "": a = ""
        FOR c = 1 TO _WIDTH(img)
            s = s + CHR$(SCREEN(r, c))
            a = a + HEX$(SCREEN(r, c, 1) \ 16) + HEX$(SCREEN(r, c, 1) AND 15)
        NEXT c
        PRINT s; " "; a
    NEXT r
    _SOURCE _CONSOLE
END SUB
