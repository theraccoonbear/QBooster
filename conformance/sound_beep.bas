' BEEP: prints nothing, queues nothing (PLAY(0) stays 0) and does not wait.
$CONSOLE:ONLY
DIM t0 AS DOUBLE, t AS DOUBLE, i AS LONG
PRINT "before"
t0 = TIMER(.001)
BEEP
BEEP: BEEP
FOR i = 1 TO 3: BEEP: NEXT
t = TIMER(.001) - t0
IF t < 0 THEN t = t + 86400
PRINT "after"
PRINT "idle:"; PLAY(0)
PRINT "no wait:"; t < 1
IF PLAY(0) = 0 THEN BEEP ELSE PRINT "never"
SYSTEM
