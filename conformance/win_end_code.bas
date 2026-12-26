' END with an exit code in a shown window of a program without $CONSOLE: it waits for a key, then the status is the code (docs/adr/1628-*.md, ADR-1557)
' window
'> wait ready
'> tap Escape
'> tap Escape
DIM f AS INTEGER
f = FREEFILE
OPEN "/dev/stdout" FOR APPEND AS #f
PRINT #f, "before END 7"
OPEN "ready" FOR OUTPUT AS #2: CLOSE #2
END 7
