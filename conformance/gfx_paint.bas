' PAINT with a colour on 32-bit images: border given and omitted, leaks to the image edges, start outside the image or on the border colour, nested borders, expression coordinates (commas inside calls), STEP and the graphics cursor, the default colour, colour argument types, a large fill
$CONSOLE:ONLY
DIM SHARED img AS LONG, sm AS LONG
DIM k AS INTEGER, u AS _UNSIGNED LONG, l AS LONG, i AS INTEGER, s AS SINGLE, d AS DOUBLE, big AS LONG
img = _NEWIMAGE(40, 30, 32)
sm = _NEWIMAGE(12, 10, 32)

Wipe sm, &HFF000000~&
_DEST sm
LINE (1, 1)-(9, 7), &HFF00FF00~&, B
LINE (4, 1)-(4, 4), &HFF00FF00~&
PAINT (2, 2), &HFFFF0000~&, &HFF00FF00~&
Dump "border given"

Wipe sm, &HFF000000~&
_DEST sm
LINE (1, 1)-(9, 7), &HFFFF0000~&, B
PAINT (6, 5), &HFFFF0000~&
Dump "border omitted: the fill colour"

Wipe sm, &HFF000000~&
_DEST sm
LINE (1, 1)-(9, 7), &HFF00FF00~&, B
PAINT (6, 5), &HFFFF0000~&
Dump "border omitted, other lines: the whole image"

Wipe sm, &HFF000000~&
_DEST sm
LINE (1, 1)-(9, 7), &HFF00FF00~&, B
PSET (9, 4), &HFF000000~&
PAINT (5, 4), &HFFFF0000~&, &HFF00FF00~&
Dump "gap: leaks to the edges"

Wipe sm, &HFF000000~&
_DEST sm
LINE (0, 3)-(11, 3), &HFF00FF00~&
LINE (3, 0)-(3, 9), &HFF00FF00~&
PAINT (11, 9), &HFF0000FF~&, &HFF00FF00~&
PAINT (0, 0), &HFFFF00FF~&, &HFF00FF00~&
Dump "corners"

Wipe sm, &HFF000000~&
_DEST sm
LINE (2, 2)-(8, 7), &HFF00FF00~&, B
PSET (5, 3), &HFF00FF01~&
PSET (5, 5), &H00000000~&
PAINT (4, 4), &HFFFF0000~&, &HFF00FF00~&
Dump "only the exact border colour stops"

_DEST _CONSOLE
PRINT "start outside the image or on the border"
FOR k = 0 TO 9
    Wipe img, &HFF000000~&
    _DEST img
    LINE (5, 5)-(30, 20), &HFF00FF00~&, B
    SELECT CASE k
        CASE 0: PAINT (-1, 10), &HFFFF0000~&, &HFF00FF00~&
        CASE 1: PAINT (40, 10), &HFFFF0000~&, &HFF00FF00~&
        CASE 2: PAINT (39.5, 10), &HFFFF0000~&, &HFF00FF00~&
        CASE 3: PAINT (39.4, 10), &HFFFF0000~&, &HFF00FF00~&
        CASE 4: PAINT (10, -0.6), &HFFFF0000~&, &HFF00FF00~&
        CASE 5: PAINT (10, -0.4), &HFFFF0000~&, &HFF00FF00~&
        CASE 6: PAINT (100, 100), &HFFFF0000~&, &HFF00FF00~&
        CASE 7: PAINT (5, 10), &HFFFF0000~&, &HFF00FF00~&
        CASE 8: PAINT (12.5, 10.5), &HFF00FF00~&
        CASE 9: PAINT (20.5, 5), &HFF00FF00~&
    END SELECT
    PSET STEP(1, 1), &HFF0000FF~&
    _DEST _CONSOLE
    PRINT k; Sum$(&HFF000000~&)
NEXT k

PRINT "nested borders"
Wipe img, &HFF000000~&
_DEST img
LINE (2, 2)-(37, 27), &HFF00FF00~&, B
CIRCLE (20, 15), 8, &HFF00FF00~&
CIRCLE (20, 15), 3, &HFF00FF00~&
PAINT (4, 4), &HFFFF0000~&, &HFF00FF00~&
PAINT (20, 15), &HFF0000FF~&, &HFF00FF00~&
PAINT (20, 10), &HFFFFFF00~&, &HFF00FF00~&
_DEST _CONSOLE
PRINT Sum$(&HFF000000~&)

