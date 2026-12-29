' Keys typed while the program is busy: INPUT$ takes the oldest n of them, INKEY$ gives the rest, and an INPUT$ for more than were typed waits for the others; input typed into the window (docs/adr/1599-*.md)
' window
' realtime-input
$CONSOLE
'> wait ready
'> tap a
'> tap b
'> tap c
'> tap d
'> tap e
'> wait again
'> tap x
'> tap y
'> wait more
'> tap z
DIM s AS STRING, k AS STRING, n AS LONG
SCREEN 0
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
_DELAY 1.5
s = "[" + INPUT$(3) + "] inkey"
FOR n = 1 TO 3
    k = INKEY$
    IF LEN(k) THEN s = s + STR$(ASC(k)) ELSE s = s + " none"
NEXT
OPEN "again" FOR OUTPUT AS #1: CLOSE #1
_DELAY 1.5
OPEN "more" FOR OUTPUT AS #1: CLOSE #1
s = s + " [" + INPUT$(3) + "]"
s = s + STR$(LEN(INKEY$))
_DEST _CONSOLE
PRINT s
SYSTEM
