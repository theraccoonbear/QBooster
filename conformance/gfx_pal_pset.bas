' PSET and POINT on palette images (256 and 13): colours masked to a byte, default colour, STEP, coordinate rounding, off-image points, POINT of out-of-range coordinates
$CONSOLE:ONLY
DIM SHARED img AS LONG, k AS INTEGER, m AS LONG

SUB Dump (title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        s = ""
        FOR x = 0 TO _WIDTH(img) - 1
            s = s + " " + HEX$(POINT(x, y))
        NEXT x
        PRINT title; y; s
    NEXT y
    _SOURCE _CONSOLE
END SUB

FOR k = 0 TO 1
    IF k = 0 THEN m = 256 ELSE m = 13
    PRINT "mode"; m
    img = _NEWIMAGE(8, 3, m)
    _DEST img
    PSET (0, 0), 1: PSET (1, 0), 15: PSET (2, 0), 255: PSET (3, 0), 256: PSET (4, 0), 257: PSET (5, 0), 511
    PSET (6, 0), -1: PSET (7, 0), &H12345678
    PSET (0, 1)
    COLOR 7
    PSET (1, 1)
    PSET (2.5, 1), 20: PSET (3.5, 1), 21: PSET (4.4, 1), 22: PSET (5.6, 1), 23
    PSET (-0.5, 2), 30: PSET (-0.6, 2), 31: PSET (7.4, 2), 32: PSET (7.5, 2), 33: PSET (8, 2), 34
    PSET (0, -1), 35: PSET (0, 3), 36
    _DEST _CONSOLE
    Dump "row"
    _DEST img
    PSET (1, 1), 40
    PSET STEP(1, 1), 41
    PSET STEP(2, -1), 42
    PSET STEP(-0.5, 0.5), 43
    PSET STEP(0, 0)
    _DEST _CONSOLE
    Dump "step"
    _SOURCE img
    PRINT "off"; POINT(-1, 0); POINT(8, 0); POINT(0, 3); POINT(0, -1); POINT(7.5, 0); POINT(6.5, 0); POINT(-0.5, 0); POINT(1000000, 0)
    _SOURCE _CONSOLE
    _FREEIMAGE img
NEXT k
PRINT "done"
SYSTEM
