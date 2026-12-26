' DRAW C sets the colour (spaces and a sign allowed, a negative number is its 32-bit pattern) and keeps it for the next DRAW; PSET, LINE, CIRCLE and PAINT with a colour set the colour DRAW starts with; a PSET without a colour does not use it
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
DIM c AS _UNSIGNED LONG
img = _NEWIMAGE(40, 24, 32)
_DEST img
CLS , 0
PSET (2, 2), green
DRAW "R4"
DRAW "BD2 R4"
LINE (2, 8)-(8, 8), red
DRAW "BD2 R4"
CIRCLE (20, 6), 3, blue
DRAW "BM14,14 R4"
LINE (12, 12)-(18, 16), white, B
PAINT (13, 13), red, white
DRAW "BM14,14 R2"
DRAW "BM30,2 R4"
DRAW "C" + STR$(blue) + " BM10,2 R4 BD2 R4"
DRAW "BD2 R4"
DRAW "C" + STR$(red) + "BD2 R4 C" + STR$(green) + " BD2 R4"
DRAW "BM2,18 C" + STR$(&HFF123456~&) + " R4"
DRAW "BM2,20 C 4294967295 R4"
DRAW "BM12,20 C-1 R4"
DRAW "BM22,20 C0 R4"
DRAW "BM22,22 C" + STR$(&H80FF0000~&) + " R6"
DRAW "BM30,16 C" + STR$(white) + ";R2;D2;L2;U2"
PSET (35, 22)
PSET STEP(2, 0), red
DRAW "BM2,16 R3"
_DEST _CONSOLE
Dump "color"
PRINT "done"
SYSTEM
