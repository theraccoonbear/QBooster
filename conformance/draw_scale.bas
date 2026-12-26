' DRAW S (scale: 4 is one pixel per unit; zero, fractions and spaces allowed) on U D L R E F G H and relative M, combined with TA, kept for the next DRAW statement
$CONSOLE:ONLY
DIM SHARED img AS LONG, red AS _UNSIGNED LONG, green AS _UNSIGNED LONG, blue AS _UNSIGNED LONG, white AS _UNSIGNED LONG

SUB Dump (title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, p AS _UNSIGNED LONG
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            p = POINT(x, y)
            IF p = 0 THEN
                s = s + "."
            ELSEIF p = white THEN
                s = s + "#"
            ELSEIF p = red THEN
                s = s + "r"
            ELSEIF p = green THEN
                s = s + "g"
            ELSEIF p = blue THEN
                s = s + "b"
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
blue = _RGB32(0, 0, 255)
white = _RGB32(255, 255, 255)
img = _NEWIMAGE(48, 36, 32)
_DEST img
CLS , 0
PSET (3, 3)
DRAW "S4 R4 D4"
DRAW "S8 R2 D2"
DRAW "S2 R8 D8"
DRAW "BM3,20 S1 R16 S16 R1 S0 R5 D5"
DRAW "BM20,3 S12 R1 D1 L1 U1"
DRAW "BM30,6 S6 E2 F2 G2 H2"
DRAW "BM30,16 S 8 M+2,+3 M+-1,+3"
DRAW "BM3,26 S5 R3 S3 R3"
DRAW "BM3,30 S.5 R10"
DRAW "BM3,32 S 2.5 R4"
PSET STEP(0, 0), red
DRAW "BM30,28 TA45 S8 R3 D3"
DRAW "BM40,30 S4 R1"
DRAW "R1"
PSET STEP(0, 0), white
_DEST _CONSOLE
Dump "scale"
PRINT "done"
SYSTEM
