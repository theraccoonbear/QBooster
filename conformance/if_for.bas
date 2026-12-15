' IF forms and FOR loops
$CONSOLE:ONLY
DIM i AS INTEGER, j AS INTEGER, x AS SINGLE, d AS DOUBLE, l AS LONG
i = 7
IF i > 5 THEN PRINT "big" ELSE PRINT "small"
IF i < 5 THEN PRINT "small" ELSE PRINT "big"
IF i = 7 THEN PRINT "seven": PRINT "still"
IF i THEN PRINT "nonzero"
IF 0 THEN PRINT "never"
IF i > 100 THEN
    PRINT "huge"
ELSEIF i > 5 THEN
    PRINT "medium"
ELSE
    PRINT "tiny"
END IF
IF i = 7 THEN
    IF i > 1 THEN PRINT "nested"
END IF
FOR i = 1 TO 5: PRINT i;: NEXT: PRINT i
FOR i = 10 TO 1 STEP -3: PRINT i;: NEXT i: PRINT i
FOR i = 1 TO 0: PRINT "never": NEXT: PRINT i
FOR x = 0 TO 1 STEP 0.1: PRINT x;: NEXT: PRINT x
FOR d = 0 TO 1 STEP 0.1: PRINT d;: NEXT: PRINT d
FOR i = 1.5 TO 3.5: PRINT i;: NEXT: PRINT i
FOR l = 1 TO 3
    FOR j = 1 TO 2
        PRINT l * 10 + j;
    NEXT j
NEXT l
PRINT
FOR i = 32760 TO 32766 STEP 3: PRINT i;: NEXT: PRINT i
SYSTEM
