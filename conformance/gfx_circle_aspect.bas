' CIRCLE aspect on 32-bit images: below and above 1, 0, negative (between -1 and 0 and below -1), huge, the default (1 on a 32-bit image), with arcs and radius lines, fractional centres, ellipses partly and wholly outside
$CONSOLE:ONLY
DIM SHARED img AS LONG, sm AS LONG
DIM k AS INTEGER, j AS INTEGER, n AS INTEGER, r AS SINGLE, c AS _UNSIGNED LONG
DIM asp(30) AS DOUBLE, rad(10) AS SINGLE, nr AS INTEGER, na AS INTEGER, cx AS SINGLE, cy AS SINGLE
img = _NEWIMAGE(48, 48, 32)
sm = _NEWIMAGE(15, 15, 32)

ON ERROR GOTO handler

READ nr
FOR k = 1 TO nr
    READ rad(k)
NEXT k
READ na
FOR k = 1 TO na
    READ asp(k)
NEXT k

FOR j = 0 TO 1
    IF j = 0 THEN cx = 24: cy = 24 ELSE cx = 23.5: cy = 24.5
    _DEST _CONSOLE
    PRINT "centre"; cx; cy
    FOR n = 1 TO nr
        r = rad(n)
        FOR k = 1 TO na
            Wipe img, &HFF000000~&
            _DEST img
            CIRCLE (cx, cy), r, &H96FFFFFF~&, , , asp(k)
            _DEST _CONSOLE
            PRINT r; asp(k); Sum$(&HFF000000~&)
        NEXT k
        Wipe img, &HFF000000~&
        _DEST img
        CIRCLE (cx, cy), r, &H96FFFFFF~&
        _DEST _CONSOLE
        PRINT r; "default"; Sum$(&HFF000000~&)
    NEXT n
NEXT j

_DEST _CONSOLE
PRINT "arcs and lines"
FOR k = 1 TO na
    Wipe img, &HFF000000~&
    _DEST img
    CIRCLE (24, 24), 15, &HFFFFFFFF~&, -0.5, -2.5, asp(k)
    CIRCLE (24, 24), 9, &HFF80FF80~&, 5, -1, asp(k)
    _DEST _CONSOLE
    PRINT asp(k); Sum$(&HFF000000~&)
NEXT k

PRINT "outside"
FOR k = 0 TO 9
    Wipe img, &HFF000000~&
    _DEST img
    SELECT CASE k
        CASE 0: CIRCLE (-5, 24), 10, &HFFFFFFFF~&, , , 0.3
        CASE 1: CIRCLE (24, -5), 10, &HFFFFFFFF~&, , , 0.3
        CASE 2: CIRCLE (24, -3), 10, &HFFFFFFFF~&, , , 5
        CASE 3: CIRCLE (-3, 24), 10, &HFFFFFFFF~&, , , 5
        CASE 4: CIRCLE (52, 24), 10, &HFFFFFFFF~&, , , 3
        CASE 5: CIRCLE (24, 52), 10, &HFFFFFFFF~&, , , 0.2
        CASE 6: CIRCLE (24, 24), 40, &HFFFFFFFF~&, , , 0.5
        CASE 7: CIRCLE (24, 24), 100, &HFFFFFFFF~&, -1, -2, 30
        CASE 8: CIRCLE (60, 60), 20, &HFFFFFFFF~&, -0.1, -1.6, 0.01
        CASE 9: CIRCLE (24, 24), 10, &HFFFFFFFF~&, , , -0.75
    END SELECT
    _DEST _CONSOLE
    PRINT k; Sum$(&HFF000000~&)
NEXT k

PRINT "dumps"
Wipe sm, &HFF000000~&
_DEST sm
CIRCLE (7, 7), 6, &HFF0000FF~&, , , 0.5
Dump "aspect 0.5"
Wipe sm, &HFF000000~&
_DEST sm
CIRCLE (7, 7), 6, &HFF0000FF~&, , , 2.5
Dump "aspect 2.5"
Wipe sm, &HFF000000~&
_DEST sm
CIRCLE (7, 7), 6, &H800000FF~&, , , 0
Dump "aspect 0"
Wipe sm, &HFF000000~&
_DEST sm
CIRCLE (7.4, 6.6), 6, &HFF0000FF~&, -1, -5, -0.4
Dump "aspect -0.4 with lines"
SYSTEM

handler:
_DEST _CONSOLE
PRINT "error"; ERR
RESUME NEXT

DATA 6, 0, 1, 3.5, 6, 11.25, 19
DATA 16
DATA 0, 0.1, 0.25, 0.5, 0.75, 0.999, 1, 1.001, 1.5, 2, 4, 100, -0.25, -0.999, -1, -2.5

SUB Wipe (i AS LONG, bg AS _UNSIGNED LONG)
    _DEST i
    _DONTBLEND
    LINE (0, 0)-(_WIDTH(i) - 1, _HEIGHT(i) - 1), bg, BF
    _BLEND
END SUB

SUB Dump (title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING, c AS _UNSIGNED LONG
    _SOURCE sm
    _DEST _CONSOLE
    PRINT title
    FOR y = 0 TO 14
        s = ""
        FOR x = 0 TO 14
            c = POINT(x, y)
            IF _BLUE32(c) = 0 THEN s = s + " ." ELSE s = s + " " + HEX$(_BLUE32(c))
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
