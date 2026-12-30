' MF (the default) waits at the end of the string of an X as at the end of the PLAY; with MB nothing waits. Prints lower and upper bounds.
$CONSOLE:ONLY
DIM t0 AS DOUBLE, a AS STRING
a = "L4 C C C C"
t0 = TIMER(.001)
PLAY "X" + VARPTR$(a)
PRINT "X alone waited at least 1.5 s:"; Since(t0) >= 1.5
PRINT "at most .36 s left:"; PLAY(0) <= .36
t0 = TIMER(.001)
PLAY "X" + VARPTR$(a) + " C C"
PRINT "X and more waited at least 2.4 s:"; Since(t0) >= 2.4
PRINT "at most .45 s left:"; PLAY(0) <= .45
t0 = TIMER(.001)
PLAY "MB X" + VARPTR$(a) + " C C"
PRINT "MB came back within 1 s:"; Since(t0) < 1
PRINT "more than 2 s left:"; PLAY(0) > 2
SYSTEM
FUNCTION Since# (t0 AS DOUBLE)
    DIM t AS DOUBLE
    t = TIMER(.001) - t0
    IF t < 0 THEN t = t + 86400
    Since# = t
END FUNCTION
