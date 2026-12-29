' A text page in a window: the cursor and its shape that LOCATE sets while another page is written than the one shown; libqb gives them to images by the numbers of the pages there are (docs/adr/1655-*.md)
' args: 1 on|2 on|3 on|5 on|1 off|2 off|3 off|1 shape|2 shape|3 shape|3 copy|3 image|1 moved|3 moved
SCREEN 0
a$ = COMMAND$
IF INSTR(a$, "moved") THEN SCREEN _NEWIMAGE(80, 25, 0)
w = VAL(a$)
COLOR 7, 0
PRINT "cursor "; a$
LOCATE 5, 10
COLOR 12, 1
PRINT "X";
LOCATE 5, 10
IF INSTR(a$, "off") THEN LOCATE , , 1, 0, 15
IF INSTR(a$, "shape") THEN LOCATE , , 1, 4, 4
SCREEN , , w, 0
SELECT CASE MID$(a$, 3)
    CASE "on", "moved": LOCATE 7, 3, 1, 0, 15
    CASE "off": LOCATE 7, 3, 0
    CASE "shape": LOCATE 7, 3, , 0, 7
    CASE "copy"
        COLOR 14, 4
        PRINT "page"; w;
        LOCATE , , 1
        PCOPY w, 0
    CASE "image"
        _DEST _NEWIMAGE(80, 25, 0)
        LOCATE 7, 3, 1, 0, 15
END SELECT
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
