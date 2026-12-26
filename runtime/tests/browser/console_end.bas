' browser: END's prompt waits for a line of console input; a page has none, so it reads the end of input at once and the program ends (docs/adr/1066-*.md)
$CONSOLE
$SCREENHIDE
_DEST _CONSOLE
PRINT "x"
END
