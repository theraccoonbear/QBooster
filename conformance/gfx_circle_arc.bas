' CIRCLE arcs on 32-bit images: start and end angles, end < start (the other arc), start = end, arcs across 0, negative angles (radius lines), angles beyond 2*pi (error 5), opaque and translucent colours
$CONSOLE:ONLY
DIM SHARED img AS LONG, sm AS LONG
DIM hd AS LONG, k AS INTEGER, j AS INTEGER, n AS INTEGER, r AS SINGLE, c AS _UNSIGNED LONG
DIM sa(40) AS DOUBLE, ea(40) AS DOUBLE, rad(10) AS SINGLE, nr AS INTEGER, na AS INTEGER
img = _NEWIMAGE(48, 48, 32)
sm = _NEWIMAGE(15, 15, 32)

ON ERROR GOTO handler

READ nr
FOR k = 1 TO nr
    READ rad(k)
NEXT k
READ na
FOR k = 1 TO na
    READ sa(k), ea(k)
NEXT k

FOR j = 0 TO 1
    IF j = 0 THEN c = &HFFFFFFFF~& ELSE c = &H5A40C0FF~&
    _DEST _CONSOLE
    PRINT "colour "; HEX$(c)
    FOR n = 1 TO nr
        r = rad(n)
        FOR k = 1 TO na
            Wipe img, &HFF000000~&
            _DEST img
            CIRCLE (24.3, 23.6), r, c, sa(k), ea(k)
            _DEST _CONSOLE
            PRINT r; sa(k); ea(k); Sum$(&HFF000000~&)
        NEXT k
    NEXT n
NEXT j

_DEST _CONSOLE
PRINT "dumps"
Wipe sm, &HFF000000~&
_DEST sm
CIRCLE (7, 7), 5, &HFF0000FF~&, 0, 1.5707963267948966#
Dump "quarter"
Wipe sm, &HFF000000~&
_DEST sm
CIRCLE (7, 7), 6, &HFF0000FF~&, -0.7853981633974483#, -3.9269908169872414#
Dump "lines to both ends"
Wipe sm, &HFF000000~&
_DEST sm
CIRCLE (7, 7), 6, &H800000FF~&, -4, 1
Dump "end before start, translucent"
Wipe sm, &HFF000000~&
_DEST sm
CIRCLE (7, 7), 0, &H800000FF~&, -1, -2
Dump "radius 0 with lines"
Wipe sm, &HFF000000~&
_DEST sm
CIRCLE (6.5, 7.5), 4.5, &HFF0000FF~&, 2, 2
Dump "start = end"

_DEST _CONSOLE
PRINT "angle limits"
FOR k = 0 TO 7
    Wipe img, &HFF000000~&
    _DEST img
    PSET (5, 5), &HFF00FF00~&
    SELECT CASE k
        CASE 0: CIRCLE (24, 24), 10, &HFFFFFFFF~&, 6.2831853071795865#, 1
        CASE 1: CIRCLE (24, 24), 10, &HFFFFFFFF~&, 1, -6.2831853071795865#
        CASE 2: CIRCLE (24, 24), 10, &HFFFFFFFF~&, 6.2832, 1
        CASE 3: CIRCLE (24, 24), 10, &HFFFFFFFF~&, 1, -6.2832
        CASE 4: CIRCLE (24, 24), 10, &HFFFFFFFF~&, 7
        CASE 5: CIRCLE (24, 24), 10, &HFFFFFFFF~&, , -100
        CASE 6: CIRCLE (24, 24), 10, &HFFFFFFFF~&, -6.2831853071795865#, 0
        CASE 7: CIRCLE (24, 24), 10, &HFFFFFFFF~&, 6.28318530717958#, 6.28318530717959#
    END SELECT
    PSET STEP(1, 0), &HFFFF0000~&
    _DEST _CONSOLE
    PRINT k; Sum$(&HFF000000~&)
NEXT k
SYSTEM

handler:
hd = _DEST
_DEST _CONSOLE
PRINT "error"; ERR
_DEST hd
RESUME NEXT

DATA 7, 0, 1, 2.5, 4, 7.5, 12, 20.25
DATA 22
DATA 0, 1.5707963267948966, 0.5, 2, 2, 0.5, 1, 1, 0, 0
DATA 3.141592653589793, 6.283185307179586, 5.5, 0.8, 0.8, 5.5
DATA -0.5, 2, 0.5, -2, -0.5, -2, -2, -0.5, -6.2831853, 3, 3, -6.2831853
DATA 0.0001, 6.2831, 1.5707963267948966, 4.71238898038469, 4.71238898038469, 1.5707963267948966
DATA 0, 3.141592653589793, 3.141592653589793, 0, -1, -1, -3, 3, 6, 0.1, 0.25, 0.26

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
