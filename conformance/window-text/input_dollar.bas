' INPUT$ waiting for a key: the page stays as it was, a text page with the cursor that LOCATE asked for or none, a graphics image without one; a program that uses _DISPLAY shows nothing more; the program writes "ready" and waits in INPUT$, so the pictures are of the wait (xshot ends the program) (docs/adr/1599-*.md)
' args: text|cursor|hidden|12|32|display|displaytext
' xshot: -k
a$ = COMMAND$
SELECT CASE a$
    CASE "12": SCREEN 12
    CASE "32", "display": SCREEN _NEWIMAGE(320, 200, 32)
    CASE ELSE: SCREEN 0
END SELECT
IF a$ = "cursor" THEN LOCATE , , 1, 4, 7
IF a$ = "hidden" THEN LOCATE , , 0
' (a space first: after _DISPLAY on a graphics image qb64pe's window here lacks some pixels of the left edge)
' (and one _DISPLAY before: the first one can show a half-drawn page in qb64pe, docs/adr/1655-*.md)
IF LEFT$(a$, 7) = "display" THEN _DISPLAY: PRINT " shown": _DISPLAY
PRINT "Press a key "; a$;
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
b$ = INPUT$(1)
SYSTEM
