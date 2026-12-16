' Probes: _LIMIT's frame clock, timed with TIMER(.001) and printed as booleans with wide margins: the run's first _LIMIT returns at once and the next waits a full period; a frame more than 32 ms late re-seeds the frame clock, so the frames after it are not cut short to catch up.
$CONSOLE:ONLY
DIM t AS DOUBLE, d AS DOUBLE, i AS INTEGER

t = TIMER(.001)
_LIMIT .5
d = TIMER(.001) - t
PRINT "first call at once"; d < 1.5
t = TIMER(.001)
_LIMIT .5
d = TIMER(.001) - t
PRINT "second call waits a period"; d >= 1.9; d < 6

_LIMIT 10
_DELAY .5
_LIMIT 10
t = TIMER(.001)
FOR i = 1 TO 5
    _LIMIT 10
NEXT i
d = TIMER(.001) - t
PRINT "late frame re-seeds"; d >= .45; d < 3
SYSTEM
