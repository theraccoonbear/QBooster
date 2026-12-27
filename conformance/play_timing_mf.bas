' MF (the default) makes PLAY wait while the string plays: 0.95 of its length less 0.25 s. Prints lower bounds of the wait and of what is left when it ends.
$CONSOLE:ONLY
DIM t0 AS DOUBLE, t AS DOUBLE, x AS DOUBLE
t0 = TIMER(.001)
PLAY "O4 L4 C C C C"
t = TIMER(.001) - t0
IF t < 0 THEN t = t + 86400
PRINT "waited at least 1.5 s:"; t >= 1.5
x = PLAY(0)
PRINT "at most .36 s left:"; x <= .36
SYSTEM
