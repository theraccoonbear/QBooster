' _ICON in a $CONSOLE:ONLY program: every form is accepted and does nothing, a bad handle included (libqb compiles sub__icon out), and no image is made
$CONSOLE:ONLY
DIM er AS LONG, img AS LONG, h AS LONG
ON ERROR GOTO oops
img = _NEWIMAGE(8, 8, 32)
PRINT "image"; img
er = 0: _ICON: PRINT "none"; er
h = _NEWIMAGE(8, 8, 32)
PRINT "next image"; h
er = 0: _ICON img: PRINT "one"; er
er = 0: _ICON img, h: PRINT "two"; er
er = 0: _ICON (img), (h): PRINT "parenthesised"; er
er = 0: _ICON img + 0, h * 1: PRINT "expressions"; er
er = 0: _ICON -999: PRINT "bad one"; er
er = 0: _ICON img, -999: PRINT "bad second"; er
er = 0: _ICON -999, img: PRINT "bad first"; er
er = 0: _ICON 0: PRINT "page 0"; er
er = 0: _ICON 7: PRINT "page 7"; er
er = 0: _ICON 1.5, 2.5: PRINT "floats"; er
IF er = 0 THEN _ICON img ELSE PRINT "never"
IF er <> 0 THEN PRINT "never" ELSE _ICON
_ICON: _ICON img: _ICON img, img: PRINT "colons"; er
_ICON ' trailing comment
_ICON img ' trailing comment
h = _NEWIMAGE(8, 8, 32)
PRINT "last image"; h
SYSTEM
oops:
er = ERR
RESUME NEXT
