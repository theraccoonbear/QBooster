' PAINT with translucent colours on 32-bit images: each blending path (alpha 255, 128, 127, other, 0), translucent borders (exact values stop the fill, blended ones do not), and _DONTBLEND writing the colour as is
$CONSOLE:ONLY
DIM SHARED img AS LONG, sm AS LONG
DIM k AS INTEGER, c AS _UNSIGNED LONG
img = _NEWIMAGE(32, 24, 32)
sm = _NEWIMAGE(8, 6, 32)

FOR k = 0 TO 6
    SELECT CASE k
        CASE 0: c = &HFFC08040~&
        CASE 1: c = &H80C08040~&
        CASE 2: c = &H7FC08040~&
        CASE 3: c = &H5AC08040~&
        CASE 4: c = &H01C08040~&
        CASE 5: c = &H00C08040~&
        CASE 6: c = &HC8FF00FF~&
    END SELECT
    Gradient
    _DEST img
    LINE (3, 3)-(28, 20), &HFF00FF00~&, B
    PAINT (10, 10), c, &HFF00FF00~&
    _DEST _CONSOLE
    PRINT "blend "; HEX$(c); Sum$
    Gradient
    _DEST img
    _DONTBLEND
    LINE (3, 3)-(28, 20), &HFF00FF00~&, B
    PAINT (10, 10), c, &HFF00FF00~&
    _BLEND
    _DEST _CONSOLE
    PRINT "dontblend "; HEX$(c); Sum$
NEXT k

PRINT "translucent borders"
Gradient
_DEST img
_DONTBLEND
LINE (3, 3)-(28, 20), &H80FF0000~&, B
_BLEND
PAINT (10, 10), &HFF0000FF~&, &H80FF0000~&
_DEST _CONSOLE
PRINT "exact"; Sum$
Gradient
_DEST img
LINE (3, 3)-(28, 20), &H80FF0000~&, B
PAINT (10, 10), &HFF0000FF~&, &H80FF0000~&
_DEST _CONSOLE
PRINT "blended"; Sum$

PRINT "border omitted"
Gradient
_DEST img
PAINT (10, 10), &H00000000~&
_DEST _CONSOLE
PRINT "alpha 0"; Sum$
Gradient
_DEST img
_DONTBLEND
PAINT (10, 10), &H00000000~&
_BLEND
_DEST _CONSOLE
PRINT "alpha 0 dontblend"; Sum$

PRINT "dumps"
_DEST sm
_DONTBLEND
LINE (0, 0)-(7, 5), &HFF204060~&, BF
LINE (1, 1)-(6, 4), &H00000000~&, B
_BLEND
PAINT (3, 3), &H80FFFFFF~&, &H00000000~&
Dump
_DEST sm
_DONTBLEND
LINE (0, 0)-(7, 5), &H40204060~&, BF
_BLEND
PAINT (0, 0), &H7F808080~&, &HFFFFFFFF~&
Dump
_DEST sm
_DONTBLEND
LINE (0, 0)-(7, 5), &H40204060~&, BF
PAINT (0, 0), &H7F808080~&, &HFFFFFFFF~&
_BLEND
Dump
SYSTEM

SUB Gradient
    DIM x AS INTEGER, y AS INTEGER
    _DEST img
    _DONTBLEND
    FOR y = 0 TO _HEIGHT(img) - 1
        FOR x = 0 TO _WIDTH(img) - 1
            PSET (x, y), _RGBA32(x * 8, y * 10, (x * y) AND 255, 255 - x - y * 3)
        NEXT x
    NEXT y
    _BLEND
END SUB

SUB Dump
    DIM x AS INTEGER, y AS INTEGER, s AS STRING
    _SOURCE sm
    _DEST _CONSOLE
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
