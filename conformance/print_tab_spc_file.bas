' TAB(n) and SPC(n) inside PRINT # and WRITE #: they count from the file's column with no width (TAB past the column starts a new line with CR LF), and a file number that names no open file counts from column 1
$CONSOLE:ONLY
DIM l AS STRING, n AS LONG
ON ERROR GOTO h
OPEN "tabspc.tmp" FOR OUTPUT AS #1
PRINT #1, TAB(5); "a"; TAB(10); "b"
PRINT #1, "abcdef"; TAB(3); "c"
PRINT #1, 12; TAB(8); "d", TAB(20); "e"
PRINT #1, SPC(3); "f"; SPC(100); "g"
PRINT #1, TAB(100); "h"
PRINT #1, "abc"; LEN(TAB(10)); LEN(SPC(90))
PRINT #1, TAB(0); "i"; TAB(-3); "j"
PRINT #1, "xy";
PRINT #1, TAB(6); "k"
WRITE #1, TAB(3), SPC(2), "w"
WRITE #1, "abc", TAB(3)
PRINT #1, TAB(40000); "after"
PRINT #1, SPC(-40000); "after"
PRINT #9, TAB(4); "x"
PRINT LEN(TAB(5)); LEN(SPC(90))
CLOSE #1
OPEN "tabspc.tmp" FOR BINARY AS #1
l = SPACE$(LOF(1))
GET #1, , l
CLOSE #1
FOR n = 1 TO LEN(l)
    SELECT CASE ASC(l, n)
        CASE 13: PRINT "<CR>";
        CASE 10: PRINT "<LF>"
        CASE ELSE: PRINT MID$(l, n, 1);
    END SELECT
NEXT
KILL "tabspc.tmp"
SYSTEM
h:
PRINT "error"; ERR; "line"; _ERRORLINE
RESUME NEXT
