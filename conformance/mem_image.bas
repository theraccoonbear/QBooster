' (byte layouts: assumes a little-endian host, as every CI platform is) _MEMIMAGE of a 32-bit image: field values, pixel bytes (little-endian BGRA), edits through _MEMPUT visible to POINT and _PUTIMAGE, lifetime tied to the image
$CONSOLE:ONLY
DIM p1 AS LONG, p2 AS LONG, p3 AS LONG, img AS LONG, img2 AS LONG, m AS _MEM, m2 AS _MEM, k AS LONG, o AS _OFFSET, e AS _OFFSET, a AS _UNSIGNED _BYTE, v AS LONG
img = _NEWIMAGE(3, 2, 32)
m = _MEMIMAGE(img)
PRINT m.SIZE; m.TYPE; m.ELEMENTSIZE; m.IMAGE; m.SOUND; _MEMEXISTS(m)
_DEST img
PSET (1, 0), _RGBA32(10, 20, 30, 255)
PSET (2, 1), _RGBA32(200, 100, 50, 128)
_DEST _CONSOLE
FOR k = 0 TO 7
    PRINT RIGHT$("0" + HEX$(_MEMGET(m, m.OFFSET + 4 + k, _UNSIGNED _BYTE)), 2);
NEXT
PRINT
o = m.OFFSET + 3
e = m.OFFSET + m.SIZE
DO WHILE o < e
    a = _MEMGET(m, o, _UNSIGNED _BYTE)
    v = a
    a = v * 3 \ 4
    _MEMPUT m, o, a
    o = o + 4
LOOP
_SOURCE img
p1 = POINT(1, 0): p2 = POINT(2, 1): p3 = POINT(0, 0)
_SOURCE _CONSOLE
PRINT HEX$(p1); " "; HEX$(p2); " "; HEX$(p3)
_MEMPUT m, m.OFFSET, &HFF00FF00~& AS _UNSIGNED LONG
_SOURCE img
p1 = POINT(0, 0)
_SOURCE _CONSOLE
PRINT HEX$(p1)
m2 = _MEMIMAGE(img)
PRINT _MEMEXISTS(m2); m2.OFFSET = m.OFFSET; m2.SIZE
_DEST img
m2 = _MEMIMAGE
_DEST _CONSOLE
PRINT m2.IMAGE; m2.SIZE
img2 = _NEWIMAGE(2, 2, 32)
m2 = _MEMIMAGE(img2)
PRINT m2.SIZE; m2.IMAGE
_MEMFREE m2
PRINT "after memfree"; _MEMEXISTS(m2)
_FREEIMAGE img
PRINT "after freeimage"; _MEMEXISTS(m); _MEMEXISTS(m2)
_FREEIMAGE img2
SYSTEM
