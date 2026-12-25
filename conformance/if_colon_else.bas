' ELSE after a colon in a single-line IF: one statement or several in each branch, nested IFs on one line, GOTO and line-number branches
$CONSOLE:ONLY
DIM a AS LONG, b AS LONG
a = 1: b = 1
IF a = 1 THEN PRINT "t1": ELSE PRINT "e1"
IF a = 2 THEN PRINT "t2": ELSE PRINT "e2"
IF a = 1 THEN PRINT "a3": PRINT "b3": ELSE PRINT "c3": PRINT "d3"
IF a = 2 THEN PRINT "a4": PRINT "b4": ELSE PRINT "c4": PRINT "d4"
IF a = 1 THEN IF b = 1 THEN PRINT "x5": ELSE PRINT "y5": ELSE PRINT "z5"
b = 2
IF a = 1 THEN IF b = 1 THEN PRINT "x6": ELSE PRINT "y6": ELSE PRINT "z6"
a = 2
IF a = 1 THEN IF b = 1 THEN PRINT "x7": ELSE PRINT "y7": ELSE PRINT "z7"
a = 1
IF a = 1 THEN GOTO l8: ELSE PRINT "e8"
PRINT "not skipped 8"
l8: PRINT "l8"
IF a = 2 THEN GOTO l9: ELSE PRINT "e9"
l9: PRINT "l9"
IF a = 1 THEN PRINT "t10":
IF a = 2 THEN 110: ELSE PRINT "e11"
PRINT "not skipped 110"
110 PRINT "line 110"
PRINT "p": IF a = 2 THEN PRINT "t12": ELSE PRINT "e12"
IF a = 1 THEN PRINT "t13": ELSE : PRINT "e13"
IF a = 2 THEN PRINT "t14": ELSE : PRINT "e14"
SYSTEM
