' CIRCLE STEP on 32-bit images: the centre relative to the graphics cursor (after PSET, LINE, CIRCLE and PAINT), chained, fractional, off the image, with arcs and aspect, and the cursor after an error
$CONSOLE:ONLY
DIM SHARED img AS LONG
DIM hd AS LONG, k AS INTEGER, dx AS SINGLE, dy AS DOUBLE
img = _NEWIMAGE(48, 48, 32)

ON ERROR GOTO handler

Wipe img, &HFF000000~&
_DEST img
PSET (10, 10), &HFF00FF00~&
CIRCLE STEP(5, 5), 3, &HFFFFFFFF~&
PSET STEP(0, 0), &HFFFF0000~&
Report "after PSET"

Wipe img, &HFF000000~&
_DEST img
CIRCLE (8, 8), 2, &HFFFFFFFF~&
FOR k = 1 TO 4
    CIRCLE STEP(7.25, 6.5), 2 + k / 2, &HFF40FF40~&, , , 1 + k / 4
NEXT k
PSET STEP(0, 0), &HFFFF0000~&
Report "chained"

Wipe img, &HFF000000~&
_DEST img
LINE (5, 40)-(20, 30), &HFF808080~&
CIRCLE STEP(-2.5, 1.25), 6, &HFFFFFFFF~&, -0.3, -2.8
LINE -STEP(10, 0), &HFF0000FF~&
Report "after LINE, then LINE -STEP"

Wipe img, &HFF000000~&
_DEST img
PSET (20, 20), &HFF00FF00~&
CIRCLE STEP(100, 0), 5, &HFFFFFFFF~&
CIRCLE STEP(-95, 5), 4, &HFFFFFFFF~&
PSET STEP(0, 0), &HFFFF0000~&
Report "off the image and back"

Wipe img, &HFF000000~&
_DEST img
dx = 3.7: dy = -2.2
PSET (30, 30), &HFF00FF00~&
CIRCLE STEP(dx, dy), dx * 2, &HFFFFFFFF~&, dx / 4, dy + 6, dx / 3
PSET STEP(0, 0), &HFFFF0000~&
Report "expressions"

Wipe img, &HFF000000~&
_DEST img
LINE (0, 0)-(47, 47), &HFF808080~&, B
PAINT (20, 20), &HFF101010~&, &HFF808080~&
CIRCLE STEP(0, 0), 5, &HFFFFFFFF~&
PSET STEP(0, 0), &HFFFF0000~&
Report "after PAINT"

Wipe img, &HFF000000~&
_DEST img
PSET (12, 12), &HFF00FF00~&
CIRCLE STEP(10, 10), 5, &HFFFFFFFF~&, 7, 1
PSET STEP(1, 0), &HFFFF0000~&
Report "error keeps the cursor"
SYSTEM

handler:
hd = _DEST
_DEST _CONSOLE
PRINT "error"; ERR
_DEST hd
RESUME NEXT

SUB Report (title AS STRING)
    _DEST _CONSOLE
    PRINT title; Sum$(&HFF000000~&)
END SUB

SUB Wipe (i AS LONG, bg AS _UNSIGNED LONG)
    _DEST i
    _DONTBLEND
    LINE (0, 0)-(_WIDTH(i) - 1, _HEIGHT(i) - 1), bg, BF
    _BLEND
END SUB

FUNCTION Sum$ (bg AS _UNSIGNED LONG)
    DIM x AS INTEGER, y AS INTEGER, n AS LONG, h AS LONG, c AS _UNSIGNED LONG
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        FOR x = 0 TO _WIDTH(img) - 1
            c = POINT(x, y)
            IF c <> bg THEN
                n = n + 1
                h = (h * 33 + x * 64 + y + _BLUE32(c) * 7 + _GREEN32(c) * 3 + _RED32(c) + _ALPHA32(c)) MOD 1000003
            END IF
        NEXT x
    NEXT y
    Sum$ = STR$(n) + STR$(h)
END FUNCTION
