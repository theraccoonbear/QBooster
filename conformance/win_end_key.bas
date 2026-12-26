' END in a shown window of a program without $CONSOLE, SCREEN 0: it waits for a key (the second tap backs up the first, which END drops if it arrives before the wait begins) and ends with status 0; input typed into the window (docs/adr/1628-*.md)
' window
'> wait ready
'> tap Escape
'> tap Escape
DIM f AS INTEGER
f = FREEFILE
OPEN "/dev/stdout" FOR APPEND AS #f
PRINT #f, "before END"
PRINT "text page"
OPEN "ready" FOR OUTPUT AS #2: CLOSE #2
END
PRINT #f, "not reached"
