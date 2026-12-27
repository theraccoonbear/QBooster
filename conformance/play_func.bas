' PLAY(n): the seconds still to play of voice n; 0 when idle, for voices 1 to 3 (idle), and voice 0 for a number outside 0 to 3. Prints ranges, never clock values.
$CONSOLE:ONLY
DIM x AS DOUBLE, t0 AS DOUBLE, t AS DOUBLE, n AS LONG
PRINT "idle:"; PLAY(0); PLAY(1); PLAY(2); PLAY(3); PLAY(4)
PLAY "MB O4 L4 C"
x = PLAY(0)
PRINT "quarter note queued:"; x > .4; x <= .5
PRINT "bare PLAY:"; PLAY > .4
PRINT "PLAY(4) is voice 0:"; PLAY(4) > .4
PRINT "PLAY(-1) is voice 0:"; PLAY(-1) > .4
PRINT "voices 1 to 3 idle:"; PLAY(1); PLAY(2); PLAY(3)
PRINT "expression argument:"; PLAY(1 - 1) > .4
t0 = TIMER(.001)
n = 0
DO WHILE PLAY(0) > 0 AND n < 500
    _DELAY .01
    n = n + 1
LOOP
t = TIMER(.001) - t0
IF t < 0 THEN t = t + 86400
PRINT "drained:"; PLAY(0); n < 500
PRINT "took about the note's length:"; t > .3; t < 3
SOUND 440, 18.2
x = PLAY(0)
PRINT "one second of SOUND:"; x > .8; x <= 1
n = 0
DO WHILE PLAY(0) > 0 AND n < 500
    _DELAY .01
    n = n + 1
LOOP
PRINT "drained again:"; PLAY(0)
SOUND WAIT
PLAY "MB O4 L4 C C"
PRINT "paused: nothing queued:"; PLAY(0)
SOUND RESUME
x = PLAY(0)
PRINT "resumed: one second:"; x > .8; x <= 1
PLAY "MB O4 L4 C"
x = PLAY(0)
PRINT "queued behind the rest:"; x > 1.3; x <= 1.5
SYSTEM
