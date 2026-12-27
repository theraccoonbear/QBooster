' CLS and COLOR on palette images: the background colour of CLS, the stored background colour, methods 0 and 1, errors for colours past 255 and for a border argument, the graphics cursor after CLS, COLOR argument forms
$CONSOLE:ONLY
DIM SHARED img AS LONG, k AS INTEGER, m AS LONG

SUB Summ (title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, sum AS LONG, lo AS LONG, hi AS LONG
    _SOURCE img
    sum = 0: lo = 999: hi = -1
    FOR y = 0 TO _HEIGHT(img) - 1
        FOR x = 0 TO _WIDTH(img) - 1
            sum = (sum * 31 + POINT(x, y)) AND &HFFFFFF
            IF POINT(x, y) < lo THEN lo = POINT(x, y)
            IF POINT(x, y) > hi THEN hi = POINT(x, y)
        NEXT x
    NEXT y
    PRINT title; " sum"; sum; "range"; lo; hi; "colours"; _DEFAULTCOLOR(img); _BACKGROUNDCOLOR(img)
    _SOURCE _CONSOLE
END SUB

SUB Cols (title AS STRING)
    DIM d AS LONG
    d = _DEST
    _DEST _CONSOLE
    PRINT title; _DEFAULTCOLOR(d); _BACKGROUNDCOLOR(d)
    _DEST d
END SUB

DIM saved AS LONG
ON ERROR GOTO handler

FOR k = 0 TO 1
    IF k = 0 THEN m = 256 ELSE m = 13
    PRINT "mode"; m
    img = _NEWIMAGE(16, 8, m)
    _DEST img
    LINE (0, 0)-(15, 7), 9, BF
    CLS
    _DEST _CONSOLE
    Summ "cls"
    _DEST img
    CLS , 5
    _DEST _CONSOLE
    Summ "cls 5"
    _DEST img
    CLS 0
    _DEST _CONSOLE
    Summ "cls 0"
    _DEST img
    LINE (0, 0)-(15, 7), 9, BF
    CLS 1, 6
    _DEST _CONSOLE
    Summ "cls 1,6"
    _DEST img
    LINE (0, 0)-(15, 7), 9, BF
    CLS , 255
    _DEST _CONSOLE
    Summ "cls 255"
    _DEST img
    LINE (0, 0)-(15, 7), 9, BF
    CLS , 256
    CLS , -1
    CLS 3
    _DEST _CONSOLE
    Summ "cls errors"
    _DEST img
    PSET (3, 3), 1
    PSET STEP(2, 2), 1
    CLS
    PSET STEP(0, 0), 4
    _DEST _CONSOLE
    _SOURCE img
    PRINT "cursor after cls"; POINT(8, 4); POINT(0, 0); POINT(3, 3); POINT(5, 5)
    _SOURCE _CONSOLE
    _DEST img
    COLOR 5
    Cols "color 5"
    COLOR , 6
    Cols "color ,6"
    COLOR 7, 8
    Cols "color 7,8"
    COLOR 255, 255
    Cols "color 255"
    COLOR 256
    COLOR , 256
    COLOR -1
    COLOR 1, 2, 3
    COLOR 1, , 3
    COLOR
    Cols "unchanged"
    CLS
    _DEST _CONSOLE
    Summ "cls uses background"
    _FREEIMAGE img
NEXT k
PRINT "done"
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR
_DEST saved
RESUME NEXT
