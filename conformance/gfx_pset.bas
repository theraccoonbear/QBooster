' PSET and POINT on 32-bit images: alpha blending (0, 1, 127, 128, 200, 255), _DONTBLEND, coordinate rounding, out-of-range POINT, default colour, STEP, blend arithmetic checksums
$CONSOLE:ONLY
DIM img AS LONG, big AS LONG, i AS INTEGER, j AS INTEGER, x AS LONG, y AS LONG, a AS LONG
DIM d(3) AS _UNSIGNED LONG, al(5) AS LONG, c AS _UNSIGNED LONG, s AS STRING
DIM h AS _INTEGER64, p AS DOUBLE
d(0) = 0: d(1) = &HFF102030~&: d(2) = &H80FFFFFF~&: d(3) = &H01ABCDEF~&
al(0) = 0: al(1) = 1: al(2) = 127: al(3) = 128: al(4) = 200: al(5) = 255

img = _NEWIMAGE(8, 2, 32)
PRINT "blend: rows are destinations, columns alpha 0 1 127 128 200 255"
FOR j = 0 TO 1
    FOR i = 0 TO 3
        _DEST img
        _DONTBLEND
        FOR x = 0 TO 5: PSET (x, 0), d(i): NEXT x
        IF j = 0 THEN _BLEND
        FOR x = 0 TO 5: PSET (x, 0), _RGBA32(200, 100, 7, al(x)): NEXT x
        _SOURCE img
        s = ""
        FOR x = 0 TO 5: s = s + HEX$(POINT(x, 0)) + " ": NEXT x
        _DEST _CONSOLE
        PRINT s
    NEXT i
    IF j = 0 THEN PRINT "dontblend: the same"
NEXT j

PRINT "coordinates"
_DEST img: _BLEND
LINE (0, 0)-(7, 1), 0, BF
PSET (2.5, 0), &HFF000001~&: PSET (3.5, 0), &HFF000002~&: PSET (-0.5, 1), &HFF000003~&: PSET (-0.6, 1), &HFF000004~&
PSET (7.4, 1.5), &HFF000005~&: PSET (8, 0), &HFF000006~&: PSET (0, -1), &HFF000007~&: PSET (5.5, 0.5), &HFF000008~&
_SOURCE img
_DEST _CONSOLE
s = ""
FOR y = 0 TO 1: FOR x = 0 TO 7: s = s + HEX$(POINT(x, y)) + " ": NEXT x: NEXT y
PRINT s
PRINT POINT(-1, 0); POINT(8, 0); POINT(0, 2); POINT(0, -1); POINT(7.5, 0); POINT(6.5, 0); POINT(-0.5, 0); POINT(2.5, 0)
p = POINT(1000000, 0): c = POINT(-1, -1)
PRINT p; c

PRINT "default colour and STEP"
_DEST img
LINE (0, 0)-(7, 1), 0, BF
PSET (0, 0)
COLOR &H80402010~&
PSET (1, 0)
COLOR &HFF112233~&
PSET (2, 0)
PSET STEP(1, 1), &HFFABCDEF~&
PSET STEP(1, -1)
PSET STEP(0.5, 0.5), &HFF000009~&
_DEST _CONSOLE
s = ""
FOR y = 0 TO 1: FOR x = 0 TO 7: s = s + HEX$(POINT(x, y)) + " ": NEXT x: NEXT y
PRINT s

PRINT "checksums: every source alpha over source channel 0-255 and 32 destination values"
big = _NEWIMAGE(256, 32, 32)
_SOURCE big
FOR a = 0 TO 255
    _DEST big
    _DONTBLEND
    FOR y = 0 TO 31
        FOR x = 0 TO 255
            PSET (x, y), _RGBA32(y * 8 + 7 * (y AND 1), 255 - y * 8, (x + y * 8) AND 255, y * 8 + 3)
        NEXT x
    NEXT y
    _BLEND
    FOR y = 0 TO 31
        FOR x = 0 TO 255
            PSET (x, y), _RGBA32(x, x XOR 85, 255 - x, a)
        NEXT x
    NEXT y
    h = 0
    FOR y = 0 TO 31
        FOR x = 0 TO 255
            c = POINT(x, y)
            h = (h * 31 + c) AND &HFFFFFFFF&&
        NEXT x
    NEXT y
    _DEST _CONSOLE
    PRINT a; HEX$(h)
NEXT a
_FREEIMAGE big

PRINT "checksum: every source alpha over every destination alpha"
big = _NEWIMAGE(256, 256, 32)
_SOURCE big
_DEST big
_DONTBLEND
FOR y = 0 TO 255: FOR x = 0 TO 255: PSET (x, y), _RGBA32(90, 180, 45, y): NEXT x: NEXT y
_BLEND
FOR y = 0 TO 255: FOR x = 0 TO 255: PSET (x, y), _RGBA32(200, 10, 130, x): NEXT x: NEXT y
_DEST _CONSOLE
FOR y = 0 TO 255
    h = 0
    FOR x = 0 TO 255
        c = POINT(x, y)
        h = (h * 31 + c) AND &HFFFFFFFF&&
    NEXT x
    IF (y AND 15) = 0 OR y = 255 THEN PRINT y; HEX$(h); " "; HEX$(POINT(0, y)); " "; HEX$(POINT(127, y)); " "; HEX$(POINT(128, y)); " "; HEX$(POINT(255, y)) ELSE PRINT y; HEX$(h)
NEXT y
SYSTEM
