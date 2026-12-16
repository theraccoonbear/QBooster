' END in a windowed $CONSOLE program: what it prints on the console at exit
' window
$CONSOLE
$SCREENHIDE
SCREEN _NEWIMAGE(32, 16, 32)
_DEST _CONSOLE
PRINT "before end"
END
PRINT "not reached"
