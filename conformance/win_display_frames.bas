' Five frames presented by _DISPLAY in a shown window, each saved with _SAVEIMAGE of _DISPLAY, then drawing never presented (scripts/headless-output-test.sh compares the headless backend's frame files with the saved images)
' window
$CONSOLE
DIM i AS INTEGER
SCREEN _NEWIMAGE(32, 24, 32)
FOR i = 0 TO 4
    LINE (0, 0)-(31, 23), _RGB32(i * 60, 20, 255 - i * 50), BF
    PSET (i, i), _RGBA32(0, 255, 0, 128)
    _PRINTSTRING (8 + i, 4), CHR$(65 + i)
    _DISPLAY
    _SAVEIMAGE "dframe" + LTRIM$(STR$(i)), _DISPLAY
NEXT i
LINE (0, 0)-(31, 23), _RGB32(255, 255, 255), BF
_DEST _CONSOLE
PRINT "frames"; i
SYSTEM
