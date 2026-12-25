' DRAW A (quarter turns) and TA (any angle, not relative to the previous one, spaces and signs allowed) rotating U D L R E F G H; relative M follows the rotation; the angle stays for the next DRAW statement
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
DIM k AS INTEGER
img = _NEWIMAGE(48, 36, 32)
_DEST img
CLS , 0
PSET (6, 6)
DRAW "A0 R5 E3 F3 L2"
DRAW "BM6,14 A1 R5 E3 F3 L2"
DRAW "BM6,22 A2 R5 E3 F3 L2"
DRAW "BM6,30 A3 R5 E3 F3 L2"
PSET STEP(0, 0), red
DRAW "BM20,6 TA0 R5 D5"
DRAW "BM20,16 TA90 R5 D5"
DRAW "BM20,26 TA180 R5 D5"
DRAW "BM30,28 TA270 R5 D5"
DRAW "BM40,6 TA45 R6"
DRAW "BM40,14 TA-45 R6"
DRAW "BM40,22 TA30 U6 TA60 U6"
DRAW "BM34,12 TA360 R3 TA450 R3"
DRAW "BM44,34 TA 90 R3 TA -90 R3"
DRAW "BM10,34 TA10.5 R5"
DRAW "BM30,34 TA 1e1"
PSET STEP(0, 0), white
_DEST _CONSOLE
Dump "angle"
PRINT "done"
SYSTEM
