' CIRCLE on a 32-bit image: pixel count and checksum for radii 0 to 20 in steps of 0.25 at integer, half and fractional centres (opaque colour)
$CONSOLE:ONLY
DIM SHARED img AS LONG
DIM k AS INTEGER, j AS INTEGER, r AS SINGLE, cx AS SINGLE, cy AS SINGLE
img = _NEWIMAGE(64, 64, 32)

FOR j = 0 TO 5
    SELECT CASE j
        CASE 0: cx = 32: cy = 32
        CASE 1: cx = 32.5: cy = 32.5
        CASE 2: cx = 31.75: cy = 32.25
        CASE 3: cx = 32.4: cy = 31.6
        CASE 4: cx = 31.5: cy = 30.5
        CASE 5: cx = 32.49: cy = 32.51
    END SELECT
    _DEST _CONSOLE
    PRINT "centre"; cx; cy
    FOR k = 0 TO 80
        r = k / 4
        Wipe
        _DEST img
        CIRCLE (cx, cy), r, &HFFFFFFFF~&
        _DEST _CONSOLE
        PRINT r; Sum$
    NEXT k
NEXT j
SYSTEM

SUB Wipe
    _DEST img
    _DONTBLEND
    LINE (0, 0)-(_WIDTH(img) - 1, _HEIGHT(img) - 1), 0, BF
    _BLEND
END SUB

FUNCTION Sum$
    DIM x AS INTEGER, y AS INTEGER, n AS LONG, h AS LONG, c AS _UNSIGNED LONG
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        FOR x = 0 TO _WIDTH(img) - 1
            c = POINT(x, y)
            IF c <> 0 THEN
                n = n + 1
                h = (h * 33 + x * 64 + y + _BLUE32(c) * 7 + _ALPHA32(c)) MOD 1000003
            END IF
        NEXT x
    NEXT y
    Sum$ = STR$(n) + STR$(h)
END FUNCTION
