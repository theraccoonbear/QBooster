' A text page in a window: SCREEN 0 with its default colours and text, no cursor (docs/adr/1655-*.md)
SCREEN 0
PRINT "Hello, text page"
PRINT
PRINT "0123456789 ABCDEFGHIJKLMNOPQRSTUVWXYZ abcdefghijklmnopqrstuvwxyz"
LOCATE 25, 1
PRINT "last row";
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
