' MB returns at once: a two second PLAY string or SOUND is queued and the call returns well within a second. Prints an upper bound of the return and what is queued.
$CONSOLE:ONLY
DIM t0 AS DOUBLE, t AS DOUBLE, x AS DOUBLE
t0 = TIMER(.001)
PLAY "MB O4 L4 C C C C"
t = TIMER(.001) - t0
IF t < 0 THEN t = t + 86400
PRINT "PLAY returned within a second:"; t < 1
x = PLAY(0)
PRINT "two seconds queued:"; x > 1.5; x <= 2
t0 = TIMER(.001)
SOUND 440, 36.4
t = TIMER(.001) - t0
IF t < 0 THEN t = t + 86400
PRINT "SOUND after MB returned within a second:"; t < 1
x = PLAY(0)
PRINT "four seconds queued:"; x > 3.5; x <= 4
SYSTEM
