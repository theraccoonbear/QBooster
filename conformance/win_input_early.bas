' Keys typed while the program is busy: the INPUT after it takes them, up to its Enter, and INKEY$ gives the rest; input typed into the window (docs/adr/1599-*.md)
' window
' realtime-input
$CONSOLE
'> wait ready
'> tap a
'> tap b
'> tap Return
'> tap c
'> tap d
'> wait again
'> tap x
'> tap y
'> tap Return
DIM s AS STRING, a AS STRING, k AS STRING, n AS LONG
SCREEN 0
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
_DELAY 1.5
INPUT a
s = "[" + a + "] inkey"
FOR n = 1 TO 3
    k = INKEY$
    IF LEN(k) THEN s = s + STR$(ASC(k)) ELSE s = s + " none"
NEXT
OPEN "again" FOR OUTPUT AS #1: CLOSE #1
_DELAY 1.5
LINE INPUT a
s = s + " [" + a + "]" + STR$(LEN(INKEY$))
_DEST _CONSOLE
PRINT s
SYSTEM
