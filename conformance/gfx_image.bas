' Image handles: _NEWIMAGE numbering and reuse, _FREEIMAGE, _DEST/_SOURCE/_CONSOLE values, _WIDTH/_HEIGHT, _BLEND state, initial pixels
$CONSOLE:ONLY
DIM a AS LONG, b AS LONG, c AS LONG, d AS LONG, e AS LONG, f AS LONG, g AS LONG, t AS LONG, u AS LONG, i AS INTEGER
DIM h(9) AS LONG

PRINT "start"; _DEST; _SOURCE; _CONSOLE
PRINT "text sizes"; _WIDTH; _HEIGHT; _WIDTH(0); _HEIGHT(0); _WIDTH(_CONSOLE); _HEIGHT(_CONSOLE)

a = _NEWIMAGE(10, 5, 32): b = _NEWIMAGE(3, 4, 32): c = _NEWIMAGE(1, 1, 32)
PRINT "new"; a; b; c; _WIDTH(a); _HEIGHT(a); _WIDTH(b); _HEIGHT(b); _WIDTH(c); _HEIGHT(c)
_FREEIMAGE b
d = _NEWIMAGE(2, 7, 32)
PRINT "reuse"; d; _WIDTH(d); _HEIGHT(d)
_FREEIMAGE a: _FREEIMAGE c
e = _NEWIMAGE(2, 2, 32): f = _NEWIMAGE(3, 3, 32): g = _NEWIMAGE(640, 480, 32)
PRINT "lifo"; e; f; g

_DEST e: t = _DEST: u = _WIDTH: _DEST _CONSOLE
PRINT "dest"; t; u
_DEST e: _FREEIMAGE e: t = _DEST: _DEST _CONSOLE
PRINT "dest after free"; t
_SOURCE f: t = _SOURCE: _SOURCE _CONSOLE
PRINT "source"; t
_SOURCE f: _FREEIMAGE f: t = _SOURCE: _SOURCE _CONSOLE
PRINT "source after free"; t
_DEST 0: t = _DEST: u = _WIDTH: _DEST _CONSOLE
PRINT "dest 0"; t; u
_SOURCE 0: t = _SOURCE: _SOURCE _CONSOLE
PRINT "source 0"; t; _SOURCE
_DEST g: t = _HEIGHT: u = _WIDTH: _DEST _CONSOLE
PRINT "640x480"; u; t

PRINT "blend"; _BLEND(g)
_DONTBLEND g: PRINT _BLEND(g)
_BLEND g: PRINT _BLEND(g)
_DEST g: _DONTBLEND: t = _BLEND: _DEST _CONSOLE
PRINT t; _BLEND(g)
_DEST g: _BLEND: t = _BLEND: _DEST _CONSOLE
PRINT t; _BLEND(g); _BLEND(0); _BLEND(_CONSOLE)

_DONTBLEND g: _FREEIMAGE g
a = _NEWIMAGE(5, 5, 32)
PRINT "fresh after freeing a dontblend image"; a; _BLEND(a)
_SOURCE a
PRINT "initial pixels"; POINT(0, 0); POINT(4, 4); POINT(2, 3)
_SOURCE _CONSOLE

FOR i = 0 TO 9: h(i) = _NEWIMAGE(i + 1, 2 * i + 1, 32): NEXT i
FOR i = 0 TO 9 STEP 2: _FREEIMAGE h(i): NEXT i
FOR i = 0 TO 9 STEP 2: h(i) = _NEWIMAGE(3, 3, 32): NEXT i
FOR i = 0 TO 9: PRINT h(i); _WIDTH(h(i)); _HEIGHT(h(i)): NEXT i
SYSTEM
