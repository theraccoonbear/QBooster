' IF cond GOTO label with no THEN: a label and a line number, with and without ELSE, at the start of a line, after a colon and inside a block IF
$CONSOLE:ONLY
DIM a AS LONG
a = 1
IF a = 1 GOTO l1
PRINT "not skipped 1"
l1: PRINT "l1"
IF a = 2 GOTO l2
PRINT "fell through 2"
l2:
IF a = 1 GOTO l3 ELSE PRINT "else 3"
PRINT "not skipped 3"
l3: PRINT "l3"
IF a = 2 GOTO l4 ELSE PRINT "else 4"
PRINT "after else 4"
l4:
IF a = 2 GOTO l5 ELSE GOTO l6
PRINT "not skipped 5"
l5: PRINT "l5"
l6: PRINT "l6"
PRINT "x": IF a = 1 GOTO l7
PRINT "not skipped 7"
l7: PRINT "l7"
PRINT "y": IF a = 3 GOTO l8 ELSE PRINT "else 8": PRINT "after else 8"
l8:
IF a = 1 GOTO 100
PRINT "not skipped 100"
100 PRINT "line 100"
IF a = 2 GOTO 200 ELSE GOTO 300
PRINT "not skipped 300"
200 PRINT "line 200"
300 PRINT "line 300"
IF a = 1 AND a < 5 GOTO l9
PRINT "not skipped 9"
l9: PRINT "l9"
IF a = 1 THEN
    IF a > 0 GOTO l10
    PRINT "not skipped 10"
    l10: PRINT "l10"
END IF
IF a = 1 GOTO l11: PRINT "after goto on the line"
PRINT "not reached 11"
l11: PRINT "l11"
SYSTEM
