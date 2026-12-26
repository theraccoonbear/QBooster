' A text page in a window: text scrolled off the page, CLS, LOCATE to a row and VIEW PRINT (docs/adr/1655-*.md)
' args: scroll|cls|view
SCREEN 0
a$ = COMMAND$
LOCATE , , 0
FOR i = 1 TO 40
    COLOR 1 + (i MOD 15), i MOD 8
    PRINT "line"; i
NEXT i
IF a$ = "cls" THEN
    COLOR 15, 4
    CLS
    PRINT "after CLS"
ELSEIF a$ = "view" THEN
    VIEW PRINT 5 TO 10
    FOR i = 1 TO 12
        PRINT "view"; i
    NEXT i
    CLS 2
    PRINT "view cleared"
END IF
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
