' Probes: _LIMIT paces a loop to the rate (the first call of a run can be short); constant, variable and expression rates. TIMER moves in steps of about 1/18 s, so the bounds keep a wide margin (timing-robust booleans only). The _DELAY first moves the program's millisecond clock past 0, which sub__limit takes to mean "no call yet": a first call within the program's first millisecond would leave the loop unpaced (#319, ADR-1319).
$CONSOLE:ONLY
DIM t AS DOUBLE, d AS DOUBLE, i AS INTEGER, r AS SINGLE

_DELAY .05
t = TIMER
FOR i = 1 TO 11
    _LIMIT 20
NEXT i
d = TIMER - t
IF d < 0 THEN d = d + 86400
PRINT "loop"; d >= .35; d < 3

r = 2.5
t = TIMER
FOR i = 1 TO 2
    _LIMIT r
NEXT i
d = TIMER - t
IF d < 0 THEN d = d + 86400
PRINT "variable"; d >= .3; d < 3

t = TIMER
FOR i = 1 TO 5
    _LIMIT 5 * 2
NEXT i
d = TIMER - t
IF d < 0 THEN d = d + 86400
PRINT "expression"; d >= .3; d < 3
SYSTEM
