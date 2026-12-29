' INPUT waiting for a key: the text page's cursor, shown even when LOCATE hid it, and a graphics image's own, a block that stays in the palette modes and a line that blinks in 256 and 32-bit colours; after the last column; in a program that uses _DISPLAY, whose window shows the prompt; the program writes "ready" and waits in INPUT, so the pictures are of the wait (xshot ends the program) (docs/adr/1599-*.md)
' args: text|hidden|shape|7|11|12|13|256|32|edge|display|displaytext
' xshot: -k
a$ = COMMAND$
SELECT CASE a$
    CASE "7": SCREEN 7
    CASE "11": SCREEN 11
    CASE "12": SCREEN 12
    CASE "13": SCREEN 13
    CASE "256": SCREEN _NEWIMAGE(320, 200, 256)
    CASE "32", "display": SCREEN _NEWIMAGE(320, 200, 32)
    CASE ELSE: SCREEN 0
END SELECT
IF a$ = "32" THEN COLOR _RGB32(255, 200, 0), _RGB32(0, 0, 100)
IF a$ = "hidden" THEN LOCATE , , 0
IF a$ = "shape" THEN LOCATE , , 1, 4, 7
IF LEFT$(a$, 7) = "display" THEN PRINT "shown": _DISPLAY
PRINT "INPUT "; a$
IF a$ = "edge" THEN LOCATE 5, 69
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
IF a$ = "12" OR a$ = "32" THEN
    LINE INPUT "Line:"; b$
ELSEIF a$ = "edge" THEN
    INPUT "ten chars", b$
ELSE
    INPUT "Name"; b$
END IF
SYSTEM
