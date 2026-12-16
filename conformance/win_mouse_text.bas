' _MOUSEINPUT, _MOUSEX and _MOUSEY with no user input in a shown window whose display is SCREEN 0 (no SCREEN statement)
' window
$CONSOLE
DIM m AS LONG, x AS SINGLE, y AS SINGLE
m = _MOUSEINPUT
x = _MOUSEX: y = _MOUSEY
_DEST _CONSOLE
PRINT m; x; y
SYSTEM
