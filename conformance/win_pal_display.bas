' Three frames of a palette image presented by _DISPLAY in a shown window, each saved with _SAVEIMAGE of _DISPLAY, a palette entry changed between frames (scripts/headless-output-test.sh compares the headless backend's frame files with the saved images)
' window
$CONSOLE
DIM i AS INTEGER
SCREEN _NEWIMAGE(32, 24, 256)
FOR i = 0 TO 2
    LINE (0, 0)-(31, 23), 4 + i, BF
    PSET (i, i), 9
    CIRCLE (16, 12), 6 + i, 12
    _PALETTECOLOR 9, _RGB32(i * 100, 255 - i * 80, 30)
    _PALETTECOLOR 12, _RGB32(255, i * 90, i * 20)
    _DISPLAY
    _SAVEIMAGE "pframe" + LTRIM$(STR$(i)), _DISPLAY
NEXT i
_DEST _CONSOLE
PRINT "frames"; i
SYSTEM
