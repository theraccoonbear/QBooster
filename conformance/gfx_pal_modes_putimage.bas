' _PUTIMAGE and _COPYIMAGE with the legacy palette modes: indexes copied as they are between palette images of any mode (not masked), through the source palette to a 32-bit image, a mode argument of _COPYIMAGE that differs from the image's own
$CONSOLE:ONLY
DIM SHARED a AS LONG, b AS LONG, f AS LONG, k AS INTEGER, m AS INTEGER, x AS INTEGER, y AS INTEGER, saved AS LONG, c AS LONG
DIM modes(7) AS INTEGER

SUB Show (img AS LONG, title AS STRING)
    DIM x AS INTEGER, y AS INTEGER, s AS STRING
    _SOURCE img
    s = ""
    FOR y = 0 TO _HEIGHT(img) - 1
        FOR x = 0 TO _WIDTH(img) - 1
            s = s + " " + HEX$(POINT(x, y))
        NEXT x
        s = s + " /"
    NEXT y
    PRINT title; s
    _SOURCE _CONSOLE
END SUB

ON ERROR GOTO handler
modes(0) = 1: modes(1) = 2: modes(2) = 7: modes(3) = 8: modes(4) = 9: modes(5) = 10: modes(6) = 11: modes(7) = 12
a = _NEWIMAGE(4, 2, 256)
_DEST a
FOR y = 0 TO 1: FOR x = 0 TO 3: PSET (x, y), y * 4 + x + 250: NEXT x: NEXT y
_DEST _CONSOLE
f = _NEWIMAGE(4, 2, 32)
FOR k = 0 TO 7
    m = modes(k)
    b = _NEWIMAGE(4, 2, m)
    PRINT "mode"; m
    _PUTIMAGE (0, 0), a, b
    Show b, "256 onto"
    _DEST b
    PSET (0, 0), 1: PSET (1, 0), 2: PSET (2, 1), 3: PSET (3, 1), 1
    _DEST _CONSOLE
    IF m <> 10 THEN
        _PUTIMAGE (0, 0), b, f
        Show f, "onto 32"
    END IF
    _PUTIMAGE (0, 0)-(3, 1), b, a
    Show a, "onto 256"
    _PUTIMAGE (3, 0)-(0, 1), f, b
    c = _COPYIMAGE(b)
    Show c, "copy"
    _FREEIMAGE c
    c = _COPYIMAGE(b, 256)
    c = _COPYIMAGE(b, 32)
    c = _COPYIMAGE(b, m)
    _FREEIMAGE c
    _FREEIMAGE b
NEXT k
PRINT "done"
SYSTEM

handler:
saved = _DEST
_DEST _CONSOLE
PRINT "error"; ERR
_DEST saved
RESUME NEXT
