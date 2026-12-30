' stress: the four voices, raw samples and their length at once, for four seconds, while the audio thread reads (docs/adr/1622-*.md)
$CONSOLE:ONLY
DEFLNG A-Z
DIM t AS DOUBLE, u AS DOUBLE
t = TIMER(.001)
DO
    FOR v = 0 TO 3
        IF PLAY(v) < .1 THEN SOUND 200 + (n * 37) MOD 900, .1 + (n MOD 5) / 10, , , , , v
        ' nothing here takes the device's lock, which would order the two threads and hide a race
        u = TIMER(.001) + .003: DO: LOOP UNTIL TIMER(.001) > u
    NEXT
    IF n MOD 4 = 0 THEN
        FOR i = 1 TO 1500: _SNDRAW .1, -.1: NEXT
        u = TIMER(.001) + .003: DO: LOOP UNTIL TIMER(.001) > u
        DO: LOOP WHILE _SNDRAWLEN > .05
    END IF
    n = n + 1
LOOP UNTIL TIMER(.001) > t + 4
IF n > 40 THEN PRINT "done" ELSE PRINT "only"; n; "rounds"
SYSTEM
