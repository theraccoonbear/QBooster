' RESUME 0 (retry, as bare RESUME) for conditions not in elseif_err_retry: DO WHILE, DO UNTIL, LOOP WHILE, CASE with TO, IS and a list, a later CASE, and IF, ELSEIF and loop conditions inside a SUB and a FUNCTION
$CONSOLE:ONLY
DIM SHARED a(1 TO 4) AS INTEGER
DIM SHARED i AS INTEGER
DIM n AS INTEGER
ON ERROR GOTO handler
a(1) = 10: a(2) = 20: a(3) = 0

PRINT "-- DO WHILE"
i = 7: n = 0
DO WHILE a(i) = 20
    n = n + 1
    IF n > 2 THEN EXIT DO
LOOP
PRINT "after 1:"; n

PRINT "-- DO UNTIL"
i = 7: n = 0
DO UNTIL a(i) = 20
    n = n + 1
    IF n > 2 THEN EXIT DO
LOOP
PRINT "after 2:"; n

PRINT "-- LOOP WHILE"
i = 7: n = 0
DO
    n = n + 1
    IF n > 2 THEN EXIT DO
LOOP WHILE a(i) = 20
PRINT "after 3:"; n

PRINT "-- CASE TO"
i = 7
SELECT CASE 15
    CASE 1 TO a(i): PRINT "case to"
    CASE ELSE: PRINT "case else"
END SELECT

PRINT "-- CASE IS"
i = 7
SELECT CASE 15
    CASE IS > a(i): PRINT "case is"
    CASE ELSE: PRINT "case else"
END SELECT

PRINT "-- CASE list"
i = 7
SELECT CASE 20
    CASE 5, a(i): PRINT "case list"
    CASE ELSE: PRINT "case else"
END SELECT

PRINT "-- later CASE"
i = 7
SELECT CASE 20
    CASE 1: PRINT "case 1"
    CASE a(i): PRINT "case a(i)"
    CASE ELSE: PRINT "case else"
END SELECT

PRINT "-- in a SUB"
i = 7
conds
PRINT "-- in a FUNCTION"
i = 7
PRINT pick
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR; "at line"; _ERRORLINE
i = 2
RESUME 0

SUB conds
    IF a(i) = 20 THEN PRINT "sub if" ELSE PRINT "sub else"
    i = 7
    IF i = 0 THEN
        PRINT "sub if 2"
    ELSEIF a(i) = 0 THEN
        PRINT "sub elseif"
    ELSE
        PRINT "sub else 2"
    END IF
    i = 7
    WHILE a(i) = 0
        PRINT "sub while"
    WEND
    PRINT "sub end"
END SUB

FUNCTION pick
    IF a(i) = 20 THEN pick = 1 ELSE pick = 2
END FUNCTION
