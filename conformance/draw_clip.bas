' DRAW lines running off the image on any side are clipped, huge distances and coordinates wrap to 32-bit pixel coordinates as libqb does, fractions round to the nearest pixel (ties to even)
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
img = _NEWIMAGE(32, 20, 32)
_DEST img
CLS , 0
DRAW "BM-10,5 R30"
DRAW "BM-5,-5 R20 D20"
DRAW "BM40,2 L20"
DRAW "BM16,-8 D40"
DRAW "BM-20,10 E25"
DRAW "BM50,30 H40"
DRAW "BM2,2 R3000000000"
DRAW "BM2,4 R5000000000"
DRAW "BM2,6 L3000000000"
DRAW "BM2,8 S1000 R1 D1"
DRAW "BM4,10 M+100000,+3"
DRAW "BM1,1 M2147483647,3"
DRAW "BM1,12 M-5,12 M40,14"
DRAW "S4 BM3,15 R.5 R.5 R.5 R.5 R.5 R.5"
PSET STEP(0, 0), green
DRAW "BM3,17 R1.5 BR1.5 R1.5 BR2.5 R0.5"
DRAW "BM10,18 R2.4999 R2.5001"
PSET STEP(0, 0), blue
_DEST _CONSOLE
Dump "clip"
PRINT "done"
SYSTEM
