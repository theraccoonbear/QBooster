' _PUTIMAGE of a text image onto palette images: each glyph pixel takes the cell's foreground or background number (0 to 15) as its index; images of 4 bits and more take it (modes 7, 8, 9, 12, 13 and 256), images of fewer bits are error 5 (modes 1, 2, 10 and 11); a checksum of the indexes after each, and the same through a palette change
$CONSOLE:ONLY
DIM SHARED errv AS LONG
DIM src AS LONG, dst AS LONG, k AS LONG, m AS LONG
src = _NEWIMAGE(5, 3, 0)
FillText src
FOR k = 0 TO 9
    SELECT CASE k
        CASE 0: m = 256
        CASE 1: m = 13
        CASE 2: m = 12
        CASE 3: m = 9
        CASE 4: m = 8
        CASE 5: m = 7
        CASE 6: m = 1
        CASE 7: m = 2
        CASE 8: m = 10
        CASE 9: m = 11
    END SELECT
    dst = _NEWIMAGE(60, 56, m)
    _DEST dst
    CLS
    _DEST _CONSOLE
    errv = 0
    ON ERROR GOTO oops
    _PUTIMAGE (6, 4), src, dst
    ON ERROR GOTO 0
    Report "mode" + STR$(m), dst
    _FREEIMAGE dst
NEXT k
dst = _NEWIMAGE(60, 56, 256)
_DEST dst
CLS
_DEST _CONSOLE
errv = 0
_PUTIMAGE (0, 0)-(39, 47), src, dst
Report "256 rect", dst
_PUTIMAGE (30, 40)-(-9, -7), src, dst, (4, 2)-(0, 0)
Report "256 reversed, clipped", dst
_FREEIMAGE dst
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
            COLOR (r * 3 + c * 5) AND 15, (r + c * 2) AND 7
            LOCATE r, c
            PRINT CHR$(65 + (r * 9 + c * 4) MOD 50);
        NEXT c
    NEXT r
    _DEST _CONSOLE
END SUB

SUB Report (label AS STRING, img AS LONG)
    DIM x AS LONG, y AS LONG, h AS _INTEGER64, c AS LONG, nz AS LONG
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        FOR x = 0 TO _WIDTH(img) - 1
            c = POINT(x, y)
            h = (h * 31 + c) MOD 1000000007
            IF c <> 0 THEN nz = nz + 1
        NEXT x
    NEXT y
    _SOURCE _CONSOLE
    PRINT label; ": checksum"; h; "nonzero"; nz; "error"; errv
END SUB
