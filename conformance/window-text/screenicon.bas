' _SCREENICON: the window is asked to be minimised, once it is open and before; as a function it asks nothing
' args: open | early | function
' xshot: -b
IF COMMAND$ = "early" THEN _SCREENICON
SCREEN 0
COLOR 14, 1
CLS
PRINT "minimise "; COMMAND$
_DELAY 0.5
IF COMMAND$ = "open" THEN _SCREENICON
IF COMMAND$ = "function" THEN PRINT _SCREENICON
_DELAY 0.5
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
