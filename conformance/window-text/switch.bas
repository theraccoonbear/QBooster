' A window across SCREEN changes: graphics screens and the text page one after another, the last of the sequence is compared (the window is resized to each screen: 640x480, 640x400, 320x200, 640x350 and so on) (docs/adr/1655-*.md)
' args: 0|12|13|12 0|0 12|12 0 12|13 0|0 13 0|9 0|7 0 7|12 0 12 0|0 0
SCREEN 0
a$ = COMMAND$ + " "
DO WHILE LEN(a$) > 0
    p = INSTR(a$, " ")
    m = VAL(LEFT$(a$, p - 1))
    a$ = MID$(a$, p + 1)
    SCREEN m
    IF m = 0 THEN
        COLOR 14, 1
        PRINT "text page after a graphics screen"
        COLOR 7, 0
        PRINT "THANKS FOR PLAYING!"
    ELSE
        CIRCLE (100, 100), 60, 4
        LINE (10, 10)-(150, 90), 2, BF
        PRINT "graphics"
    END IF
    _DELAY 0.2
LOOP
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
