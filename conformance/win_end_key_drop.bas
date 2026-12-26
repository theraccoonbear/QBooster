' END drops the keys buffered before it, then waits for a new one: a is read by _KEYHIT and left in the INKEY$ buffer, which END clears (docs/adr/1628-*.md)
' window
'> wait r1
'> tap a
'> wait r2
'> tap Escape
'> tap Escape
DIM f AS INTEGER, k AS LONG, n AS LONG
f = FREEFILE
OPEN "/dev/stdout" FOR APPEND AS #f
OPEN "r1" FOR OUTPUT AS #2: CLOSE #2
DO
    k = _KEYHIT
    _DELAY 0.01
    n = n + 1
LOOP UNTIL k = 97 OR n > 1000
PRINT #f, "got a:"; k = 97
OPEN "r2" FOR OUTPUT AS #2: CLOSE #2
END
