' DRAW P (fill colour, border colour): flood fill from the current point, the fill colour then drawing the following lines, spaces allowed, a border equal to the fill, a start point off the image, the cursor after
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
SUB Fresh
    img = _NEWIMAGE(22, 12, 32)
    _DEST img
    CLS , 0
    LINE (2, 2)-(12, 9), white, B
END SUB

Fresh
DRAW "BM6,5 P" + STR$(red) + "," + STR$(white)
DRAW "R2 D1 BM16,2 R3"
_DEST _CONSOLE
Dump "fill"
Fresh
LINE (14, 2)-(19, 9), green, B
DRAW "BM6,5 P" + STR$(blue) + "," + STR$(white)
DRAW "BM16,5 P" + STR$(red) + "," + STR$(green)
_DEST _CONSOLE
Dump "two"
Fresh
DRAW "BM6,5 P" + STR$(red) + "," + STR$(red)
_DEST _CONSOLE
Dump "same"
Fresh
DRAW "BM6,5 P 4294901760 , 4294967295 BD1 R2"
_DEST _CONSOLE
Dump "spaces"
Fresh
DRAW "BM6,5 P" + STR$(red) + "," + STR$(white) + ";BM7,6 D1 R1 P" + STR$(green) + "," + STR$(red) + " BM7,3 R2"
_DEST _CONSOLE
Dump "twice"
Fresh
DRAW "BM-5,5 P" + STR$(red) + "," + STR$(white) + " BM30,5 P" + STR$(red) + "," + STR$(white) + " R1"
PSET STEP(0, 0), green
_DEST _CONSOLE
Dump "off"
Fresh
DRAW "BM6,5 P" + STR$(red) + "," + STR$(white)
PSET (3, 10)
DRAW "BM6,5 P" + STR$(red) + "," + STR$(white) + " BM20,10"
PSET STEP(0, 0), blue
_DEST _CONSOLE
Dump "cursor"
PRINT "done"
SYSTEM
