' _EXIT, _MOUSEINPUT, _MOUSEX and _MOUSEY with no user input, in a shown window, read once _MOUSEX leaves -1 (Xvfb maps the window asynchronously; polled with _DELAY, at most 5 s)
' window
$CONSOLE
DIM e0 AS LONG, m0 AS LONG, x0 AS SINGLE, y0 AS SINGLE, e1 AS LONG, m1 AS LONG, x1 AS SINGLE, y1 AS SINGLE, k AS INTEGER
SCREEN _NEWIMAGE(64, 48, 32)
DO WHILE _MOUSEX = -1 AND k < 500
    _DELAY 0.01
    k = k + 1
LOOP
e0 = _EXIT
m0 = _MOUSEINPUT
x0 = _MOUSEX: y0 = _MOUSEY
e1 = _EXIT
m1 = _MOUSEINPUT
x1 = _MOUSEX: y1 = _MOUSEY
_DEST _CONSOLE
PRINT "mapped"; k < 500
PRINT e0; m0; x0; y0; e1; m1; x1; y1
SYSTEM
