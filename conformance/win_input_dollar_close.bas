' Closing the window while INPUT$ waits ends the program: nothing after the INPUT$ runs, status 0; typed and closed as a person does (docs/adr/1599-*.md)
' window
' realtime-input
$CONSOLE
'> wait ready
'> tap a
'> tap b
'> close
_DEST _CONSOLE
PRINT "before"
_DEST 0
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
a$ = INPUT$(3)
_DEST _CONSOLE
PRINT "after ["; a$; "]"
SYSTEM 3
