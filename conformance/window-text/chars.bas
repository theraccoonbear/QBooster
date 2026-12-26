' A text page in a window: every printable character of the built-in fonts 16, 14 and 8 (_FONT) and of the double-width font of WIDTH 40, in 16 columns (docs/adr/1655-*.md)
' args: 16|14|8|w40
SCREEN 0
a$ = COMMAND$
IF a$ = "14" THEN _FONT 14
IF a$ = "8" THEN _FONT 8
IF a$ = "w40" THEN WIDTH 40, 25
FOR n = 1 TO 255
    IF n < 7 OR n > 13 THEN
        IF n < 28 OR n > 31 THEN
            r = 1 + (n \ 16)
            c = 1 + 2 * (n MOD 16)
            LOCATE r, c
            COLOR 7 + (n MOD 8), n MOD 3
            PRINT CHR$(n);
        END IF
    END IF
NEXT n
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
