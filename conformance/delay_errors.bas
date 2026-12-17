' Probes: _DELAY errors: a negative count and a count above 2147483.647 are error 5 and the statement waits for nothing; the boundary 2147483.647 itself is not run.
$CONSOLE:ONLY
DIM e AS INTEGER, t AS DOUBLE, d AS DOUBLE, big AS DOUBLE
ON ERROR GOTO Trap

t = TIMER
e = 0
_DELAY -1
PRINT "negative, e ="; e
e = 0
_DELAY -0.001
PRINT "small negative, e ="; e
e = 0
_DELAY 2147484
PRINT "too long, e ="; e
big = 1E10
e = 0
_DELAY big
PRINT "huge, e ="; e
e = 0
_DELAY 0
PRINT "zero, e ="; e
d = TIMER - t
IF d < 0 THEN d = d + 86400
PRINT "no wait"; d < 2
SYSTEM

Trap:
e = ERR
PRINT "  trap"; ERR
RESUME NEXT
