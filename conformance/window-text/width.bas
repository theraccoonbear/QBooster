' A text page in a window after WIDTH: the sizes of the window for 40 and 80 columns and 25, 43 and 50 rows (the font the size picks, the double-width fonts for 40 columns), a ruler and coloured text in each (docs/adr/1655-*.md)
' args: 80 25|40 25|80 43|40 43|80 50|40 50|80 30|40 12
SCREEN 0
a$ = COMMAND$
p = INSTR(a$, " ")
w = VAL(LEFT$(a$, p - 1))
h = VAL(MID$(a$, p + 1))
WIDTH w, h
FOR i = 1 TO w
    LOCATE 1, i
    PRINT CHR$(48 + i MOD 10);
NEXT i
COLOR 14, 1
LOCATE 2, 1
PRINT "WIDTH "; w; ","; h;
COLOR 12, 3
LOCATE 3, 1
PRINT "ABCDEFGHIJKLMNOPQRSTUVWXYZ abcdefghijklmnopqrstuvwxyz"
COLOR 15, 4
LOCATE h, 1
PRINT "last row";
LOCATE h, w
PRINT "R";
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
