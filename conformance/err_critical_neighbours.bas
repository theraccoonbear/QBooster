' Codes next to the critical ones (10, 12, 255, 258, 262, 269, 272, 501, 519) still reach the ON ERROR handler
$CONSOLE:ONLY
DIM i AS INTEGER, c AS LONG
ON ERROR GOTO h
FOR i = 1 TO 9
    READ c
    ERROR c
    PRINT "after"; c
NEXT
PRINT "done"
SYSTEM

h:
PRINT "handler"; ERR
RESUME NEXT

DATA 10, 12, 255, 258, 262, 269, 272, 501, 519
