' DRAW's TA angle, S scale and colour belong to each image: they carry over between DRAW statements, are separate for every image, are copied by _COPYIMAGE, and TA and S are reset by CLS
$CONSOLE:ONLY
DIM SHARED img AS LONG, red AS _UNSIGNED LONG, green AS _UNSIGNED LONG, blue AS _UNSIGNED LONG, white AS _UNSIGNED LONG

SUB Dump (title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, p AS _UNSIGNED LONG, d AS LONG
    d = _DEST
    _DEST _CONSOLE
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
    _DEST d
END SUB

red = _RGB32(255, 0, 0)
green = _RGB32(0, 255, 0)
blue = _RGB32(0, 0, 255)
white = _RGB32(255, 255, 255)
DIM a AS LONG, b AS LONG, c AS LONG
a = _NEWIMAGE(30, 14, 32)
b = _NEWIMAGE(30, 14, 32)
_DEST a
CLS , 0
DRAW "BM3,3 TA90 S8 R3 C" + STR$(red)
DRAW "BM8,12 R3 TA0 R3"
_DEST b
CLS , 0
DRAW "BM3,3 R3"
_DEST a
DRAW "BM18,12 R3"
c = _COPYIMAGE(a)
_DEST c
DRAW "BM3,6 R3"
_DEST a
DRAW "BM9,2 TA45 S12"
CLS , 0
DRAW "BM3,3 R3"
_DEST c
DRAW "BM18,12 R3"
img = a
Dump "a1"
img = c
Dump "c1"
_DEST a
DRAW "TA90 S8 BM3,10"
CLS
DRAW "R3"
_DEST _CONSOLE
img = a
Dump "a"
img = b
Dump "b"
img = c
Dump "c"
PRINT "done"
SYSTEM
