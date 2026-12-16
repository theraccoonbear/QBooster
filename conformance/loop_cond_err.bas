' DO WHILE/UNTIL, LOOP WHILE/UNTIL and WHILE...WEND conditions that raise a handled error (array subscript out of range) under ON ERROR ... RESUME NEXT: whether the loop is entered, continued or left
$CONSOLE:ONLY
DIM a(1 TO 3) AS INTEGER
DIM i AS INTEGER, n AS INTEGER
ON ERROR GOTO handler
a(1) = 1: a(2) = 1: a(3) = 1

n = 0: i = 4
DO WHILE a(i)
    n = n + 1
    PRINT "DO WHILE body"; n
    IF n >= 3 THEN EXIT DO
LOOP
PRINT "after DO WHILE:"; n

n = 0: i = 4
DO UNTIL a(i)
    n = n + 1
    PRINT "DO UNTIL body"; n
    IF n >= 3 THEN EXIT DO
LOOP
PRINT "after DO UNTIL:"; n

n = 0: i = 4
DO
    n = n + 1
    PRINT "LOOP WHILE body"; n
    IF n >= 3 THEN EXIT DO
LOOP WHILE a(i)
PRINT "after LOOP WHILE:"; n

n = 0: i = 4
DO
    n = n + 1
    PRINT "LOOP UNTIL body"; n
    IF n >= 3 THEN EXIT DO
LOOP UNTIL a(i)
PRINT "after LOOP UNTIL:"; n

n = 0: i = 4
WHILE a(i)
    n = n + 1
    PRINT "WHILE body"; n
    IF n >= 3 THEN GOTO wend_done
WEND
wend_done:
PRINT "after WHILE:"; n

' the condition raises an error only on the second test
n = 0: i = 2
DO WHILE a(i)
    n = n + 1
    PRINT "DO WHILE late body"; n
    i = i + 2
    IF n >= 3 THEN EXIT DO
LOOP
PRINT "after DO WHILE late:"; n; i

n = 0: i = 2
DO
    n = n + 1
    PRINT "LOOP WHILE late body"; n
    i = i + 2
    IF n >= 3 THEN EXIT DO
LOOP WHILE a(i - 2)
PRINT "after LOOP WHILE late:"; n; i

n = 0: i = 2
DO
    n = n + 1
    PRINT "LOOP UNTIL late body"; n
    i = i + 2
    IF n >= 3 THEN EXIT DO
LOOP UNTIL a(i - 2) = 0
PRINT "after LOOP UNTIL late:"; n; i

n = 0: i = 2
WHILE a(i)
    n = n + 1
    PRINT "WHILE late body"; n
    i = i + 2
    IF n >= 3 THEN GOTO wend_late_done
WEND
wend_late_done:
PRINT "after WHILE late:"; n; i

' a condition whose error comes from a function call
n = 0
DO
    n = n + 1
    PRINT "LOOP WHILE SQR body"; n
    IF n >= 3 THEN EXIT DO
LOOP WHILE SQR(-1) >= 0
PRINT "after LOOP WHILE SQR:"; n
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR; "at line"; _ERRORLINE
RESUME NEXT
