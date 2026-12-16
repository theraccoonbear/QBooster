' Falling off the end of a windowed $CONSOLE program: what it prints on the console at exit
' window
$CONSOLE
$SCREENHIDE
SCREEN _NEWIMAGE(32, 16, 32)
_DEST _CONSOLE
PRINT "last line"
