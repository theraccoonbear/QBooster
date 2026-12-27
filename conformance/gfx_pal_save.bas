' _SAVEIMAGE of a palette image (the palette entries as the file's colours, the entry's own alpha) read back with _LOADIMAGE, and a copy of the same pixels through _PUTIMAGE to a 32-bit image
$CONSOLE:ONLY
DIM img AS LONG, back AS LONG, x AS LONG, y AS LONG, c AS _INTEGER64, f AS LONG, k AS INTEGER

IF _FILEEXISTS("pal_save.png") THEN KILL "pal_save.png"
img = _NEWIMAGE(6, 4, 256)
_DEST img
FOR y = 0 TO 3: FOR x = 0 TO 5: PSET (x, y), y * 6 + x: NEXT x: NEXT y
_DEST _CONSOLE
_PALETTECOLOR 1, &HFF102030~&, img
_PALETTECOLOR 2, &H80405060~&, img
_PALETTECOLOR 3, &H00708090~&, img
PALETTE 4, &H3F
_SAVEIMAGE "pal_save.png", img
back = _LOADIMAGE("pal_save.png", 32)
PRINT "reloaded"; back; _WIDTH(back); _HEIGHT(back)
_SOURCE back
FOR y = 0 TO 3
    FOR x = 0 TO 5
        c = POINT(x, y)
        PRINT HEX$(c); " ";
    NEXT x
    PRINT
NEXT y
_SOURCE _CONSOLE
KILL "pal_save.png"
SYSTEM
