' _SCREENMOVE with neither _MIDDLE nor x, y and with both: compiled, and error 5 when run, in a console program too; ELSE after its arguments
$CONSOLE:ONLY
ON ERROR GOTO oops
DIM c AS LONG
PRINT "neither"
_SCREENMOVE
PRINT "both"
_SCREENMOVE _MIDDLE 1, 2
PRINT "one line IF"
IF c THEN _SCREENMOVE 1, 2 ELSE _SCREENMOVE
IF c = 0 THEN _SCREENMOVE 1, 2 ELSE _SCREENMOVE 3, 4
IF c = 0 THEN _SCREENMOVE _MIDDLE ELSE _SCREENMOVE
_SCREENMOVE (1), _RGB(1, 2, 3)
PRINT "end"
SYSTEM
oops:
PRINT "error"; ERR
RESUME NEXT
