' Probes: _LIMIT errors: a rate of 0, a negative rate and a rate under one frame a minute are error 5 and the statement waits for nothing.
$CONSOLE:ONLY
DIM e AS INTEGER, t AS DOUBLE, d AS DOUBLE, r AS DOUBLE
ON ERROR GOTO Trap

t = TIMER
e = 0
_LIMIT 0
PRINT "zero, e ="; e
e = 0
_LIMIT -5
PRINT "negative, e ="; e
r = 0.01
e = 0
_LIMIT r
PRINT "slow, e ="; e
d = TIMER - t
IF d < 0 THEN d = d + 86400
PRINT "no wait"; d < 2
SYSTEM

Trap:
e = ERR
PRINT "  trap"; ERR
RESUME NEXT
