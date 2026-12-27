' A text page in a window: every foreground 0 to 15 on every background 0 to 7, then the foregrounds 16 to 31 (attribute bit 7, which flashes with the window's clock) on every background; both phases of the flash are compared (docs/adr/1655-*.md)
SCREEN 0
FOR b = 0 TO 7
    FOR f = 0 TO 15
        COLOR f, b
        PRINT " ## ";
    NEXT f
    PRINT
NEXT b
FOR b = 0 TO 7
    FOR f = 16 TO 31
        COLOR f, b
        PRINT " ## ";
    NEXT f
    PRINT
NEXT b
COLOR 7, 0
PRINT "done";
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
