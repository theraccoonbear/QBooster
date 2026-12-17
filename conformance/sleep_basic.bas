' Probes: SLEEP n in a console program with no key pressed waits n seconds; n is rounded to a LONG, ties to even (1.5 sleeps 2 s, 2.5 sleeps 2 s); constant, variable and expression forms. Timed with TIMER(.001), booleans with wide margins. SLEEP with no argument, 0 or a negative count has no time limit (in a console program it does not return) and is not run.
$CONSOLE:ONLY
DIM t AS DOUBLE, d AS DOUBLE, s AS SINGLE

t = TIMER(.001)
SLEEP 1
d = TIMER(.001) - t
IF d < 0 THEN d = d + 86400
PRINT "SLEEP 1"; d >= .95; d < 4

s = 1.5
t = TIMER(.001)
SLEEP s
d = TIMER(.001) - t
IF d < 0 THEN d = d + 86400
PRINT "SLEEP 1.5"; d >= 1.95; d < 5

t = TIMER(.001)
SLEEP 5 / 2
d = TIMER(.001) - t
IF d < 0 THEN d = d + 86400
PRINT "SLEEP 5 / 2"; d >= 1.95; d < 2.9
SYSTEM