PRINT "expression coordinates"
Wipe img, &HFF000000~&
_DEST img
LINE (2, 2)-(37, 27), &HFF00FF00~&, B
LINE (20, 2)-(20, 27), &HFF00FF00~&
PAINT (Avg(4, 12), _HEIGHT(img) \ 2), &HFFFF0000~&, &HFF00FF00~&
PAINT ((3 + 4) * 4, INSTR(1, "abcdef", "e") + 2), &HFF0000FF~&, _RGB32(0, 255, 0)
_DEST _CONSOLE
PRINT Sum$(&HFF000000~&)

PRINT "STEP"
Wipe img, &HFF000000~&
_DEST img
LINE (2, 2)-(37, 27), &HFF00FF00~&, B
LINE (20, 2)-(20, 27), &HFF00FF00~&
PSET (5, 5), &HFF00FF00~&
PAINT STEP(1, 1), &HFFFF0000~&, &HFF00FF00~&
PAINT STEP(20.4, 3.6), &HFF0000FF~&, &HFF00FF00~&
PSET STEP(0, 0), &HFFFFFFFF~&
PAINT STEP(50, 0), &HFF0000FF~&, &HFF00FF00~&
PSET STEP(-48, 1), &HFFFFFFFF~&
_DEST _CONSOLE
PRINT Sum$(&HFF000000~&)

PRINT "default colour"
Wipe img, &HFF000000~&
_DEST img
COLOR &HFF336699~&
LINE (2, 2)-(37, 27), , B
PAINT (10, 10)
COLOR &HFFFFFFFF~&
LINE (10, 10)-(15, 15), &HFF00FF00~&, B
PAINT (12, 12), , &HFF00FF00~&
_DEST _CONSOLE
PRINT Sum$(&HFF000000~&)

PRINT "colour types"
FOR k = 0 TO 7
    Wipe img, &HFF000000~&
    _DEST img
    LINE (2, 2)-(37, 27), &HFF00FF00~&, B
    u = &HFF102030~&: l = &HFF00FF00&: i = -1: s = 4278190335#: d = 4278255360#
    SELECT CASE k
        CASE 0: PAINT (10, 10), _RGB32(10, 20, 30), _RGB32(0, 255, 0)
        CASE 1: PAINT (10, 10), u, l
        CASE 2: PAINT (10, 10), i, l
        CASE 3: PAINT (10, 10), s, d
        CASE 4: PAINT (10, 10), _RGBA32(200, 100, 50, 255), -16711936
        CASE 5: PAINT (10, 10), 255, l
        CASE 6: PAINT (10, 10), l
        CASE 7: PAINT (10, 10), -16777216 + 65535, &HFF00FF00
    END SELECT
    _DEST _CONSOLE
    PRINT k; Sum$(&HFF000000~&)
NEXT k

PRINT "large fill"
big = _NEWIMAGE(320, 240, 32)
_DEST big
LINE (0, 0)-(319, 239), &HFF000000~&, BF
FOR k = 0 TO 30
    CIRCLE (k * 10 + 5, (k * 37) MOD 240), 4 + k MOD 9, &HFF00FF00~&
    LINE (k * 10, 0)-(k * 9 + 20, 239 - k * 3), &HFF00FF00~&
NEXT k
PAINT (160, 120), &HFFFF0000~&, &HFF00FF00~&
_DEST _CONSOLE
PRINT BigSum$(big)
SYSTEM

FUNCTION Avg! (a AS SINGLE, b AS SINGLE)
    Avg! = (a + b) / 2
END FUNCTION

SUB Wipe (i AS LONG, bg AS _UNSIGNED LONG)
    _DEST i
    _DONTBLEND
    LINE (0, 0)-(_WIDTH(i) - 1, _HEIGHT(i) - 1), bg, BF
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

FUNCTION BigSum$ (im AS LONG)
    DIM x AS INTEGER, y AS INTEGER, n AS LONG, h AS LONG, c AS _UNSIGNED LONG
    _SOURCE im
    FOR y = 0 TO _HEIGHT(im) - 1
        FOR x = 0 TO _WIDTH(im) - 1
            c = POINT(x, y)
            IF c = &HFFFF0000~& THEN
                n = n + 1
                h = (h * 33 + x * 512 + y) MOD 1000003
            END IF
        NEXT x
    NEXT y
    BigSum$ = STR$(n) + STR$(h)
END FUNCTION
