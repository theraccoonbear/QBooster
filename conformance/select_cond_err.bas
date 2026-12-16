' SELECT CASE selectors and CASE expressions (value, list, TO, IS) and WHILE, DO WHILE, DO UNTIL and LOOP UNTIL conditions that raise a handled error (subscript out of range) under ON ERROR ... RESUME NEXT: the line reported and which branch runs
$CONSOLE:ONLY
DIM a(1 TO 4) AS INTEGER
DIM i AS INTEGER, n AS INTEGER
ON ERROR GOTO handler
a(1) = 10
i = 7

PRINT "-- selector raises"
SELECT CASE a(i)
    CASE 1: PRINT "case 1"
    CASE 10: PRINT "case 10"
    CASE ELSE: PRINT "case else"
END SELECT
PRINT "after 1"

PRINT "-- selector raises, no CASE matches"
SELECT CASE a(i)
    CASE 1: PRINT "case 1"
    CASE 2
        PRINT "case 2"
END SELECT
PRINT "after 2"

PRINT "-- CASE value raises"
SELECT CASE i
    CASE 1: PRINT "case 1"
    CASE a(i)
        PRINT "case a(i) a"
        PRINT "case a(i) b"
    CASE 7: PRINT "case 7"
END SELECT
PRINT "after 3"

PRINT "-- CASE list item raises"
SELECT CASE i
    CASE 1, a(i), 3: PRINT "case list"
    CASE 7: PRINT "case 7"
END SELECT
PRINT "after 4"

PRINT "-- CASE range raises"
SELECT CASE i
    CASE 1 TO a(i): PRINT "case to"
    CASE ELSE: PRINT "case else"
END SELECT
PRINT "after 5"

PRINT "-- CASE IS raises"
SELECT CASE i
    CASE IS > a(i): PRINT "case is"
    CASE ELSE: PRINT "case else"
END SELECT
PRINT "after 6"

PRINT "-- string selector raises"
SELECT CASE STR$(a(i))
    CASE " 10": PRINT "case 10"
    CASE ELSE: PRINT "case else"
END SELECT
PRINT "after 7"

PRINT "-- loops"
n = 0
WHILE a(i)
    n = n + 1
    IF n > 2 THEN EXIT WHILE
WEND
PRINT "WHILE:"; n
n = 0
DO WHILE a(i) = 0
    n = n + 1
    IF n > 2 THEN EXIT DO
LOOP
PRINT "DO WHILE:"; n
n = 0
DO UNTIL a(i)
    n = n + 1
    IF n > 2 THEN EXIT DO
LOOP
PRINT "DO UNTIL:"; n
n = 0
DO
    n = n + 1
    IF n > 2 THEN EXIT DO
LOOP UNTIL a(i) = 0
PRINT "LOOP UNTIL:"; n
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR; "at line"; _ERRORLINE
RESUME NEXT
