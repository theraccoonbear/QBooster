' Probes: _LIMIT paces a loop to the rate (the first call of a run can be short); constant, variable and expression rates. TIMER moves in steps of about 1/18 s, so the bounds keep a wide margin (timing-robust booleans only).
$CONSOLE:ONLY
DIM t AS DOUBLE, d AS DOUBLE, i AS INTEGER, r AS SINGLE

t = TIMER
FOR i = 1 TO 11
    _LIMIT 20
NEXT i
d = TIMER - t
PRINT "loop"; d >= .35; d < 3

r = 2.5
t = TIMER
FOR i = 1 TO 2
    _LIMIT r
NEXT i
d = TIMER - t
PRINT "variable"; d >= .3; d < 3

t = TIMER
FOR i = 1 TO 5
    _LIMIT 5 * 2
NEXT i
d = TIMER - t
PRINT "expression"; d >= .3; d < 3
SYSTEM
