' PSET, LINE, CIRCLE, PAINT and CLS on the legacy palette modes 1, 2, 7 to 12: colours masked to the mode's bit depth, the default circle aspect of each mode, colour and tile PAINT (the 1, 2 and 4 bits per pixel tiles), a box fill
$CONSOLE:ONLY
DIM SHARED img AS LONG, k AS INTEGER, m AS INTEGER, t AS STRING, saved AS LONG
DIM modes(7) AS INTEGER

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

ON ERROR GOTO handler
modes(0) = 1: modes(1) = 2: modes(2) = 7: modes(3) = 8: modes(4) = 9: modes(5) = 10: modes(6) = 11: modes(7) = 12
FOR k = 0 TO 7
    m = modes(k)
    PRINT "mode"; m
    img = _NEWIMAGE(36, 14, m)
    _DEST img
    PSET (0, 0), 1: PSET (1, 0), 2: PSET (2, 0), 3: PSET (3, 0), 4: PSET (4, 0), 7: PSET (5, 0), 8: PSET (6, 0), 15: PSET (7, 0), 16: PSET (8, 0), 255: PSET (9, 0), -1
    PSET (0, 1)
    LINE (0, 2)-(35, 2), 5
    LINE (2, 4)-(10, 8), 6, B
    LINE (12, 4)-(20, 8), 3, BF
    LINE (22, 4)-(30, 8), 15, BF
    CIRCLE (18, 7), 6, 7
    _DEST _CONSOLE
    Dump "draw"
    _DEST img
    CLS
    CIRCLE (18, 7), 10, 3
    CIRCLE (18, 7), 4, 1, , , 0.5
    _DEST _CONSOLE
    Dump "circle"
    _DEST img
    CLS
    LINE (2, 2)-(16, 10), 1, B
    LINE (22, 3)-(22, 12), 1
    PAINT (5, 5), 3, 1
    PAINT (30, 8), 2
    _DEST _CONSOLE
    Dump "paint"
    _DEST img
    CLS
    LINE (2, 2)-(16, 10), 1, B
    IF m = 1 THEN t = CHR$(&H1B) + CHR$(&HE4) + CHR$(&H39)
    IF m = 2 THEN t = CHR$(&HAA) + CHR$(&H55) + CHR$(&HF0)
    IF m <> 1 AND m <> 2 THEN t = CHR$(&HF0) + CHR$(&H0F) + CHR$(&H33) + CHR$(&HCC) + CHR$(&HAA) + CHR$(&H55) + CHR$(&HFF) + CHR$(&H00)
    PAINT (5, 5), t, 1
    PAINT (25, 8), t
    _DEST _CONSOLE
    Dump "tile"
    _DEST img
    CLS
    PAINT (5, 5), t, 255
    CLS , 1
    CLS , 16
    _DEST _CONSOLE
    Dump "cls"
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
