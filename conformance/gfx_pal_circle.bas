' CIRCLE on palette images: 256 (aspect 1) and 13 (the mode's default aspect), arcs, radius lines, an explicit aspect, STEP, default colour, colours masked to a byte, clipping
$CONSOLE:ONLY
DIM SHARED img AS LONG, k AS INTEGER, m AS LONG

SUB Dump (title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, sum AS LONG
    _SOURCE img
    sum = 0
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            IF POINT(x, y) = 0 THEN s = s + "." ELSE s = s + CHR$(48 + POINT(x, y) MOD 75)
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
    img = _NEWIMAGE(40, 24, m)
    _DEST img
    CIRCLE (20, 12), 10, 1
    _DEST _CONSOLE
    Dump "circle"
    _DEST img
    CLS
    CIRCLE (20, 12), 8, 2, , , 0.5
    CIRCLE (20, 12), 8, 3, , , 2
    _DEST _CONSOLE
    Dump "aspect"
    _DEST img
    CLS
    CIRCLE (20, 12), 10, 4, 0, 3.14159
    CIRCLE (20, 12), 6, 5, -0.5, -2.5
    CIRCLE (20, 12), 8, 6, 4, 1
    _DEST _CONSOLE
    Dump "arcs"
    _DEST img
    CLS
    COLOR 7
    CIRCLE (10, 10), 5
    CIRCLE STEP(15, 0), 5
    CIRCLE STEP(0, 0), 3, 300
    CIRCLE (30, 20), 4, 511
    CIRCLE (5, 20), 3, 257
    _DEST _CONSOLE
    Dump "default"
    _DEST img
    CLS
    CIRCLE (0, 0), 8, 8
    CIRCLE (39, 23), 8, 9
    CIRCLE (20, -4), 6, 10
    CIRCLE (60, 12), 10, 11
    CIRCLE (20, 12), 0, 12
    CIRCLE (30, 12), 1, 13
    _DEST _CONSOLE
    Dump "clip"
    _FREEIMAGE img
NEXT k
PRINT "done"
SYSTEM
