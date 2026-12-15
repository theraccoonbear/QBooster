' DO/LOOP in every form, WHILE/WEND, EXIT DO and EXIT FOR (including from nested loops)
$CONSOLE:ONLY
DIM i AS INTEGER, j AS INTEGER
i = 0
DO WHILE i < 3
    PRINT "while"; i
    i = i + 1
LOOP
DO UNTIL i = 0
    PRINT "until"; i
    i = i - 1
LOOP
DO
    PRINT "loop while"; i
    i = i + 1
LOOP WHILE i < 2
DO
    PRINT "loop until"; i
    i = i + 1
LOOP UNTIL i >= 4
DO WHILE i > 100
    PRINT "never"
LOOP
DO
    PRINT "body runs once"; i
LOOP UNTIL -1
i = 0
DO
    i = i + 1
    IF i = 3 THEN EXIT DO
    PRINT "plain"; i
LOOP
PRINT "after exit do"; i
i = 0
WHILE i < 2
    PRINT "wend"; i
    i = i + 1
WEND
FOR i = 1 TO 10
    IF i = 4 THEN EXIT FOR
    PRINT "for"; i
NEXT i
PRINT "after exit for"; i
FOR i = 1 TO 3
    j = 0
    DO
        j = j + 1
        IF j > i THEN EXIT DO
        FOR k% = 1 TO 5
            IF k% = 2 THEN EXIT FOR
            PRINT i; j; k%
        NEXT
    LOOP
NEXT
DO: i = i + 1: LOOP UNTIL i > 20
PRINT i
DO WHILE i > 0: i = i - 7: LOOP: PRINT i
SYSTEM
