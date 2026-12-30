' A text page in a window when automatic display is off: only what was on the page at a _DISPLAY is shown, and _AUTODISPLAY shows the rest (the cursor is hidden, its phase would be the clock's at the _DISPLAY) (docs/adr/1655-*.md)
' args: manual|auto
SCREEN 0
a$ = COMMAND$
LOCATE , , 0
_DISPLAY ' the first one can show a half-drawn page in qb64pe (docs/adr/1655-*.md)
COLOR 14, 1
PRINT "shown by _DISPLAY"
_DISPLAY
_DELAY 0.2
COLOR 12, 2
PRINT "not shown while _DISPLAY is the mode"
IF a$ = "auto" THEN _AUTODISPLAY
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
