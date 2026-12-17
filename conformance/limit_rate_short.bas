' Probes: _LIMIT's rate on any host, timed with TIMER(.001) and printed as booleans: 60 frames of _LIMIT 60 take at least 59 periods (.983 s after the loop's first frame, which re-seeds; the case accepts .96 s or more). The upper bound of 8 s only catches a gross error: on the macos-latest runner a 9 ms sleep took 25 to 55 ms on average and frames came up to .107 s apart (#209), which bounds 60 frames by 6.4 s.
$CONSOLE:ONLY
DIM t AS DOUBLE, d AS DOUBLE, i AS INTEGER

_LIMIT 60
_DELAY .1
t = TIMER(.001)
FOR i = 1 TO 60
    _LIMIT 60
NEXT i
d = TIMER(.001) - t
IF d < 0 THEN d = d + 86400
PRINT "60 frames at 60"; d >= .96; d < 8
SYSTEM
