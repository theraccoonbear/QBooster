' END inside a SUB of a program without $CONSOLE: the same wait for a key (docs/adr/1628-*.md)
' window
'> wait ready
'> tap a
'> tap a
DECLARE SUB leave ()
DIM f AS INTEGER
f = FREEFILE
OPEN "/dev/stdout" FOR APPEND AS #f
PRINT #f, "before leave"
leave
PRINT #f, "not reached"
SYSTEM

SUB leave
    OPEN "ready" FOR OUTPUT AS #2: CLOSE #2
    END
END SUB
