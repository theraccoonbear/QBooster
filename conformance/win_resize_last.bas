' $RESIZE forms in lower and mixed case, the last of them ($RESIZE:ON after $RESIZE:SMOOTH) in effect: the screen keeps its size and _DISPLAY turns _AUTODISPLAY off
' window
$CONSOLE
$resize:smooth
$Resize:Stretch
$Resize:On
DIM w AS LONG, h AS LONG, a AS LONG
SCREEN _NEWIMAGE(64, 48, 32)
_DISPLAY
w = _WIDTH: h = _HEIGHT: a = _AUTODISPLAY
_DEST _CONSOLE
PRINT w; h; a
SYSTEM
