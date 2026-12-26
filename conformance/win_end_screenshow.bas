' END after $SCREENHIDE and _SCREENSHOW in a program without $CONSOLE: the window is shown, so END waits for a key (docs/adr/1628-*.md)
' window
'> wait ready
'> tap Escape
'> tap Escape
$SCREENHIDE
DIM f AS INTEGER
f = FREEFILE
OPEN "/dev/stdout" FOR APPEND AS #f
PRINT #f, "before _SCREENSHOW"
_SCREENSHOW
OPEN "ready" FOR OUTPUT AS #2: CLOSE #2
END
