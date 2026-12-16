' CLS and LOCATE in a windowed $CONSOLE program after _DEST _CONSOLE write the same sequences as in a $CONSOLE:ONLY program, and CLS with dest _CONSOLE clears the console while _DEST stays on the window
' window
$CONSOLE
$SCREENHIDE
_DEST _CONSOLE
PRINT "cls": CLS: PRINT "after"
PRINT "cls 1, 4": CLS 1, 4: PRINT "after"
PRINT "locate": LOCATE 2, 3: PRINT "after"
PRINT "locate row": LOCATE 2: PRINT "after"
DIM d AS LONG
_DEST 0
CLS , , _CONSOLE
d = _DEST
_DEST _CONSOLE
PRINT "dest"; d
SYSTEM
