' The window's title set before the first frame, as the window opens, and never changed
_TITLE "set before the window"
SCREEN 0
PRINT "early title"
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
