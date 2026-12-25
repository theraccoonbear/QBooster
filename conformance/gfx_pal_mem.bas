' (byte layouts: assumes a little-endian host, as every CI platform is) _MEMIMAGE of a palette image: field values (one byte per pixel), pixel bytes, edits through _MEMPUT visible to POINT and _PUTIMAGE, lifetime tied to the image
$CONSOLE:ONLY
DIM img AS LONG, dst AS LONG, m AS _MEM, k AS LONG, a AS _UNSIGNED _BYTE, p1 AS LONG, p2 AS LONG, p3 AS LONG, o AS _OFFSET
img = _NEWIMAGE(3, 2, 256)
m = _MEMIMAGE(img)
PRINT m.SIZE; m.TYPE; m.ELEMENTSIZE; m.IMAGE; m.SOUND; _MEMEXISTS(m)
_DEST img
PSET (1, 0), 10
PSET (2, 1), 200
_DEST _CONSOLE
FOR k = 0 TO 5
    PRINT RIGHT$("0" + HEX$(_MEMGET(m, m.OFFSET + k, _UNSIGNED _BYTE)), 2);
NEXT
PRINT
_MEMPUT m, m.OFFSET, 77 AS _UNSIGNED _BYTE
_MEMPUT m, m.OFFSET + 5, 255 AS _UNSIGNED _BYTE
_SOURCE img
p1 = POINT(0, 0): p2 = POINT(2, 1): p3 = POINT(1, 0)
_SOURCE _CONSOLE
PRINT p1; p2; p3
dst = _NEWIMAGE(3, 2, 32)
_PUTIMAGE (0, 0), img, dst
_SOURCE dst
PRINT HEX$(POINT(0, 0)); " "; HEX$(POINT(2, 1)); " "; HEX$(POINT(1, 0))
_SOURCE _CONSOLE
_DEST img
m = _MEMIMAGE
_DEST _CONSOLE
PRINT m.IMAGE; m.SIZE
_FREEIMAGE img
PRINT "after freeimage"; _MEMEXISTS(m)
SYSTEM
