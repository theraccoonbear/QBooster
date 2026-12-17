' Probes: _LIMIT's frame clock, timed with TIMER(.001) and printed as booleans with wide margins: the run's first _LIMIT returns at once and the next waits a full period; a frame more than 32 ms late re-seeds the frame clock, so the frames after it are not cut short to catch up. The _DELAY first moves the program's millisecond clock past 0, which sub__limit takes to mean "no call yet": a first call within the program's first millisecond would not seed the frame clock, and the second would return at once (#319, ADR-1319).
$CONSOLE:ONLY
DIM t AS DOUBLE, d AS DOUBLE, i AS INTEGER

_DELAY .05
t = TIMER(.001)
_LIMIT .5
d = TIMER(.001) - t
IF d < 0 THEN d = d + 86400
PRINT "first call at once"; d < 1.5
t = TIMER(.001)
_LIMIT .5
d = TIMER(.001) - t
IF d < 0 THEN d = d + 86400
PRINT "second call waits a period"; d >= 1.9; d < 6

_LIMIT 10
_DELAY .5
_LIMIT 10
t = TIMER(.001)
FOR i = 1 TO 5
    _LIMIT 10
NEXT i
d = TIMER(.001) - t
IF d < 0 THEN d = d + 86400
PRINT "late frame re-seeds"; d >= .45; d < 3
SYSTEM
