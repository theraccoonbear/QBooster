' $RESIZE:ON in a shown window: the screen keeps its size, _DISPLAY turns _AUTODISPLAY off and _FULLSCREEN reads 0
' window
$CONSOLE
$RESIZE:ON
DIM w AS LONG, h AS LONG, a AS LONG, f AS LONG
SCREEN _NEWIMAGE(64, 48, 32)
PSET (1, 1), _RGB32(255, 0, 0)
_DISPLAY
w = _WIDTH: h = _HEIGHT: a = _AUTODISPLAY: f = _FULLSCREEN
_DEST _CONSOLE
PRINT w; h; a; f
SYSTEM
