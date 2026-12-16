' SCREEN with an image handle in a windowed program: startup _DEST, _SOURCE, _DISPLAY and sizes; values after the switch; handles freed by the switch and reused by _NEWIMAGE; _FREEIMAGE of the screen (error 5) and of a former screen; SCREEN with a freed handle (error 258); SCREEN with the current screen
' window
$CONSOLE
$SCREENHIDE
DIM SHARED e AS LONG
DIM d0 AS LONG, s0 AS LONG, p0 AS LONG, c0 AS LONG, w0 AS LONG, h0 AS LONG
DIM h AS LONG, d1 AS LONG, s1 AS LONG, p1 AS LONG, w1 AS LONG, ht1 AS LONG, n1 AS LONG, n2 AS LONG
DIM k AS LONG, d2 AS LONG, s2 AS LONG, p2 AS LONG, w2 AS LONG, ht2 AS LONG, e1 AS LONG, e2 AS LONG, e3 AS LONG, e4 AS LONG, n3 AS LONG
DIM d3 AS LONG, p3 AS LONG, dd AS LONG, ds AS LONG
ON ERROR GOTO handler
d0 = _DEST: s0 = _SOURCE: p0 = _DISPLAY: c0 = _CONSOLE: w0 = _WIDTH: h0 = _HEIGHT
h = _NEWIMAGE(320, 240, 32)
_DEST _CONSOLE
_SOURCE _CONSOLE
SCREEN h
d1 = _DEST: s1 = _SOURCE: p1 = _DISPLAY: w1 = _WIDTH: ht1 = _HEIGHT
n1 = _NEWIMAGE(4, 4, 32)
n2 = _NEWIMAGE(4, 4, 32)
e = 0: _FREEIMAGE h: e1 = e
k = _NEWIMAGE(64, 48, 32)
SCREEN k
d2 = _DEST: s2 = _SOURCE: p2 = _DISPLAY: w2 = _WIDTH: ht2 = _HEIGHT
dd = _WIDTH(h)
e = 0: _FREEIMAGE h: e2 = e
e = 0: SCREEN h: e3 = e
ds = _DEST
n3 = _NEWIMAGE(4, 4, 32)
e = 0: SCREEN k: e4 = e
d3 = _DEST: p3 = _DISPLAY
_DEST _CONSOLE
PRINT "start"; d0; s0; p0; c0; w0; h0
PRINT "screen"; h; d1; s1; p1; w1; ht1
PRINT "new after switch"; n1; n2
PRINT "free screen"; e1
PRINT "second screen"; k; d2; s2; p2; w2; ht2
PRINT "former screen"; dd; e2
PRINT "freed handle"; e3; ds; n3
PRINT "same screen"; e4; d3; p3
SYSTEM
handler:
e = ERR
RESUME NEXT
