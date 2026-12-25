' LINE on palette images (256 and 13): lines, boxes and filled boxes, STEP forms, styles, default colour, colours masked to a byte, clipping at the image edges
$CONSOLE:ONLY
DIM SHARED img AS LONG, k AS INTEGER, m AS LONG

SUB Dump (title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, sum AS LONG
    _SOURCE img
    sum = 0
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            s = s + CHR$(48 + POINT(x, y) MOD 75)
            sum = (sum * 31 + POINT(x, y)) AND &HFFFFFF
        NEXT x
        PRINT title; y; " "; s
    NEXT y
    PRINT title; " sum"; sum
    _SOURCE _CONSOLE
END SUB

FOR k = 0 TO 1
    IF k = 0 THEN m = 256 ELSE m = 13
    PRINT "mode"; m
    img = _NEWIMAGE(24, 12, m)
    _DEST img
    LINE (0, 0)-(23, 11), 1
    LINE (23, 0)-(0, 11), 2
    LINE (2, 5)-(20, 5), 3
    LINE (12, 0)-(12, 11), 4
    _DEST _CONSOLE
    Dump "lines"
    _DEST img
    CLS
    LINE (2, 2)-(10, 8), 5, B
    LINE (14, 2)-(22, 8), 6, BF
    LINE (20, 10)-(16, 6), 7, B
    LINE (3, 3)-(9, 7), 8, BF
    _DEST _CONSOLE
    Dump "boxes"
    _DEST img
    CLS
    COLOR 9
    LINE (0, 0)-(23, 0)
    LINE -(23, 11)
    LINE -STEP(-23, 0), 10
    LINE STEP(0, -3)-STEP(5, 2)
    LINE (10, 3)-(14, 7), , B
    LINE (16, 3)-(20, 7), , BF
    _DEST _CONSOLE
    Dump "default"
    _DEST img
    CLS
    LINE (0, 1)-(23, 1), 11, , &HF0F0
    LINE (0, 3)-(23, 3), 12, , &HAAAA
    LINE (0, 5)-(23, 5), 13, , &H1
    LINE (0, 7)-(23, 7), 14, , &HFFFF
    LINE (0, 9)-(23, 9), 15, , &H0
    LINE (23, 11)-(0, 11), 16, , &H8001
    LINE (2, 0)-(10, 8), 17, B, &HCCCC
    _DEST _CONSOLE
    Dump "style"
    _DEST img
    CLS
    LINE (-5, -5)-(30, 20), 18
    LINE (-5, 6)-(30, 6), 19
    LINE (5, -5)-(5, 30), 20
    LINE (-10, -10)-(-1, -1), 21
    LINE (-3, 4)-(40, 4), 22, , &HF0F0
    LINE (-3, 8)-(3, 14), 23, B
    LINE (20, 9)-(30, 14), 24, BF
    LINE (-4, -4)-(2, 2), 25, BF
    _DEST _CONSOLE
    Dump "clip"
    _DEST img
    CLS
    LINE (0, 0)-(5, 0), 256
    LINE (0, 1)-(5, 1), 257
    LINE (0, 2)-(5, 2), -1
    LINE (0, 3)-(5, 3), 300, B
    LINE (0, 5)-(5, 8), 511, BF
    _DEST _CONSOLE
    Dump "mask"
    _FREEIMAGE img
NEXT k
PRINT "done"
SYSTEM
