' PLAY(n) per voice: PLAY with several strings queues each voice's music separately; a voice left out stays idle. Prints ranges, never clock values.
$CONSOLE:ONLY
DIM x AS DOUBLE, y AS DOUBLE, n AS LONG
PLAY "MB O4 L4 C", "MB O4 L2 C", , "MB O4 L1 C"
x = PLAY(0)
y = PLAY(1)
PRINT "voice 0, a quarter note:"; x > .4; x <= .5
PRINT "voice 1, a half note:"; y > .9; y <= 1
PRINT "voice 2, left out:"; PLAY(2)
PRINT "voice 3, a whole note:"; PLAY(3) > 1.9; PLAY(3) <= 2
PRINT "longest last:"; PLAY(3) > PLAY(1); PLAY(1) > PLAY(0)
PRINT "PLAY(7) is voice 0:"; PLAY(7) > .3; PLAY(7) <= .5
PLAY "MB O4 L4 C", , "MB O4 L4 C C"
PRINT "voice 0 queued behind its note:"; PLAY(0) > .8; PLAY(0) <= 1
PRINT "voice 2 now:"; PLAY(2) > .9; PLAY(2) <= 1
SOUND 440, 18.2, 1, 0, 1, 0, 2
PRINT "SOUND on voice 2 queued behind its music:"; PLAY(2) > 1.9; PLAY(2) <= 2
SOUND WAIT
SOUND 440, 18.2, 1, 0, 1, 0, 1
PLAY "MB C", "MB C"
PRINT "paused: voice 1 holds what it had:"; PLAY(1) > .1
SOUND RESUME
PRINT "resumed: voice 1 queued the second and the PLAY:"; PLAY(1) > 1.1
SYSTEM
