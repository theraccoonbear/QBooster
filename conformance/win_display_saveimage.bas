' Drawing after _DISPLAY in a shown window: POINT and _SAVEIMAGE of the display image (default handle and _DISPLAY) read back with _LOADIMAGE
' window
$CONSOLE
DIM s AS LONG, r AS LONG, q AS LONG, i AS INTEGER
DIM v(7) AS _UNSIGNED LONG
s = _NEWIMAGE(16, 8, 32)
SCREEN s
LINE (0, 0)-(15, 7), _RGB32(0, 0, 0), BF
PSET (1, 1), _RGB32(255, 0, 0)
_DISPLAY
PSET (2, 1), _RGB32(0, 255, 0)
v(0) = POINT(1, 1): v(1) = POINT(2, 1)
_SAVEIMAGE "default"
_SAVEIMAGE "display", _DISPLAY
PSET (3, 1), _RGB32(0, 0, 255)
_DISPLAY
r = _LOADIMAGE("default.png", 32)
q = _LOADIMAGE("display.png", 32)
_SOURCE r
v(2) = POINT(1, 1): v(3) = POINT(2, 1): v(4) = POINT(3, 1)
_SOURCE q
v(5) = POINT(1, 1): v(6) = POINT(2, 1): v(7) = POINT(3, 1)
_DEST _CONSOLE
FOR i = 0 TO 7: PRINT HEX$(v(i)); " ";: NEXT i
PRINT
SYSTEM
