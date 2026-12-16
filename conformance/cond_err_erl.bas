' ERL for IF/ELSEIF, SELECT CASE and loop conditions that raise a handled error (subscript out of range) under ON ERROR ... RESUME NEXT, in a program with line numbers
$CONSOLE:ONLY
DIM a(1 TO 4) AS INTEGER
DIM i AS INTEGER, n AS INTEGER
ON ERROR GOTO 900
a(1) = 10
i = 7
100 IF a(i) > 0 THEN PRINT "if"
110 IF i = 0 THEN
    PRINT "if"
120 ELSEIF a(i) > 0 THEN
    PRINT "elseif true"
END IF
130 IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) > 100 THEN
    PRINT "elseif false"
ELSE
140 PRINT "else"
END IF
200 SELECT CASE a(i)
    CASE 10: PRINT "case 10"
END SELECT
210 SELECT CASE i
    CASE a(i): PRINT "case a(i)"
    CASE ELSE: PRINT "case else"
END SELECT
n = 0
300 WHILE a(i)
    n = n + 1
    IF n > 1 THEN EXIT WHILE
WEND
n = 0
310 DO
    n = n + 1
    IF n > 1 THEN EXIT DO
320 LOOP UNTIL a(i)
PRINT "done"
SYSTEM

900 PRINT "error"; ERR; "ERL"; ERL; "line"; _ERRORLINE
RESUME NEXT
