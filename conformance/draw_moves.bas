' DRAW movement commands U D L R E F G H on a 32-bit image: no number moves one pixel, lengths, lower case, spaces, tabs and semicolons between commands, the image edge clipping a line, the graphics cursor left on the last point
$CONSOLE:ONLY
DIM SHARED img AS LONG, red AS _UNSIGNED LONG, green AS _UNSIGNED LONG

SUB Dump (title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, p AS _UNSIGNED LONG
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            p = POINT(x, y)
            IF p = 0 THEN
                s = s + "."
            ELSEIF p = _RGB32(255, 255, 255) THEN
                s = s + "#"
            ELSEIF p = red THEN
                s = s + "r"
            ELSEIF p = green THEN
                s = s + "g"
            ELSE
                s = s + "?"
            END IF
        NEXT x
        PRINT title; y; " "; s
    NEXT y
    _SOURCE _CONSOLE
END SUB

red = _RGB32(255, 0, 0)
green = _RGB32(0, 255, 0)
img = _NEWIMAGE(40, 24, 32)
_DEST img

PSET (3, 3)
DRAW "R5 D5 L5 U5"
PSET STEP(0, 0), red
DRAW "BM12,3"
DRAW "R U2 L"
DRAW "r3d3l3u3"
DRAW "BM22,2; R4; D4; L4; U4"
DRAW "BM30,2" + CHR$(9) + "R2" + CHR$(9) + "D2"
DRAW "BM3,12"
DRAW "E4 F4 G4 H4"
DRAW "BM15,12 E2 F2 G2 H2"
DRAW "BM24,12 e F g H"
DRAW "BM33,16 U9 H3"
DRAW "BM1,22 R100"
DRAW "BM30,20 D9 L100 U30 R100"
DRAW "BM8,19 U0 R0 D0 L0 E0 F0 G0 H0"
PSET STEP(0, 0), green
DRAW "BM36,21 D2 R9"
PSET STEP(0, 0), red
_DEST _CONSOLE
Dump "moves"
PRINT "done"
SYSTEM
