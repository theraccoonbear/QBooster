' browser: _ICON sets the page's favicon (docs/adr/1691-*.md): a 32-bit image, then, once the file "go" exists, a palette image that replaces it; prints each image's size and pixels (ARGB), which scripts/web-test.mjs --check icon compares with the favicon
$CONSOLE
DIM a AS LONG, b AS LONG, x AS LONG, y AS LONG, t AS DOUBLE
SCREEN _NEWIMAGE(64, 48, 32)
a = _NEWIMAGE(5, 4, 32)
_DEST a
_DONTBLEND a
FOR y = 0 TO 3
    FOR x = 0 TO 4
        PSET (x, y), _RGB32(x * 50 + 5, y * 70 + 9, x * y * 20 + 3)
    NEXT
NEXT
' half transparent red, green and blue, and a clear pixel
PSET (0, 3), _RGBA32(255, 0, 0, 128)
PSET (1, 3), _RGBA32(0, 255, 0, 128)
PSET (2, 3), _RGBA32(0, 0, 255, 128)
PSET (3, 3), _RGBA32(0, 0, 0, 0)
b = _NEWIMAGE(3, 6, 256)
_DEST b
FOR y = 0 TO 5
    FOR x = 0 TO 2
        PSET (x, y), 32 + y * 3 + x
    NEXT
NEXT
_PALETTECOLOR 33, _RGB32(250, 128, 7), b
_DEST _CONSOLE
_ICON a
Dump a
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
t = TIMER(.001)
DO WHILE TIMER(.001) - t < 60 AND NOT _FILEEXISTS("go"): _DELAY 0.01: LOOP
_ICON b
Dump b
SYSTEM

SUB Dump (h AS LONG)
    DIM x AS LONG, y AS LONG, c AS _UNSIGNED LONG, s AS STRING
    _SOURCE h
    PRINT "icon"; _WIDTH(h); _HEIGHT(h)
    FOR y = 0 TO _HEIGHT(h) - 1
        s = ""
        FOR x = 0 TO _WIDTH(h) - 1
            c = POINT(x, y)
            IF _PIXELSIZE(h) = 1 THEN c = _PALETTECOLOR(c, h) OR &HFF000000
            s = s + " " + RIGHT$("00000000" + HEX$(c), 8)
        NEXT
        PRINT s
    NEXT
END SUB
