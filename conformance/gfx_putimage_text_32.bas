' _PUTIMAGE of a text image onto a 32-bit image: each cell is drawn with its font and its attribute's colours through the text palette, copy only (no scaling), with no blending; whole image, a destination point, an exact destination rectangle (also reversed), a source rectangle (also reversed), clipping at the destination's edge, a size that would scale (error 5), STEP, fonts 8, 14, 16 and the 40-column fonts 9, 15, 17; a checksum of the destination after each
$CONSOLE:ONLY
DIM SHARED errv AS LONG
DIM src AS LONG, dst AS LONG, f AS LONG, k AS LONG
src = _NEWIMAGE(6, 4, 0)
dst = _NEWIMAGE(100, 80, 32)
FillText src
ClearImg dst
_PUTIMAGE , src, dst
Report "whole", dst
ClearImg dst
_PUTIMAGE (10, 5), src, dst
Report "point", dst
ClearImg dst
_PUTIMAGE (10, 5)-(57, 68), src, dst
Report "rect", dst
ClearImg dst
_PUTIMAGE (57, 68)-(10, 5), src, dst
Report "rect reversed", dst
ClearImg dst
_PUTIMAGE (57, 5)-(10, 68), src, dst
Report "rect mirrored", dst
ClearImg dst
_PUTIMAGE (10, 68)-(57, 5), src, dst
Report "rect flipped", dst
ClearImg dst
_PUTIMAGE (3, 4), src, dst, (1, 1)-(3, 2)
Report "source rect", dst
ClearImg dst
_PUTIMAGE (3, 4), src, dst, (3, 2)-(1, 1)
Report "source rect reversed", dst
ClearImg dst
_PUTIMAGE (3, 4)-(26, 35), src, dst, (1, 1)-(3, 2)
Report "both rects", dst
ClearImg dst
_PUTIMAGE , src, dst, (2, 0)-(5, 3)
Report "source rect, no destination", dst
ClearImg dst
_PUTIMAGE (-12, -20), src, dst
Report "clipped top left", dst
ClearImg dst
_PUTIMAGE (80, 60), src, dst
Report "clipped bottom right", dst
ClearImg dst
_PUTIMAGE (200, 10), src, dst
Report "off the image", dst
ClearImg dst
_PUTIMAGE (0, 0), src, dst, (-2, -1)-(8, 6)
Report "source rect past the cells", dst
ClearImg dst
_PUTIMAGE STEP(5, 6), src, dst
_PUTIMAGE STEP(1, 1), src, dst
Report "STEP", dst
ClearImg dst
_DEST dst
_PUTIMAGE (7, 9), src
_DEST _CONSOLE
Report "default destination", dst
ON ERROR GOTO oops
_PUTIMAGE (0, 0)-(10, 10), src, dst
ON ERROR GOTO 0
PRINT "scaling: error"; errv
Report "after the error", dst
FOR k = 0 TO 5
    SELECT CASE k
        CASE 0: f = 8
        CASE 1: f = 14
        CASE 2: f = 16
        CASE 3: f = 9
        CASE 4: f = 15
        CASE 5: f = 17
    END SELECT
    _FONT f, src
    ClearImg dst
    _PUTIMAGE (4, 3), src, dst
    Report "font" + STR$(f), dst
NEXT k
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
            PRINT CHR$(((r - 1) * _WIDTH(img) + c) * 11 AND 255);
        NEXT c
    NEXT r
    _DEST _CONSOLE
END SUB

SUB ClearImg (img AS LONG)
    _DEST img
    LINE (0, 0)-(_WIDTH(img) - 1, _HEIGHT(img) - 1), _RGB32(1, 2, 3), BF
    _DEST _CONSOLE
END SUB

SUB Report (label AS STRING, img AS LONG)
    DIM x AS LONG, y AS LONG, h AS _INTEGER64, c AS _UNSIGNED LONG, lit AS LONG
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        FOR x = 0 TO _WIDTH(img) - 1
            c = POINT(x, y)
            h = (h * 31 + c) MOD 1000000007
            IF c <> _RGB32(1, 2, 3) THEN lit = lit + 1
        NEXT x
    NEXT y
    _SOURCE _CONSOLE
    PRINT label; ": checksum"; h; "touched"; lit
END SUB
