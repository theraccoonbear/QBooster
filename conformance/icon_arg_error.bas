' _ICON whose argument raises an error does nothing: the error is the argument's, no SCREEN page is made for the handle the argument came to (the next image takes the handle it would have had), in either argument
' window
$CONSOLE
$SCREENHIDE
DIM SHARED er AS LONG
DIM a(3) AS LONG, k AS LONG, img AS LONG, h AS LONG
ON ERROR GOTO oops
img = _NEWIMAGE(64, 48, 32)
SCREEN img
_DEST _CONSOLE
k = 99
h = _NEWIMAGE(8, 8, 32): PRINT "before"; h
_FREEIMAGE h
er = 0: _ICON 3 + a(k): PRINT "one"; er
h = _NEWIMAGE(8, 8, 32): PRINT "after one"; h
_FREEIMAGE h
er = 0: _ICON 4 + a(k), img: PRINT "main"; er
h = _NEWIMAGE(8, 8, 32): PRINT "after main"; h
_FREEIMAGE h
er = 0: _ICON img, 5 + a(k): PRINT "small"; er
h = _NEWIMAGE(8, 8, 32): PRINT "after small"; h
_FREEIMAGE h
er = 0: _ICON 3: PRINT "good page"; er
h = _NEWIMAGE(8, 8, 32): PRINT "after good page"; h
SYSTEM
oops:
er = ERR
RESUME NEXT
