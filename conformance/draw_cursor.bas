' DRAW starts at the graphics cursor and leaves it on the last point (not moved by N, moved without a line by B, fractions kept), so PSET, LINE and CIRCLE with STEP continue from it and set the point it starts from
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
img = _NEWIMAGE(40, 28, 32)
_DEST img
CLS , 0
DRAW "R2"
PSET STEP(0, 0), red
PSET (4, 4), white
DRAW "R3 D3"
PSET STEP(0, 0), red
PSET STEP(2, 0), green
DRAW "R2"
LINE (20, 3)-(24, 3), white
DRAW "D3"
LINE -STEP(0, 3), blue
LINE STEP(2, 0)-STEP(2, 0), red
CIRCLE (10, 20), 3, white
DRAW "R4"
CIRCLE STEP(4, 0), 2, green
DRAW "BM30,20 NR4 ND4"
PSET STEP(0, 0), blue
DRAW "BM30,25 S2 R1 R1 R1 R1 R1 R1"
PSET STEP(0, 0), red
DRAW "BM5,24 S1 R1 R1 R1 R1 R1 R1 R1 R1"
PSET STEP(0, 0), green
DRAW "BM33,10 S6 R1 D1"
PSET STEP(0, 0), blue
DRAW "BM20,12 S2 R1 D1 R1 D1 R1 D1"
PSET STEP(0, 0), white
LINE STEP(0, 0)-STEP(3, 0), red
_DEST _CONSOLE
Dump "cur"
PRINT "done"
SYSTEM
