' Falling off the end of a program without $CONSOLE, in a shown window: the same wait for a key (docs/adr/1628-*.md)
' window
'> wait ready
'> tap Return
'> tap Return
DIM f AS INTEGER
f = FREEFILE
OPEN "/dev/stdout" FOR APPEND AS #f
PRINT #f, "last line"
OPEN "ready" FOR OUTPUT AS #2: CLOSE #2
