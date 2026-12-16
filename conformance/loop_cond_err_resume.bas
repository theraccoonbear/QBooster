' DO WHILE/UNTIL, LOOP WHILE/UNTIL and WHILE...WEND conditions that raise a handled error (array subscript out of range), with the handler RESUMEing to a label after the loop or inside its body
$CONSOLE:ONLY
DIM a(1 TO 3) AS INTEGER
DIM i AS INTEGER, n AS INTEGER, stage AS INTEGER
ON ERROR GOTO handler
a(1) = 1: a(2) = 1: a(3) = 1

stage = 1: n = 0: i = 4
DO WHILE a(i)
    n = n + 1
    PRINT "DO WHILE body"; n
    IF n >= 3 THEN EXIT DO
LOOP
after1:
PRINT "after DO WHILE:"; n

stage = 2: n = 0: i = 4
DO UNTIL a(i)
    n = n + 1
    PRINT "DO UNTIL body"; n
    IF n >= 3 THEN EXIT DO
LOOP
after2:
PRINT "after DO UNTIL:"; n

stage = 3: n = 0: i = 4
DO
    n = n + 1
    PRINT "LOOP WHILE body"; n
    IF n >= 3 THEN EXIT DO
LOOP WHILE a(i)
after3:
PRINT "after LOOP WHILE:"; n

stage = 4: n = 0: i = 4
DO
    n = n + 1
    PRINT "LOOP UNTIL body"; n
    IF n >= 3 THEN EXIT DO
LOOP UNTIL a(i)
after4:
PRINT "after LOOP UNTIL:"; n

stage = 5: n = 0: i = 4
WHILE a(i)
    n = n + 1
    PRINT "WHILE body"; n
    IF n >= 3 THEN GOTO after5
WEND
after5:
PRINT "after WHILE:"; n

' RESUME to a label inside the loop body
stage = 6: n = 0: i = 4
DO WHILE a(i)
    n = n + 1
    body6:
    PRINT "DO WHILE into body"; n
    IF n >= 3 THEN EXIT DO
LOOP
PRINT "after DO WHILE into body:"; n

stage = 7: n = 0: i = 4
DO UNTIL a(i)
    n = n + 1
    body7:
    PRINT "DO UNTIL into body"; n
    IF n >= 3 THEN EXIT DO
LOOP
PRINT "after DO UNTIL into body:"; n

stage = 8: n = 0: i = 4
DO
    n = n + 1
    body8:
    PRINT "LOOP WHILE into body"; n
    IF n >= 3 THEN EXIT DO
LOOP WHILE a(i)
PRINT "after LOOP WHILE into body:"; n

stage = 9: n = 0: i = 4
DO
    n = n + 1
    body9:
    PRINT "LOOP UNTIL into body"; n
    IF n >= 3 THEN EXIT DO
LOOP UNTIL a(i)
PRINT "after LOOP UNTIL into body:"; n

stage = 10: n = 0: i = 4
WHILE a(i)
    n = n + 1
    body10:
    PRINT "WHILE into body"; n
    IF n >= 3 THEN GOTO after10
WEND
after10:
PRINT "after WHILE into body:"; n
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR; "at line"; _ERRORLINE; "stage"; stage
SELECT CASE stage
    CASE 1: RESUME after1
    CASE 2: RESUME after2
    CASE 3: RESUME after3
    CASE 4: RESUME after4
    CASE 5: RESUME after5
    CASE 6: n = n + 1: RESUME body6
    CASE 7: n = n + 1: RESUME body7
    CASE 8: n = n + 1: RESUME body8
    CASE 9: n = n + 1: RESUME body9
    CASE ELSE: n = n + 1: RESUME body10
END SELECT
