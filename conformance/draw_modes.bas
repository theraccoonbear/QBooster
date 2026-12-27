' DRAW on every image depth: the aspect ratio of each mode (1, 2, 7 to 13) stretches horizontal moves, E F G H and relative M, while 256 and 32 use square pixels
$CONSOLE:ONLY
DIM SHARED img AS LONG

SUB Dump (title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            IF POINT(x, y) = 0 THEN s = s + "." ELSE s = s + "#"
        NEXT x
        PRINT title; y; " "; s
    NEXT y
    _SOURCE _CONSOLE
END SUB

DIM modes(10) AS INTEGER, k AS INTEGER, m AS INTEGER, c AS STRING
modes(0) = 1: modes(1) = 2: modes(2) = 7: modes(3) = 8: modes(4) = 9: modes(5) = 10
modes(6) = 11: modes(7) = 12: modes(8) = 13: modes(9) = 256: modes(10) = 32
FOR k = 0 TO 10
    m = modes(k)
    PRINT "mode"; m
    img = _NEWIMAGE(40, 26, m)
    _DEST img
    IF m = 32 THEN c = "C" + STR$(_RGB32(255, 255, 255)) ELSE c = "C1"
    DRAW c + " BM20,13 U6 D6 L6 R6 E5 F5 G5 H5"
    DRAW "BM3,3 R10 D4 L10 U4"
    DRAW "BM30,3 M+8,+6 M-8,+0 M+0,-6"
    DRAW "BM4,22 TA30 R10 TA0 R2"
    DRAW "BM34,20 A1 R4 E2 D2"
    _DEST _CONSOLE
    Dump "m"
    _FREEIMAGE img
NEXT k
PRINT "done"
SYSTEM
