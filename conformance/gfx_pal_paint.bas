' PAINT on palette images: a colour fill to a border, to its own colour, with the default colour, on an already painted pixel, outside the image, STEP, colours masked to a byte; tile patterns (the 8-bit tile of mode 13, the 4-plane tile of 256) with and without a border colour
$CONSOLE:ONLY
DIM SHARED img AS LONG, k AS INTEGER, m AS LONG, t AS STRING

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

SUB Frame
    CLS
    LINE (2, 2)-(20, 12), 5, B
    LINE (6, 6)-(10, 9), 6, B
    LINE (14, 4)-(14, 10), 5
    CIRCLE (26, 16), 5, 7
END SUB

DIM saved AS LONG
ON ERROR GOTO handler

FOR k = 0 TO 1
    IF k = 0 THEN m = 256 ELSE m = 13
    PRINT "mode"; m
    img = _NEWIMAGE(30, 20, m)
    _DEST img
    Frame
    PAINT (4, 4), 1, 5
    PAINT (8, 7), 2, 6
    PAINT (17, 8), 3, 5
    PAINT (26, 16), 4, 7
    _DEST _CONSOLE
    Dump "border"
    _DEST img
    Frame
    PAINT (0, 0), 8
    PAINT (3, 3), 9
    PAINT (8, 7), 10
    _DEST _CONSOLE
    Dump "own colour"
    _DEST img
    Frame
    COLOR 11
    PAINT (3, 3)
    PAINT (8, 7), , 6
    PAINT (3, 3), 12, 12
    _DEST _CONSOLE
    Dump "default"
    _DEST img
    Frame
    PAINT (5, 2), 13, 5
    PAINT (50, 50), 14, 5
    PAINT (-1, 3), 15, 5
    PAINT STEP(3, 3), 16, 5
    PAINT STEP(-1, 0), 17, 6
    PAINT (3, 3), 300, 5
    PAINT (8, 7), 511, 6
    _DEST _CONSOLE
    Dump "forms"
    _DEST img
    Frame
    PAINT (4, 4), 18, 5, "x"
    _DEST _CONSOLE
    _FREEIMAGE img
NEXT k

PRINT "tiles"
FOR k = 0 TO 1
    IF k = 0 THEN m = 256 ELSE m = 13
    PRINT "mode"; m
    img = _NEWIMAGE(30, 20, m)
    IF m = 13 THEN t = CHR$(1) + CHR$(2) + CHR$(3) ELSE t = CHR$(&HF0) + CHR$(&H0F) + CHR$(&H33) + CHR$(&HCC) + CHR$(&HAA) + CHR$(&H55) + CHR$(&HFF) + CHR$(&H00)
    _DEST img
    Frame
    PAINT (4, 4), t, 5
    PAINT (8, 7), t
    PAINT (26, 16), t, 7
    _DEST _CONSOLE
    Dump "tile"
    _DEST img
    Frame
    LINE (0, 0)-(29, 19), 3, BF
    LINE (2, 2)-(20, 12), 0, BF
    PAINT (4, 4), t
    PAINT (4, 4), t, 3
    _DEST _CONSOLE
    Dump "tile no border"
    _DEST img
    CLS
    PAINT (4, 4), t, 300
    PAINT (4, 4), "", 1
    _DEST _CONSOLE
    Dump "tile mask"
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
