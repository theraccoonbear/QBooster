' _FULLSCREEN function before and after _FULLSCREEN and _FULLSCREEN _SQUAREPIXELS in a shown window; not after _FULLSCREEN OFF, whose effect depends on whether the display thread has applied the earlier request yet
' window
$CONSOLE
DIM f0 AS LONG, f1 AS LONG, f2 AS LONG, f3 AS LONG
f0 = _FULLSCREEN
SCREEN _NEWIMAGE(64, 48, 32)
f1 = _FULLSCREEN
_FULLSCREEN
f2 = _FULLSCREEN
_FULLSCREEN _SQUAREPIXELS
f3 = _FULLSCREEN
_FULLSCREEN OFF
_DEST _CONSOLE
PRINT f0; f1; f2; f3
SYSTEM
