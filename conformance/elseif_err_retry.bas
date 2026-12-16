' IF/ELSEIF, SELECT CASE and loop conditions that raise a handled error (subscript out of range) under ON ERROR with RESUME (retry) after the handler fixes the subscript: which statement runs again
$CONSOLE:ONLY
DIM SHARED a(1 TO 4) AS INTEGER
DIM SHARED i AS INTEGER
DIM n AS INTEGER
ON ERROR GOTO handler
a(1) = 10: a(2) = 20: a(3) = 0

PRINT "-- IF condition"
i = 7
IF a(i) = 20 THEN
    PRINT "if"
ELSE
    PRINT "else"
END IF
PRINT "after 1"

PRINT "-- single-line IF"
i = 7
IF a(i) = 20 THEN PRINT "then" ELSE PRINT "else"
PRINT "after 2"

PRINT "-- ELSEIF, true before the retry"
i = 7
IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) > 0 THEN
    PRINT "elseif"
ELSE
    PRINT "else"
END IF
PRINT "after 3"

PRINT "-- ELSEIF, false before the retry"
i = 7
IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) = 20 THEN
    PRINT "elseif"
ELSE
    PRINT "else a"
    PRINT "else b"
END IF
PRINT "after 4"

PRINT "-- second ELSEIF"
i = 7
IF i = 0 THEN
    PRINT "if"
ELSEIF i = 1 THEN
    PRINT "elseif 1"
ELSEIF a(i) > 0 THEN
    PRINT "elseif 2"
END IF
PRINT "after 5"

PRINT "-- SELECT CASE selector"
i = 7
SELECT CASE a(i)
    CASE 10: PRINT "case 10"
    CASE 20: PRINT "case 20"
END SELECT
PRINT "after 6"

PRINT "-- CASE expression"
i = 7
n = 20
SELECT CASE n
    CASE a(i): PRINT "case a(i)"
    CASE ELSE: PRINT "case else"
END SELECT
PRINT "after 7"

PRINT "-- WHILE"
i = 7
n = 0
WHILE a(i) = 20
    n = n + 1
    IF n > 2 THEN EXIT WHILE
WEND
PRINT "after 8:"; n

PRINT "-- LOOP UNTIL"
i = 7
n = 0
DO
    n = n + 1
    IF n > 2 THEN EXIT DO
LOOP UNTIL a(i) = 20
PRINT "after 9:"; n
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR; "at line"; _ERRORLINE
i = 2
RESUME
