' A text page set by _NEWIMAGE(w, h, 0) and SCREEN img: its size sets the window's (8 by 16 pixels a cell), and a text image of another size replacing it (docs/adr/1655-*.md)
' args: 40 25|100 30|132 50|20 10|80 25 40 12
SCREEN 0
a$ = COMMAND$ + " "
DO WHILE LEN(a$) > 0
    p = INSTR(a$, " ")
    w = VAL(LEFT$(a$, p - 1))
    a$ = MID$(a$, p + 1)
    p = INSTR(a$, " ")
    h = VAL(LEFT$(a$, p - 1))
    a$ = MID$(a$, p + 1)
    img& = _NEWIMAGE(w, h, 0)
    SCREEN img&
    COLOR 10, 2
    PRINT "image"; w; "x"; h
    COLOR 15, 1
    LOCATE h, 1
    PRINT "bottom";
    LOCATE 3, w - 3
    PRINT "ABCDE";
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
