' Under $ASSERTS:CONSOLE asserts are on and the program has a console as with $CONSOLE; results through _DEST _CONSOLE
' window
$ASSERTS:CONSOLE
$SCREENHIDE
_DEST _CONSOLE
PRINT "console"
_ASSERT 1
PRINT "passed"
_ASSERT -1, "message"
PRINT "passed with a message"
SYSTEM
