' DRAW M command: absolute and relative (a sign on x makes both relative), spaces around the numbers, lower case, fractions rounded as the line is drawn, off-image targets, the cursor after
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
img = _NEWIMAGE(40, 24, 32)
_DEST img
CLS , 0
PSET (2, 2), white
DRAW "M10,2"
DRAW "M10,8"
DRAW "M 14 , 4"
DRAW "m22,10"
DRAW "BM30,2"
DRAW "M+4,+4"
DRAW "M-2,+6"
DRAW "M+0,-3"
DRAW "M-4, 0"
DRAW "C" + STR$(red) + "BM2,12"
DRAW "M+8,+0 M+0,+6 M-8,+0 M+0,-6"
DRAW "C" + STR$(green)
DRAW "BM14,12 M+3.5,+3.5 M+0.5,-0.5 M-1.5,-1.5"
DRAW "C" + STR$(blue) + "BM22,12M+5,+5M+-1,+-1"
DRAW "BM30,14 M35,14 M 35 , 20"
DRAW "BM1,23 M-3,-3"
DRAW "BM39,23 M+3,+3 M+0,-100"
DRAW "BM20,20 M0,0"
PSET STEP(0, 0), white
_DEST _CONSOLE
Dump "m"
PRINT "done"
SYSTEM
