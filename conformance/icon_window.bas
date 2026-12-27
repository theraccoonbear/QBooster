' _ICON in a program with a window: every form, the two image handles the no-argument form makes and keeps, and the errors of a bad handle (258 not an image, 5 a text image)
' window
$CONSOLE
$SCREENHIDE
DIM SHARED er AS LONG
DIM img AS LONG, small AS LONG, txt AS LONG, pal AS LONG, h AS LONG, h2 AS LONG, a AS LONG, b AS LONG
ON ERROR GOTO oops
img = _NEWIMAGE(64, 48, 32)
SCREEN img
_DEST _CONSOLE
small = _NEWIMAGE(16, 16, 32)
txt = _NEWIMAGE(80, 25, 0)
pal = _NEWIMAGE(32, 32, 256)
PRINT "images"; img; small; txt; pal
er = 0: _ICON img: PRINT "one"; er
er = 0: _ICON img, small: PRINT "two"; er
er = 0: _ICON (img), (small): PRINT "parenthesised"; er
er = 0: _ICON img + 0, small * 1: PRINT "expressions"; er
er = 0: _ICON pal: PRINT "palette image"; er
er = 0: _ICON img, pal: PRINT "palette small"; er
er = 0: _ICON 0: PRINT "screen page 0"; er
er = 0: _ICON 0.4: PRINT "page 0.4"; er
er = 0: _ICON img, 0: PRINT "small page 0"; er
h = _NEWIMAGE(8, 8, 32)
PRINT "before page 3"; h
_FREEIMAGE h
er = 0: _ICON 3: PRINT "page 3"; er
h = _NEWIMAGE(8, 8, 32)
PRINT "after page 3"; h
er = 0: _ICON -999: PRINT "bad one"; er
er = 0: _ICON img, -999: PRINT "bad small"; er
er = 0: _ICON -999, img: PRINT "bad first"; er
er = 0: _ICON -999, -888: PRINT "both bad"; er
er = 0: _ICON txt: PRINT "text image"; er
er = 0: _ICON img, txt: PRINT "text small"; er
er = 0: _ICON txt, img: PRINT "text first"; er
er = 0: _ICON txt, -999: PRINT "text then bad"; er
er = 0: _ICON -999, txt: PRINT "bad then text"; er
_FREEIMAGE small
er = 0: _ICON small: PRINT "freed image"; er
er = 0: _ICON img, small: PRINT "freed small"; er
a = _NEWIMAGE(8, 8, 32)
PRINT "reused handle"; a
er = 0: _ICON small: PRINT "freed handle taken by another image"; er
SYSTEM
oops:
er = ERR
RESUME NEXT
