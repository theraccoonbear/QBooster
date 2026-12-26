' END in a shown window of a program without $CONSOLE, on a 32-bit graphics screen: it waits for a key and ends with status 0 (docs/adr/1628-*.md)
' window
'> wait ready
'> tap space
'> tap space
DIM f AS INTEGER
f = FREEFILE
OPEN "/dev/stdout" FOR APPEND AS #f
SCREEN _NEWIMAGE(64, 48, 32)
PRINT #f, "before END"
PSET (3, 4), _RGB32(10, 20, 30)
OPEN "ready" FOR OUTPUT AS #2: CLOSE #2
END
