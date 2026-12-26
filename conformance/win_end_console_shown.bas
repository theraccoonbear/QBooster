' END in a shown window of a $CONSOLE program: the prompt is the window's, not the console's: it waits for a key and writes nothing more to the console (docs/adr/1628-*.md)
' window
'> wait ready
'> tap Escape
'> tap Escape
$CONSOLE
_DEST _CONSOLE
PRINT "before END"
OPEN "ready" FOR OUTPUT AS #2: CLOSE #2
END
