' PAINT with a tile pattern string on 32-bit images: libqb fills the image's pixel bytes as if they were one byte per pixel, with 4-plane tiles of 8 pixels by ceil(len/4) rows; border given (a byte value) or not (the start byte), pattern lengths 1 to 33, STEP and the graphics cursor
$CONSOLE:ONLY
DIM SHARED img AS LONG, sm AS LONG
DIM k AS INTEGER, p AS STRING, n AS INTEGER
img = _NEWIMAGE(32, 24, 32)
sm = _NEWIMAGE(8, 6, 32)

Prep
PAINT (3, 3), CHR$(&HAA) + CHR$(&H55)
Dump "two bytes, no border"
Prep
PAINT (3, 3), CHR$(1) + CHR$(2) + CHR$(3) + CHR$(4) + CHR$(5), &HFF00FF00~&
Dump "five bytes, border that no byte matches"
Prep
PAINT (3, 3), CHR$(255) + CHR$(0) + CHR$(255) + CHR$(0), 0
Dump "border 0"
Prep
PAINT (5, 2), CHR$(&H81), 255
Dump "border 255"
Prep
PAINT (0, 0), CHR$(&H0F) + CHR$(&HF0) + CHR$(&H3C) + CHR$(&HC3) + CHR$(&H18) + CHR$(&H24) + CHR$(&H42) + CHR$(&H99)
Dump "eight bytes from a 0 byte"
Prep
PAINT (2, 0), CHR$(&H12) + CHR$(&H34) + CHR$(&H56), 0
Dump "start on the border byte"
Prep
PSET (2, 1), &HFF000000~&
PAINT STEP(2, 2), "Q", 64
PSET STEP(0, 0), &HFFFFFFFF~&
Dump "STEP and the cursor"

_DEST _CONSOLE
PRINT "lengths"
FOR n = 1 TO 33
    p = ""
    FOR k = 1 TO n
        p = p + CHR$((k * 37 + n * 11) AND 255)
    NEXT k
    Fill
    _DEST img
    PAINT ((n * 7) MOD 32, (n * 5) MOD 24), p
    _DEST _CONSOLE
    PRINT n; Sum$
    Fill
    _DEST img
    PAINT ((n * 3) MOD 32, (n * 11) MOD 24), p, n * 7
    _DEST _CONSOLE
    PRINT n; Sum$
NEXT n
SYSTEM

SUB Prep
    _DEST sm
    _DONTBLEND
    LINE (0, 0)-(7, 5), &HFF000000~&, BF
    LINE (1, 1)-(6, 4), &HFF00FF00~&, B
    PSET (6, 0), &H00000000~&
    PSET (7, 0), &H12345678~&
    _BLEND
END SUB

SUB Fill
    DIM x AS INTEGER, y AS INTEGER
    _DEST img
    _DONTBLEND
    FOR y = 0 TO _HEIGHT(img) - 1
        FOR x = 0 TO _WIDTH(img) - 1
            PSET (x, y), _RGBA32((x * 9) AND 255, (y * 7) AND 252, ((x + y) * 5) AND 224, (x * y) AND 7)
        NEXT x
    NEXT y
    _BLEND
END SUB

SUB Dump (title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING
    _SOURCE sm
    _DEST _CONSOLE
    PRINT title
    FOR y = 0 TO _HEIGHT(sm) - 1
        s = ""
        FOR x = 0 TO _WIDTH(sm) - 1
            s = s + " " + HEX$(POINT(x, y))
        NEXT x
        PRINT s
    NEXT y
END SUB

FUNCTION Sum$
    DIM x AS INTEGER, y AS INTEGER, h AS LONG, c AS _UNSIGNED LONG
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        FOR x = 0 TO _WIDTH(img) - 1
            c = POINT(x, y)
            h = (h * 33 + x * 64 + y + _BLUE32(c) * 7 + _GREEN32(c) * 3 + _RED32(c) + _ALPHA32(c) * 5) MOD 1000003
        NEXT x
    NEXT y
    Sum$ = STR$(h)
END FUNCTION
