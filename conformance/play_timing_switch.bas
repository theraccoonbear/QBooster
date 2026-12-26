' MB and MF inside one string: MF at the end waits for the string, MB at the end waits for what MF was playing. Prints lower bounds of the waits.
$CONSOLE:ONLY
DIM t0 AS DOUBLE, t AS DOUBLE
t0 = TIMER(.001)
PLAY "MB O4 L4 C C MF"
t = TIMER(.001) - t0
IF t < 0 THEN t = t + 86400
PRINT "MF at the end waited at least .6 s:"; t >= .6
DO WHILE PLAY(0) > 0
    _DELAY .05
LOOP
t0 = TIMER(.001)
PLAY "MF O4 L4 C C MB"
t = TIMER(.001) - t0
IF t < 0 THEN t = t + 86400
PRINT "MB at the end waited at least .6 s:"; t >= .6
SYSTEM
