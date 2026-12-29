' Closing the window while INPUT waits in a program that has used _EXIT: INPUT goes on, and _EXIT tells of the request after it; typed and closed as a person does (docs/adr/1599-*.md)
' window
' realtime-input
$CONSOLE
'> wait ready
'> tap a
'> tap b
'> close
'> tap c
'> tap d
'> tap Return
DIM n AS LONG
_DEST _CONSOLE
PRINT "before"; _EXIT
_DEST 0
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
INPUT a$
n = _EXIT
_DEST _CONSOLE
PRINT "after ["; a$; "]"; n; _EXIT
SYSTEM
