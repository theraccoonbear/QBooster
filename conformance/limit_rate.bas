' Probes: _LIMIT's rate, timed with TIMER(.001) and printed as booleans with a wide margin: 300 frames of _LIMIT 60 take 5 s (299 periods after the loop's first frame, which re-seeds; qb64pe 4.5.0 measured 4.984 s three times in a row; the case accepts 4.9 to 8 s). The loop is half of #58's 600 frames so the case stays inside the 10 s run limit. The upper bound holds only where the host's sleep returns close to the time asked for (fine-sleep; #209); limit_rate_short checks the rate on every host.
' requires: fine-sleep
$CONSOLE:ONLY
DIM t AS DOUBLE, d AS DOUBLE, i AS INTEGER

_LIMIT 60
_DELAY .1
t = TIMER(.001)
FOR i = 1 TO 300
    _LIMIT 60
NEXT i
d = TIMER(.001) - t
IF d < 0 THEN d = d + 86400
PRINT "300 frames at 60"; d >= 4.9; d < 8
SYSTEM
