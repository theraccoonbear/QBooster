' _MEMIMAGE of SCREEN pages by number (0 and a second page) on palette screens, and the IMAGE field of _MEMIMAGE without a handle: 0 before any call with one, then the handle of the last call that gave one (an invalid one included)
$CONSOLE:ONLY
DIM m AS _MEM, n AS _MEM
ON ERROR GOTO handler
SCREEN 13
PSET (3, 0), 77
m = _MEMIMAGE
r1 = m.IMAGE
m = _MEMIMAGE(0)
_DEST _CONSOLE
PRINT "no handle first:"; r1
PRINT "page 0:"; m.IMAGE; m.SIZE; m.ELEMENTSIZE; _MEMGET(m, m.OFFSET + 3, _UNSIGNED _BYTE)
img& = _NEWIMAGE(5, 5, 256)
n = _MEMIMAGE(img&)
_DEST 0
m = _MEMIMAGE
_DEST _CONSOLE
PRINT "no handle on page 0 after an image:"; m.IMAGE = img&; m.SIZE
n = _MEMIMAGE(-12345)
PRINT "invalid handle:"; n.IMAGE; n.SIZE
_DEST img&
m = _MEMIMAGE
_DEST _CONSOLE
PRINT "no handle after an invalid one:"; m.IMAGE; m.SIZE
SCREEN 12
SCREEN , , 1, 0
PSET (1, 1), 9
_DEST _CONSOLE
m = _MEMIMAGE(1)
n = _MEMIMAGE(0)
PRINT "page 1:"; m.SIZE; _MEMGET(m, m.OFFSET + 641, _UNSIGNED _BYTE); "page 0:"; n.SIZE; _MEMGET(n, n.OFFSET + 641, _UNSIGNED _BYTE); m.OFFSET = n.OFFSET
SYSTEM

handler:
_DEST _CONSOLE
PRINT "error"; ERR
RESUME NEXT
