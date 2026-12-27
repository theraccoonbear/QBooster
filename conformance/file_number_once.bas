' PRINT #, PRINT # USING and WRITE # evaluate the file number once per statement; TAB and SPC count in the file for the whole statement, also inside a FUNCTION an item calls
$CONSOLE:ONLY
DIM l AS STRING, n AS LONG
OPEN "fnonce.tmp" FOR OUTPUT AS #1
PRINT #f, "a"; 1; "b"
PRINT
PRINT #f, "a", "b"; 2
PRINT
PRINT #f,
PRINT
PRINT #f, USING "##.# &"; 1.5; "x"; 2.5; "y"
PRINT
PRINT #f, USING "###"; 7
PRINT
WRITE #f, 1, 2
PRINT
WRITE #f, "s"
PRINT
WRITE #f,
PRINT
PRINT #f, g$; "k"
PRINT
PRINT #f, "x"; h$; "y"
PRINT
PRINT #f, TAB(5); "t"
PRINT
PRINT #f, SPC(2); "s"
PRINT
WRITE #f, TAB(4), SPC(3)
PRINT
CLOSE
OPEN "fnonce.tmp" FOR BINARY AS #1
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
PRINT LEN(TAB(5)); LEN(SPC(3))
KILL "fnonce.tmp"
SYSTEM
FUNCTION f
    PRINT "f";
    f = 1
END FUNCTION
FUNCTION g$
    g$ = "ab" + TAB(10)
END FUNCTION
FUNCTION h$
    h$ = SPC(4)
END FUNCTION
