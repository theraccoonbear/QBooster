' Probes: _LIMIT: the first call returns at once, later calls pace a loop to the rate; constant, variable and expression rates (timing-robust booleans only).
$CONSOLE:ONLY
DIM t AS DOUBLE, d AS DOUBLE, i AS INTEGER, r AS SINGLE

t = TIMER
FOR i = 1 TO 6
    _LIMIT 20
NEXT i
d = TIMER - t
PRINT "loop"; d >= .2; d < 2

r = 2.5
t = TIMER
_LIMIT r
d = TIMER - t
PRINT "variable"; d >= .3; d < 2

t = TIMER
_LIMIT 5 * 2
d = TIMER - t
PRINT "expression"; d >= .06; d < 2
SYSTEM
