' ERL: the last line number passed before a handled error, on numbered lines, lines after them, text labels (where an error a false ELSEIF left pending is handled, and one on the first CASE's line), numbers on ELSE, END IF, CASE, END SELECT, NEXT, LOOP and WEND lines, the handler's own number, SUBs and FUNCTIONs, before any error and after RESUME; ERL is a DOUBLE
$CONSOLE:ONLY
DIM SHARED a(1 TO 4) AS INTEGER
DIM SHARED i AS INTEGER
DIM n AS INTEGER, k AS INTEGER
PRINT "before any error"; ERL
ON ERROR GOTO 900
i = 7
10 PRINT a(i)
PRINT "after RESUME NEXT"; ERL; ERR
PRINT a(i)
20 n = 1: PRINT a(i): n = 2
textlabel: PRINT a(i)
30
PRINT a(i)
40 IF i = 0 THEN
    PRINT "if"
41 ELSEIF i = 1 THEN
    PRINT "elseif"
42 ELSE
    PRINT a(i)
43 END IF
PRINT a(i)
IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) > 100 THEN
    PRINT "elseif"
ELSE
pending: PRINT "after the label"
END IF
50 SELECT CASE i
51 CASE 1
    PRINT "case 1"
52 CASE ELSE
    PRINT a(i)
53 END SELECT
PRINT a(i)
SELECT CASE i
caselabel: CASE 7
    PRINT a(i)
END SELECT
60 FOR k = 1 TO 1
    PRINT a(i)
61 NEXT
PRINT a(i)
70 DO
    n = n + 1
71 LOOP UNTIL n > 3
PRINT a(i)
n = 0
72 WHILE n < 1
    n = n + 1
73 WEND
PRINT a(i)
80 numbered
PRINT a(i)
81 n = numfunc
PRINT a(i)
70000 PRINT a(i)
PRINT ERL / 3
9999999999 PRINT a(i)
PRINT "end"; ERL
SYSTEM

900 PRINT "error"; ERR; "ERL"; ERL; "line"; _ERRORLINE
RESUME NEXT

SUB numbered
    PRINT a(i)
100 PRINT a(i)
    PRINT a(i)
END SUB

FUNCTION numfunc
    numfunc = a(i)
200 numfunc = a(i)
END FUNCTION
