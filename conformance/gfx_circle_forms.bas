' CIRCLE on 32-bit images: translucent colours (pixels plotted twice), _DONTBLEND, circles partly and wholly outside, default colour, negative radius, argument types, graphics cursor, error on a text destination
$CONSOLE:ONLY
DIM SHARED img AS LONG, sm AS LONG
DIM k AS INTEGER, j AS INTEGER, r AS SINGLE, cx AS SINGLE, cy AS SINGLE, c AS _UNSIGNED LONG
DIM gr AS SINGLE, gk AS SINGLE, ci AS INTEGER, cd AS DOUBLE, cl AS LONG
img = _NEWIMAGE(64, 64, 32)
sm = _NEWIMAGE(15, 15, 32)

ON ERROR GOTO handler

FOR j = 0 TO 1
    IF j = 0 THEN c = &H5A0000FF~& ELSE c = &H960000FF~&
    FOR k = 0 TO 5
        SELECT CASE k
            CASE 0: r = 0
            CASE 1: r = 1
            CASE 2: r = 1.5
            CASE 3: r = 2.5
            CASE 4: r = 4
            CASE 5: r = 6.25
        END SELECT
        Wipe sm, &HFF000000~&
        _DEST sm
        CIRCLE (7, 7), r, c
        Dump "alpha" + STR$(_ALPHA32(c)) + " r" + STR$(r)
    NEXT k
NEXT j

FOR j = 0 TO 3
    SELECT CASE j
        CASE 0: c = &H5A0000FF~&: cx = 32: cy = 32
        CASE 1: c = &H960000FF~&: cx = 32: cy = 32
        CASE 2: c = &H5A0000FF~&: cx = 31.75: cy = 32.25
        CASE 3: c = &H960000FF~&: cx = 32.5: cy = 31.5
    END SELECT
    _DEST _CONSOLE
    PRINT "alpha"; _ALPHA32(c); "centre"; cx; cy
    FOR k = 0 TO 40
        r = k / 2
        Wipe img, &HFF000000~&
        _DEST img
        CIRCLE (cx, cy), r, c
        _DEST _CONSOLE
        PRINT r; Sum$(&HFF000000~&)
    NEXT k
NEXT j

_DEST _CONSOLE
PRINT "dontblend"
Wipe sm, &HFF000000~&
_DEST sm
_DONTBLEND
CIRCLE (7, 7), 3, &H5A0000FF~&
CIRCLE (7, 7), 5.5, &H96123456~&
_BLEND
DumpHex

_DEST _CONSOLE
PRINT "partly and wholly outside"
FOR j = 0 TO 17
    SELECT CASE j
        CASE 0: cx = -3: cy = 10: r = 10
        CASE 1: cx = 70: cy = 30: r = 9.5
        CASE 2: cx = 30: cy = -5.5: r = 12
        CASE 3: cx = 30: cy = 68: r = 7.25
        CASE 4: cx = -0.5: cy = -0.5: r = 6
        CASE 5: cx = 63.5: cy = 63.5: r = 6
        CASE 6: cx = 32: cy = 32: r = 40
        CASE 7: cx = 32: cy = 32: r = 46
        CASE 8: cx = 32: cy = 32: r = 1000
        CASE 9: cx = -30: cy = 30: r = 10
        CASE 10: cx = 100: cy = 100: r = 5
        CASE 11: cx = -10.6: cy = 20: r = 10
        CASE 12: cx = -10.4: cy = 20: r = 10
        CASE 13: cx = 74.4: cy = 20: r = 10
        CASE 14: cx = 74.6: cy = 20: r = 10.1
        CASE 15: cx = 20: cy = -10.5: r = 10
        CASE 16: cx = -1: cy = -1: r = 0
        CASE 17: cx = 64: cy = 63: r = 0.5
    END SELECT
    Wipe img, 0
    _DEST img
    CIRCLE (cx, cy), r, &HFFFFFFFF~&
    _DEST _CONSOLE
    PRINT cx; cy; r; Sum$(0)
NEXT j

_DEST _CONSOLE
PRINT "default colour, negative radius, argument types"
Wipe img, 0
_DEST img
COLOR &HFF112233~&
CIRCLE (20, 20), 6
_DEST _CONSOLE
PRINT Sum$(0)
Wipe img, 0
_DEST img
CIRCLE (20, 20), -6, &HFF112233~&
_DEST _CONSOLE
PRINT Sum$(0)
Wipe img, 0
_DEST img
gr = 13.7: gk = 0.45
CIRCLE (31.3, 30.8), gr - gk * gr * 0.18, _RGBA(255, 200, 40, 150)
CIRCLE (31.3, 30.8), gr * (1 - gk * 0.3) + 1, _RGBA(110, 230, 80, 90)
_DEST _CONSOLE
PRINT Sum$(0)
Wipe img, 0
_DEST img
ci = 21: cd = 40.25: cl = 9
CIRCLE (ci, cd), cl, &HFF0000FF~&
CIRCLE (cd, ci), ci / 4, &HFF0000FE~&
CIRCLE (cl, cl), cd / 7, &HFF0000FD~&
_DEST _CONSOLE
PRINT Sum$(0)

PRINT "graphics cursor"
Wipe img, 0
_DEST img
CIRCLE (10.6, 20.2), 3, &HFF0000FF~&
PSET STEP(0, 0), &HFF0000FE~&
CIRCLE (-50, 70), 5, &HFF0000FF~&
PSET STEP(60, -60), &HFF0000FD~&
CIRCLE (40.5, 41.5), 2, &HFF0000FF~&
LINE -STEP(5, 0), &HFF0000FC~&
_SOURCE img
_DEST _CONSOLE
PRINT HEX$(POINT(11, 20)); " "; HEX$(POINT(10, 10)); " "; HEX$(POINT(40, 42)); " "; HEX$(POINT(45, 42)); " "; HEX$(POINT(46, 42)); " "; HEX$(POINT(45, 41))
PRINT Sum$(0)

PRINT "text destination"
_DEST _CONSOLE
CIRCLE (1, 1), 1, &HFFFFFFFF~&
PRINT "after"
SYSTEM

handler:
PRINT "error"; ERR
RESUME NEXT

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

SUB DumpHex
    DIM x AS INTEGER, y AS INTEGER, s AS STRING
    _SOURCE sm
    _DEST _CONSOLE
    FOR y = 0 TO 14
        s = ""
        FOR x = 0 TO 14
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
