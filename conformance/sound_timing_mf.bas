' SOUND in the default MF mode waits while the sound plays, as PLAY does. Prints a lower bound of the wait.
$CONSOLE:ONLY
DIM t0 AS DOUBLE, t AS DOUBLE
t0 = TIMER(.001)
SOUND 440, 36.4
t = TIMER(.001) - t0
IF t < 0 THEN t = t + 86400
PRINT "waited at least 1.5 s:"; t >= 1.5
SYSTEM
