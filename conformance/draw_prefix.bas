' DRAW B (move without drawing) and N (draw and return) prefixes: each applies to the next movement or M command only, setting (not toggling) its state, in any order and spacing, with M, forgotten at the end of the statement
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
PSET (2, 2)
DRAW "B R5 D3"
DRAW "BR4 D3"
DRAW "BD2 R4"
DRAW "BM10,10 R4 BU3 R4 D2"
DRAW "N R6"
PSET STEP(0, 0), blue
DRAW "NU4 R2"
PSET STEP(0, 0), green
DRAW "BM25,3 NR5 ND5 NL5 NU5"
DRAW "NE3 NF3 NG3 NH3"
DRAW "BM4,18 BB R3"
DRAW "NN R3 D3"
DRAW "B N R3"
DRAW "B C" + STR$(red) + " ; R3"
DRAW "BM30,18 B"
DRAW "R3"
DRAW "BM30,20 N"
DRAW "R3"
DRAW "BM3,22 BM8,22 NM12,22 NM+3,+0"
DRAW "BM2,20 B D2 R2 U2"
DRAW "BM34,3 BNR4 NBR4 BNBN D4"
PSET STEP(0, 0), white
_DEST _CONSOLE
Dump "prefix"
PRINT "done"
SYSTEM
