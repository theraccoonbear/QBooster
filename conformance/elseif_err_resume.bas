' IF/ELSEIF, SELECT CASE and loop conditions that raise a handled error (subscript out of range) under ON ERROR with RESUME to a label: the line reported and where execution goes on
$CONSOLE:ONLY
DIM a(1 TO 4) AS INTEGER
DIM i AS INTEGER, n AS INTEGER, stage AS INTEGER
ON ERROR GOTO handler
a(1) = 10
i = 7

stage = 1
IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) > 0 THEN
    PRINT "elseif true"
END IF
PRINT "not reached 1"
back1:
PRINT "back 1"

stage = 2
IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) > 100 THEN
    PRINT "elseif false"
ELSE
    PRINT "else"
END IF
PRINT "not reached 2"
back2:
PRINT "back 2"

stage = 3
IF i = 0 THEN
    PRINT "if"
ELSEIF a(i) > 100 THEN
    PRINT "elseif false"
ELSEIF i = 7 THEN
    PRINT "second elseif"
END IF
PRINT "not reached 3"
back3:
PRINT "back 3"

stage = 4
IF a(i) > 0 THEN
    PRINT "if"
END IF
PRINT "not reached 4"
back4:
PRINT "back 4"

stage = 5
SELECT CASE a(i)
    CASE 10: PRINT "case 10"
    CASE ELSE: PRINT "case else"
END SELECT
PRINT "not reached 5"
back5:
PRINT "back 5"

stage = 6
SELECT CASE i
    CASE 1: PRINT "case 1"
    CASE a(i): PRINT "case a(i)"
    CASE 7: PRINT "case 7"
END SELECT
PRINT "not reached 6"
back6:
PRINT "back 6"

stage = 7
n = 0
WHILE a(i)
    n = n + 1
    PRINT "while body"
    IF n > 2 THEN EXIT WHILE
WEND
PRINT "not reached 7"
back7:
PRINT "back 7"

stage = 8
n = 0
DO
    n = n + 1
    PRINT "do body"; n
    IF n > 2 THEN EXIT DO
LOOP UNTIL a(i)
PRINT "not reached 8"
back8:
PRINT "back 8"
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR; "at line"; _ERRORLINE; "stage"; stage
SELECT CASE stage
    CASE 1: RESUME back1
    CASE 2: RESUME back2
    CASE 3: RESUME back3
    CASE 4: RESUME back4
    CASE 5: RESUME back5
    CASE 6: RESUME back6
    CASE 7: RESUME back7
    CASE 8: RESUME back8
END SELECT
RESUME NEXT
