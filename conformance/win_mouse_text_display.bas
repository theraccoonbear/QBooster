' _MOUSEX and _MOUSEY with no user input in a shown window whose display is SCREEN 0, before and after _DISPLAY
' window
$CONSOLE
DIM x0 AS SINGLE, y0 AS SINGLE, x1 AS SINGLE, y1 AS SINGLE, a AS LONG
x0 = _MOUSEX: y0 = _MOUSEY
_DISPLAY
a = _AUTODISPLAY
x1 = _MOUSEX: y1 = _MOUSEY
_DEST _CONSOLE
PRINT x0; y0; a; x1; y1
SYSTEM
