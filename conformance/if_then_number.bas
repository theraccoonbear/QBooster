' IF cond THEN number and ELSE number: a bare line number after THEN or ELSE is a GOTO, with and without the other branch, at the start of a line and after a colon
$CONSOLE:ONLY
DIM a AS LONG
a = 1
IF a = 1 THEN 100
PRINT "not skipped 100"
100 PRINT "line 100"
IF a = 2 THEN 200
PRINT "fell through 200"
200 PRINT "line 200"
IF a = 2 THEN 300 ELSE 400
PRINT "not skipped 400"
300 PRINT "line 300"
400 PRINT "line 400"
IF a = 1 THEN 500 ELSE PRINT "else 500"
PRINT "not skipped 500"
500 PRINT "line 500"
IF a = 2 THEN PRINT "then 600" ELSE 700
PRINT "not skipped 700"
700 PRINT "line 700"
PRINT "x": IF a = 1 THEN 800
PRINT "not skipped 800"
800 PRINT "line 800"
PRINT "y": IF a = 1 THEN 900 ELSE PRINT "else 900": PRINT "after else 900"
PRINT "not reached 900"
900 PRINT "line 900"
SYSTEM
