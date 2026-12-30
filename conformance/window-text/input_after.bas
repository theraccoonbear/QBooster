' After INPUT: the text cursor is hidden again where LOCATE hid it and shown where it asked for one; a program that uses _DISPLAY shows the page INPUT has left, scrolled by Enter, and nothing printed later (a _DISPLAY after INPUT, since what INPUT itself shows last can be older in qb64pe, docs/adr/1655-*.md); "ready" is written once INPUT has ended (docs/adr/1599-*.md)
' args: hidden|asked|7|13|display
'> wait asking
'> tap o
'> tap k
'> tap Return
a$ = COMMAND$
SELECT CASE a$
    CASE "7": SCREEN 7
    CASE "13": SCREEN 13
    CASE ELSE: SCREEN 0
END SELECT
IF a$ = "asked" THEN LOCATE , , 1, 4, 7 ELSE LOCATE , , 0
FOR i = 1 TO 24: PRINT " row"; i: NEXT
IF a$ = "display" THEN _DISPLAY
LOCATE 25, 2
_DELAY 0.3
OPEN "asking" FOR OUTPUT AS #9
CLOSE #9
INPUT "Name"; b$
IF a$ = "display" THEN _DISPLAY
_DELAY 0.3
IF a$ = "display" THEN LOCATE 10, 5: PRINT "not shown"
_DELAY 0.2
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
DO: _LIMIT 30: LOOP UNTIL _FILEEXISTS("done")
SYSTEM
