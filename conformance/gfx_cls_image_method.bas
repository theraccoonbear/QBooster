' CLS with a method on a 32-bit image: 0 clears the whole image, 1 the graphics viewport (the whole image without VIEW)
$CONSOLE:ONLY
DIM img AS LONG
img = _NEWIMAGE(3, 3, 32)
_DEST img
PSET (1, 1), _RGB32(255, 0, 0)
CLS 0, _RGB32(0, 255, 0)
_SOURCE img
_DEST _CONSOLE
PRINT "method0 "; HEX$(POINT(1, 1)); " "; HEX$(POINT(2, 2))
_DEST img
PSET (1, 1), _RGB32(255, 0, 0)
CLS 1, _RGB32(0, 255, 0)
_DEST _CONSOLE
PRINT "method1 "; HEX$(POINT(1, 1)); " "; HEX$(POINT(2, 2))
SYSTEM
