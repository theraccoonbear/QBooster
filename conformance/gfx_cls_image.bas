' CLS on a 32-bit image (SSS's slingshot test clears an offscreen image to black): the default background, an explicit colour, a translucent colour written as is, the dest form, and the graphics cursor left at the centre
$CONSOLE:ONLY
DIM img AS LONG, other AS LONG
img = _NEWIMAGE(5, 4, 32)
other = _NEWIMAGE(3, 3, 32)

_DEST img
PSET (1, 1), _RGB32(255, 0, 0)
CLS
_SOURCE img
_DEST _CONSOLE
PRINT "default"; HEX$(POINT(1, 1)); " "; HEX$(POINT(0, 0)); " "; HEX$(_BACKGROUNDCOLOR(img))

_DEST img
CLS , _RGB32(0, 128, 255)
_SOURCE img
_DEST _CONSOLE
PRINT "colour"; HEX$(POINT(0, 0)); " "; HEX$(POINT(4, 3)); " "; HEX$(POINT(2, 2))

_DEST img
CLS , _RGBA32(10, 20, 30, 40)
_SOURCE img
_DEST _CONSOLE
PRINT "alpha"; HEX$(POINT(0, 0)); " "; HEX$(POINT(4, 3))

_DEST img
COLOR _RGB32(255, 255, 0), _RGB32(1, 2, 3)
CLS
_SOURCE img
_DEST _CONSOLE
PRINT "bgcolor"; HEX$(POINT(2, 1))

_DEST img
PSET (0, 0), _RGB32(9, 9, 9)
PSET STEP(0, 0), _RGB32(255, 255, 255)
CLS , _RGB32(7, 7, 7)
PSET STEP(0, 0), _RGB32(255, 255, 255)
_SOURCE img
_DEST _CONSOLE
PRINT "cursor"; HEX$(POINT(2, 2)); " "; HEX$(POINT(2, 1)); " "; HEX$(POINT(0, 0))

CLS , _RGB32(50, 60, 70), other
_SOURCE other
PRINT "dest"; HEX$(POINT(1, 1)); " "; _DEST = _CONSOLE; " "; HEX$(POINT(1, 1))
_SOURCE img
PRINT HEX$(POINT(0, 0))
SYSTEM
