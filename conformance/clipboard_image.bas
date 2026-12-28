' _CLIPBOARDIMAGE: 32-bit, palette and text images in and out, a copy each time
' window
' clipboard
$CONSOLE
$SCREENHIDE
_DEST _CONSOLE
DIM h AS LONG, c AS LONG, k AS LONG
PRINT "none:"; _CLIPBOARDIMAGE
h = _NEWIMAGE(3, 2, 32)
_DEST h
_DONTBLEND
PSET (0, 0), _RGBA32(1, 2, 3, 4)
PSET (1, 0), _RGBA32(255, 0, 0, 255)
PSET (2, 0), _RGBA32(10, 20, 30, 0)
PSET (0, 1), _RGBA32(0, 255, 0, 128)
_CLIPBOARDIMAGE = h
PSET (0, 0), _RGBA32(9, 9, 9, 9)
_DEST _CONSOLE
c = _CLIPBOARDIMAGE
PRINT c < -1; c <> h; _DEST = _CONSOLE
dump c
k = _CLIPBOARDIMAGE
PRINT k <> c
_FREEIMAGE c
dump k
_FREEIMAGE k

h = _NEWIMAGE(4, 1, 256)
_PALETTECOLOR 7, _RGBA32(12, 34, 56, 78), h
_DEST h
PSET (0, 0), 7
PSET (1, 0), 4
PSET (2, 0), 255
_DEST _CONSOLE
_CLIPBOARDIMAGE = h
dump _CLIPBOARDIMAGE

FOR k = 8 TO 16
    IF k = 8 OR k = 14 OR k = 16 THEN
        h = _NEWIMAGE(3, 2, 0)
        _FONT k, h
        _DEST h
        COLOR 14, 1
        PRINT "Ag";
        COLOR 28, 4
        LOCATE 2, 1
        PRINT CHR$(219); "x";
        _DEST _CONSOLE
        _CLIPBOARDIMAGE = h
        c = _CLIPBOARDIMAGE
        PRINT "font"; k; _WIDTH(c); _HEIGHT(c); _PIXELSIZE(c)
        rows c
        _FREEIMAGE c
        _FREEIMAGE h
    END IF
NEXT
SYSTEM

SUB dump (i AS LONG)
    DIM x AS LONG, y AS LONG
    PRINT _WIDTH(i); _HEIGHT(i); _PIXELSIZE(i)
    _SOURCE i
    FOR y = 0 TO _HEIGHT(i) - 1
        FOR x = 0 TO _WIDTH(i) - 1
            PRINT HEX$(POINT(x, y)); " ";
        NEXT
        PRINT
    NEXT
END SUB

SUB rows (i AS LONG)
    DIM x AS LONG, y AS LONG, p AS _UNSIGNED LONG
    _SOURCE i
    PRINT HEX$(POINT(0, 0)); " "; HEX$(POINT(0, _HEIGHT(i) - 1)); " "; HEX$(POINT(_WIDTH(i) - 1, 0))
    FOR y = 0 TO _HEIGHT(i) - 1
        FOR x = 0 TO _WIDTH(i) - 1
            p = POINT(x, y)
            IF p = _RGB32(255, 255, 85) THEN PRINT "#"; ELSE IF p = _RGB32(255, 85, 85) THEN PRINT "+"; ELSE IF p = _RGB32(0, 0, 170) THEN PRINT "."; ELSE IF p = _RGB32(0, 0, 0) THEN PRINT " "; ELSE PRINT "-";
        NEXT
        PRINT
    NEXT
END SUB
