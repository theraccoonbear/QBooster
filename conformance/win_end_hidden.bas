' END with $SCREENHIDE in a program without $CONSOLE: no prompt, no wait, no key needed; it just ends (docs/adr/1628-*.md)
' window
$SCREENHIDE
DIM f AS INTEGER
f = FREEFILE
OPEN "/dev/stdout" FOR APPEND AS #f
PRINT #f, "before END"
END
PRINT #f, "not reached"
