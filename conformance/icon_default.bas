' _ICON with no argument in a program with a window: the built-in icons are two 32-bit images (16 by 16, 32 by 32) made on the first call and kept, so later images take later handles; freeing one makes the next call error 258, and a new image in its slot is used as the icon
' window
$CONSOLE
$SCREENHIDE
DIM SHARED er AS LONG
DIM img AS LONG, a AS LONG, b AS LONG, c AS LONG, d AS LONG, e AS LONG, f AS LONG, w AS LONG, ht AS LONG
ON ERROR GOTO oops
img = _NEWIMAGE(64, 48, 32)
SCREEN img
_DEST _CONSOLE
a = _NEWIMAGE(4, 4, 32)
PRINT "before"; img; a
_FREEIMAGE a
er = 0: _ICON: PRINT "first"; er
a = _NEWIMAGE(4, 4, 32)
b = _NEWIMAGE(4, 4, 32)
PRINT "after"; a; b
er = 0: _ICON: PRINT "second"; er
c = _NEWIMAGE(4, 4, 32)
PRINT "third image"; c
FOR d = a + 1 TO a - 3 STEP -1
    w = -1: ht = -1
    er = 0
    w = _WIDTH(d): ht = _HEIGHT(d)
    PRINT "handle"; d; w; ht; er
NEXT
_FREEIMAGE a
_FREEIMAGE b
er = 0: _ICON: PRINT "after freeing two"; er
e = _NEWIMAGE(4, 4, 32)
f = _NEWIMAGE(5, 5, 32)
PRINT "new images"; e; f
er = 0: _ICON: PRINT "slots taken again"; er
er = 0: _ICON e: PRINT "one"; er
SYSTEM
oops:
er = ERR
RESUME NEXT
