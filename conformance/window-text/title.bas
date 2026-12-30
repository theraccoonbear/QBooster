' The window's title: _TITLE before the window opens, then changed after it shows (the last title is what xshot reads)
SCREEN 0
_TITLE "first title"
_DISPLAY ' the first one can show a half-drawn page in qb64pe (docs/adr/1655-*.md)
PRINT "title test"
_DISPLAY
_DELAY 0.2
_TITLE "Titel " + CHR$(195) + CHR$(188) + " second"
PRINT _TITLE$
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
