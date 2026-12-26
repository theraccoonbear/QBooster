' A text page in a window: the cursor LOCATE shows, by font, start and stop scan lines (every rule of libqb's cursor drawing: no cursor, one line, the line from the bottom, 2 and 3 lines from the bottom, half a cell, from a line to the bottom, start after stop), in the colour of the cell it is on, hidden, and held after a full row; both phases of the blink are compared (docs/adr/1655-*.md)
' args: 16 4 4|16 0 0|16 0 7|16 0 15|16 0 31|16 1 2|16 1 5|16 2 3|16 2 4|16 2 9|16 3 3|16 3 4|16 3 5|16 3 8|16 5 5|16 6 7|16 5 3|16 7 0|16 4 31|16 16 31|16 15 15|14 4 4|14 0 13|14 12 13|8 4 4|8 0 7|8 3 5|hide|hold
SCREEN 0
a$ = COMMAND$
COLOR 7, 0
PRINT "cursor "; a$
COLOR 12, 1
LOCATE 5, 10
PRINT "X";
LOCATE 5, 10, 1, 4, 4
IF a$ = "hide" THEN
    LOCATE 5, 10, 0
ELSEIF a$ = "hold" THEN
    LOCATE 7, 1
    COLOR 14, 4
    PRINT STRING$(80, "H");
    LOCATE , , 1, 0, 15
ELSE
    p = INSTR(a$, " ")
    q = INSTR(p + 1, a$, " ")
    f = VAL(LEFT$(a$, p - 1))
    s = VAL(MID$(a$, p + 1, q - p - 1))
    e = VAL(MID$(a$, q + 1))
    IF f <> 16 THEN _FONT f
    LOCATE 5, 10, 1, s, e
END IF
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
